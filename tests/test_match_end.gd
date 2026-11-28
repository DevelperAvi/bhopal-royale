extends SceneTree
# End-of-match flow: results screen shows the right numbers, then the
# countdown reloads straight into the lobby (no splash), and START MATCH
# unlocks once the world has loaded again.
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
	_flow().call("_launch_match_now")
	prof = root.get_node_or_null("PlayerProfile") # autoload exists once the scene runs
	for i in 30:
		await process_frame
	var p: Node = current_scene.get_node("Player")
	p.set("kills", 2)
	var matches0: int = int(prof.get("matches_played"))
	_gm().call("_end_match", false)
	for i in 10:
		await process_frame
	var res: MatchResults = null
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is MatchResults:
			res = n
	var ok_res: bool = res != null and int(res.data.get("kills", -1)) == 2 and int(res.data.get("xp_gain", 0)) == 50 + 2 * 25
	print("ENDTEST results_shown=%s kills=%s xp_gain=%s matches %d->%d" % [res != null, res.data.get("kills") if res else "-", res.data.get("xp_gain") if res else "-", matches0, int(prof.get("matches_played"))])
	var t0 := Time.get_ticks_msec()
	var old := current_scene
	while current_scene == old or current_scene == null:
		await process_frame
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	for i in 5:
		await process_frame
	var f := _flow()
	var lobby_at_once: bool = f != null and (f.get("_lobby") as Control).visible and not (f.get("_splash") as Control).visible
	var start_locked: bool = f != null and (f.get("_start_btn") as Button).disabled
	print("ENDTEST returned_after=%.1fs lobby_immediately=%s start_locked_while_loading=%s" % [secs, lobby_at_once, start_locked])
	while _gm() == null or not _gm().get("world_ready"):
		await process_frame
	for i in 10:
		await process_frame
	var start_ok: bool = not (f.get("_start_btn") as Button).disabled
	print("ENDTEST start_unlocked_after_load=%s" % start_ok)
	var ok: bool = ok_res and secs >= 7.0 and secs <= 10.5 and lobby_at_once and start_locked and start_ok and int(prof.get("matches_played")) == matches0 + 1
	print("RESULT: %s" % ("ALL PASS" if ok else "FAILURES"))
	quit(0 if ok else 1)
