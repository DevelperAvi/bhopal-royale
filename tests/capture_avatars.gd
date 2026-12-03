extends SceneTree
# Windowed: lines up custom avatar looks and screenshots them.
#   godot --path . --resolution 1600x900 --script res://tests/capture_avatars.gd -- <out_dir>
const LOOKS := [
	"look:g=m,sk=3",
	"look:g=f,sk=2",
	"look:g=m,sk=5,hs=2,bd=3,tp=tee,tpc=0,bt=jeans,btc=4,sh=sneakers,shc=0,ht=cap,htc=9,ey=aviators",
	"look:g=f,sk=1,hs=1,hc=1,tp=jacket,tpc=1,in=vest,inc=0,bt=jeans,btc=3,sh=boots,shc=1,ey=shades",
	"look:g=m,sk=4,hs=0,bd=2,tp=kurta,tpc=0,bt=chinos,btc=11,sh=sandals,shc=9,ht=topi,htc=0,ey=glasses",
	"look:g=f,sk=4,hs=4,hc=3,tp=hoodie,tpc=12,bt=skirt,btc=1,sh=sneakers,shc=0,ht=beanie,htc=2",
	"look:g=m,sk=6,hs=3,hc=0,bd=1,tp=shirt,tpc=5,bt=cargo,btc=6,sh=boots,shc=11,ey=goggles,ht=bucket,htc=6",
	"look:g=f,sk=0,hs=2,hc=0,tp=polo,tpc=7,bt=shorts,btc=11,sh=formal,shc=1,ey=glasses",
]
func _shot(out: String, name: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.70)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.82)
	e.ambient_light_energy = 0.55
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_m.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.42, 0.40, 0.37)
	floor_m.material_override = fmat
	w.add_child(floor_m)
	var t0 := Time.get_ticks_msec()
	var all_parts := []
	for i in LOOKS.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - (LOOKS.size() - 1) * 0.5) * 0.85, 0, 0)
		w.add_child(holder)
		var tb := Time.get_ticks_msec()
		var parts: Dictionary = Characters.build_character_rig(LOOKS[i], holder)
		print("BUILD ", i, " ", Time.get_ticks_msec() - tb, " ms")
		(parts["backpack"] as Node3D).visible = false
		all_parts.append(parts)
	print("TOTAL build ", Time.get_ticks_msec() - t0, " ms")
	for p in all_parts:
		Characters.animate(p, 0.0, 0.0, false, false)
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	await process_frame
	cam.make_current()
	cam.position = Vector3(0, 1.1, 6.2)
	cam.look_at(Vector3(0, 0.95, 0))
	await _shot(out, "av_row_front")
	cam.position = Vector3(0, 1.1, -6.2)
	cam.look_at(Vector3(0, 0.95, 0))
	await _shot(out, "av_row_back")
	# Close-ups of the faces / bodies
	for i in [0, 1, 2, 3]:
		var hx: float = (i - (LOOKS.size() - 1) * 0.5) * 0.85
		cam.fov = 30
		cam.position = Vector3(hx + 0.18, 1.62, 0.85)
		cam.look_at(Vector3(hx, 1.58, 0))
		await _shot(out, "av_face_%d" % i)
		cam.position = Vector3(hx + 1.2, 1.0, 2.6)
		cam.look_at(Vector3(hx, 0.92, 0))
		await _shot(out, "av_body_%d" % i)
	quit()
