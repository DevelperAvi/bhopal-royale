extends SceneTree
# Verify "stay logged in": authenticate, then rebuild a session from the
# saved token (+ refresh) and confirm it is usable.
const KEY := "bhopalroyale_serverkey_change_me"
const SessionClass = preload("res://addons/com.heroiclabs.nakama/api/NakamaSession.gd")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var nak = load("res://addons/com.heroiclabs.nakama/Nakama.gd").new()
	root.add_child(nak)
	var client = nak.create_client(KEY, "127.0.0.1", 7350, "http")
	var u := "restore_%d" % (Time.get_unix_time_from_system() as int)
	var s = await client.authenticate_email_async(u + "@bhopalroyale.local", "pass1234", u, true)
	if s.is_exception():
		print("FAIL auth: ", s.get_exception().message); quit(); return
	var token: String = s.token
	var refresh: String = s.refresh_token
	print("OK auth, saved token len=", token.length())

	# Rebuild from saved tokens (what the game does on next launch).
	var restored = SessionClass.new(token, false, refresh)
	print("OK restored username=", restored.username, " expired=", restored.is_expired())

	# Use the restored session to hit the API.
	var fl = await client.list_friends_async(restored, null, 10, null)
	if fl.is_exception():
		print("FAIL restored session unusable: ", fl.get_exception().message)
	else:
		print("OK restored session works (friends listed)")

	# Refresh path.
	var ns = await client.session_refresh_async(restored)
	print("OK refresh -> ", "exception" if ns.is_exception() else "new token len=" + str(ns.token.length()))
	print("RESTORE DONE")
	quit()
