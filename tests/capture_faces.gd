extends SceneTree
# Windowed portrait sheet: male + female heads (front, 3/4, profile) and
# full bodies, under soft key/fill light.
#   godot --path . --resolution 1200x900 --script res://tests/capture_faces.gd -- <out_dir> [look_m] [look_f]
func _shot(out: String, name: String) -> void:
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var looks := ["look:g=m,sk=3", "look:g=f,sk=2"]
	if args.size() > 2:
		looks = [args[1], args[2]]
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.40, 0.46)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.74)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 38, 0)
	key.light_energy = 1.35
	key.light_color = Color(1.0, 0.93, 0.84)
	w.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -60, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.75, 0.82, 1.0)
	w.add_child(fill)
	var cam := Camera3D.new()
	w.add_child(cam)
	await process_frame
	cam.make_current()
	for i in 2:
		for c in w.get_children():
			if c.name.begins_with("H"):
				c.free()
		var holder := Node3D.new()
		holder.name = "H"
		w.add_child(holder)
		var parts: Dictionary = Characters.build_character_rig(looks[i], holder)
		if parts.has("backpack"):
			(parts["backpack"] as Node3D).visible = false
		for k in 3:
			Characters.animate(parts, 0.0, 0.0, false, false)
			await process_frame
		var hp: Vector3 = (parts["head"] as Node3D).global_position + Vector3(0, 0.13, 0)
		var tag := "m" if i == 0 else "f"
		cam.fov = 18
		var views := {"front": Vector3(0, 0, 1), "34": Vector3(0.62, 0, 0.78), "side": Vector3(1, 0, 0.02)}
		for v in views:
			cam.position = hp + (views[v] as Vector3).normalized() * 0.95 + Vector3(0, 0.02, 0)
			cam.look_at(hp)
			await _shot(out, "%s_face_%s" % [tag, v])
		var eye_c: Vector3 = (parts["head"] as Node3D).global_position + Vector3(0.03, 0.135, 0.08)
		cam.position = eye_c + Vector3(0.02, 0.01, 0.30)
		cam.look_at(eye_c)
		await _shot(out, "%s_eye" % tag)
		cam.fov = 30
		cam.position = Vector3(0.0, 1.0, 2.9)
		cam.look_at(Vector3(0, 0.92, 0))
		await _shot(out, "%s_body_front" % tag)
		cam.position = Vector3(1.9, 1.1, 2.1)
		cam.look_at(Vector3(0, 0.95, 0))
		await _shot(out, "%s_body_34" % tag)
	quit()
