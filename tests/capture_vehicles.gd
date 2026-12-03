extends SceneTree
# Windowed showroom: renders every vehicle model from a few angles.
#   godot --path . --resolution 1280x720 --script res://tests/capture_vehicles.gd -- <out_dir> [model_prefix]
const VIEWS := [["fl", Vector3(1, 0.42, 1.25)], ["rr", Vector3(-1.1, 0.5, -1.2)], ["side", Vector3(-1.6, 0.18, 0.0)], ["front", Vector3(0.0, 0.25, 1.6)]]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var only: String = args[1] if args.size() > 1 else ""
	var w := Node3D.new()
	root.add_child(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.35, 0.55, 0.85)
	psm.sky_horizon_color = Color(0.78, 0.82, 0.86)
	psm.ground_bottom_color = Color(0.25, 0.24, 0.22)
	psm.ground_horizon_color = Color(0.6, 0.6, 0.58)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	w.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.42, 0.42)
	fm.roughness = 0.85
	floor_mi.material_override = fm
	w.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.fov = 40.0
	w.add_child(cam)
	cam.make_current()
	await process_frame
	for id in VehicleModels.MODELS.keys():
		if only != "" and not String(id).begins_with(only):
			continue
		var t0 := Time.get_ticks_usec()
		var d := VehicleModels.make_display(id)
		var info := VehicleModels.build(id)
		var mesh: ArrayMesh = info["mesh"]
		var verts := 0
		for si in mesh.get_surface_count():
			verts += mesh.surface_get_array_len(si)
		print("MODEL %s surfaces=%d verts=%d build=%.0fms" % [id, mesh.get_surface_count(), verts, (Time.get_ticks_usec() - t0) / 1000.0])
		w.add_child(d)
		var half: Vector2 = info["half"]
		var size := maxf(half.y * 2.0, 1.6)
		var look := Vector3(0, 0.75 if size > 3.0 else 0.6, 0)
		for v in VIEWS:
			var dir: Vector3 = v[1]
			cam.global_position = look + dir.normalized() * size * 1.45
			cam.look_at(look, Vector3.UP)
			for i in 4:
				await process_frame
			root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [id, v[0]]))
		w.remove_child(d)
		d.queue_free()
	quit()
