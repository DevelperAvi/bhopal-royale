extends SceneTree
# Windowed close-ups of the hands on each gun (3 angles per gun).
#   godot --path . --resolution 1200x900 --script res://tests/capture_hands.gd -- <out_dir> [gun ...]
var rigs: Array = []
func _anim() -> void:
	for p in rigs:
		Characters.animate(p, 0.0, 0.0, false, false, true, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0)
func _shot(out: String, name: String) -> void:
	for i in 30:
		_anim()
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var guns: Array = Array(args.slice(1)) if args.size() > 1 else ["pistol", "smg", "assault_rifle", "shotgun", "dmr", "sniper", "lmg"]
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.70)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.85)
	e.ambient_light_energy = 0.7
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	w.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 28
	w.add_child(cam)
	await process_frame
	cam.make_current()
	for g in guns:
		for c in w.get_children():
			if c.name.begins_with("H"):
				c.free()
		rigs.clear()
		var holder := Node3D.new()
		holder.name = "H"
		w.add_child(holder)
		var parts: Dictionary = Characters.build_character_rig("look:g=m,sk=3,tp=tee,tpc=6,bt=cargo,btc=6", holder)
		(parts["backpack"] as Node3D).visible = false
		var ws: Dictionary = Characters.build_weapon_set(parts["weapon_mount"])
		(ws[g] as Node3D).visible = true
		rigs.append(parts)
		var views := {"r": [Vector3(1.1, 1.35, 0.45), Vector3(0, 1.30, 0.40)], "l": [Vector3(-1.1, 1.35, 0.5), Vector3(0, 1.30, 0.40)], "under": [Vector3(0.5, 0.75, 1.1), Vector3(0, 1.28, 0.35)], "top": [Vector3(0.25, 2.3, 0.55), Vector3(0, 1.3, 0.40)]}
		for v in views:
			cam.position = views[v][0]
			cam.look_at(views[v][1])
			await _shot(out, "%s_%s" % [g, v])
		print("DONE ", g)
	quit()
