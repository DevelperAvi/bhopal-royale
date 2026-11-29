extends SceneTree
# Acts as a second online user from the desktop: registers/logs in, goes
# online, and sends a friend request to a target username, then stays
# connected (so it shows as "online" on the other device) until killed.
#   godot --headless --path . --script res://tests/desktop_user.gd -- USER PASS TARGET

const KEY := "bhopalroyale_serverkey_change_me"
const HOST := "127.0.0.1"
const PORT := 7350
const SCHEME := "http"

var _socket = null

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var user := args[0] if args.size() > 0 else "desktop1"
	var pw := args[1] if args.size() > 1 else "pass1234"
	var target := args[2] if args.size() > 2 else "Avi"

	var nak = load("res://addons/com.heroiclabs.nakama/Nakama.gd").new()
	root.add_child(nak)
	var client = nak.create_client(KEY, HOST, PORT, SCHEME)

	var s = await client.authenticate_email_async(user + "@bhopalroyale.local", pw, user, true)
	if s.is_exception():
		print("LOGIN FAIL: ", s.get_exception().message)
		quit(); return
	print("DESKTOP signed in as ", user)

	_socket = nak.create_socket_from(client)
	var r = await _socket.connect_async(s, true) # appear online
	if r != null and r.has_method("is_exception") and r.is_exception():
		print("SOCKET FAIL: ", r.get_exception().message)
	else:
		print("DESKTOP online=", _socket.is_connected_to_host())

	var af = await client.add_friends_async(s, null, [target])
	if af.is_exception():
		print("ADD FRIEND FAIL: ", af.get_exception().message)
	else:
		print("DESKTOP sent friend request to ", target)

	var fl = await client.list_friends_async(s, null, 100, null)
	if not fl.is_exception():
		for f in fl.friends:
			print("   friend ", f.user.username, " state=", f.state, " online=", f.user.online)

	print("DESKTOP staying online — close this process to go offline")
	# Keep the socket alive (stay "online") by never quitting.
	while true:
		await create_timer(5.0).timeout
		print("DESKTOP heartbeat online=", _socket.is_connected_to_host())
