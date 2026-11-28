extends SceneTree
# Windowed dev tool: end a match, capture the results screen, let the
# countdown return to the lobby, capture the lobby while the world reloads.
var out_dir := ""
func _shot(n: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png(out_dir + "/" + n + ".png")
	print("SHOT %s t=%.1f" % [n, Time.get_ticks_msec() / 1000.0])

func _gm() -> Node:
	return current_scene.get_node_or_null("GameManager") if current_scene else null

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://"
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", true)
		prof.set("player_name", "Bhopali")
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	while _gm() == null or not _gm().get("world_ready"):
		await process_frame
	var gm := _gm()
	# Start the way the START button does (closes the lobby menu).
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is AppFlow:
			n.call("_launch_match_now")
	for i in 120:
		await process_frame
	var p: Node = current_scene.get_node("Player")
	p.set("kills", 3)
	p.set("damage_dealt", 412.0)
	gm.set("headshots", 2)
	gm.set("longest_kill_m", 87.0)
	gm.set("match_elapsed", 431.0)
	gm.call("_end_match", false)
	for i in 12:
		await process_frame
	await _shot("r1_results_in")
	for i in 150:
		await process_frame
	await _shot("r2_results_counted")
	# wait for the automatic return (scene reload)
	var old_scene := current_scene
	while current_scene == old_scene or current_scene == null:
		await process_frame
	for i in 30:
		await process_frame
	await _shot("r3_lobby_loading")
	while _gm() == null or not _gm().get("world_ready"):
		await process_frame
	for i in 20:
		await process_frame
	await _shot("r4_lobby_ready")
	quit()
