extends SceneTree
# Windowed showroom: renders every fighter (full body + face), every weapon,
# the parachute and every loot pickup under neutral daylight, for visual QA.
#   godot --path . --resolution 1600x900 --script res://tests/capture_showroom.gd -- <out_dir> [prefix]

const WEAPONS := ["assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg"]
const LOOT := ["medkit", "bandage", "energy_drink", "painkiller", "armor1", "armor2", "armor3",
	"helmet1", "helmet2", "helmet3", "scope_2x", "scope_4x", "scope_8x", "extended_mag",
	"suppressor", "red_dot", "quickdraw_mag", "grenade_frag", "grenade_smoke", "grenade_flash",
	"ammo_556", "ammo_762", "ammo_9mm", "ammo_12g", "ammo_300", "assault_rifle", "sniper", "shotgun"]

var out := ""
var only := ""
var cam: Camera3D

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	only = a[1] if a.size() > 1 else ""
	var stage := Node3D.new()
	root.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.50, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.55, 0.52, 0.46)
	floor_mi.material_override = fm
	stage.add_child(floor_mi)
	cam = Camera3D.new()
	cam.fov = 40
	stage.add_child(cam)
	cam.make_current()

	# Fighters in a row
	var ids: Array = Characters.get_ids()
	var rigs: Array = []
	for i in ids.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - (ids.size() - 1) * 0.5) * 1.3, 0, 0)
		stage.add_child(holder)
		var parts: Dictionary = Characters.build_character_rig(ids[i], holder)
		rigs.append([holder, parts])
	await _settle()
	for r in rigs:
		Characters.animate(r[1], 0.0, 0.0, false, false, true)
	await _shot("c0_lineup", Vector3(0, 1.0, 6.2), Vector3(0, 0.95, 0))
	for i in ids.size():
		var hp: Vector3 = (rigs[i][0] as Node3D).position
		await _shot("c1_face_%s" % ids[i], hp + Vector3(0.0, 1.62, 0.75), hp + Vector3(0, 1.58, 0))
		await _shot("c2_body_%s" % ids[i], hp + Vector3(0.9, 1.1, 2.3), hp + Vector3(0, 0.95, 0))
	for r in rigs:
		(r[0] as Node3D).queue_free()

	# Weapons on a rack
	var wroot := Node3D.new()
	stage.add_child(wroot)
	for i in WEAPONS.size():
		var w: Node3D = Characters.build_weapon_mesh(WEAPONS[i])
		w.position = Vector3(0, 0.25 + i * 0.32, 0)
		w.rotation_degrees = Vector3(0, 90, 0)
		wroot.add_child(w)
	await _settle()
	await _shot("w0_rack", Vector3(0.0, 1.3, 2.6), Vector3(0, 1.2, 0))
	await _shot("w1_ar_close", Vector3(0.0, 0.32, 0.75), Vector3(0, 0.25, 0))
	wroot.queue_free()

	# Parachute
	var chute: Node3D = Characters.build_parachute_rig(ids[0])
	chute.position = Vector3(0, 0.5, 0)
	stage.add_child(chute)
	await _settle()
	await _shot("p0_parachute", Vector3(4.5, 3.4, 6.0), Vector3(0, 2.6, 0))
	chute.queue_free()

	# Loot pickups (grid)
	var lroot := Node3D.new()
	stage.add_child(lroot)
	var cols := 7
	for i in LOOT.size():
		var c := StaticBody3D.new()
		c.set_script(load("res://scripts/loot_crate.gd"))
		c.position = Vector3((i % cols - (cols - 1) * 0.5) * 1.25, 0, (i / cols) * 1.25 - 1.9)
		lroot.add_child(c)
		c.call("setup", LOOT[i])
		c.set_process(false)
	await _settle()
	await _shot("l0_loot", Vector3(0, 5.2, 6.4), Vector3(0, 0, 0.2))
	await _shot("l1_loot_close", Vector3(-2.5, 1.6, 2.4), Vector3(-2.5, 0.2, -0.9))
	quit()

func _settle() -> void:
	for i in 8:
		await process_frame

func _shot(name: String, from: Vector3, at: Vector3) -> void:
	if only != "" and not name.begins_with(only):
		return
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
