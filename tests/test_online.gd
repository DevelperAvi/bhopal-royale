extends SceneTree
# Headless check of the Nakama client path: two accounts, friend, invite RPC.
#   godot --headless --path . --script res://tests/test_online.gd

const KEY := "bhopalroyale_serverkey_change_me"
const HOST := "127.0.0.1"
const PORT := 7350
const SCHEME := "http"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame # let the SceneTree start pumping frames first
	var nak = load("res://addons/com.heroiclabs.nakama/Nakama.gd").new()
	root.add_child(nak)
	var client = nak.create_client(KEY, HOST, PORT, SCHEME)

	var ua := "itest_a_%d" % (Time.get_unix_time_from_system() as int)
	var ub := "itest_b_%d" % (Time.get_unix_time_from_system() as int)

	var sa = await client.authenticate_email_async(ua + "@bhopalroyale.local", "pass1234", ua, true)
	_check("auth A", sa)
	# Prove the realtime socket (wss) works through the tunnel too.
	var sock = nak.create_socket_from(client)
	var sr = await sock.connect_async(sa, true)
	if sr != null and sr.has_method("is_exception") and sr.is_exception():
		print("FAIL socket wss: ", sr.get_exception().message)
	else:
		print("OK socket wss connected=", sock.is_connected_to_host())
	var sb = await client.authenticate_email_async(ub + "@bhopalroyale.local", "pass1234", ub, true)
	_check("auth B", sb)

	# A adds B as a friend.
	var r1 = await client.add_friends_async(sa, null, [ub])
	_check("A add friend B", r1)
	# B adds A back -> mutual.
	var r2 = await client.add_friends_async(sb, null, [ua])
	_check("B add friend A", r2)

	var fl = await client.list_friends_async(sa, null, 100, null)
	if fl.is_exception():
		print("FAIL list friends: ", fl.get_exception().message)
	else:
		print("OK list friends for A: count=", fl.friends.size())
		for f in fl.friends:
			print("   - ", f.user.username, " state=", f.state, " online=", f.user.online, " id=", f.user.id)

	# A invites B via the server RPC (needs B's user id).
	var bid := str(sb.user_id)
	var payload := JSON.stringify({"user_id": bid, "address": "woody-unfold.tun.ply.gg:65142", "from": ua})
	var rpc = await client.rpc_async(sa, "invite_send", payload)
	if rpc.is_exception():
		print("FAIL invite rpc: ", rpc.get_exception().message)
	else:
		print("OK invite rpc -> ", rpc.payload)

	# Short invite code: create then resolve back to the address.
	var cc = await client.rpc_async(sa, "code_create", JSON.stringify({"address": "woody-unfold.tun.ply.gg:65142"}))
	if cc.is_exception():
		print("FAIL code_create: ", cc.get_exception().message)
	else:
		var code := str(JSON.parse_string(cc.payload).get("code", ""))
		print("OK code_create -> ", code)
		var cr = await client.rpc_async(sb, "code_resolve", JSON.stringify({"code": code}))
		if cr.is_exception():
			print("FAIL code_resolve: ", cr.get_exception().message)
		else:
			print("OK code_resolve -> ", str(JSON.parse_string(cr.payload).get("address", "")))

	print("INTEGRATION DONE")
	quit()

func _check(label: String, res) -> void:
	if res == null:
		print("FAIL ", label, " (null)")
	elif res.has_method("is_exception") and res.is_exception():
		print("FAIL ", label, ": ", res.get_exception().message)
	else:
		print("OK ", label)
