extends SceneTree
# Windowed: draw calls at the phone bench spots, with each map layer hidden in
# turn, to see where the draw calls go. Camera far = the phone's "low" draw
# distance (240 m); average of four view directions per spot.
#   godot --path . --resolution 1200x540 --script res://tests/draw_census.gd
const SPOTS := [
	["city", Vector3(330, 0, 60)],
	["aliganj", Vector3(257, 0, -258)],
	["zone6", Vector3(104, 0, 478)],
	["taj", Vector3(-262, 0, -276)],
]
const LAYERS := ["StreetProps", "RoofProps", "Landmarks", "BuildingChunks", "map_osm_buildings"]

func _init() -> void:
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
	for n in root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var p := current_scene.get_node_or_null("Player")
	if p:
		p.set_process(false)
		p.set_physics_process(false)
	var cam := Camera3D.new()
	cam.far = 240.0
	cam.fov = 75.0
	current_scene.add_child(cam)
	cam.make_current()
	var layer_nodes: Dictionary = {}
	for nm in LAYERS:
		layer_nodes[nm] = current_scene.find_children(nm, "", true, false)
	for s in SPOTS:
		var line := "DRAWS %-8s" % s[0]
		var base := await _avg_draws(cam, s[1])
		line += " all=%d" % base
		for nm in LAYERS:
			for n in layer_nodes[nm]:
				(n as Node3D).visible = false
			var d := await _avg_draws(cam, s[1])
			for n in layer_nodes[nm]:
				(n as Node3D).visible = true
			line += "  %s=%d" % [nm, base - d]
		print(line)
	quit()

func _avg_draws(cam: Camera3D, at: Vector3) -> int:
	var sum := 0
	for k in 4:
		var a := TAU * float(k) / 4.0
		# Third-person-ish view: a little behind and above the player.
		cam.global_position = at + Vector3(0, 3.0, 0)
		cam.look_at(at + Vector3(sin(a) * 30.0, 1.5, cos(a) * 30.0), Vector3.UP)
		for i in 6:
			await process_frame
		sum += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return sum / 4
