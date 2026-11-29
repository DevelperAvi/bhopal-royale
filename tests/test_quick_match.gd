extends SceneTree
# Quick match: with no party, START MATCH in DUO launches a 20-fighter match
# (10 teams of 2) where a bot is our partner; after the match the private
# session closes so the lobby is back to normal.
func _gm() -> Node:
	return current_scene.get_node_or_null("GameManager") if current_scene else null

func _flow() -> AppFlow:
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is AppFlow:
			return n
	return null

func _init() -> void:
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof != null:
		prof.set("permissions_granted", true)
		prof.set("player_name", "Tester")
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	while _gm() == null or not _gm().get("world_ready"):
		await process_frame
	for i in 10:
		await process_frame
	var f := _flow()
	NetSession.I.set_team_size(2)
	f.call("_refresh_lan_mode")
	var line: String = (f.get("_mode_line") as Label).text
	f.call("_on_start_match")
	var t0 := Time.get_ticks_msec()
	while not NetSession.I.in_match and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	for i in 30:
		await process_frame
	var ns := NetSession.I
	var me := ns.multiplayer.get_unique_id()
	var mates := 0
	for id in ns.teams:
		if id != me and ns.teams[id] == ns.my_team():
			mates += 1
	var alive: int = int(_gm().get("alive_count"))
	var teams_n: int = ns.teams_alive().size()
	print("QUICK line='%s' in_match=%s alive=%d teams=%d bot_partners=%d" % [line, ns.in_match, alive, teams_n, mates])
	var ok_match: bool = ns.in_match and alive == 20 and teams_n == 10 and mates == 1 and line.contains("DUO") and line.contains("20")
	# End it and come back: the private session must close.
	_gm().call("_end_match", false)
	var old := current_scene
	while current_scene == old or current_scene == null:
		await process_frame
	for i in 10:
		await process_frame
	var closed := not NetSession.active()
	print("QUICK after_match session_closed=%s" % closed)
	print("RESULT: %s" % ("ALL PASS" if ok_match and closed else "FAILURES"))
	quit(0 if ok_match and closed else 1)
