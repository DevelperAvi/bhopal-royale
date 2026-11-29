extends Node
class_name NetSession
# LAN multiplayer, phase 1 (autoload "Net" — same node path on every peer).
#
#   Host (listen server): Net.host()      -> ENet server on PORT
#   Client:               Net.join(ip)    -> connects to the host
#
# Each peer simulates its OWN player and sends a compact state 20x/s
# (unreliable); everyone shows the others as RemotePlayer avatars with
# interpolation. The host starts the match for all with a shared seed, so
# zone, drop plane and loot positions match. Bots and vehicles are not
# synced yet (phase 2), so LAN matches run without them.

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
var _demo_walk := false
var _demo_t := 0.0
var _demo_attack := false           # test: --lan-demo-attack hits the other player every 0.5 s after landing
var _demo_hit_t := 0.0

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

func mode_text() -> String:
	return "%dv%d" % [team_size, team_size]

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
	return "HOSTING  %s  •  %s  •  players: %d" % [local_ip(), mode_text(), peer_count()]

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
	return true

func join(ip: String) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), PORT)
	if err != OK:
		_set_status("Join failed")
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_set_status("Connecting to %s…" % ip)
	return true

func leave() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	in_match = false
	_started = false
	_auto_start_t = -1.0
	alive.clear()
	_last_hitter = 0
	teams.clear()
	infos.clear()
	for id in _avatars.keys():
		_remove_avatar(id)
	peers_changed.emit(0)

func local_ip() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			if not ip.begins_with("172.17.") and not ip.begins_with("172.21."):
				return ip
	return "?"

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
	if ids.size() > team_size * 2:
		_set_status("Too many players for %s — pick a bigger mode" % mode_text())
		return
	# Fill team 0 first, then team 1 (empty slots get bots).
	var t: Dictionary = {}
	for i in ids.size():
		t[ids[i]] = 0 if i < team_size else 1
	_started = true
	_auto_start_t = -1.0
	_rpc_start.rpc(randi(), t, team_size, infos)

@rpc("authority", "call_local", "reliable")
func _rpc_start(seed_v: int, team_map: Dictionary = {}, ts: int = 1, roster: Dictionary = {}) -> void:
	match_seed = seed_v
	teams = team_map
	team_size = ts
	for id in roster: # everyone starts from the host's exact player list
		infos[id] = roster[id]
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
	_push_alive(true)

# Back in the lobby after a match: keep the connection, clear match state.
func back_to_lobby() -> void:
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
	return str((infos.get(id, {}) as Dictionary).get("name", "Player"))

func _push_alive(reset := false) -> void:
	var gm := _gm()
	if gm and gm.has_method("net_alive_changed"):
		gm.net_alive_changed(alive_count(), reset, enemies_alive())

# Our bullet / grenade hit another player's hitbox on this machine.
func send_hit(target_id: int, amount: float, headshot: bool) -> void:
	if in_match and alive.get(target_id, false):
		_rpc_hit.rpc_id(target_id, amount, headshot)

@rpc("any_peer", "reliable")
func _rpc_hit(amount: float, headshot: bool) -> void:
	if not in_match:
		return
	var from_id := multiplayer.get_remote_sender_id()
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("take_damage"):
		return
	_last_hitter = from_id
	var av: Variant = _avatars.get(from_id)
	player.take_damage(amount, av if is_instance_valid(av) else null, headshot)

# GameManager: our own fighter just died.
func local_died() -> void:
	var me := multiplayer.get_unique_id()
	if not alive.get(me, false):
		return
	alive[me] = false
	_rpc_died.rpc(_last_hitter)

@rpc("any_peer", "reliable")
func _rpc_died(killer_id: int) -> void:
	var victim_id := multiplayer.get_remote_sender_id()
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

# ---------------- state sync ----------------
func _process(delta: float) -> void:
	if _auto_start_t > 0.0:
		_auto_start_t -= delta
		if _auto_start_t <= 0.0:
			host_start_match()
	if not is_active() or not in_match:
		return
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
	_rpc_state.rpc(player.global_position, yaw, pitch, Vector2(vel.x, vel.z).length(), int(player.get("move_state")), flags, str(player.get("current_weapon")))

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
	var info: Dictionary = infos.get(id, {"name": "Player %d" % id, "char": "nawab_e_bhopal"})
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
