extends Node
class_name NetSession
# Multiplayer session (autoload "Net" — same node path on every peer).
#
#   Same Wi-Fi:  Net.host() / Net.join(ip)          -> ENet on PORT
#   Internet:    Net.host_online() / join_online(id) -> relayed by the Nakama
#                server (NakamaMultiplayerBridge); friends use a short code.
# Both give the same Godot multiplayer API, so everything below is shared.
#
# Each peer simulates its OWN player and sends a compact state 20x/s;
# everyone shows the others as RemotePlayer avatars with interpolation. The
# host starts the match for all with a shared seed, so zone, drop plane and
# loot positions match, and runs the bots for everyone.

signal status_changed(text: String)
signal peers_changed(count: int)
signal mode_changed

# Team mode: two teams of `team_size` (1v1 / 2v2 / 4v4). The host assigns
# teams at match start; bullets ignore teammates, grenades don't.
var team_size := 1
var teams: Dictionary = {}          # peer_id -> team (0 / 1) for this match

const PORT := 7777
const MAX_CLIENTS := 15
const SEND_HZ := 20.0

enum Mode { OFFLINE, HOST, CLIENT }
var mode: int = Mode.OFFLINE
var match_seed: int = 0
var in_match := false
var infos: Dictionary = {}          # peer_id -> {name, char, weapon}
var _avatars: Dictionary = {}       # peer_id -> RemotePlayer
var _send_t := 0.0
var _auto_start_t := -1.0
var _started := false               # host has launched the match (late joiners are turned away)
var alive: Dictionary = {}          # peer_id -> bool, this match's roster
var _last_hitter := 0               # peer who last damaged us (kill credit)
# Bots fill empty team slots. The host runs the real BotAI; every other peer
# shows a RemotePlayer puppet. Bots use negative ids (-1, -2, …) everywhere.
var bots: Dictionary = {}           # bot id -> {name, char}
var bot_nodes: Dictionary = {}      # host only: bot id -> BotAI
var _bot_send_t := 0.0
const BOT_SEND_HZ := 15.0
var _demo_walk := false
var _demo_t := 0.0
var _demo_attack := false           # test: --lan-demo-attack hits the other player every 0.5 s after landing
var _demo_hit_t := 0.0
var _demo_hunt := false             # test: --lan-demo-hunt moves enemy bots next to a joined player
var _demo_boat := false             # test: --lan-demo-boat boards the first boat and drives it
var _demo_boat_done := false
var _demo_boat_veh: Node = null
var _demo_boat_t := 0.0

static var I: NetSession = null

func _ready() -> void:
	I = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _set_status("Could not reach host"); leave())
	multiplayer.server_disconnected.connect(func(): _set_status("Host left the game"); leave())
	for a in OS.get_cmdline_user_args():
		if a == "--lan-demo-walk":
			_demo_walk = true
		elif a == "--lan-demo-boat":
			_demo_boat = true
		elif a == "--lan-demo-hunt":
			_demo_hunt = true
			_demo_attack = true
		elif a == "--lan-demo-attack":
			_demo_attack = true
		elif a.begins_with("--lan-mode="):
			team_size = clampi(int(a.trim_prefix("--lan-mode=")), 1, 4) # test: 1 / 2 / 4

func is_active() -> bool:
	return mode != Mode.OFFLINE

func is_host() -> bool:
	return mode == Mode.HOST

func peer_count() -> int:
	return infos.size()

const MATCH_SIZE := 20             # fighters per LAN match (people + bots)

static func mode_name(ts: int) -> String:
	return {1: "SOLO", 2: "DUO", 4: "SQUAD"}.get(ts, "SOLO")

func mode_text() -> String:
	return mode_name(team_size)

func team_count() -> int:
	return ceili(float(MATCH_SIZE) / float(team_size))

func set_team_size(ts: int) -> void:
	if is_active() and not is_host():
		return # only the host chooses
	team_size = clampi(ts, 1, 4)
	mode_changed.emit()
	if is_host():
		_rpc_mode.rpc(team_size)
		_set_status(_host_status())

@rpc("authority", "reliable")
func _rpc_mode(ts: int) -> void:
	team_size = ts
	mode_changed.emit()
	if not in_match:
		_set_status("JOINED host  •  %s  •  waiting for host to start" % mode_text())

func _host_status() -> String:
	if is_online_session():
		var c := ("code %s" % online_code) if online_code != "" else "making invite code…"
		return "HOSTING ONLINE  •  %s  •  %s  •  players: %d" % [c, mode_text(), peer_count()]
	var where := "local %s" % local_ip()
	if public_ip != "":
		where += "  •  ONLINE %s" % public_ip
	return "HOSTING  %s  •  %s  •  players: %d" % [where, mode_text(), peer_count()]

# Shown in the LAN host status; internet play goes through host_online().
var public_ip := ""
var _ip_req: HTTPRequest = null

func _fetch_public_ip() -> void:
	if public_ip != "" or _ip_req != null:
		return
	_ip_req = HTTPRequest.new()
	_ip_req.timeout = 8.0
	add_child(_ip_req)
	_ip_req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		var ip := body.get_string_from_utf8().strip_edges()
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and ip.is_valid_ip_address():
			public_ip = ip
			if is_host():
				_set_status(_host_status())
		_ip_req.queue_free()
		_ip_req = null)
	if _ip_req.request("https://api.ipify.org") != OK:
		_ip_req.queue_free()
		_ip_req = null

func team_of(id: int) -> int:
	return int(teams.get(id, -1))

func my_team() -> int:
	return team_of(multiplayer.get_unique_id())

func is_teammate(id: int) -> bool:
	return in_match and team_of(id) >= 0 and team_of(id) == my_team()

# Players still alive who are NOT on my team.
func enemies_alive() -> int:
	var n := 0
	for id in alive:
		if alive[id] and not is_teammate(id) and id != multiplayer.get_unique_id():
			n += 1
	return n

# ---------------- session ----------------
func host() -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_CLIENTS)
	if err != OK:
		_set_status("Host failed (port %d busy?)" % PORT)
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	infos[1] = _my_info()
	_set_status(_host_status())
	peers_changed.emit(peer_count())
	_fetch_public_ip()
	return true

# ---------------- online (relayed through Nakama) ----------------
# Internet matches don't need any tunnel on the host: every packet travels
# over each player's Nakama websocket and the server relays it. The host
# creates a Nakama match; friends join it by match id (via invite / code).
var _bridge = null                  # NakamaMultiplayerBridge while online
var online_match_id := ""
var online_code := ""               # short code friends type to join
var _join_timeout := -1.0
const ONLINE_JOIN_TIMEOUT := 12.0

func is_online_session() -> bool:
	return _bridge != null

func _online_node() -> Node:
	return get_node_or_null("/root/Online")

func _new_bridge() -> bool:
	var O := _online_node()
	if O == null or not O.logged_in():
		_set_status("Sign in first to play online")
		return false
	if not O.online():
		await O.ensure_socket()
	if not O.online():
		_set_status("Can't reach the game server — check your internet")
		return false
	_bridge = NakamaMultiplayerBridge.new(O.socket)
	_bridge.match_join_error.connect(func(ex):
		_set_status("Online: %s" % str(ex.message if ex else "error"))
		leave())
	multiplayer.multiplayer_peer = _bridge.multiplayer_peer
	return true

func host_online() -> bool:
	leave()
	_set_status("Creating online match…")
	if not await _new_bridge():
		return false
	var br = _bridge
	await br.create_match()
	if _bridge != br or br.match_state != NakamaMultiplayerBridge.MatchState.CONNECTED:
		if _bridge == br:
			_set_status("Could not create online match")
			leave()
		return false
	mode = Mode.HOST
	online_match_id = br.match_id
	infos[1] = _my_info()
	peers_changed.emit(peer_count())
	_set_status(_host_status())
	var O := _online_node()
	if O:
		var code: String = await O.create_invite_code(online_match_id)
		if _bridge == br and code != "":
			online_code = code
			_set_status(_host_status())
	return true

func join_online(match_id: String) -> bool:
	leave()
	if match_id.strip_edges() == "":
		_set_status("Match not found")
		return false
	_set_status("Connecting to online match…")
	if not await _new_bridge():
		return false
	mode = Mode.CLIENT
	online_match_id = match_id
	_join_timeout = ONLINE_JOIN_TIMEOUT
	_bridge.join_match(match_id) # finishes via connected_to_server
	return true

# Join by short invite code (online) — or by IP / host:port (same Wi-Fi).
func join_any(text: String) -> void:
	var t := text.strip_edges()
	if t == "":
		return
	if _looks_like_code(t):
		var O := _online_node()
		if O == null:
			return
		_set_status("Looking up code %s…" % t.to_upper())
		var mid: String = await O.resolve_invite_code(t)
		if mid == "":
			_set_status("Code %s not found — ask your friend for a new one" % t.to_upper())
			return
		await join_online(mid)
	else:
		join(t)

static func _looks_like_code(t: String) -> bool:
	if t.length() < 4 or t.length() > 8:
		return false
	for ch in t:
		if not ((ch >= "0" and ch <= "9") or (ch.to_upper() >= "A" and ch.to_upper() <= "Z")):
			return false
	return not t.is_valid_int() # a bare number is never a code

func join(ip: String) -> bool:
	leave()
	# Same-Wi-Fi join. Accepts "host", "host:port" or "host port"; a bare
	# host keeps the default PORT. (Internet matches use join_online.)
	var addr := ip.strip_edges().replace(" ", ":")
	var host_part := addr
	var port_part := PORT
	var colon := addr.rfind(":")
	if colon > 0 and not addr.ends_with(":"):
		var maybe := addr.substr(colon + 1).strip_edges()
		if maybe.is_valid_int():
			host_part = addr.substr(0, colon).strip_edges()
			port_part = clampi(int(maybe), 1, 65535)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_part, port_part)
	if err != OK:
		_set_status("Join failed")
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_set_status("Connecting to %s…" % addr)
	return true

func leave() -> void:
	mode = Mode.OFFLINE # first, so disconnect events during teardown are ignored
	_join_timeout = -1.0
	var br = _bridge
	_bridge = null
	online_match_id = ""
	online_code = ""
	if br:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new() # detach before its cleanup fires
		br.leave()
	elif multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	in_match = false
	_started = false
	_auto_start_t = -1.0
	alive.clear()
	_last_hitter = 0
	teams.clear()
	bots.clear()
	bot_nodes.clear()
	_veh_owners.clear()
	infos.clear()
	for id in _avatars.keys():
		_remove_avatar(id)
	peers_changed.emit(0)

func local_ip() -> String:
	# Prefer a real home LAN address; Docker/WSL virtual adapters use 172.x,
	# so only fall back to those if nothing better exists.
	var fallback := ""
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10."):
			return ip
		if ip.begins_with("172.") and fallback == "":
			fallback = ip
	return fallback if fallback != "" else "?"

func _my_info() -> Dictionary:
	var prof := get_node_or_null("/root/PlayerProfile")
	var nm: String = str(prof.get("player_name")) if prof and str(prof.get("player_name")) != "" else "Player"
	var ch: String = str(prof.get("selected_character_id")) if prof else "nawab_e_bhopal"
	return {"name": nm, "char": ch}

func _set_status(t: String) -> void:
	status_changed.emit(t)
	if OS.is_debug_build():
		print("NET ", t)

# ---------------- connection events ----------------
func _on_connected() -> void:
	if mode != Mode.CLIENT:
		return # a relayed host also flips to "connected"; only joiners say hello
	_join_timeout = -1.0
	infos[multiplayer.get_unique_id()] = _my_info()
	_rpc_hello.rpc_id(1, _my_info())
	_set_status("JOINED host  •  %s  •  waiting for host to start" % mode_text())

func _on_peer_connected(id: int) -> void:
	if is_host():
		if _started:
			# Match already running: no mid-match joins yet (phase 2).
			_rpc_reject.rpc_id(id, "Match already running — wait for the next one")
			get_tree().create_timer(0.5).timeout.connect(func():
				if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
					(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id))
			return
		# Tell the newcomer who is already here, and the mode.
		for pid in infos:
			_rpc_hello.rpc_id(id, infos[pid], pid)
		_rpc_mode.rpc_id(id, team_size)
		if _auto_host_flag():
			_auto_start_t = 6.0 # debug: hands-free LAN test, counted from the latest join

func _on_peer_disconnected(id: int) -> void:
	if mode == Mode.OFFLINE:
		return
	if id == 1 and mode == Mode.CLIENT and is_online_session():
		# Relayed matches have no "server" connection to drop: the host
		# leaving the Nakama match is how we learn they are gone.
		(func():
			if in_match:
				_rpc_abort()
			leave()
			_set_status("Host left the game")).call_deferred()
		return
	if is_host():
		for vid in _veh_owners.keys(): # free anything they were driving
			if int(_veh_owners[vid]) == id:
				_veh_owners.erase(vid)
				_rpc_vehicle_owner.rpc(vid, 0)
				var v := _veh(vid)
				if v:
					v.call("net_set_owner", 0)
	if in_match and alive.get(id, false):
		alive[id] = false
		var gm := _gm()
		if gm:
			gm.kill_feed.emit("%s left the match" % _name_of(id))
		_push_alive()
	infos.erase(id)
	_remove_avatar(id)
	peers_changed.emit(peer_count())
	if is_host():
		_set_status(_host_status())
		if peer_count() <= 1 and not _started:
			_auto_start_t = -1.0 # nobody left to play with

@rpc("authority", "reliable")
func _rpc_reject(reason: String) -> void:
	(func():
		leave()
		_set_status(reason)).call_deferred()

@rpc("any_peer", "reliable")
func _rpc_hello(info: Dictionary, about_id: int = 0) -> void:
	var sender := multiplayer.get_remote_sender_id()
	# Only the host may speak about other peers; clients introduce themselves.
	var id: int = about_id if (about_id != 0 and sender == 1) else sender
	if id == multiplayer.get_unique_id():
		return
	infos[id] = info
	peers_changed.emit(peer_count())
	if is_host():
		_set_status(_host_status())
		# The host is the roster: pass the newcomer on to everyone else.
		for pid in multiplayer.get_peers():
			if pid != id:
				_rpc_hello.rpc_id(pid, info, id)
	if in_match:
		_ensure_avatar(id)

# ---------------- match start ----------------
func host_start_match() -> void:
	if not is_host() or _started:
		return
	var ids: Array = infos.keys()
	ids.sort() # host (1) first, then in id order
	# Battle royale: MATCH_SIZE slots in teams of team_size. People who joined
	# fill the first teams together; bots take every other slot.
	var t: Dictionary = {}
	for i in ids.size():
		t[ids[i]] = i / team_size
	bot_nodes.clear()
	_veh_owners.clear()
	var gm := _gm()
	var total_slots: int = int(gm.get("effective_max_players")) if (ids.size() <= 1 and gm and bool(gm.get("is_mobile"))) else MATCH_SIZE
	var want_bots: int = maxi(0, total_slots - ids.size())
	if gm and gm.has_method("net_ensure_bots"):
		gm.net_ensure_bots(want_bots)
	var roster_bots: Dictionary = {}
	var slot := ids.size()
	var bid := -1
	for b in get_tree().get_nodes_in_group("bot"):
		if slot >= total_slots:
			break
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var bot := b as BotAI
		bot.net_id = bid
		bot.net_team = slot / team_size
		t[bid] = bot.net_team
		bot_nodes[bid] = bot
		roster_bots[bid] = {"name": bot.display_name, "char": bot.character_id}
		bid -= 1
		slot += 1
	_started = true
	_auto_start_t = -1.0
	_rpc_start.rpc(randi(), t, team_size, infos, roster_bots)

@rpc("authority", "call_local", "reliable")
func _rpc_start(seed_v: int, team_map: Dictionary = {}, ts: int = 1, roster: Dictionary = {}, roster_bots: Dictionary = {}) -> void:
	match_seed = seed_v
	teams = team_map
	team_size = ts
	for id in roster: # everyone starts from the host's exact player list
		infos[id] = roster[id]
	bots = roster_bots
	if OS.is_debug_build():
		print("NET start %s teams=%s me=%d" % [mode_text(), str(teams), multiplayer.get_unique_id()])
	var flow: Node = null
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n is AppFlow:
			flow = n
	if flow and flow.has_method("net_begin_match"):
		flow.call("net_begin_match")

# Called by GameManager when the local match has actually begun.
func on_local_match_started() -> void:
	in_match = true
	_last_hitter = 0
	alive.clear()
	alive[multiplayer.get_unique_id()] = true
	for id in infos:
		alive[id] = true
		if id != multiplayer.get_unique_id():
			_ensure_avatar(id)
	for id in bots:
		alive[id] = true
		if not is_host():
			_ensure_avatar(id) # puppet; the host has the real bot
	_push_alive(true)

# Back in the lobby after a match: keep the connection, clear match state.
func back_to_lobby() -> void:
	if is_host() and in_match:
		_rpc_abort.rpc() # the host left the match world: bots stop, end it for everyone
	bots.clear()
	bot_nodes.clear()
	_veh_owners.clear()
	in_match = false
	_started = false
	_auto_start_t = -1.0
	_last_hitter = 0
	alive.clear()
	teams.clear()
	for id in _avatars.keys():
		_remove_avatar(id)
	if is_host():
		_set_status(_host_status())
	elif mode == Mode.CLIENT:
		_set_status("JOINED host  •  %s  •  waiting for host to start" % mode_text())

# ---------------- combat ----------------
func alive_count() -> int:
	var n := 0
	for id in alive:
		if alive[id]:
			n += 1
	return n

func _gm() -> Node:
	return get_tree().get_first_node_in_group("game_manager")

func _name_of(id: int) -> String:
	if id < 0:
		return str((bots.get(id, {}) as Dictionary).get("name", "Bot"))
	return str((infos.get(id, {}) as Dictionary).get("name", "Player"))

# Shared id of a fighter node on this machine (0 = unknown / the zone).
func code_of(n: Variant) -> int:
	if n == null or not is_instance_valid(n):
		return 0
	if n is RemotePlayer:
		return (n as RemotePlayer).peer_id
	if n is RemotePlayer.Hitbox:
		return (n as RemotePlayer.Hitbox).rp.peer_id
	if n is BotAI:
		return (n as BotAI).net_id
	if (n as Node).is_in_group("player"):
		return multiplayer.get_unique_id()
	return 0

# True when `n` is on my team in a LAN match (my bullets pass through it).
static func is_friendly(n: Variant) -> bool:
	var t := team_of_node(n)
	return t >= 0 and t == I.my_team()

# Team of a fighter node during a LAN match (-1 = none / solo).
static func team_of_node(n: Variant) -> int:
	if I == null or not I.in_match or n == null or not is_instance_valid(n):
		return -1
	if n is BotAI:
		return (n as BotAI).net_team
	var c := I.code_of(n)
	return I.team_of(c) if c != 0 else -1

@rpc("authority", "reliable")
func _rpc_abort() -> void:
	if not in_match:
		return
	var gm := _gm()
	if gm:
		gm.kill_feed.emit("Host left the match")
		if gm.has_method("_end_match"):
			gm._end_match(false)

func _push_alive(reset := false) -> void:
	var gm := _gm()
	if gm and gm.has_method("net_alive_changed"):
		gm.net_alive_changed(alive_count(), reset, enemies_alive(), teams_alive(), my_team())

# Teams that still have someone standing.
func teams_alive() -> Array:
	var out: Array = []
	for id in alive:
		if alive[id]:
			var t := team_of(id)
			if not out.has(t):
				out.append(t)
	return out

# Something on this machine (our bullet/grenade, or a host bot) hit the
# hitbox of fighter `target_id`. Players take the damage on their own device;
# bots take it on the host.
func send_hit(target_id: int, amount: float, headshot: bool, attacker: Node = null) -> void:
	if not in_match or not alive.get(target_id, false):
		return
	var by := code_of(attacker)
	if target_id < 0:
		if is_host():
			var bot: Variant = bot_nodes.get(target_id)
			if is_instance_valid(bot):
				(bot as BotAI).take_damage(amount, attacker, headshot)
		else:
			_rpc_bot_hit.rpc_id(1, target_id, amount, headshot)
	else:
		_rpc_hit.rpc_id(target_id, amount, headshot, by)

@rpc("any_peer", "reliable")
func _rpc_hit(amount: float, headshot: bool, by: int = 0) -> void:
	if not in_match:
		return
	var from_id := multiplayer.get_remote_sender_id()
	# Only the host may attribute a hit to someone else (its bots).
	var attacker_id: int = by if (from_id == 1 and by != 0) else from_id
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("take_damage"):
		return
	_last_hitter = attacker_id
	var av: Variant = _avatars.get(attacker_id)
	player.take_damage(amount, av if is_instance_valid(av) else null, headshot)

@rpc("any_peer", "reliable")
func _rpc_bot_hit(bot_id: int, amount: float, headshot: bool) -> void:
	if not is_host() or not in_match:
		return
	var bot: Variant = bot_nodes.get(bot_id)
	if not is_instance_valid(bot):
		return
	var shooter: Variant = _avatars.get(multiplayer.get_remote_sender_id())
	(bot as BotAI).take_damage(amount, shooter if is_instance_valid(shooter) else null, headshot)

# GameManager: our own fighter just died.
func local_died(victim: Node = null) -> void:
	var me := multiplayer.get_unique_id()
	if not alive.get(me, false):
		return
	alive[me] = false
	var killer := _last_hitter
	if victim:
		var veh: Variant = victim.get("current_vehicle")
		if veh != null and is_instance_valid(veh) and int((veh as Node).get("net_vid")) >= 0:
			vehicle_release(veh) # don't leave it frozen for everyone
		var k := code_of(victim.get("last_attacker"))
		if k != 0 and k != me:
			killer = k
	_rpc_died.rpc(killer)
	_push_alive() # may end the match if my team is now wiped out

# Host: one of its bots died -> tell everyone.
func host_bot_died(bot: BotAI) -> void:
	if not in_match or not alive.get(bot.net_id, false):
		return
	alive[bot.net_id] = false
	bot_nodes.erase(bot.net_id)
	_rpc_died.rpc(code_of(bot.last_attacker), bot.net_id)
	_push_alive()

@rpc("any_peer", "reliable")
func _rpc_died(killer_id: int, bot_victim: int = 0) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var victim_id: int = bot_victim if (sender == 1 and bot_victim < 0) else sender
	if not in_match or not alive.get(victim_id, false):
		return
	alive[victim_id] = false
	var gm := _gm()
	var me := multiplayer.get_unique_id()
	if gm:
		var killer: String = "The Safe Zone" if killer_id == 0 else ("You" if killer_id == me else _name_of(killer_id))
		gm.kill_feed.emit("%s eliminated %s" % [killer, _name_of(victim_id)])
		var av: Variant = _avatars.get(victim_id)
		if is_instance_valid(av) and gm.has_method("spawn_death_crate"):
			gm.spawn_death_crate((av as Node3D).global_position, (av as RemotePlayer).get_weapon())
	_remove_avatar(victim_id)
	if killer_id == me:
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("add_kill"):
			player.add_kill()
	_push_alive()

# Our shot, so others see a tracer and hear it.
func local_shot(from: Vector3, to: Vector3, weapon: String, suppressed: bool) -> void:
	if in_match:
		_rpc_shot.rpc(from, to, weapon, suppressed)

@rpc("any_peer", "unreliable")
func _rpc_shot(from: Vector3, to: Vector3, weapon: String, suppressed: bool) -> void:
	if not in_match:
		return
	var av: Variant = _avatars.get(multiplayer.get_remote_sender_id())
	if is_instance_valid(av):
		(av as RemotePlayer).show_shot(from, to, weapon, suppressed)

# ---------------- team voice chat ----------------
# VoiceChat hands us a compact audio packet; we fan it out to living teammates
# only (push-to-talk, so this fires ~10x/s just while someone is speaking).
func send_voice(data: PackedByteArray) -> void:
	if not in_match or data.is_empty():
		return
	var me := multiplayer.get_unique_id()
	for pid in multiplayer.get_peers():
		if pid > 0 and pid != me and is_teammate(pid) and alive.get(pid, false):
			_rpc_voice.rpc_id(pid, data)

@rpc("any_peer", "unreliable_ordered")
func _rpc_voice(data: PackedByteArray) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not in_match or not is_teammate(sender):
		return
	var v := get_node_or_null("/root/Voice")
	if v and v.has_method("receive"):
		v.receive(sender, data)

# ---------------- team quick chat radio ----------------
func send_quick_chat(msg_id: String, ping_pos: Vector3, has_ping: bool) -> void:
	if not in_match or multiplayer.multiplayer_peer == null:
		return
	var me := multiplayer.get_unique_id()
	for pid in multiplayer.get_peers():
		if pid > 0 and pid != me and is_teammate(pid) and alive.get(pid, false):
			_rpc_quick_chat.rpc_id(pid, msg_id, ping_pos, has_ping)

@rpc("any_peer", "reliable")
func _rpc_quick_chat(msg_id: String, ping_pos: Vector3, has_ping: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if not in_match or not is_teammate(sender):
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("receive_quick_chat"):
		p.receive_quick_chat(_name_of(sender), msg_id, ping_pos, has_ping)

# Host: a bot fired.
func bot_shot(bot_id: int, from: Vector3, to: Vector3, weapon: String) -> void:
	if in_match:
		_rpc_bot_shot.rpc(bot_id, from, to, weapon)

@rpc("authority", "unreliable")
func _rpc_bot_shot(bot_id: int, from: Vector3, to: Vector3, weapon: String) -> void:
	if not in_match:
		return
	var av: Variant = _avatars.get(bot_id)
	if is_instance_valid(av):
		(av as RemotePlayer).show_shot(from, to, weapon, false)

# Host: positions of all living bots, batched.
func _send_bot_states() -> void:
	var batch: Array = []
	for id in bot_nodes:
		var b: Variant = bot_nodes[id]
		if not is_instance_valid(b):
			continue
		var bot := b as BotAI
		var yaw: float = bot.model_root.global_rotation.y if bot.model_root else bot.global_rotation.y
		batch.append([id, bot.global_position, yaw, Vector2(bot.velocity.x, bot.velocity.z).length(), bot.move_state, bot.current_weapon])
	if not batch.is_empty():
		_rpc_bot_states.rpc(batch)

@rpc("authority", "unreliable_ordered")
func _rpc_bot_states(batch: Array) -> void:
	if not in_match:
		return
	for e in batch:
		var id: int = e[0]
		if not alive.get(id, false):
			continue
		var av := _ensure_avatar(id)
		if av:
			av.push_state(e[1], e[2], 0.0, e[3], e[4], 0, e[5])

# ---------------- state sync ----------------
func _process(delta: float) -> void:
	if _join_timeout > 0.0:
		_join_timeout -= delta
		if _join_timeout <= 0.0:
			leave()
			_set_status("Could not reach host — match ended or code is old")
	if _auto_start_t > 0.0:
		_auto_start_t -= delta
		if _auto_start_t <= 0.0:
			host_start_match()
	if not is_active() or not in_match:
		return
	if is_host() and not bot_nodes.is_empty():
		_bot_send_t -= delta
		if _bot_send_t <= 0.0:
			_bot_send_t = 1.0 / BOT_SEND_HZ
			_send_bot_states()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if _demo_walk:
		_demo_t += delta
		player.call("set_touch_move", Vector2(0.0, -0.7))
		player.rotate_y(delta * 0.35)
	if _demo_attack and int(player.get("move_state")) == 3:
		_demo_hit_t -= delta
		if _demo_hit_t <= 0.0:
			_demo_hit_t = 0.5
			for id in _avatars: # test only: hit the first ENEMY player through its hitbox
				var av: RemotePlayer = _avatars[id]
				if is_instance_valid(av) and av.hitbox and not av.is_teammate:
					# Real bullet ray from 3 m beside them, so the hitbox collision is exercised.
					var tgt := av.global_position + Vector3(0, 1.2, 0)
					var q := PhysicsRayQueryParameters3D.create(tgt + Vector3(3, 0, 0), tgt)
					q.collision_mask = 1
					q.hit_from_inside = true
					q.exclude = [(player as CollisionObject3D).get_rid()]
					var res := player.get_world_3d().direct_space_state.intersect_ray(q)
					if not res.is_empty() and res.collider == av.hitbox:
						av.hitbox.take_damage(20.0, player, false)
					else:
						print("NETDBG demo ray missed: ", res.get("collider"))
					break
			if is_host() and _demo_hunt: # test only: put enemy bots 10 m from a joined player
				for aid in _avatars:
					var hv: RemotePlayer = _avatars[aid]
					if is_instance_valid(hv) and hv.peer_id > 0 and int(hv.get("_stance")) >= 0:
						var k := 0
						for id in bot_nodes:
							var hb: BotAI = bot_nodes[id]
							if is_instance_valid(hb) and hb.move_state == BotAI.MoveState.GROUND and hb.net_team != team_of(aid) and hb.global_position.distance_to(hv.global_position) > 30.0:
								hb.global_position = hv.global_position + Vector3(10.0 + k * 2.0, 0.5, 0.0)
								k += 1
						break
			if is_host() and not _demo_hunt: # test only: the host also hits enemy bots it runs
				for id in bot_nodes:
					var bot: BotAI = bot_nodes[id]
					if is_instance_valid(bot) and bot.net_team != my_team():
						bot.take_damage(20.0, player, false)
						break
	if _demo_boat and int(player.get("move_state")) == 3 and not _demo_boat_done:
		# test only: board the first boat and drive it
		var gm := _gm()
		if gm:
			for v in gm.get("net_vehicles"):
				if is_instance_valid(v) and str(v.get("vehicle_variant")) == "boat":
					_demo_boat_done = true
					player.global_position = (v as Node3D).global_position + Vector3(0, 1.0, 0)
					v.call("enter", player)
					_demo_boat_veh = v
					break
	if is_instance_valid(_demo_boat_veh) and _demo_boat_veh.get("driver") == player:
		var vb := _demo_boat_veh as RigidBody3D
		vb.apply_central_force(-vb.global_transform.basis.z * vb.mass * 6.0)
		_demo_boat_t += delta
		if _demo_boat_t > 25.0:
			_demo_boat_veh.call("request_exit")
	_send_t -= delta
	if _send_t > 0.0:
		return
	_send_t = 1.0 / SEND_HZ
	var model: Node3D = player.get("model_root")
	var yaw: float = model.global_rotation.y if model else player.global_rotation.y
	var arm: Node3D = player.get("spring_arm")
	var pitch: float = arm.rotation.x if arm else 0.0
	var vel: Vector3 = player.get("velocity")
	var flags := 0
	if player.get("is_crouching"): flags |= 1
	if player.get("is_proning"): flags |= 2
	if player.get("is_scoped"): flags |= 4
	var pos: Vector3 = player.global_position
	var veh: Node = player.get("current_vehicle")
	if veh and is_instance_valid(veh) and int(veh.get("net_vid")) >= 0:
		# Driving: others see us on the seat, and the vehicle follows our pose.
		if model:
			pos = model.global_position
		var vt: Transform3D = (veh as Node3D).global_transform
		_rpc_vehicle_pose.rpc(int(veh.get("net_vid")), vt.origin, vt.basis.get_rotation_quaternion())
	_rpc_state.rpc(pos, yaw, pitch, Vector2(vel.x, vel.z).length(), int(player.get("move_state")), flags, str(player.get("current_weapon")))

# ---------------- vehicles ----------------
var _veh_owners: Dictionary = {}    # host only: vehicle id -> driver peer id

func _veh(vid: int) -> Node:
	var gm := _gm()
	return gm.vehicle_by_net_id(vid) if gm and gm.has_method("vehicle_by_net_id") else null

func _veh_authority(veh: Node) -> int:
	var o: int = int(veh.get("net_owner"))
	return o if o != 0 else 1 # parked vehicles: the host

func vehicle_damage_is_mine(veh: Node) -> bool:
	return _veh_authority(veh) == multiplayer.get_unique_id()

# Our player got in: drive it locally right away; the host confirms or refuses.
func vehicle_claim(veh: Node) -> void:
	var vid: int = veh.get("net_vid")
	veh.call("net_set_owner", multiplayer.get_unique_id())
	if is_host():
		_host_claim(vid, 1)
	else:
		_rpc_vehicle_claim.rpc_id(1, vid)

func _host_claim(vid: int, who: int) -> void:
	var cur: int = int(_veh_owners.get(vid, 0))
	if cur == 0 or cur == who:
		_veh_owners[vid] = who
		_rpc_vehicle_owner.rpc(vid, who)
		var v := _veh(vid)
		if v:
			v.call("net_set_owner", who)
	elif who == 1:
		var v := _veh(vid)
		if v:
			v.call("request_exit")
			v.call("net_set_owner", cur)
	else:
		_rpc_vehicle_denied.rpc_id(who, vid, cur)

@rpc("any_peer", "reliable")
func _rpc_vehicle_claim(vid: int) -> void:
	if is_host():
		_host_claim(vid, multiplayer.get_remote_sender_id())

@rpc("authority", "reliable")
func _rpc_vehicle_owner(vid: int, who: int) -> void:
	var v := _veh(vid)
	if v and not (who != multiplayer.get_unique_id() and v.get("driver") != null):
		v.call("net_set_owner", who)

@rpc("authority", "reliable")
func _rpc_vehicle_denied(vid: int, owner_id: int) -> void:
	var v := _veh(vid)
	if v:
		v.call("request_exit") # someone got there first
		v.call("net_set_owner", owner_id)

# Our player got out (or died): hand it back with its final pose.
func vehicle_release(veh: Node) -> void:
	var vid: int = veh.get("net_vid")
	var t: Transform3D = (veh as Node3D).global_transform
	veh.call("net_set_owner", 0)
	if is_host():
		_veh_owners.erase(vid)
	_rpc_vehicle_release.rpc(vid, t.origin, t.basis.get_rotation_quaternion())

@rpc("any_peer", "reliable")
func _rpc_vehicle_release(vid: int, pos: Vector3, rot: Quaternion) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var v := _veh(vid)
	if is_host() and int(_veh_owners.get(vid, 0)) == sender:
		_veh_owners.erase(vid)
	if v and int(v.get("net_owner")) == sender:
		v.call("net_set_owner", 0)
		(v as Node3D).global_transform = Transform3D(Basis(rot), pos)

@rpc("any_peer", "unreliable_ordered")
func _rpc_vehicle_pose(vid: int, pos: Vector3, rot: Quaternion) -> void:
	if not in_match:
		return
	var v := _veh(vid)
	if v == null or v.get("driver") != null:
		return # we are driving it ourselves
	var sender := multiplayer.get_remote_sender_id()
	if int(v.get("net_owner")) != sender:
		v.call("net_set_owner", sender)
	v.call("net_push_pose", pos, rot)

func forward_vehicle_hit(veh: Node, amount: float) -> void:
	var to := _veh_authority(veh)
	if to != multiplayer.get_unique_id():
		_rpc_vehicle_hit.rpc_id(to, int(veh.get("net_vid")), amount)

@rpc("any_peer", "reliable")
func _rpc_vehicle_hit(vid: int, amount: float) -> void:
	var v := _veh(vid)
	if v:
		v.set("_net_apply_direct", true)
		v.call("take_damage", amount, null, false)
		if is_instance_valid(v):
			v.set("_net_apply_direct", false)

func vehicle_destroyed(vid: int) -> void:
	if is_host():
		_veh_owners.erase(vid)
	_rpc_vehicle_destroyed.rpc(vid)

@rpc("any_peer", "reliable")
func _rpc_vehicle_destroyed(vid: int) -> void:
	var v := _veh(vid)
	if v:
		if v.get("driver") != null:
			v.call("request_exit")
		v.queue_free()
	if is_host():
		_veh_owners.erase(vid)

@rpc("any_peer", "unreliable_ordered")
func _rpc_state(pos: Vector3, yaw: float, pitch: float, speed: float, mstate: int, flags: int, weapon: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not in_match:
		return
	if not alive.get(id, true):
		return # dead players stay gone
	var av := _ensure_avatar(id)
	if av:
		av.push_state(pos, yaw, pitch, speed, mstate, flags, weapon)

func _ensure_avatar(id: int) -> RemotePlayer:
	if _avatars.has(id) and is_instance_valid(_avatars[id]):
		return _avatars[id]
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var info: Dictionary = (bots if id < 0 else infos).get(id, {"name": "Player %d" % id, "char": "nawab_e_bhopal"})
	var av := RemotePlayer.new()
	av.name = "Remote_%d" % id
	scene.add_child(av)
	av.setup(str(info.get("name", "Player")), str(info.get("char", "nawab_e_bhopal")), id)
	av.set_team(is_teammate(id))
	_avatars[id] = av
	return av

func _remove_avatar(id: int) -> void:
	if _avatars.has(id):
		if is_instance_valid(_avatars[id]):
			_avatars[id].queue_free()
		_avatars.erase(id)

static func active() -> bool:
	return I != null and I.is_active()

static func hosting() -> bool:
	return I != null and I.is_host()

# Debug / test: auto-host (and auto-start when someone joins).
static func _auto_host_flag() -> bool:
	if "--lan-host" in OS.get_cmdline_user_args():
		return true
	return OS.is_debug_build() and FileAccess.file_exists("user://lan_host")

var _dbg_t := 0.0
func _physics_process(delta: float) -> void:
	if not OS.is_debug_build() or not in_match:
		return
	_dbg_t -= delta
	if _dbg_t > 0.0:
		return
	_dbg_t = 3.0
	var parts: Array = []
	for id in _avatars:
		if is_instance_valid(_avatars[id]):
			parts.append("%d@%s" % [id, str((_avatars[id] as Node3D).global_position.snapped(Vector3.ONE * 0.1))])
	var me := get_tree().get_first_node_in_group("player") as Node3D
	print("NETDBG me=%s state=%s avatars=[%s]" % [str(me.global_position.snapped(Vector3.ONE * 0.1)) if me else "-", str(me.get("move_state")) if me else "-", ", ".join(parts)])
	var gmv := _gm()
	if gmv:
		var vparts: Array = []
		for v in gmv.get("net_vehicles"):
			if is_instance_valid(v) and int(v.get("net_owner")) != 0:
				vparts.append("%d:%d@%s" % [int(v.get("net_vid")), int(v.get("net_owner")), str((v as Node3D).global_position.snapped(Vector3.ONE * 0.1))])
		if not vparts.is_empty():
			print("NETDBG driven=[%s]" % ", ".join(vparts))

# Alive fighters the local player can watch after dying: teammates first.
# Each entry: {"node": Node3D, "name": String, "mate": bool}.
func spectate_targets() -> Array:
	var mates: Array = []
	var others: Array = []
	for id in _avatars:
		var av: Variant = _avatars[id]
		if is_instance_valid(av) and alive.get(id, false):
			var e := {"node": av, "name": _name_of(id), "mate": is_teammate(id)}
			(mates if e["mate"] else others).append(e)
	for id in bot_nodes:
		var b: Variant = bot_nodes[id]
		if is_instance_valid(b) and alive.get(id, false):
			var dn: Variant = (b as Node).get("display_name")
			var e2 := {"node": b, "name": str(dn) if dn != null else "Bot", "mate": is_friendly(b)}
			(mates if e2["mate"] else others).append(e2)
	return mates + others
