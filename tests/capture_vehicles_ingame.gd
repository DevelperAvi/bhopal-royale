extends SceneTree
# Windowed: each vehicle model parked on a real Old Bhopal street with the
# player seated, photographed from the side and 3/4 front.
#   godot --path . --resolution 1280x720 --script res://tests/capture_vehicles_ingame.gd -- <out_dir> [model_prefix]
const SPOT := Vector3(330, 0, 100) # street by Peetal Nagri, looking down the road

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var only: String = args[1] if args.size() > 1 else ""
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", true)
		prof.set("player_name", "Tester")
	change_scene_to_file("res://main.tscn")
	await process_frame
	while true:
		var gm: Node = current_scene.get_node_or_null("GameManager") if current_scene else null
		if gm and gm.get("world_ready"):
			break
		await process_frame
	paused = false
	var player: Node3D = current_scene.get_node("Player")
	player.call("force_eject_from_plane")
	var look := OS.get_environment("AV_LOOK")
	if look != "":
		player.call("set_character", look)
	for i in 30:
		await physics_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	for v0 in current_scene.get_tree().get_nodes_in_group("vehicle"):
		(v0 as Node3D).visible = false
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.far = 400.0
	current_scene.add_child(cam)
	for id in VehicleModels.MODELS.keys():
		if only != "" and not String(id).begins_with(only):
			continue
		var v := BhopalVehicle.new()
		v.vehicle_variant = VehicleModels.MODELS[id]["class"]
		v.model_id = id
		v.name = id + "_shot"
		current_scene.add_child(v)
		v.global_position = SPOT + Vector3(0, 0.6, 0)
		v.global_rotation = Vector3(0, 0.0, 0)
		for i in 40:
			await physics_frame
		v.call("enter", player)
		for i in 20:
			await physics_frame
		v.freeze = true
		cam.make_current()
		var c: Vector3 = v.global_position
		for view in [["side", Vector3(-5.2, 1.4, 0.4)], ["fq", Vector3(-3.6, 1.8, 4.4)]]:
			cam.global_position = c + (view[1] as Vector3) * (0.62 if v.vehicle_variant == "motorcycle" else 1.0)
			cam.look_at(c + Vector3(0, 0.9, 0), Vector3.UP)
			for i in 8:
				await process_frame
			root.get_texture().get_image().save_png(out.path_join("ig_%s_%s.png" % [id, view[0]]))
		print("SHOT ", id)
		v.call("request_exit")
		for i in 10:
			await physics_frame
		v.queue_free()
		for i in 5:
			await physics_frame
	quit()
