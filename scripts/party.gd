extends Node
class_name PartyLink

# Lobby party on the same Wi-Fi.
#  - Discovery: every game in the lobby broadcasts a small "hi" on UDP
#    DISCO_PORT about once a second; whoever hears it answers with a direct
#    (unicast) "hi", so it still works on phones that drop broadcasts.
#  - Invites: INVITE makes us the party leader (NetSession host) if we are not
#    in a party yet and sends the target our leader's address; ACCEPT joins it.
#  - Outfits: party members' outfits are kept in NetSession.infos, so the
#    lobby stage can show everyone standing together.
# Lives under the NetSession node (same path on every peer, so RPCs work).

signal nearby_changed
signal invite_received(from_name: String, from_key: String)
signal notice(text: String)

const DISCO_PORTS := [7779, 7780]   # second port lets two copies share one PC (tests)
const HELLO_EVERY := 1.2
const FORGET_AFTER := 5.0

static var I: PartyLink = null

var my_key := ""                    # random id for this game instance
var nearby: Dictionary = {}         # key -> {name, char, ip, port, seen, leader}
var pending_invite: Dictionary = {} # from an invite we got: {key, name, ip}
var invited: Dictionary = {}        # key -> time we invited them
var _udp := PacketPeerUDP.new()
var _port := 0
var _t := 0.0
var _replied: Dictionary = {}       # key -> time we last answered them directly
var _auto_invite := false
var _auto_accept := false

static func ensure() -> PartyLink:
	if I and is_instance_valid(I):
		return I
	if NetSession.I == null:
		return null
	var p := PartyLink.new()
	p.name = "PartyLink"
	NetSession.I.add_child(p)
	return p

func _ready() -> void:
	I = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	my_key = "%08x%08x" % [rng.randi(), rng.randi()]
	for p in DISCO_PORTS:
		if _udp.bind(p) == OK:
			_port = p
			break
	_udp.set_broadcast_enabled(true)
	for a in OS.get_cmdline_user_args():
		if a == "--party-auto-invite":
			_auto_invite = true
		elif a == "--party-auto-accept":
			_auto_accept = true

func _exit_tree() -> void:
	_udp.close()
	if I == self:
		I = null

func _my_name() -> String:
	var prof := get_node_or_null("/root/PlayerProfile")
	var nm: String = str(prof.get("player_name")) if prof else ""
	return nm if nm != "" else "Player"

func _my_char() -> String:
	var prof := get_node_or_null("/root/PlayerProfile")
	return str(prof.get("selected_character_id")) if prof else "nawab_e_bhopal"

func _in_lobby() -> bool:
	return NetSession.I != null and not NetSession.I.in_match

# ---------------- discovery ----------------
func _process(delta: float) -> void:
	_read_packets()
	if not _in_lobby():
		return
	_t -= delta
	if _t <= 0.0:
		_t = HELLO_EVERY
		_broadcast_hi()
		_expire()
		if _auto_invite and not nearby.is_empty() and invited.is_empty():
			invite(nearby.keys()[0])

func _hi_packet(direct: bool) -> PackedByteArray:
	var leader := NetSession.hosting()
	return JSON.stringify({"t": "hi", "k": my_key, "n": _my_name(), "c": _my_char(), "d": direct,
		"l": leader, "m": NetSession.I.peer_count() if NetSession.active() else 1}).to_utf8_buffer()

func _send(ip: String, port: int, data: PackedByteArray) -> void:
	_udp.set_dest_address(ip, port)
	_udp.put_packet(data)

func _broadcast_hi() -> void:
	var pkt := _hi_packet(false)
	var targets: Array = ["255.255.255.255"]
	var lip := NetSession.I.local_ip() if NetSession.I else "?"
	if lip.count(".") == 3:
		var parts := lip.split(".")
		targets.append("%s.%s.%s.255" % [parts[0], parts[1], parts[2]])
	for ip in targets:
		for p in DISCO_PORTS:
			_send(ip, p, pkt)
	for p in DISCO_PORTS: # same-PC copies (tests)
		if p != _port:
			_send("127.0.0.1", p, pkt)

func _read_packets() -> void:
	while _udp.get_available_packet_count() > 0:
		var data := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		var msg: Variant = JSON.parse_string(data.get_string_from_utf8())
		if typeof(msg) != TYPE_DICTIONARY:
			continue
		var m: Dictionary = msg
		var key := str(m.get("k", ""))
		if key == "" or key == my_key:
			continue
		match str(m.get("t", "")):
			"hi":
				_on_hi(m, key, ip, port)
			"inv":
				_on_invite(m, key, ip)
			"dec":
				invited.erase(key)
				notice.emit("%s declined your invite" % str(m.get("n", "Player")))

func _on_hi(m: Dictionary, key: String, ip: String, port: int) -> void:
	var is_new := not nearby.has(key)
	var reply_port := int(DISCO_PORTS[0]) if port == 0 else port
	nearby[key] = {"name": str(m.get("n", "Player")), "char": str(m.get("c", "")), "ip": ip,
		"port": reply_port, "seen": Time.get_ticks_msec() / 1000.0, "leader": bool(m.get("l", false))}
	# They may not hear broadcasts (phones): answer them directly now and then.
	if not bool(m.get("d", false)) and _in_lobby():
		var now := Time.get_ticks_msec() / 1000.0
		if now - float(_replied.get(key, -99.0)) > 2.5:
			_replied[key] = now
			_send(ip, reply_port, _hi_packet(true))
	if is_new and OS.is_debug_build():
		print("PARTY nearby: %s at %s:%d (direct=%s)" % [str(m.get("n", "")), ip, reply_port, str(m.get("d", false))])
	if is_new:
		nearby_changed.emit()

func _expire() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var gone := false
	for key in nearby.keys():
		if now - float(nearby[key]["seen"]) > FORGET_AFTER:
			nearby.erase(key)
			gone = true
	if gone:
		nearby_changed.emit()

# True when this nearby player already plays in our party.
func is_member(key: String) -> bool:
	if not nearby.has(key) or not NetSession.active():
		return false
	var nm := str(nearby[key]["name"])
	for id in NetSession.I.infos:
		if id != NetSession.I.multiplayer.get_unique_id() and str((NetSession.I.infos[id] as Dictionary).get("name", "")) == nm:
			return true
	return false

# ---------------- invites ----------------
# Address of our party leader: us (start hosting if we have no party yet),
# or the host we already joined.
func _leader_ip() -> String:
	if not NetSession.active():
		if not NetSession.I.host():
			return ""
	if NetSession.hosting():
		return NetSession.I.local_ip()
	var peer := NetSession.I.multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		var host_peer := (peer as ENetMultiplayerPeer).get_peer(1)
		if host_peer:
			return host_peer.get_remote_address()
	return ""

func invite(key: String) -> void:
	if not nearby.has(key) or not _in_lobby():
		return
	var lip := _leader_ip()
	if lip == "" or lip == "?":
		notice.emit("Couldn't start a party (network?)")
		return
	invited[key] = Time.get_ticks_msec() / 1000.0
	var n: Dictionary = nearby[key]
	_send(str(n["ip"]), int(n["port"]), JSON.stringify({"t": "inv", "k": my_key, "n": _my_name(), "ip": lip}).to_utf8_buffer())
	notice.emit("Invite sent to %s" % str(n["name"]))
	nearby_changed.emit()

func _on_invite(m: Dictionary, key: String, from_ip: String) -> void:
	if not _in_lobby():
		return
	var ip := str(m.get("ip", ""))
	if not ip.is_valid_ip_address():
		ip = from_ip
	pending_invite = {"key": key, "name": str(m.get("n", "Player")), "ip": ip, "from_ip": from_ip}
	if OS.is_debug_build():
		print("PARTY invite from %s -> leader %s" % [pending_invite["name"], ip])
	invite_received.emit(pending_invite["name"], key)
	if _auto_accept:
		accept_invite()

func accept_invite() -> void:
	if pending_invite.is_empty():
		return
	var inv := pending_invite
	pending_invite = {}
	NetSession.I.join(str(inv["ip"]))
	notice.emit("Joining %s's party…" % str(inv["name"]))

func decline_invite() -> void:
	if pending_invite.is_empty():
		return
	var inv := pending_invite
	pending_invite = {}
	var n: Dictionary = nearby.get(inv["key"], {"port": DISCO_PORTS[0]})
	_send(str(inv["from_ip"]), int(n["port"]), JSON.stringify({"t": "dec", "k": my_key, "n": _my_name()}).to_utf8_buffer())

# ---------------- outfits ----------------
# Tell the party our new outfit (lobby stage + in-match look).
func share_outfit() -> void:
	if NetSession.I == null or not NetSession.active():
		return
	var me := NetSession.I.multiplayer.get_unique_id()
	_apply_outfit(me, _my_char())
	if NetSession.hosting():
		_rpc_outfit.rpc(_my_char(), me)
	else:
		_rpc_outfit.rpc_id(1, _my_char(), me)

@rpc("any_peer", "reliable")
func _rpc_outfit(char_id: String, about: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var id: int = about if sender == 1 else sender # only the host speaks for others
	_apply_outfit(id, char_id)
	if NetSession.hosting():
		for pid in multiplayer.get_peers():
			if pid != id:
				_rpc_outfit.rpc_id(pid, char_id, id)

func _apply_outfit(id: int, char_id: String) -> void:
	var info: Dictionary = NetSession.I.infos.get(id, {})
	if info.is_empty():
		return
	info["char"] = char_id
	NetSession.I.infos[id] = info
	NetSession.I.peers_changed.emit(NetSession.I.peer_count())
