extends Node
# Online account + friends backend (Nakama), autoload "Online".
#
# Handles identity only: register / login, a friends list with online
# presence, and "join my match" invites. Online matches are also relayed
# through this server (NetSession + NakamaMultiplayerBridge), so any phone
# can host: an invite / short code just carries the Nakama match id.
#
# The server runs in Docker on the PC and is reached through a fixed playit
# TCP tunnel (HOST/PORT below). Test against a local server with the
# command-line flag  --nakama=127.0.0.1:7350

signal auth_changed(logged_in: bool)
signal friends_changed()
signal invite_received(from_name: String, match_id: String)
signal notice(message: String)       # human-readable status / errors

const SERVER_KEY := "bhopalroyale_serverkey_change_me"
# playit.gg TCP tunnel -> 127.0.0.1:7350 on the PC (address never changes).
const HOST := "PLAYIT_HOST_HERE"
const PORT := 0
const SCHEME := "http"
const EMAIL_DOMAIN := "@bhopalroyale.local"  # username -> synthetic email
const INVITE_CODE := 1001
const SESSION_PATH := "user://session.dat"
const SessionClass = preload("res://addons/com.heroiclabs.nakama/api/NakamaSession.gd")

var client = null                     # NakamaClient
var session = null                    # NakamaSession
var socket = null                     # NakamaSocket
var username := ""

func _ready() -> void:
	var nak := get_node_or_null("/root/Nakama")
	if nak:
		var h := HOST
		var p := PORT
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--nakama="): # test: point at another server
				var hp := a.trim_prefix("--nakama=").split(":")
				h = hp[0]
				if hp.size() > 1:
					p = int(hp[1])
		# Log errors only: debug level prints login tokens to the device log.
		client = nak.create_client(SERVER_KEY, h, p, SCHEME, 10, NakamaLogger.LOG_LEVEL.ERROR)
	_try_restore_session.call_deferred()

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
		if ns.is_exception():
			_clear_session()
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
	if client == null:
		notice.emit("Online service unavailable")
		return false
	var email := user.to_lower() + EMAIL_DOMAIN
	var s = await client.authenticate_email_async(email, password, user, create)
	if s.is_exception():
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
