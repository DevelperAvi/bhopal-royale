extends SceneTree
# Two-process check of online play relayed through Nakama (no tunnel on the
# host). Needs the server up (server/start_online.bat). Run both; drop the
# --nakama flag to go through the real published Cloudflare tunnel:
#   godot --headless --path . --script res://tests/test_online_relay.gd -- --nakama=127.0.0.1:7350 --relay-role=host --relay-file=<tmp>/code.txt
#   godot --headless --path . --script res://tests/test_online_relay.gd -- --nakama=127.0.0.1:7350 --relay-role=join --relay-file=<tmp>/code.txt
# Host makes an online match + short code; joiner joins by code; they swap
# hellos, the host starts a match (big reliable RPC), then the host leaves
# and the joiner must notice. Prints RELAY PASS / RELAY FAIL.

var role := ""
var code_file := ""

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relay-role="):
			role = a.trim_prefix("--relay-role=")
		elif a.begins_with("--relay-file="):
			code_file = a.trim_prefix("--relay-file=")
	_run.call_deferred()

func _fail(msg: String) -> void:
	print("RELAY FAIL [%s] %s" % [role, msg])
	quit(1)

func _wait(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call():
		await process_frame
		t += 1.0 / 60.0
		if t > secs:
			return false
	return true

func _run() -> void:
	await process_frame
	await process_frame
	var O = root.get_node("Online")
	var Net = root.get_node("Net")
	await O.wait_ready() # without --nakama this looks up the published tunnel
	if O.client == null:
		return _fail("no server address")
	print("RELAY [%s] server %s" % [role, O.server_host])
	# Never touch the real saved login: sign in a throwaway account in memory.
	O.session = null
	var u := "relay_%s_%d" % [role, Time.get_ticks_usec() % 1000000]
	var s = await O.client.authenticate_email_async(u + "@bhopalroyale.local", "pass1234", u, true)
	if s.is_exception():
		return _fail("auth: " + s.get_exception().message)
	O.session = s
	O.username = u
	await O._open_socket()
	if not O.online():
		return _fail("socket did not connect")
	print("RELAY [%s] signed in as %s" % [role, u])

	if role == "host":
		if not await Net.host_online():
			return _fail("host_online failed")
		if not await _wait(func(): return Net.online_code != "", 10.0):
			return _fail("no invite code")
		print("RELAY [host] match=%s code=%s" % [Net.online_match_id, Net.online_code])
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(Net.online_code)
		f.close()
		if not await _wait(func(): return Net.peer_count() >= 2, 40.0):
			return _fail("joiner never arrived (peers=%d)" % Net.peer_count())
		print("RELAY [host] joiner hello received: ", Net.infos)
		Net.team_size = 2
		Net.host_start_match() # reliable RPC with the full roster
		await _wait(func(): return false, 3.0)
		print("RELAY [host] leaving")
		Net.leave()
		await _wait(func(): return false, 2.0)
		print("RELAY PASS [host]")
		quit(0)
	else:
		if not await _wait(func(): return FileAccess.file_exists(code_file), 40.0):
			return _fail("no code file")
		var code := FileAccess.get_file_as_string(code_file).strip_edges()
		print("RELAY [join] joining code ", code)
		var last := [""]
		Net.status_changed.connect(func(t): last[0] = t; print("RELAY [join] status: ", t))
		Net.join_any(code)
		if not await _wait(func(): return Net.multiplayer.get_unique_id() > 1 and Net.infos.has(1), 15.0):
			return _fail("did not connect to host (status: %s)" % last[0])
		print("RELAY [join] my id=%d host info=%s" % [Net.multiplayer.get_unique_id(), Net.infos[1]])
		if not await _wait(func(): return not Net.teams.is_empty(), 10.0):
			return _fail("never got host's match start")
		print("RELAY [join] match start received teams=", Net.teams, " size=", Net.team_size)
		if not await _wait(func(): return not Net.is_active(), 15.0):
			return _fail("did not notice host leaving")
		print("RELAY [join] final status: ", last[0])
		print("RELAY PASS [join]")
		quit(0)
