extends SceneTree
# Windowed: one fighter per weapon, holding it; shots from 3 angles + poses.
#   godot --path . --resolution 1600x900 --script res://tests/capture_gun_holds.gd -- <out_dir>
const GUNS := ["pistol", "smg", "assault_rifle", "shotgun", "dmr", "sniper", "lmg"]
var rigs: Array = []
var pose := {"scoped": false, "sprint": false, "reload": 0.0, "crouch": false, "prone": false}

func _shot(out: String, name: String) -> void:
	for i in 30:
		_anim()
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _anim() -> void:
	for p in rigs:
		Characters.animate(p, 1.0, 1.6 if pose["sprint"] else 0.0, pose["sprint"], false, true, pose["crouch"], pose["prone"], pose["scoped"], 0.0, false, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, false, false, NAN, NAN, 0.0, pose["reload"])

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
	e.ambient_light_energy = 0.6
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.2
	w.add_child(sun)
	var look := "look:g=m,sk=3,tp=tee,tpc=6,bt=cargo,btc=6,sh=boots,shc=1"
	for i in GUNS.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - (GUNS.size() - 1) * 0.5) * 1.25, 0, 0)
		w.add_child(holder)
		var parts: Dictionary = Characters.build_character_rig(look, holder)
		(parts["backpack"] as Node3D).visible = false
		var ws: Dictionary = Characters.build_weapon_set(parts["weapon_mount"])
		(ws[GUNS[i]] as Node3D).visible = true
		rigs.append(parts)
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	await process_frame
	cam.make_current()
	var views := {"front": Vector3(0, 1.4, 7.5), "side": Vector3(-11, 1.4, 0.6), "back34": Vector3(3.5, 2.0, -6.5)}
	for v in views:
		cam.position = views[v]
		cam.look_at(Vector3(0, 1.1, 0))
		await _shot(out, "hold_" + v)
	# Close side views per gun
	cam.fov = 30
	for i in GUNS.size():
		var hx: float = (i - (GUNS.size() - 1) * 0.5) * 1.25
		cam.position = Vector3(hx + 1.6, 1.55, 1.3)
		cam.look_at(Vector3(hx, 1.3, 0.2))
		await _shot(out, "close_" + GUNS[i])
		cam.position = Vector3(hx + 2.2, 1.35, 0.25)
		cam.look_at(Vector3(hx, 1.3, 0.25))
		await _shot(out, "side_" + GUNS[i])
	cam.fov = 40
	cam.position = Vector3(-3.0, 1.6, 6.5)
	cam.look_at(Vector3(0, 1.1, 0))
	pose["scoped"] = true
	await _shot(out, "pose_ads")
	pose["scoped"] = false
	pose["sprint"] = true
	await _shot(out, "pose_sprint")
	pose["sprint"] = false
	pose["reload"] = 0.5
	await _shot(out, "pose_reload")
	pose["reload"] = 0.0
	pose["crouch"] = true
	await _shot(out, "pose_crouch")
	pose["crouch"] = false
	pose["prone"] = true
	cam.position = Vector3(-4.0, 2.4, 5.5)
	cam.look_at(Vector3(0, 0.3, 0))
	await _shot(out, "pose_prone")
	quit()
