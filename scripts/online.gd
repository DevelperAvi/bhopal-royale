extends Node
# Online account + friends backend (Nakama), autoload "Online".
#
# Handles identity only: register / login, a friends list with online
# presence, and "join my match" invites. Online matches are also relayed
# through this server (NetSession + NakamaMultiplayerBridge), so any phone
# can host: an invite / short code just carries the Nakama match id.
#
# The server runs in Docker on the PC behind a free Cloudflare quick tunnel,
# whose address changes on every restart. server/start_online.ps1 publishes
# the current address to the repo's "server-url" branch (server.json) and
# the game reads it from there at launch — no rebuild when it changes.
# Test against a local server with the command-line flag
#   --nakama=127.0.0.1:7350

signal auth_changed(logged_in: bool)
signal friends_changed()
signal invite_received(from_name: String, match_id: String)
signal notice(message: String)       # human-readable status / errors
signal server_ready()                # address lookup finished (client may still be null)

const SERVER_KEY := "bhopalroyale_serverkey_change_me"
# Where the current tunnel address is published (first that answers wins).
const ADDRESS_URLS := [
	"https://api.github.com/repos/DevelperAvi/bhopal-royale/contents/server.json?ref=server-url",
	"https://raw.githubusercontent.com/DevelperAvi/bhopal-royale/server-url/server.json",
]
const HOST_CACHE := "user://server_host.txt"
const EMAIL_DOMAIN := "@bhopalroyale.local"  # username -> synthetic email
const INVITE_CODE := 1001
const SESSION_PATH := "user://session.dat"
const SessionClass = preload("res://addons/com.heroiclabs.nakama/api/NakamaSession.gd")

var client = null                     # NakamaClient
var session = null                    # NakamaSession
var socket = null                     # NakamaSocket
var username := ""
var server_host := ""                 # current tunnel host (e.g. xyz.trycloudflare.com)
var _resolved := false
var _override := false                # --nakama= given: never look the address up

func _ready() -> void:
	# Menus pause the tree; the server lookup (HTTPRequest children) must
	# keep running or login waits forever.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup.call_deferred()

func _setup() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nakama="): # test: point at another server
			var hp := a.trim_prefix("--nakama=").split(":")
			_override = true
			_make_client(hp[0], int(hp[1]) if hp.size() > 1 else 7350, "http")
	if not _override:
		var h := await _fetch_server_host()
		if h == "":
			h = _cached_host() # offline lookup: try the last address we knew
		if h != "":
			_make_client(h, 443, "https")
	_resolved = true
	server_ready.emit()
	_try_restore_session()

func _make_client(h: String, p: int, scheme: String) -> void:
	var nak := get_node_or_null("/root/Nakama")
	if nak == null:
		return
	server_host = h
	# Log errors only: debug level prints login tokens to the device log.
	client = nak.create_client(SERVER_KEY, h, p, scheme, 10, NakamaLogger.LOG_LEVEL.ERROR)

func wait_ready() -> void:
	if not _resolved:
		await server_ready

func _cached_host() -> String:
	if FileAccess.file_exists(HOST_CACHE):
		return FileAccess.get_file_as_string(HOST_CACHE).strip_edges()
	return ""

# Ask GitHub for the server's current address. Returns "" if unreachable.
func _fetch_server_host() -> String:
	for url in ADDRESS_URLS:
		var req := HTTPRequest.new()
		req.timeout = 8.0
		add_child(req)
		var headers := PackedStringArray(["Accept: application/vnd.github.raw+json", "Cache-Control: no-cache"])
		if req.request(url, headers) != OK:
			req.queue_free()
			continue
		var res: Array = await req.request_completed
		req.queue_free()
		if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
			continue
		var d = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
		if typeof(d) == TYPE_DICTIONARY and str(d.get("host", "")) != "":
			var h := str(d["host"]).strip_edges()
			var f := FileAccess.open(HOST_CACHE, FileAccess.WRITE)
			if f:
				f.store_string(h)
			return h
	return ""

# The server restarted (new tunnel address)? Look it up again and rebuild
# the client. True when the address changed.
func _refresh_server() -> bool:
	if _override:
		return false
	var h := await _fetch_server_host()
	if h == "" or h == server_host:
		return false
	_make_client(h, 443, "https")
	return true

# Stay logged in: reload the saved token on launch, refreshing it if the
# short-lived auth token has expired but the refresh token is still valid.
func _try_restore_session() -> void:
	if client == null or logged_in():
		return
	if not FileAccess.file_exists(SESSION_PATH):
		return
	var f := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	var token := str(d.get("token", ""))
	var refresh := str(d.get("refresh", ""))
	if token == "":
		return
	var sess = SessionClass.new(token, false, refresh)
	if sess.is_expired():
		if refresh == "" or sess.is_refresh_expired():
			_clear_session()
			return
		var ns = await client.session_refresh_async(sess)
		if ns.is_exception() and await _refresh_server():
			ns = await client.session_refresh_async(sess) # server had moved
		if ns.is_exception():
			if not _is_network_error(ns.get_exception()):
				_clear_session() # really rejected; a network blip keeps the login
			return
		sess = ns
	session = sess
	username = session.username
	_save_session()
	auth_changed.emit(true)
	await _open_socket()

func _save_session() -> void:
	if session == null:
		return
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"token": session.token, "refresh": session.refresh_token}))

func _clear_session() -> void:
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(SESSION_PATH)

func logged_in() -> bool:
	return session != null and not session.is_expired()

func online() -> bool:
	return socket != null and socket.is_connected_to_host()

# ---------------- auth ----------------
# username + password, mapped to a synthetic unique email behind the scenes.
func login(user: String, password: String, create: bool) -> bool:
	user = user.strip_edges()
	if user.length() < 3 or password.length() < 8:
		notice.emit("Username 3+ and password 8+ characters")
		return false
	await wait_ready()
	if client == null:
		await _refresh_server()
	if client == null:
		notice.emit("Game server is offline — try again later")
		return false
	var email := user.to_lower() + EMAIL_DOMAIN
	var s = await client.authenticate_email_async(email, password, user, create)
	if s.is_exception() and _is_network_error(s.get_exception()) and await _refresh_server():
		s = await client.authenticate_email_async(email, password, user, create) # server had moved
	if s.is_exception():
		if _is_network_error(s.get_exception()):
			notice.emit("Game server is offline — try again later")
			return false
		notice.emit(_short(s.get_exception()))
		return false
	session = s
	username = user
	_save_session()
	auth_changed.emit(true)
	await _open_socket()
	return true

# Reconnect the realtime socket if it dropped (Wi-Fi blip, app resumed).
func ensure_socket() -> void:
	if logged_in() and not online():
		await _open_socket()
		if not online() and await _refresh_server():
			await _open_socket() # server had moved to a new address

# Real server answers carry an HTTP status (400/401/409…). No answer gives a
# small HTTPRequest result code instead; a dead Cloudflare tunnel gives 5xx.
func _is_network_error(ex) -> bool:
	return ex == null or int(ex.status_code) < 100 or int(ex.status_code) >= 500

func _open_socket() -> void:
	var nak := get_node_or_null("/root/Nakama")
	if nak == null:
		return
	if socket and socket.is_connected_to_host():
		socket.close()
	socket = nak.create_socket_from(client)
	socket.received_notification.connect(_on_notification)
	socket.received_status_presence.connect(func(_e): friends_changed.emit())
	var r = await socket.connect_async(session, true) # appear online
	if r.is_exception():
		notice.emit("Connect: " + _short(r.get_exception()))

func logout() -> void:
	if socket and socket.is_connected_to_host():
		socket.close()
	socket = null
	session = null
	username = ""
	_clear_session()
	auth_changed.emit(false)

# ---------------- friends ----------------
func add_friend(name: String) -> void:
	name = name.strip_edges()
	if not logged_in() or name == "":
		return
	if name.to_lower() == username.to_lower():
		notice.emit("You can't add yourself")
		return
	var r = await client.add_friends_async(session, null, [name])
	if r.is_exception():
		notice.emit("Add friend: " + _short(r.get_exception()))
	else:
		notice.emit("Friend request sent to %s" % name)
		friends_changed.emit()

func remove_friend(name: String) -> void:
	if not logged_in():
		return
	await client.delete_friends_async(session, PackedStringArray(), [name])
	friends_changed.emit()

# Returns an array of {user_id, name, state, online}.
# state: 0 mutual friend, 1 request sent, 2 request received, 3 blocked.
func list_friends() -> Array:
	if not logged_in():
		return []
	var r = await client.list_friends_async(session, null, 100, null)
	if r.is_exception():
		return []
	var out: Array = []
	for f in r.friends:
		out.append({
			"user_id": f.user.id,
			"name": f.user.username,
			"state": int(f.state),
			"online": bool(f.user.online),
		})
	return out

# ---------------- invites ----------------
# Invite a friend into the online match I'm hosting (or have joined).
func invite(user_id: String) -> void:
	if not logged_in():
		return
	var mid: String = NetSession.I.online_match_id if NetSession.I else ""
	if mid == "":
		notice.emit("Press HOST first, then invite")
		return
	var payload := JSON.stringify({"user_id": user_id, "match_id": mid, "from": username})
	var r = await client.rpc_async(session, "invite_send", payload)
	if r.is_exception():
		notice.emit("Invite: " + _short(r.get_exception()))
	else:
		notice.emit("Invite sent")

# ---------------- short invite codes ----------------
# Host: turn my match id into a short shareable code (e.g. "7K9Q2A").
func create_invite_code(match_id: String) -> String:
	if not logged_in() or match_id == "":
		return ""
	var r = await client.rpc_async(session, "code_create", JSON.stringify({"match_id": match_id}))
	if r.is_exception():
		notice.emit("Code: " + _short(r.get_exception()))
		return ""
	var d = JSON.parse_string(r.payload)
	return str(d.get("code", "")) if typeof(d) == TYPE_DICTIONARY else ""

# Friend: look up the match behind a code so we can join it.
func resolve_invite_code(code: String) -> String:
	if not logged_in():
		return ""
	var r = await client.rpc_async(session, "code_resolve", JSON.stringify({"code": code.strip_edges().to_upper()}))
	if r.is_exception():
		notice.emit("Code: " + _short(r.get_exception()))
		return ""
	var d = JSON.parse_string(r.payload)
	if typeof(d) != TYPE_DICTIONARY:
		return ""
	return str(d.get("match_id", ""))

func _on_notification(n) -> void:
	if int(n.code) != INVITE_CODE:
		return
	var c = n.content
	if typeof(c) == TYPE_STRING:
		c = JSON.parse_string(c)
	if typeof(c) != TYPE_DICTIONARY:
		return
	invite_received.emit(str(c.get("from", "Friend")), str(c.get("match_id", "")))

func _short(ex) -> String:
	if ex == null:
		return "error"
	var m := str(ex.message)
	return m if m != "" else "error"
