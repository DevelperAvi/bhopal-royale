extends SceneTree
# Windowed: death screen + spectate camera (offline: watches bots).
#   godot --path . --resolution 1280x600 --script res://tests/capture_spectate.gd -- <out_dir>
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", true)
	change_scene_to_file("res://main.tscn")
	await process_frame
	var gm: Node
	while true:
		gm = current_scene.get_node_or_null("GameManager") if current_scene else null
		if gm and gm.get("world_ready"):
			break
		await process_frame
	paused = false
	var af: Variant = gm.get("_app_flow")
	if af is CanvasItem or af is CanvasLayer:
		af.visible = false
	var player: Node3D = current_scene.get_node("Player")
	player.force_eject_from_plane()
	player.global_position = gm.get_safe_spawn_position(104, 478, false)
	for c in gm.get("combatants"):
		if c is BotAI and (c as BotAI).move_state == BotAI.MoveState.PLANE:
			c.call("_jump_from_plane")
	for i in 900: # bots land
		await physics_frame
	# Fake a team death: freeze the player and free the camera like _die().
	var cam: Camera3D = player.get("camera")
	var tf := cam.global_transform
	cam.get_parent().remove_child(cam)
	current_scene.add_child(cam)
	cam.global_transform = tf
	cam.current = true
	player.set_physics_process(false)
	player.visible = false
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n.name.contains("Touch") or n is TouchHUD:
			(n as CanvasLayer).visible = false
	var ui := SpectateUI.new(gm)
	gm.add_child(ui)
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("spec_1_death.png"))
	ui.call("_start_spectating")
	for i in 90:
		await process_frame
	var t: Variant = ui.call("_current_node")
	print("SPEC target=", (t as Node).name if t else "none", " cam_dist=", cam.global_position.distance_to((t as Node3D).global_position) if t else -1.0)
	root.get_texture().get_image().save_png(out.path_join("spec_2_watch.png"))
	ui.call("_switch", 1)
	for i in 60:
		await process_frame
	var t2: Variant = ui.call("_current_node")
	print("SPEC switched=", t2 != t, " cam_dist=", cam.global_position.distance_to((t2 as Node3D).global_position) if t2 else -1.0)
	root.get_texture().get_image().save_png(out.path_join("spec_3_next.png"))
	quit()
