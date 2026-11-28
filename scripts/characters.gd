extends Node
class_name Characters

const ROSTER := {
	"nawab_e_bhopal": {
		"display_name": "Nawab-e-Bhopal",
		"description": "Royal navy sherwani, crimson sash, gold kalgi & aviators",
		"color_primary": Color(0.06, 0.08, 0.24),
		"color_secondary": Color(0.88, 0.72, 0.22),
		"accessory": "shades",
		"perk": "speed",
		"perk_label": "+15% sprint speed",
		"perk_value": 0.15,
		"base_speed": 6.0,
		"base_jump": 4.8,
		"base_hp_regen": 0.0,
		"base_accuracy": 1.0,
		"base_stamina": 100.0
	},
	"poetic_lyricist": {
		"display_name": "Poetic Lyricist",
		"description": "Cream chikankari kurta + maroon shawl + glasses",
		"color_primary": Color(0.93, 0.90, 0.80),
		"color_secondary": Color(0.52, 0.10, 0.14),
		"accessory": "shawl",
		"perk": "hp_regen",
		"perk_label": "+2 HP/sec regen",
		"perk_value": 2.0,
		"base_speed": 5.2,
		"base_jump": 4.8,
		"base_hp_regen": 2.0,
		"base_accuracy": 1.0,
		"base_stamina": 100.0
	},
	"comedy_king": {
		"display_name": "Comedy King",
		"description": "Retro printed shirt + handlebar mustache + topi",
		"color_primary": Color(0.88, 0.28, 0.45),
		"color_secondary": Color(0.18, 0.78, 0.88),
		"accessory": "mustache",
		"perk": "accuracy",
		"perk_label": "+20% hip-fire accuracy",
		"perk_value": 0.20,
		"base_speed": 5.2,
		"base_jump": 4.8,
		"base_hp_regen": 0.0,
		"base_accuracy": 1.2,
		"base_stamina": 100.0
	},
	"lake_city_athlete": {
		"display_name": "Lake City Athlete",
		"description": "Emerald-gold tracksuit + headband + hockey stick",
		"color_primary": Color(0.06, 0.42, 0.22),
		"color_secondary": Color(0.92, 0.80, 0.14),
		"accessory": "hockey_stick",
		"perk": "jump_stamina",
		"perk_label": "+25% stamina & jump",
		"perk_value": 0.25,
		"base_speed": 5.2,
		"base_jump": 6.0,
		"base_hp_regen": 0.0,
		"base_accuracy": 1.0,
		"base_stamina": 125.0
	}
}

static func get_ids() -> Array:
	return ROSTER.keys()

static func get_data(id: String) -> Dictionary:
	return ROSTER.get(id, ROSTER["nawab_e_bhopal"])

static func _mat(color: Color, metallic: float = 0.05, roughness: float = 0.65, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_energy
	return m

static func _fabric_mat(id: String, base_col: Color, accent_col: Color) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var col := base_col
			if id == "comedy_king":
				# Retro geometric diamond & stripe print
				var dx: int = abs((x % 16) - 8)
				var dy: int = abs((y % 16) - 8)
				if dx + dy < 5:
					col = accent_col
				elif (x + y) % 16 == 0:
					col = Color(0.98, 0.88, 0.35)
			elif id == "poetic_lyricist":
				# Chikankari subtle woven embroidery dots
				if (x % 8 == 4 and y % 8 == 4) or ((x + 4) % 16 == 0 and (y + 4) % 16 == 0):
					col = base_col.lightened(0.08)
				elif y % 16 == 0:
					col = base_col.darkened(0.05)
			elif id == "lake_city_athlete":
				if x < 6 or x > 57:
					col = accent_col
			else:
				# Nawab royal silk brocade: deep navy weave with subtle gold diamond motif
				var dx_n: int = abs((x % 16) - 8)
				var dy_n: int = abs((y % 16) - 8)
				if dx_n + dy_n == 5:
					col = base_col.lerp(accent_col, 0.24)
				elif (x + y) % 8 == 0:
					col = base_col.lightened(0.05)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.72
	return m

static func _mesh_part(mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = mat
	return mi

static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func _cyl(r_top: float, r_bot: float, h: float, segs: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	return c

static func _sphere(r: float, segs: int = 14) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = 8
	return s

static func _build_arm_limb(pivot_pos: Vector3, sleeve_col: Color, trim_col: Color, skin_col: Color, is_athlete: bool, side_sign: float) -> Dictionary:
	var shoulder := Node3D.new()
	shoulder.position = pivot_pos

	# Shoulder pad / deltoid cap
	shoulder.add_child(_mesh_part(_sphere(0.108, 10), Vector3(0, -0.02, 0), _mat(sleeve_col, 0.05, 0.7), Vector3.ZERO, Vector3(1.0, 0.88, 0.96)))
	# Upper sleeve / bicep
	shoulder.add_child(_mesh_part(_cyl(0.088, 0.076, 0.27, 10), Vector3(0, -0.145, 0), _mat(sleeve_col, 0.05, 0.7)))

	# Elbow joint + Forearm + Hand
	var elbow := Node3D.new()
	elbow.name = "Elbow"
	elbow.position = Vector3(0, -0.27, 0)
	shoulder.add_child(elbow)

	elbow.add_child(_mesh_part(_sphere(0.072, 8), Vector3.ZERO, _mat(sleeve_col.darkened(0.06), 0.05, 0.7)))
	# Stripe/cuff accent
	elbow.add_child(_mesh_part(_cyl(0.080, 0.076, 0.04, 10), Vector3(0, -0.035, 0), _mat(trim_col, 0.2, 0.45)))
	# Forearm
	var forearm_col := sleeve_col.darkened(0.12) if not is_athlete else sleeve_col
	elbow.add_child(_mesh_part(_cyl(0.074, 0.058, 0.24, 10), Vector3(0, -0.15, 0), _mat(forearm_col, 0.05, 0.7)))
	# Hand / tactical glove + thumb silhouette
	var hand_col := Color(0.14, 0.14, 0.16) if is_athlete else skin_col
	elbow.add_child(_mesh_part(_box(Vector3(0.068, 0.105, 0.082)), Vector3(0, -0.285, 0.015), _mat(hand_col, 0.05, 0.65)))
	elbow.add_child(_mesh_part(_box(Vector3(0.032, 0.055, 0.038)), Vector3(-side_sign * 0.035, -0.270, 0.045), _mat(hand_col.darkened(0.05), 0.05, 0.65), Vector3(18, 0, side_sign * 22)))

	return {"shoulder": shoulder, "elbow": elbow}

static func _build_leg_limb(pivot_pos: Vector3, pant_col: Color, trim_col: Color, shoe_col: Color, is_athlete: bool) -> Dictionary:
	var hip := Node3D.new()
	hip.position = pivot_pos

	# Hip ball + Thigh
	hip.add_child(_mesh_part(_sphere(0.115, 10), Vector3(0, -0.01, 0), _mat(pant_col, 0.05, 0.75)))
	hip.add_child(_mesh_part(_cyl(0.115, 0.095, 0.35, 10), Vector3(0, -0.17, 0), _mat(pant_col, 0.05, 0.75)))
	if is_athlete:
		hip.add_child(_mesh_part(_box(Vector3(0.028, 0.30, 0.045)), Vector3(0.105 if pivot_pos.x > 0 else -0.105, -0.17, 0), _mat(trim_col)))

	# Knee joint + Shin
	var knee := Node3D.new()
	knee.name = "Knee"
	knee.position = Vector3(0, -0.35, 0)
	hip.add_child(knee)

	knee.add_child(_mesh_part(_sphere(0.090, 8), Vector3.ZERO, _mat(pant_col.darkened(0.08), 0.05, 0.75)))
	if not is_athlete:
		knee.add_child(_mesh_part(_box(Vector3(0.14, 0.09, 0.05)), Vector3(0, 0.0, 0.075), _mat(pant_col.darkened(0.25), 0.1, 0.7)))
	else:
		knee.add_child(_mesh_part(_box(Vector3(0.028, 0.28, 0.045)), Vector3(0.095 if pivot_pos.x > 0 else -0.095, -0.15, 0), _mat(trim_col)))
	knee.add_child(_mesh_part(_cyl(0.092, 0.072, 0.31, 10), Vector3(0, -0.155, 0), _mat(pant_col.darkened(0.08), 0.05, 0.75)))

	# Ankle + Boot / Sneaker
	var ankle := Node3D.new()
	ankle.name = "Ankle"
	ankle.position = Vector3(0, -0.31, 0)
	knee.add_child(ankle)

	ankle.add_child(_mesh_part(_box(Vector3(0.145, 0.095, 0.21)), Vector3(0, -0.03, 0.025), _mat(shoe_col, 0.1, 0.55)))
	ankle.add_child(_mesh_part(_sphere(0.072, 10), Vector3(0, -0.045, 0.125), _mat(shoe_col, 0.1, 0.50), Vector3.ZERO, Vector3(0.95, 0.68, 1.05)))
	var sole_col := Color(0.92, 0.92, 0.92) if is_athlete else Color(0.06, 0.06, 0.07)
	ankle.add_child(_mesh_part(_box(Vector3(0.155, 0.038, 0.27)), Vector3(0, -0.08, 0.045), _mat(sole_col, 0.05, 0.8)))

	return {"hip": hip, "knee": knee, "ankle": ankle}

static func build_character_rig(id: String, parent: Node3D) -> Dictionary:
	for child in parent.get_children():
		child.queue_free()

	var data := get_data(id)
	var parts := {}
	var skin := Color(0.74, 0.56, 0.41)
	var primary: Color = data["color_primary"]
	var secondary: Color = data["color_secondary"]
	var torso_mat := _fabric_mat(id, primary, secondary)
	var is_athlete := (id == "lake_city_athlete")
	var is_nawab := (id == "nawab_e_bhopal")
	var is_poet := (id == "poetic_lyricist")
	var is_comedy := (id == "comedy_king")

	# Pelvis / hips root connects legs + upper torso smoothly
	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, 0.78, 0)
	parent.add_child(pelvis)
	parts["pelvis"] = pelvis
	var pelvis_col := Color(0.14, 0.14, 0.18) if is_comedy else (Color(0.90, 0.87, 0.78) if (is_poet or is_nawab) else primary.darkened(0.15))
	pelvis.add_child(_mesh_part(_cyl(0.24, 0.22, 0.18, 12), Vector3(0, 0.02, 0), _mat(pelvis_col, 0.05, 0.75), Vector3.ZERO, Vector3(1.12, 1.0, 0.72)))

	# Torso pivot relative to pelvis (world y = 0.78 + 0.37 = 1.15)
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.37, 0)
	pelvis.add_child(torso)
	parts["torso"] = torso

	# Anatomical V-tapered ribcage, trapezius slope & tapered waist
	torso.add_child(_mesh_part(_box(Vector3(0.64, 0.44, 0.36)), Vector3(0, 0.13, 0), torso_mat))
	torso.add_child(_mesh_part(_cyl(0.26, 0.33, 0.14, 12), Vector3(0, 0.33, 0), torso_mat, Vector3.ZERO, Vector3(1.06, 1.0, 0.62)))
	torso.add_child(_mesh_part(_box(Vector3(0.52, 0.31, 0.31)), Vector3(0, -0.21, 0), torso_mat))
	# Collar
	if is_nawab:
		torso.add_child(_mesh_part(_cyl(0.185, 0.205, 0.12, 14), Vector3(0, 0.425, 0), _mat(primary, 0.12, 0.55)))
		torso.add_child(_mesh_part(_cyl(0.192, 0.195, 0.032, 14), Vector3(0, 0.47, 0), _mat(secondary, 0.82, 0.25)))
		torso.add_child(_mesh_part(_cyl(0.165, 0.17, 0.04, 12), Vector3(0, 0.475, 0), _mat(Color(0.55, 0.08, 0.12), 0.1, 0.6)))
	elif is_poet:
		torso.add_child(_mesh_part(_cyl(0.18, 0.20, 0.10, 12), Vector3(0, 0.42, 0), _mat(primary, 0.05, 0.7)))
		torso.add_child(_mesh_part(_cyl(0.185, 0.19, 0.025, 12), Vector3(0, 0.455, 0), _mat(Color(0.85, 0.72, 0.24), 0.4, 0.4)))
	elif is_athlete:
		torso.add_child(_mesh_part(_cyl(0.185, 0.20, 0.11, 12), Vector3(0, 0.425, 0), _mat(primary, 0.08, 0.6)))
		torso.add_child(_mesh_part(_cyl(0.190, 0.192, 0.028, 12), Vector3(0, 0.465, 0), _mat(secondary, 0.15, 0.45)))
	else:
		torso.add_child(_mesh_part(_cyl(0.18, 0.20, 0.09, 12), Vector3(0, 0.415, 0), _mat(Color(0.95, 0.95, 0.96), 0.05, 0.7)))
	# Tactical belt + buckle
	var belt_col := Color(0.48, 0.07, 0.11) if is_nawab else (Color(0.32, 0.18, 0.09) if is_poet else (Color(0.12, 0.62, 0.74) if is_comedy else Color(0.12, 0.10, 0.09)))
	torso.add_child(_mesh_part(_box(Vector3(0.61, 0.09 if is_nawab else 0.08, 0.37)), Vector3(0, -0.35, 0), _mat(belt_col, 0.15, 0.5)))
	torso.add_child(_mesh_part(_box(Vector3(0.13 if is_nawab else 0.12, 0.095, 0.045)), Vector3(0, -0.35, 0.18), _mat(Color(0.88, 0.74, 0.22), 0.88, 0.22)))
	# Parachute tactical backpack on back (-Z), styled per character for third-person silhouette
	var pack_col := Color(0.08, 0.10, 0.22) if is_nawab else (Color(0.34, 0.20, 0.11) if is_poet else (Color(0.14, 0.42, 0.52) if is_comedy else Color(0.06, 0.28, 0.15)))
	torso.add_child(_mesh_part(_box(Vector3(0.42, 0.52, 0.18)), Vector3(0, 0.06, -0.26), _mat(pack_col, 0.12, 0.72)))
	torso.add_child(_mesh_part(_box(Vector3(0.32, 0.14, 0.06)), Vector3(0, -0.10, -0.36), _mat(secondary, 0.35 if is_nawab else 0.15, 0.45)))
	if is_nawab:
		torso.add_child(_mesh_part(_box(Vector3(0.36, 0.04, 0.05)), Vector3(0, 0.18, -0.35), _mat(secondary, 0.75, 0.28)))
		torso.add_child(_mesh_part(_box(Vector3(0.10, 0.22, 0.04)), Vector3(0, 0.04, -0.35), _mat(Color(0.55, 0.08, 0.12), 0.1, 0.65)))
	elif is_poet:
		# Brass satchel straps + rolled poetry manuscript scroll on pack
		for sx in [-0.12, 0.12]:
			torso.add_child(_mesh_part(_box(Vector3(0.035, 0.46, 0.03)), Vector3(sx, 0.06, -0.355), _mat(Color(0.85, 0.70, 0.22), 0.75, 0.3)))
		torso.add_child(_mesh_part(_cyl(0.045, 0.045, 0.44, 10), Vector3(0, 0.32, -0.29), _mat(Color(0.92, 0.88, 0.76), 0.05, 0.75), Vector3(0, 0, 90)))
		torso.add_child(_mesh_part(_cyl(0.048, 0.048, 0.04, 10), Vector3(0, 0.32, -0.29), _mat(secondary, 0.2, 0.5), Vector3(0, 0, 90)))
	elif is_comedy:
		torso.add_child(_mesh_part(_box(Vector3(0.36, 0.045, 0.04)), Vector3(0, 0.19, -0.35), _mat(Color(0.98, 0.85, 0.25), 0.2, 0.4)))
		torso.add_child(_mesh_part(_box(Vector3(0.14, 0.14, 0.03)), Vector3(0.10, 0.06, -0.355), _mat(primary, 0.1, 0.6), Vector3(0, 0, 14)))
	elif is_athlete:
		torso.add_child(_mesh_part(_box(Vector3(0.38, 0.05, 0.04)), Vector3(0, 0.18, -0.35), _mat(secondary, 0.2, 0.45)))
		torso.add_child(_mesh_part(_sphere(0.055, 10), Vector3(-0.14, -0.02, -0.37), _mat(Color(0.96, 0.96, 0.96), 0.1, 0.4)))

	# Head + Neck attached to torso so upper-body lean/twist carries head seamlessly
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, 0.51, 0)
	torso.add_child(head_pivot)
	parts["head"] = head_pivot

	head_pivot.add_child(_mesh_part(_cyl(0.105, 0.125, 0.14, 10), Vector3(0, 0.02, 0), _mat(skin.darkened(0.06), 0.0, 0.7)))
	head_pivot.add_child(_mesh_part(_sphere(0.235, 14), Vector3(0, 0.23, 0), _mat(skin, 0.0, 0.65), Vector3.ZERO, Vector3(0.94, 1.06, 0.98)))
	# Sculpted jawline & chin
	head_pivot.add_child(_mesh_part(_sphere(0.16, 12), Vector3(0, 0.11, 0.065), _mat(skin.darkened(0.03), 0.0, 0.65), Vector3.ZERO, Vector3(0.92, 0.78, 0.95)))
	# Ears
	for side in [-1, 1]:
		head_pivot.add_child(_mesh_part(_sphere(0.055, 8), Vector3(side * 0.23, 0.21, 0.0), _mat(skin.darkened(0.05)), Vector3.ZERO, Vector3(0.55, 1.0, 0.8)))
	# Nose
	head_pivot.add_child(_mesh_part(_box(Vector3(0.045, 0.08, 0.06)), Vector3(0, 0.20, 0.24), _mat(skin.darkened(0.08))))
	# Eyes (sclera + pupil + brow)
	for side in [-1, 1]:
		head_pivot.add_child(_mesh_part(_box(Vector3(0.06, 0.035, 0.02)), Vector3(side * 0.085, 0.25, 0.225), _mat(Color(0.96, 0.96, 0.96), 0.0, 0.3)))
		head_pivot.add_child(_mesh_part(_sphere(0.018, 8), Vector3(side * 0.085, 0.25, 0.235), _mat(Color(0.06, 0.05, 0.05), 0.2, 0.2)))
		head_pivot.add_child(_mesh_part(_box(Vector3(0.075, 0.02, 0.025)), Vector3(side * 0.085, 0.29, 0.225), _mat(Color(0.08, 0.06, 0.05))))

	# Articulated Arms (attached to torso shoulders)
	var sleeve_col := secondary if id == "comedy_king" else primary
	var trim_col := secondary
	var l_arm_dict := _build_arm_limb(Vector3(-0.41, 0.35, 0), sleeve_col, trim_col, skin, is_athlete, -1.0)
	torso.add_child(l_arm_dict["shoulder"])
	parts["left_arm"] = l_arm_dict["shoulder"]
	parts["left_elbow"] = l_arm_dict["elbow"]

	var r_arm_dict := _build_arm_limb(Vector3(0.41, 0.35, 0), sleeve_col, trim_col, skin, is_athlete, 1.0)
	torso.add_child(r_arm_dict["shoulder"])
	parts["right_arm"] = r_arm_dict["shoulder"]
	parts["right_elbow"] = r_arm_dict["elbow"]

	if is_nawab:
		var gold_cuff := _mat(secondary, 0.82, 0.26)
		for elb in [l_arm_dict["elbow"], r_arm_dict["elbow"]]:
			elb.add_child(_mesh_part(_cyl(0.066, 0.064, 0.045, 10), Vector3(0, -0.23, 0), gold_cuff))
	elif is_poet:
		var chikan_cuff := _mat(Color(0.88, 0.74, 0.24), 0.45, 0.4)
		for elb in [l_arm_dict["elbow"], r_arm_dict["elbow"]]:
			elb.add_child(_mesh_part(_cyl(0.065, 0.062, 0.038, 10), Vector3(0, -0.22, 0), chikan_cuff))
	elif is_athlete:
		var wrist_m := _mat(secondary, 0.15, 0.55)
		for elb in [l_arm_dict["elbow"], r_arm_dict["elbow"]]:
			elb.add_child(_mesh_part(_cyl(0.066, 0.063, 0.055, 10), Vector3(0, -0.225, 0), wrist_m))
	elif is_comedy:
		var retro_cuff := _mat(primary, 0.1, 0.6)
		for elb in [l_arm_dict["elbow"], r_arm_dict["elbow"]]:
			elb.add_child(_mesh_part(_cyl(0.070, 0.068, 0.045, 10), Vector3(0, -0.18, 0), retro_cuff))

	# Articulated Legs (attached to pelvis)
	var pant_col := Color(0.14, 0.14, 0.18) if id == "comedy_king" else (Color(0.90, 0.87, 0.78) if (id == "poetic_lyricist" or is_nawab) else primary.darkened(0.15))
	var shoe_col := Color(0.10, 0.18, 0.12) if is_athlete else (Color(0.45, 0.22, 0.10) if id == "poetic_lyricist" else (Color(0.07, 0.09, 0.20) if is_nawab else Color(0.10, 0.08, 0.08)))
	var l_leg_dict := _build_leg_limb(Vector3(-0.17, -0.02, 0), pant_col, secondary, shoe_col, is_athlete)
	pelvis.add_child(l_leg_dict["hip"])
	parts["left_leg"] = l_leg_dict["hip"]
	parts["left_knee"] = l_leg_dict["knee"]
	parts["left_ankle"] = l_leg_dict["ankle"]

	var r_leg_dict := _build_leg_limb(Vector3(0.17, -0.02, 0), pant_col, secondary, shoe_col, is_athlete)
	pelvis.add_child(r_leg_dict["hip"])
	parts["right_leg"] = r_leg_dict["hip"]
	parts["right_knee"] = r_leg_dict["knee"]
	parts["right_ankle"] = r_leg_dict["ankle"]

	_build_headwear(id, data, head_pivot)
	_build_torso_extras(id, data, torso)

	var weapon_mount := Node3D.new()
	weapon_mount.position = Vector3(0.0, -0.27, 0.12)
	r_arm_dict["elbow"].add_child(weapon_mount)
	parts["weapon_mount"] = weapon_mount

	return parts

static func _build_headwear(id: String, data: Dictionary, head_pivot: Node3D) -> void:
	var dark_hair := _mat(Color(0.07, 0.06, 0.05), 0.1, 0.7)
	match data["accessory"]:
		"shades":
			# Swept royal hair + side-part crest + ornate gold/crimson kalgi sarpech
			var gold_m := _mat(data["color_secondary"], 0.88, 0.22)
			var ruby_m := _mat(Color(0.75, 0.08, 0.14), 0.35, 0.20, 0.35)
			var lens_m := _mat(Color(0.05, 0.07, 0.12), 0.75, 0.10)
			head_pivot.add_child(_mesh_part(_sphere(0.246, 12), Vector3(0, 0.285, -0.02), dark_hair, Vector3.ZERO, Vector3(0.99, 0.66, 1.03)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.28, 0.09, 0.22)), Vector3(0, 0.40, 0.04), dark_hair, Vector3(-8, 0, 0)))
			# Royal kalgi sarpech plume + jewel base
			head_pivot.add_child(_mesh_part(_box(Vector3(0.07, 0.07, 0.045)), Vector3(0, 0.42, 0.18), gold_m))
			head_pivot.add_child(_mesh_part(_sphere(0.024, 8), Vector3(0, 0.42, 0.205), ruby_m))
			head_pivot.add_child(_mesh_part(_cyl(0.012, 0.036, 0.14, 8), Vector3(0, 0.50, 0.16), gold_m, Vector3(-16, 0, 0)))
			head_pivot.add_child(_mesh_part(_cyl(0.008, 0.024, 0.11, 8), Vector3(0.03, 0.49, 0.155), gold_m, Vector3(-14, 0, -18)))
			head_pivot.add_child(_mesh_part(_cyl(0.008, 0.024, 0.11, 8), Vector3(-0.03, 0.49, 0.155), gold_m, Vector3(-14, 0, 18)))
			# Gold-rimmed double-bridge aviator sunglasses sitting cleanly ahead of eyes
			for side in [-1, 1]:
				head_pivot.add_child(_mesh_part(_cyl(0.062, 0.050, 0.016, 14), Vector3(side * 0.088, 0.246, 0.258), lens_m, Vector3(90, 0, side * -6)))
				head_pivot.add_child(_mesh_part(_cyl(0.067, 0.055, 0.010, 14), Vector3(side * 0.088, 0.246, 0.253), gold_m, Vector3(90, 0, side * -6)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.018, 0.014, 0.24)), Vector3(side * 0.19, 0.252, 0.13), gold_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.09, 0.014, 0.016)), Vector3(0, 0.272, 0.258), gold_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.07, 0.014, 0.016)), Vector3(0, 0.248, 0.258), gold_m))
			# Tailored royal chevron mustache & neat goatee
			head_pivot.add_child(_mesh_part(_box(Vector3(0.11, 0.026, 0.03)), Vector3(0, 0.145, 0.238), dark_hair))
			for side in [-1, 1]:
				head_pivot.add_child(_mesh_part(_box(Vector3(0.055, 0.020, 0.026)), Vector3(side * 0.068, 0.138, 0.230), dark_hair, Vector3(0, side * -18, side * -14)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.072, 0.062, 0.038)), Vector3(0, 0.038, 0.215), dark_hair))
		"shawl":
			var salt_pepper := _mat(Color(0.20, 0.18, 0.18), 0.08, 0.75)
			var frame_m := _mat(Color(0.22, 0.14, 0.08), 0.65, 0.28)
			head_pivot.add_child(_mesh_part(_sphere(0.244, 12), Vector3(0, 0.275, -0.03), salt_pepper, Vector3.ZERO, Vector3(0.98, 0.64, 1.02)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.27, 0.07, 0.20)), Vector3(0, 0.39, 0.02), salt_pepper, Vector3(-6, 0, 6)))
			# Round intellectual spectacles positioned cleanly in front of eyes + temple arms
			for side in [-1, 1]:
				var rim := TorusMesh.new()
				rim.inner_radius = 0.042
				rim.outer_radius = 0.055
				head_pivot.add_child(_mesh_part(rim, Vector3(side * 0.085, 0.248, 0.256), frame_m, Vector3(90, 0, 0)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.014, 0.012, 0.24)), Vector3(side * 0.18, 0.252, 0.13), frame_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.06, 0.014, 0.016)), Vector3(0, 0.252, 0.256), frame_m))
		"mustache":
			# Sculpted retro hair beneath jaunty tilted Nehru/Bhopal Topi cap + gold pin
			head_pivot.add_child(_mesh_part(_sphere(0.238, 12), Vector3(0, 0.26, -0.03), dark_hair, Vector3.ZERO, Vector3(0.97, 0.56, 1.00)))
			head_pivot.add_child(_mesh_part(_cyl(0.22, 0.235, 0.14, 14), Vector3(0, 0.41, 0.0), _mat(Color(0.93, 0.91, 0.84), 0.05, 0.7), Vector3(-6, 0, 5)))
			head_pivot.add_child(_mesh_part(_cyl(0.238, 0.238, 0.032, 14), Vector3(0, 0.355, 0.0), _mat(data["color_secondary"], 0.2, 0.4), Vector3(-6, 0, 5)))
			head_pivot.add_child(_mesh_part(_sphere(0.024, 8), Vector3(0.11, 0.365, 0.21), _mat(Color(0.95, 0.80, 0.20), 0.85, 0.2)))
			# Iconic curled handlebar mustache
			head_pivot.add_child(_mesh_part(_box(Vector3(0.14, 0.038, 0.04)), Vector3(0, 0.14, 0.242), dark_hair))
			for side in [-1, 1]:
				head_pivot.add_child(_mesh_part(_cyl(0.016, 0.024, 0.11, 8), Vector3(side * 0.105, 0.158, 0.236), dark_hair, Vector3(0, 0, side * -58)))
		"hockey_stick":
			head_pivot.add_child(_mesh_part(_sphere(0.242, 12), Vector3(0, 0.28, -0.02), dark_hair, Vector3.ZERO, Vector3(0.98, 0.65, 1.02)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.26, 0.08, 0.20)), Vector3(0, 0.41, 0.02), dark_hair, Vector3(-12, 0, 0)))
			# Athletic sweatband with gold stripe + trailing tie ribbons at back (-Z)
			head_pivot.add_child(_mesh_part(_cyl(0.245, 0.245, 0.07, 14), Vector3(0, 0.33, 0.0), _mat(data["color_primary"], 0.1, 0.65)))
			head_pivot.add_child(_mesh_part(_cyl(0.248, 0.248, 0.022, 14), Vector3(0, 0.33, 0.0), _mat(data["color_secondary"], 0.2, 0.45)))
			for side in [-1, 1]:
				head_pivot.add_child(_mesh_part(_box(Vector3(0.025, 0.14, 0.018)), Vector3(side * 0.03, 0.27, -0.255), _mat(data["color_secondary"], 0.1, 0.6), Vector3(22, 0, side * 14)))

	if id == "poetic_lyricist":
		var poet_hair := _mat(Color(0.20, 0.18, 0.18))
		head_pivot.add_child(_mesh_part(_box(Vector3(0.11, 0.025, 0.03)), Vector3(0, 0.14, 0.234), poet_hair))
		head_pivot.add_child(_mesh_part(_box(Vector3(0.09, 0.055, 0.036)), Vector3(0, 0.038, 0.216), poet_hair))

static func _build_torso_extras(id: String, data: Dictionary, torso: Node3D) -> void:
	match data["accessory"]:
		"shawl":
			var shawl_m := _mat(data["color_secondary"], 0.05, 0.78)
			var gold_b := _mat(Color(0.88, 0.72, 0.22), 0.55, 0.35)
			var kurta_m := _mat(data["color_primary"], 0.04, 0.75)
			# Split chikankari kurta lower panels with gold-trimmed hem
			torso.add_child(_mesh_part(_box(Vector3(0.56, 0.24, 0.13)), Vector3(0, -0.45, -0.10), kurta_m))
			torso.add_child(_mesh_part(_box(Vector3(0.57, 0.025, 0.14)), Vector3(0, -0.56, -0.10), gold_b))
			for side in [-1, 1]:
				torso.add_child(_mesh_part(_box(Vector3(0.25, 0.24, 0.13)), Vector3(side * 0.145, -0.45, 0.09), kurta_m))
				torso.add_child(_mesh_part(_box(Vector3(0.26, 0.025, 0.14)), Vector3(side * 0.145, -0.56, 0.09), gold_b))
			# Draped Kashmiri maroon shawl over shoulder + back fold + gold borders
			torso.add_child(_mesh_part(_box(Vector3(0.72, 0.16, 0.42)), Vector3(0, 0.34, 0.0), shawl_m, Vector3(0, 0, -14)))
			torso.add_child(_mesh_part(_box(Vector3(0.22, 0.74, 0.43)), Vector3(-0.22, 0.01, 0.01), shawl_m, Vector3(0, 0, -16)))
			torso.add_child(_mesh_part(_box(Vector3(0.03, 0.74, 0.44)), Vector3(-0.12, 0.01, 0.01), gold_b, Vector3(0, 0, -16)))
			torso.add_child(_mesh_part(_box(Vector3(0.40, 0.26, 0.05)), Vector3(-0.12, 0.18, -0.20), shawl_m, Vector3(0, 0, 12)))
			torso.add_child(_mesh_part(_box(Vector3(0.41, 0.03, 0.055)), Vector3(-0.12, 0.05, -0.20), gold_b, Vector3(0, 0, 12)))
			# Gold fountain pen in chest pocket
			torso.add_child(_mesh_part(_cyl(0.015, 0.015, 0.16, 8), Vector3(0.18, 0.18, 0.21), _mat(Color(0.92, 0.80, 0.20), 0.85, 0.2), Vector3(0, 0, 12)))
		"hockey_stick":
			var gold_a := _mat(data["color_secondary"], 0.25, 0.45)
			var track_m := _mat(data["color_primary"], 0.08, 0.6)
			# Gold athletic chest band + center track jacket zipper + shoulder stripes + medal crest
			torso.add_child(_mesh_part(_box(Vector3(0.69, 0.08, 0.39)), Vector3(0, 0.20, 0), gold_a))
			torso.add_child(_mesh_part(_box(Vector3(0.035, 0.74, 0.025)), Vector3(0, 0.04, 0.195), gold_a))
			for side in [-1, 1]:
				torso.add_child(_mesh_part(_box(Vector3(0.16, 0.035, 0.12)), Vector3(side * 0.27, 0.40, 0.0), gold_a, Vector3(0, 0, side * -8)))
			torso.add_child(_mesh_part(_cyl(0.045, 0.045, 0.02, 10), Vector3(0.18, 0.28, 0.205), _mat(Color(0.96, 0.82, 0.22), 0.88, 0.2), Vector3(90, 0, 0)))
			torso.add_child(_mesh_part(_box(Vector3(0.03, 0.06, 0.02)), Vector3(0.18, 0.32, 0.202), track_m))
			# Curved hockey stick mounted cleanly clear of the gym pack (-Z = -0.39)
			var stick := Node3D.new()
			stick.position = Vector3(0.06, 0.10, -0.39)
			stick.rotation_degrees = Vector3(0, 0, -28)
			stick.add_child(_mesh_part(_cyl(0.032, 0.032, 1.15, 8), Vector3(0, 0.05, 0), _mat(Color(0.55, 0.36, 0.16), 0.1, 0.5)))
			stick.add_child(_mesh_part(_cyl(0.035, 0.035, 0.32, 8), Vector3(0, 0.46, 0), gold_a))
			stick.add_child(_mesh_part(_box(Vector3(0.21, 0.075, 0.045)), Vector3(0.095, -0.52, 0), _mat(Color(0.12, 0.12, 0.14), 0.2, 0.45), Vector3(0, 0, -18)))
			torso.add_child(stick)

	if id == "nawab_e_bhopal":
		var coat_mat := _mat(data["color_primary"], 0.10, 0.56)
		var gold_trim := _mat(data["color_secondary"], 0.88, 0.22)
		var crimson_silk := _mat(Color(0.58, 0.08, 0.12), 0.10, 0.55)
		# Split front & rear sherwani coat panels with gold hem piping (reduces thigh clipping)
		torso.add_child(_mesh_part(_box(Vector3(0.58, 0.27, 0.14)), Vector3(0, -0.47, -0.10), coat_mat))
		torso.add_child(_mesh_part(_box(Vector3(0.59, 0.03, 0.15)), Vector3(0, -0.60, -0.10), gold_trim))
		for side in [-1, 1]:
			torso.add_child(_mesh_part(_box(Vector3(0.26, 0.27, 0.14)), Vector3(side * 0.15, -0.47, 0.09), coat_mat))
			torso.add_child(_mesh_part(_box(Vector3(0.27, 0.03, 0.15)), Vector3(side * 0.15, -0.60, 0.09), gold_trim))
			# Royal gold shoulder epaulettes (visible from both front & TPP rear view)
			torso.add_child(_mesh_part(_box(Vector3(0.19, 0.035, 0.16)), Vector3(side * 0.27, 0.40, 0.0), gold_trim, Vector3(0, 0, side * -8)))
			torso.add_child(_mesh_part(_box(Vector3(0.14, 0.025, 0.12)), Vector3(side * 0.27, 0.42, 0.0), crimson_silk, Vector3(0, 0, side * -8)))
		# Gold embroidered center placket + 5 royal gold buttons
		torso.add_child(_mesh_part(_box(Vector3(0.09, 0.72, 0.032)), Vector3(0, 0.04, 0.20), gold_trim))
		for by in [0.29, 0.15, 0.01, -0.13, -0.27]:
			torso.add_child(_mesh_part(_sphere(0.026, 8), Vector3(0, by, 0.218), gold_trim))
		# Crimson silk pocket square with gold border + royal lapel brooch
		torso.add_child(_mesh_part(_box(Vector3(0.11, 0.065, 0.03)), Vector3(0.18, 0.23, 0.20), crimson_silk))
		torso.add_child(_mesh_part(_box(Vector3(0.12, 0.022, 0.032)), Vector3(0.18, 0.20, 0.202), gold_trim))
		torso.add_child(_mesh_part(_sphere(0.028, 8), Vector3(-0.14, 0.26, 0.208), gold_trim))
		# Draped crimson kamarbandh sash tail on left hip
		torso.add_child(_mesh_part(_box(Vector3(0.10, 0.24, 0.05)), Vector3(-0.27, -0.45, 0.12), crimson_silk, Vector3(0, 0, 8)))
		torso.add_child(_mesh_part(_box(Vector3(0.105, 0.035, 0.055)), Vector3(-0.29, -0.56, 0.12), gold_trim, Vector3(0, 0, 8)))

	if id == "comedy_king":
		var cyan_m := _mat(data["color_secondary"], 0.15, 0.45)
		var gold_btn := _mat(Color(0.98, 0.84, 0.25), 0.82, 0.25)
		# Crisp white undershirt V + retro camp-collar lapels + gold buttons + bright suspenders
		torso.add_child(_mesh_part(_box(Vector3(0.16, 0.32, 0.03)), Vector3(0, 0.22, 0.19), _mat(Color(0.95, 0.95, 0.96))))
		for side in [-1, 1]:
			torso.add_child(_mesh_part(_box(Vector3(0.09, 0.34, 0.038)), Vector3(side * 0.11, 0.21, 0.195), cyan_m, Vector3(0, 0, side * -8)))
			torso.add_child(_mesh_part(_box(Vector3(0.045, 0.42, 0.03)), Vector3(side * 0.16, -0.14, 0.185), gold_btn))
		for by in [0.02, -0.10, -0.22]:
			torso.add_child(_mesh_part(_sphere(0.022, 8), Vector3(0, by, 0.205), gold_btn))
		# Retro handkerchief peek in chest pocket
		torso.add_child(_mesh_part(_box(Vector3(0.10, 0.06, 0.028)), Vector3(0.20, 0.20, 0.198), _mat(Color(0.98, 0.86, 0.28))))

static func build_weapon_mesh(weapon_id: String) -> Node3D:
	var root := Node3D.new()
	var gunmetal := _mat(Color(0.16, 0.17, 0.19), 0.75, 0.35)
	var dark_steel := _mat(Color(0.08, 0.08, 0.10), 0.85, 0.25)
	var wood := _mat(Color(0.42, 0.24, 0.12), 0.05, 0.55)
	var optic_lens := _mat(Color(0.2, 0.75, 1.0), 0.8, 0.1, 0.6)

	match weapon_id:
		"assault_rifle":
			root.add_child(_mesh_part(_box(Vector3(0.065, 0.09, 0.42)), Vector3(0, 0.0, 0.18), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.055, 0.07, 0.26)), Vector3(0, 0.0, 0.48), dark_steel))
			root.add_child(_mesh_part(_cyl(0.018, 0.018, 0.24, 8), Vector3(0, 0.01, 0.70), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.05, 0.16, 0.20)), Vector3(0, -0.02, -0.08), dark_steel))
			root.add_child(_mesh_part(_box(Vector3(0.045, 0.18, 0.07)), Vector3(0, -0.13, 0.26), dark_steel, Vector3(14, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.04, 0.11, 0.05)), Vector3(0, -0.09, 0.07), dark_steel, Vector3(-18, 0, 0)))
			# Red-dot optic
			root.add_child(_mesh_part(_box(Vector3(0.045, 0.05, 0.09)), Vector3(0, 0.07, 0.16), dark_steel))
			root.add_child(_mesh_part(_sphere(0.012, 8), Vector3(0, 0.07, 0.17), _mat(Color(1.0, 0.2, 0.15), 0.0, 0.2, 2.0)))
			var muzzle := Node3D.new()
			muzzle.name = "MuzzlePoint"
			muzzle.position = Vector3(0, 0.01, 0.83)
			root.add_child(muzzle)
		"sniper":
			root.add_child(_mesh_part(_box(Vector3(0.06, 0.085, 0.56)), Vector3(0, -0.01, 0.22), wood))
			root.add_child(_mesh_part(_box(Vector3(0.05, 0.12, 0.24)), Vector3(0, -0.03, -0.14), wood))
			root.add_child(_mesh_part(_cyl(0.018, 0.022, 0.62, 10), Vector3(0, 0.02, 0.72), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.04, 0.04, 0.07)), Vector3(0, 0.02, 1.04), gunmetal))
			# Magnified scope + lens
			root.add_child(_mesh_part(_cyl(0.028, 0.028, 0.34, 12), Vector3(0, 0.085, 0.25), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.034, 0.034, 0.04, 12), Vector3(0, 0.085, 0.42), optic_lens, Vector3(90, 0, 0)))
			# Bipod legs
			for side in [-1, 1]:
				root.add_child(_mesh_part(_cyl(0.01, 0.01, 0.18, 6), Vector3(side * 0.06, -0.09, 0.56), dark_steel, Vector3(0, 0, side * 22)))
			var muzzle := Node3D.new()
			muzzle.name = "MuzzlePoint"
			muzzle.position = Vector3(0, 0.02, 1.08)
			root.add_child(muzzle)
		"shotgun":
			root.add_child(_mesh_part(_box(Vector3(0.068, 0.095, 0.30)), Vector3(0, 0.0, 0.12), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.05, 0.11, 0.22)), Vector3(0, -0.03, -0.11), wood, Vector3(-10, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.022, 0.022, 0.48, 10), Vector3(0, 0.025, 0.46), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.018, 0.018, 0.40, 8), Vector3(0, -0.015, 0.42), gunmetal, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.06, 0.055, 0.16)), Vector3(0, -0.02, 0.42), wood))
			var muzzle := Node3D.new()
			muzzle.name = "MuzzlePoint"
			muzzle.position = Vector3(0, 0.025, 0.71)
			root.add_child(muzzle)
		"smg":
			root.add_child(_mesh_part(_box(Vector3(0.06, 0.08, 0.26)), Vector3(0, 0.0, 0.10), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.045, 0.14, 0.09)), Vector3(0, -0.08, 0.04), dark_steel, Vector3(10, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.04, 0.10, 0.17)), Vector3(0, -0.02, -0.14), dark_steel))
			root.add_child(_mesh_part(_cyl(0.016, 0.016, 0.14, 8), Vector3(0, 0.0, 0.42), dark_steel, Vector3(90, 0, 0)))
			var muzzle_smg := Node3D.new()
			muzzle_smg.name = "MuzzlePoint"
			muzzle_smg.position = Vector3(0, 0.0, 0.5)
			root.add_child(muzzle_smg)
		"dmr":
			root.add_child(_mesh_part(_box(Vector3(0.062, 0.088, 0.50)), Vector3(0, 0.0, 0.20), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.05, 0.11, 0.22)), Vector3(0, -0.02, -0.12), wood))
			root.add_child(_mesh_part(_cyl(0.018, 0.02, 0.5, 10), Vector3(0, 0.02, 0.60), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.024, 0.024, 0.22, 10), Vector3(0, 0.075, 0.30), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.028, 0.028, 0.03, 10), Vector3(0, 0.075, 0.40), optic_lens, Vector3(90, 0, 0)))
			var muzzle_dmr := Node3D.new()
			muzzle_dmr.name = "MuzzlePoint"
			muzzle_dmr.position = Vector3(0, 0.02, 0.86)
			root.add_child(muzzle_dmr)
		"pistol":
			root.add_child(_mesh_part(_box(Vector3(0.05, 0.065, 0.20)), Vector3(0, 0.03, 0.06), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.04, 0.13, 0.07)), Vector3(0, -0.07, -0.04), dark_steel, Vector3(8, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.015, 0.015, 0.10, 8), Vector3(0, 0.03, 0.26), dark_steel, Vector3(90, 0, 0)))
			var muzzle_pst := Node3D.new()
			muzzle_pst.name = "MuzzlePoint"
			muzzle_pst.position = Vector3(0, 0.03, 0.32)
			root.add_child(muzzle_pst)
		"lmg":
			root.add_child(_mesh_part(_box(Vector3(0.07, 0.10, 0.48)), Vector3(0, 0.01, 0.20), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.055, 0.12, 0.22)), Vector3(0, -0.03, -0.16), dark_steel))
			root.add_child(_mesh_part(_box(Vector3(0.06, 0.16, 0.10)), Vector3(0, -0.14, 0.10), dark_steel))
			root.add_child(_mesh_part(_cyl(0.02, 0.022, 0.56, 10), Vector3(0, 0.02, 0.64), dark_steel, Vector3(90, 0, 0)))
			for side in [-1, 1]:
				root.add_child(_mesh_part(_cyl(0.01, 0.01, 0.18, 6), Vector3(side * 0.06, -0.09, 0.56), dark_steel, Vector3(0, 0, side * 22)))
			var muzzle_lmg := Node3D.new()
			muzzle_lmg.name = "MuzzlePoint"
			muzzle_lmg.position = Vector3(0, 0.02, 0.94)
			root.add_child(muzzle_lmg)
	return root

static func build_weapon_set(mount: Node3D) -> Dictionary:
	var nodes := {}
	var supp_mat := _mat(Color(0.07, 0.07, 0.09), 0.85, 0.25)
	var rdot_mat := _mat(Color(0.10, 0.11, 0.13), 0.80, 0.30)
	var rdot_lens := _mat(Color(0.15, 0.85, 1.0), 0.9, 0.1, 1.4)
	for key in ["assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg"]:
		var w_node: Node3D = build_weapon_mesh(key)
		var mpt: Node3D = w_node.get_node_or_null("MuzzlePoint")
		if mpt and key != "shotgun":
			var supp := _mesh_part(_cyl(0.026, 0.026, 0.20, 10), mpt.position + Vector3(0, 0, 0.07), supp_mat, Vector3(90, 0, 0))
			supp.name = "SuppressorMesh"
			supp.visible = false
			w_node.add_child(supp)
		var rdot := _mesh_part(_box(Vector3(0.042, 0.044, 0.075)), Vector3(0, 0.088, 0.16), rdot_mat)
		rdot.name = "RedDotMesh"
		rdot.visible = false
		var rglass := _mesh_part(_box(Vector3(0.028, 0.026, 0.01)), Vector3(0, 0.015, 0.0), rdot_lens)
		rdot.add_child(rglass)
		w_node.add_child(rdot)
		nodes[key] = w_node
		mount.add_child(w_node)
		w_node.visible = false
	return nodes

static func build_parachute_rig(id: String) -> Node3D:
	var data := get_data(id)
	var root := Node3D.new()
	root.position = Vector3.ZERO

	# Pivot right at shoulder riser attachment so pendulum sway feels natural
	var canopy_pivot := Node3D.new()
	canopy_pivot.name = "CanopyPivot"
	canopy_pivot.position = Vector3(0.0, 1.38, 0.0)
	root.add_child(canopy_pivot)

	var pri_mat := _mat(data["color_primary"], 0.04, 0.56)
	var sec_mat := _mat(data["color_secondary"], 0.04, 0.56)
	var intake_mat := _mat(Color(0.05, 0.06, 0.08), 0.05, 0.85)
	var cord_mat := _mat(Color(0.90, 0.92, 0.95), 0.08, 0.68)
	var strap_mat := _mat(Color(0.14, 0.15, 0.17), 0.10, 0.72)
	var toggle_mat := _mat(Color(0.96, 0.58, 0.12), 0.05, 0.40)

	# 7-cell arched ram-air parafoil canopy (-Z = leading edge, +Z = trailing edge)
	var canopy_y := 2.28
	var cell_mesh := _sphere(0.5, 12)
	var intake_mesh := BoxMesh.new()
	intake_mesh.size = Vector3(0.42, 0.13, 0.10)
	var seam_mesh := BoxMesh.new()
	seam_mesh.size = Vector3(0.03, 0.18, 1.48)

	for ci in range(-3, 4):
		var fi := float(ci)
		var cell_x := fi * 0.52
		var cell_y := canopy_y + 0.30 - (fi * fi) * 0.045
		var cell_roll := -fi * deg_to_rad(7.5)
		var use_pri: bool = (ci == 0 or absi(ci) == 3)
		var cell := _mesh_part(
			cell_mesh,
			Vector3(cell_x, cell_y, 0.0),
			pri_mat if use_pri else sec_mat,
			Vector3(0.0, 0.0, cell_roll),
			Vector3(0.55, 0.24, 1.66)
		)
		canopy_pivot.add_child(cell)

		# Front ram-air intake opening along leading edge (-Z)
		var intake := MeshInstance3D.new()
		intake.mesh = intake_mesh
		intake.material_override = intake_mat
		intake.position = Vector3(cell_x, cell_y - 0.02, -0.78)
		intake.rotation.z = cell_roll
		canopy_pivot.add_child(intake)

		# Rib seam between cells
		if ci < 3:
			var seam_x := (fi + 0.5) * 0.52
			var seam_y := canopy_y + 0.28 - pow(fi + 0.5, 2.0) * 0.045
			var seam := MeshInstance3D.new()
			seam.mesh = seam_mesh
			seam.material_override = intake_mat
			seam.position = Vector3(seam_x, seam_y - 0.02, 0.02)
			seam.rotation.z = -(fi + 0.5) * deg_to_rad(7.5)
			canopy_pivot.add_child(seam)

	# Vertical wingtip stabilizers
	var stab_mesh := BoxMesh.new()
	stab_mesh.size = Vector3(0.05, 0.44, 1.38)
	for sx in [-1.0, 1.0]:
		var stab := MeshInstance3D.new()
		stab.mesh = stab_mesh
		stab.material_override = pri_mat
		stab.position = Vector3(sx * 1.88, canopy_y - 0.24, 0.06)
		stab.rotation.z = deg_to_rad(-sx * 24.0)
		canopy_pivot.add_child(stab)

	# Shoulder risers (harness D-ring up to riser split) + A/B cascade shroud lines + steering toggle cords
	var _add_cord := func(top_pt: Vector3, bot_pt: Vector3, rad: float, m: Material) -> void:
		var mid := (top_pt + bot_pt) * 0.5
		var clen := top_pt.distance_to(bot_pt)
		if clen < 0.01:
			return
		var cord := MeshInstance3D.new()
		cord.mesh = _cyl(rad, rad, clen, 6)
		cord.material_override = m
		cord.position = mid
		var d := (top_pt - bot_pt).normalized()
		cord.basis = Basis(Quaternion(Vector3.UP, d))
		canopy_pivot.add_child(cord)

	for sx in [-1.0, 1.0]:
		var shoulder_pt := Vector3(sx * 0.22, 0.02, 0.02)
		var split_pt := Vector3(sx * 0.42, 0.85, 0.0)
		_add_cord.call(split_pt, shoulder_pt, 0.022, strap_mat)

		# 4 cascade shroud lines per side (inner & outer, front & rear ribs)
		for rib_x in [0.54, 1.46]:
			for rib_z in [-0.48, 0.46]:
				var rib_y := canopy_y + 0.22 - pow(rib_x / 0.52, 2.0) * 0.042
				_add_cord.call(Vector3(sx * rib_x, rib_y, rib_z), split_pt, 0.010, cord_mat)

		# Steering brake line down to pilot hand toggle
		var brake_top := Vector3(sx * 1.15, canopy_y + 0.06, 0.68)
		var hand_pt := Vector3(sx * 0.34, 0.50, 0.16)
		_add_cord.call(brake_top, hand_pt, 0.008, cord_mat)
		var toggle := MeshInstance3D.new()
		toggle.mesh = _cyl(0.024, 0.024, 0.11, 6)
		toggle.material_override = toggle_mat
		toggle.position = hand_pt
		canopy_pivot.add_child(toggle)

	root.set_meta("canopy", canopy_pivot)
	return root

static func animate(parts: Dictionary, phase: float, speed_ratio: float, moving: bool, skydiving: bool, armed: bool = false, crouching: bool = false, proning: bool = false, scoped: bool = false, equip_frac: float = 0.0, sitting: bool = false, driving: bool = false, lean: float = 0.0, aim_yaw_rel: float = 0.0, aim_pitch: float = 0.0, strafe_x: float = 0.0, turn_rate: float = 0.0, slope_pitch: float = 0.0, idle_time: float = 0.0, swimming: bool = false, knocked: bool = false, head_yaw_override: float = NAN, head_pitch_override: float = NAN, head_impulse_x: float = 0.0, reload_frac: float = 0.0, turn_vel: float = 0.0, airborne: bool = false, vel_y: float = 0.0, parachuting: bool = false) -> void:
	if not parts.has("left_arm") or not is_instance_valid(parts["left_arm"]):
		return
	var pelvis: Node3D = parts.get("pelvis") as Node3D
	var torso: Node3D = parts.get("torso") as Node3D
	var head: Node3D = parts.get("head") as Node3D
	var l_arm: Node3D = parts.get("left_arm") as Node3D
	var r_arm: Node3D = parts.get("right_arm") as Node3D
	var l_elb: Node3D = parts.get("left_elbow") as Node3D
	var r_elb: Node3D = parts.get("right_elbow") as Node3D
	var l_leg: Node3D = parts.get("left_leg") as Node3D
	var r_leg: Node3D = parts.get("right_leg") as Node3D
	var l_knee: Node3D = parts.get("left_knee") as Node3D
	var r_knee: Node3D = parts.get("right_knee") as Node3D
	var l_ank: Node3D = parts.get("left_ankle") as Node3D
	var r_ank: Node3D = parts.get("right_ankle") as Node3D
	var model_root: Node3D = pelvis.get_parent() as Node3D if pelvis else (torso.get_parent() as Node3D if torso else null)
	var w_mount: Node3D = parts.get("weapon_mount") as Node3D

	var h_yaw_src: float = aim_yaw_rel if is_nan(head_yaw_override) else head_yaw_override
	var h_pitch_src: float = aim_pitch if is_nan(head_pitch_override) else head_pitch_override
	var reload_dip: float = sin(clampf(reload_frac, 0.0, 1.0) * PI) * 0.24

	if swimming:
		if model_root:
			model_root.position.y = 0.0
			model_root.rotation.x = 0.0
		var stroke: float = sin(phase)
		var stroke_c: float = cos(phase)
		var swim_pitch: float = deg_to_rad(72.0 if moving else 18.0)
		if pelvis:
			pelvis.position = Vector3(0.0, 0.35 + sin(idle_time * 2.5) * 0.04, 0.0)
			pelvis.rotation = Vector3(lerpf(pelvis.rotation.x, swim_pitch, 0.2), sin(phase) * (0.14 if moving else 0.0), 0.0)
		if torso:
			torso.position = Vector3(0.0, 0.37, 0.0)
			torso.rotation = Vector3(deg_to_rad(-14.0), clampf(h_yaw_src * 0.30, -0.45, 0.45), 0.0)
		if head:
			var sw_hy: float = clampf(h_yaw_src * 0.72, -1.05, 1.05)
			var sw_hp: float = deg_to_rad(-48.0 if moving else -12.0) - clampf(h_pitch_src * 0.55, -0.45, 0.45) + head_impulse_x
			head.rotation.x = lerpf(head.rotation.x, sw_hp, 0.28)
			head.rotation.y = lerpf(head.rotation.y, sw_hy, 0.28)
			head.rotation.z = lerpf(head.rotation.z, 0.0, 0.25)
		if moving:
			l_arm.rotation = Vector3(deg_to_rad(-95.0) + stroke * 0.75, 0.0, deg_to_rad(-24.0) - stroke_c * 0.25)
			r_arm.rotation = Vector3(deg_to_rad(-95.0) - stroke * 0.75, 0.0, deg_to_rad(24.0) + stroke_c * 0.25)
			l_leg.rotation = Vector3(stroke * 0.35, 0.0, deg_to_rad(-6.0))
			r_leg.rotation = Vector3(-stroke * 0.35, 0.0, deg_to_rad(6.0))
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-35.0)
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-35.0)
			if l_knee:
				l_knee.rotation.x = maxf(0.08, 0.22 - stroke * 0.18)
			if r_knee:
				r_knee.rotation.x = maxf(0.08, 0.22 + stroke * 0.18)
		else:
			var tread: float = sin(idle_time * 3.8)
			l_arm.rotation = Vector3(deg_to_rad(-38.0), 0.0, deg_to_rad(-34.0) + tread * 0.25)
			r_arm.rotation = Vector3(deg_to_rad(-38.0), 0.0, deg_to_rad(34.0) - tread * 0.25)
			l_leg.rotation = Vector3(tread * 0.30, 0.0, deg_to_rad(-8.0))
			r_leg.rotation = Vector3(-tread * 0.30, 0.0, deg_to_rad(8.0))
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-55.0)
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-55.0)
		if w_mount:
			w_mount.rotation.x = 0.0
		return

	if knocked:
		if pelvis:
			pelvis.position = Vector3(0.0, 0.32, 0.0)
			pelvis.rotation = Vector3(deg_to_rad(46.0), 0.0, 0.0)
		if torso:
			torso.rotation = Vector3(deg_to_rad(18.0), 0.0, 0.0)
		if head:
			head.rotation = Vector3(deg_to_rad(-38.0), 0.0, 0.0)
		var kc: float = sin(phase) * (0.35 if moving else 0.0)
		l_arm.rotation = Vector3(deg_to_rad(-52.0) + kc, 0.0, deg_to_rad(-8.0))
		r_arm.rotation = Vector3(deg_to_rad(-52.0) - kc, 0.0, deg_to_rad(8.0))
		l_leg.rotation = Vector3(deg_to_rad(-65.0) - kc * 0.4, 0.0, deg_to_rad(-8.0))
		r_leg.rotation = Vector3(deg_to_rad(-65.0) + kc * 0.4, 0.0, deg_to_rad(8.0))
		if l_knee:
			l_knee.rotation.x = deg_to_rad(105.0)
		if r_knee:
			r_knee.rotation.x = deg_to_rad(105.0)
		if w_mount:
			w_mount.rotation.x = 0.0
		return

	if skydiving:
		if parachuting:
			# Upright harness hang gripping overhead steering risers + brake toggle pulls
			if model_root:
				model_root.position.y = 0.0
			var sway: float = sin(idle_time * 2.8) * 0.06
			var pull_l: float = clampf(-strafe_x, 0.0, 1.0) * deg_to_rad(24.0)
			var pull_r: float = clampf(strafe_x, 0.0, 1.0) * deg_to_rad(24.0)
			if pelvis:
				pelvis.position = Vector3(0.0, 0.78, 0.0)
				pelvis.rotation = Vector3(deg_to_rad(-5.0), 0.0, sway * 0.5)
			if torso:
				torso.position = Vector3(0.0, 0.37, 0.0)
				torso.rotation = Vector3(deg_to_rad(6.0), clampf(h_yaw_src * 0.18, -0.25, 0.25), clampf(-strafe_x * 0.14, -0.22, 0.22))
			if head:
				var ch_hy: float = clampf(h_yaw_src * 0.75, -1.05, 1.05)
				var ch_hp: float = deg_to_rad(-8.0) - clampf(h_pitch_src * 0.55, -0.45, 0.45)
				head.rotation.x = lerpf(head.rotation.x, ch_hp, 0.28)
				head.rotation.y = lerpf(head.rotation.y, ch_hy, 0.28)
				head.rotation.z = lerpf(head.rotation.z, 0.0, 0.25)
			l_arm.rotation = Vector3(deg_to_rad(-144.0) + pull_l, 0.0, deg_to_rad(-16.0))
			r_arm.rotation = Vector3(deg_to_rad(-144.0) + pull_r, 0.0, deg_to_rad(16.0))
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-38.0) - pull_l * 0.6
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-38.0) - pull_r * 0.6
			l_leg.rotation = Vector3(deg_to_rad(-18.0) + sway, 0.0, deg_to_rad(-6.0))
			r_leg.rotation = Vector3(deg_to_rad(-12.0) - sway, 0.0, deg_to_rad(6.0))
			if l_knee:
				l_knee.rotation.x = deg_to_rad(32.0)
			if r_knee:
				r_knee.rotation.x = deg_to_rad(28.0)
		else:
			# Belly-to-earth skydiving arch (tucks tighter when speed_ratio -> 1.0)
			var dive_tuck: float = clampf(speed_ratio, 0.0, 1.0)
			var flutter: float = sin(idle_time * 10.5) * 0.07
			if model_root:
				model_root.position.y = 0.0
			if pelvis:
				pelvis.position = Vector3(0.0, 0.86, 0.0)
				pelvis.rotation = Vector3(deg_to_rad(lerpf(66.0, 82.0, dive_tuck)), 0.0, clampf(strafe_x * 0.22, -0.35, 0.35))
			if torso:
				torso.position = Vector3(0.0, 0.37, 0.0)
				torso.rotation = Vector3(deg_to_rad(lerpf(-18.0, -8.0, dive_tuck)), clampf(h_yaw_src * 0.16, -0.25, 0.25), 0.0)
			if head:
				var sky_hy: float = clampf(h_yaw_src * 0.72, -1.0, 1.0)
				var sky_hp: float = deg_to_rad(-52.0) - clampf(h_pitch_src * 0.45, -0.35, 0.35)
				head.rotation.x = lerpf(head.rotation.x, sky_hp, 0.28)
				head.rotation.y = lerpf(head.rotation.y, sky_hy, 0.28)
				head.rotation.z = lerpf(head.rotation.z, 0.0, 0.25)
			var arm_spread: float = lerpf(58.0, 22.0, dive_tuck)
			var arm_sweep: float = lerpf(-44.0, 16.0, dive_tuck)
			l_arm.rotation = Vector3(deg_to_rad(arm_sweep) + flutter, 0.0, deg_to_rad(-arm_spread))
			r_arm.rotation = Vector3(deg_to_rad(arm_sweep) - flutter, 0.0, deg_to_rad(arm_spread))
			if l_elb:
				l_elb.rotation.x = deg_to_rad(lerpf(-48.0, -24.0, dive_tuck))
			if r_elb:
				r_elb.rotation.x = deg_to_rad(lerpf(-48.0, -24.0, dive_tuck))
			var leg_spread: float = lerpf(16.0, 6.0, dive_tuck)
			l_leg.rotation = Vector3(deg_to_rad(14.0) + flutter, 0.0, deg_to_rad(-leg_spread))
			r_leg.rotation = Vector3(deg_to_rad(14.0) - flutter, 0.0, deg_to_rad(leg_spread))
			if l_knee:
				l_knee.rotation.x = deg_to_rad(lerpf(48.0, 22.0, dive_tuck))
			if r_knee:
				r_knee.rotation.x = deg_to_rad(lerpf(48.0, 22.0, dive_tuck))
		if w_mount:
			w_mount.rotation.x = 0.0
		return

	if driving:
		if model_root:
			model_root.position.y = 0.0
			model_root.rotation.x = 0.0
		if pelvis:
			pelvis.position = Vector3(0, 0.42, 0)
			pelvis.rotation = Vector3(deg_to_rad(-6.0), 0.0, 0.0)
		if torso:
			torso.position = Vector3(0, 0.37, 0)
			torso.rotation = Vector3(deg_to_rad(12.0), clampf(h_yaw_src * 0.25, -0.35, 0.35), lean * deg_to_rad(10.0))
		if head:
			var drv_hy: float = clampf(h_yaw_src * 0.65, -0.95, 0.95)
			var drv_hp: float = -clampf(h_pitch_src * 0.45, -0.40, 0.40) + head_impulse_x
			head.rotation.x = lerpf(head.rotation.x, drv_hp, 0.28)
			head.rotation.y = lerpf(head.rotation.y, drv_hy, 0.28)
			head.rotation.z = lerpf(head.rotation.z, -lean * deg_to_rad(5.0), 0.25)
		l_leg.rotation = Vector3(deg_to_rad(-82.0), deg_to_rad(8.0), deg_to_rad(-8.0))
		r_leg.rotation = Vector3(deg_to_rad(-82.0), deg_to_rad(-8.0), deg_to_rad(8.0))
		if l_knee:
			l_knee.rotation.x = deg_to_rad(86.0)
		if r_knee:
			r_knee.rotation.x = deg_to_rad(86.0)
		l_arm.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-10.0), deg_to_rad(-8.0))
		r_arm.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(10.0), deg_to_rad(8.0))
		if l_elb:
			l_elb.rotation.x = deg_to_rad(-42.0)
		if r_elb:
			r_elb.rotation.x = deg_to_rad(-42.0)
		if w_mount:
			w_mount.rotation.x = 0.0
		return

	if proning:
		if model_root:
			model_root.position.y = lerpf(model_root.position.y, 0.0, 0.25)
			model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 0.25)
		var crawl: float = sin(phase) if moving else 0.0
		var crawl_c: float = cos(phase) if moving else 0.0
		var p_pitch: float = deg_to_rad(76.0) + clampf(slope_pitch, -0.45, 0.45)
		var prone_roll: float = lean * 0.26 + (crawl * 0.11 if moving else 0.0)
		if pelvis:
			pelvis.position = Vector3(lerpf(pelvis.position.x, -lean * 0.04, 0.22), lerpf(pelvis.position.y, 0.22, 0.28), 0.0)
			pelvis.rotation = Vector3(lerpf(pelvis.rotation.x, p_pitch, 0.28), lerpf(pelvis.rotation.y, 0.0, 0.2), lerpf(pelvis.rotation.z, prone_roll, 0.24))
		if torso:
			torso.position = Vector3(lerpf(torso.position.x, -lean * 0.06, 0.24), 0.37, 0.0)
			var pr_arch: float = deg_to_rad(-24.0) + sin(idle_time * 2.0) * 0.015
			torso.rotation = Vector3(lerpf(torso.rotation.x, pr_arch, 0.24), clampf(aim_yaw_rel * 0.28, -0.38, 0.38), lean * deg_to_rad(14.0))
		if head:
			var pr_hy: float = clampf(h_yaw_src * 0.62, -0.85, 0.85)
			var pr_hp: float = deg_to_rad(-48.0) - clampf(h_pitch_src * 0.48, -0.40, 0.40) + reload_dip * 0.6 + head_impulse_x
			head.rotation.x = lerpf(head.rotation.x, pr_hp, 0.28)
			head.rotation.y = lerpf(head.rotation.y, pr_hy, 0.28)
			head.rotation.z = lerpf(head.rotation.z, -lean * deg_to_rad(10.0) - crawl * 0.06, 0.26)
		# Realistic frog-knee low crawl (knees splay & pull forward alternately)
		var l_pull: float = maxf(0.0, crawl)
		var r_pull: float = maxf(0.0, -crawl)
		l_leg.rotation = Vector3(deg_to_rad(-10.0) - l_pull * 0.48, deg_to_rad(12.0 * l_pull), deg_to_rad(-16.0 - 12.0 * l_pull))
		r_leg.rotation = Vector3(deg_to_rad(-10.0) - r_pull * 0.48, deg_to_rad(-12.0 * r_pull), deg_to_rad(16.0 + 12.0 * r_pull))
		if l_knee:
			l_knee.rotation.x = 0.16 + l_pull * 0.88
		if r_knee:
			r_knee.rotation.x = 0.16 + r_pull * 0.88
		if l_ank:
			l_ank.rotation.x = deg_to_rad(-38.0)
		if r_ank:
			r_ank.rotation.x = deg_to_rad(-38.0)
		if armed:
			var elbow_crawl: float = crawl_c * 0.14 if moving else 0.0
			r_arm.rotation = Vector3(deg_to_rad(-36.0) + elbow_crawl * 0.5, deg_to_rad(8.0), 0.0)
			l_arm.rotation = Vector3(deg_to_rad(-44.0) - elbow_crawl, deg_to_rad(-22.0), deg_to_rad(-14.0))
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-74.0)
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-76.0)
		else:
			l_arm.rotation = Vector3(deg_to_rad(-68.0) + crawl * 0.45, 0.0, deg_to_rad(-16.0))
			r_arm.rotation = Vector3(deg_to_rad(-68.0) - crawl * 0.45, 0.0, deg_to_rad(16.0))
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-72.0 + crawl * 24.0)
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-72.0 - crawl * 24.0)
		if w_mount:
			var sum_x: float = (pelvis.rotation.x if pelvis else 0.0) + (torso.rotation.x if torso else 0.0) + r_arm.rotation.x + (r_elb.rotation.x if r_elb else 0.0)
			w_mount.rotation.x = -sum_x
		return

	if sitting:
		if model_root:
			model_root.position.y = lerpf(model_root.position.y, 0.0, 0.25)
			model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 0.25)
		var breath: float = sin(idle_time * 1.9) * 0.015
		if pelvis:
			pelvis.position = Vector3(lerpf(pelvis.position.x, -lean * 0.04, 0.22), lerpf(pelvis.position.y, 0.22, 0.24), 0.0)
			pelvis.rotation = Vector3(lerpf(pelvis.rotation.x, deg_to_rad(-14.0), 0.22), lerpf(pelvis.rotation.y, 0.0, 0.2), lerpf(pelvis.rotation.z, -lean * deg_to_rad(5.0), 0.22))
		if torso:
			torso.position.x = lerpf(torso.position.x, -lean * 0.12, 0.24)
			var sit_torso_yaw: float = clampf(aim_yaw_rel * 0.45 + (h_yaw_src - aim_yaw_rel) * 0.24, -0.68, 0.68)
			torso.rotation = Vector3(lerpf(torso.rotation.x, deg_to_rad(14.0) + breath, 0.22), sit_torso_yaw, lean * deg_to_rad(16.0))
		if head:
			var sit_hy: float = clampf(h_yaw_src * 0.78, -1.10, 1.10)
			var sit_hp: float = -clampf(h_pitch_src * 0.62, -0.55, 0.55) - deg_to_rad(6.0) + reload_dip + head_impulse_x
			head.rotation.x = lerpf(head.rotation.x, sit_hp, 0.28)
			head.rotation.y = lerpf(head.rotation.y, sit_hy, 0.28)
			head.rotation.z = lerpf(head.rotation.z, -lean * deg_to_rad(7.0), 0.26)
		# Raised thighs & splayed knees keep boots resting cleanly on ground (y >= 0)
		l_leg.rotation = Vector3(deg_to_rad(-96.0), deg_to_rad(16.0), deg_to_rad(-14.0))
		r_leg.rotation = Vector3(deg_to_rad(-88.0), deg_to_rad(-16.0), deg_to_rad(14.0))
		if l_knee:
			l_knee.rotation.x = deg_to_rad(94.0)
		if r_knee:
			r_knee.rotation.x = deg_to_rad(86.0)
		if l_ank:
			l_ank.rotation.x = deg_to_rad(-14.0)
		if r_ank:
			r_ank.rotation.x = deg_to_rad(-14.0)
		if armed:
			var aim_arm_x: float = deg_to_rad(-34.0 if scoped else -22.0) - clampf(aim_pitch * 0.45, -0.45, 0.45)
			r_arm.rotation = Vector3(aim_arm_x, deg_to_rad(4.0), 0.0)
			l_arm.rotation = Vector3(deg_to_rad(-30.0) - clampf(aim_pitch * 0.35, -0.35, 0.35), deg_to_rad(-24.0), deg_to_rad(-14.0))
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-84.0 if scoped else -68.0)
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-78.0)
		else:
			# Forearms rest naturally on knees with subtle breathing
			l_arm.rotation = Vector3(deg_to_rad(-42.0) + breath * 0.5, deg_to_rad(10.0), deg_to_rad(-8.0))
			r_arm.rotation = Vector3(deg_to_rad(-42.0) + breath * 0.5, deg_to_rad(-10.0), deg_to_rad(8.0))
			if l_elb:
				l_elb.rotation.x = deg_to_rad(-48.0)
			if r_elb:
				r_elb.rotation.x = deg_to_rad(-48.0)
		if w_mount:
			if armed:
				var sum_x: float = (pelvis.rotation.x if pelvis else 0.0) + (torso.rotation.x if torso else 0.0) + r_arm.rotation.x + (r_elb.rotation.x if r_elb else 0.0)
				w_mount.rotation.x = -sum_x + deg_to_rad(36.0 * clampf(equip_frac, 0.0, 1.0)) - clampf(aim_pitch * 0.35, -0.4, 0.4)
			else:
				w_mount.rotation.x = 0.0
		return

	# Standing / Walking / Running / Crouching / Jumping / Turning / Leaning
	if model_root:
		model_root.position.y = lerpf(model_root.position.y, 0.0, 0.25)
		model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 0.25)

	var sprint_blend: float = clampf((speed_ratio - 1.05) / 0.60, 0.0, 1.0)
	var walk_blend: float = clampf(speed_ratio, 0.0, 1.0) if moving else 0.0
	var lean_dip: float = absf(lean) * 0.045
	var base_hip_y: float = (0.50 if crouching else 0.78) - lean_dip
	var bob_y: float = 0.0
	if airborne:
		bob_y = 0.03
	elif moving:
		bob_y = absf(sin(phase)) * (0.055 if sprint_blend > 0.3 else 0.024)
	else:
		bob_y = sin(idle_time * 2.1) * 0.009
	var twist_pelvis: float = (sin(phase) * (0.11 if sprint_blend > 0.3 else 0.055) * walk_blend) if (moving and not airborne) else 0.0
	var turn_lead: float = clampf(turn_vel * 0.08, -0.35, 0.35)

	if pelvis:
		pelvis.position.x = lerpf(pelvis.position.x, -lean * 0.04, 0.24)
		pelvis.position.y = lerpf(pelvis.position.y, base_hip_y + bob_y, 0.28)
		pelvis.rotation.x = lerpf(pelvis.rotation.x, deg_to_rad(10.0 if airborne else (6.0 if crouching else 0.0)), 0.24)
		pelvis.rotation.y = lerpf(pelvis.rotation.y, twist_pelvis, 0.25)
		pelvis.rotation.z = lerpf(pelvis.rotation.z, -lean * deg_to_rad(5.0) - clampf(strafe_x, -1.0, 1.0) * deg_to_rad(4.0), 0.22)

	if torso:
		var fwd_lean_deg: float = 14.0 if airborne else (18.0 if crouching else (lerpf(6.0, 17.0, sprint_blend) if moving else 1.5))
		var breath_x: float = sin(idle_time * 2.1) * 0.015 if (not moving and not airborne) else 0.0
		var look_follow_yaw: float = (h_yaw_src - aim_yaw_rel) * 0.28
		var torso_yaw: float = clampf(aim_yaw_rel * 0.50 + look_follow_yaw + turn_lead * 0.65, -0.78, 0.78) - twist_pelvis * 0.75
		torso.position.x = lerpf(torso.position.x, -lean * 0.14, 0.26)
		torso.rotation.x = lerpf(torso.rotation.x, deg_to_rad(fwd_lean_deg) + breath_x + reload_dip * 0.25, 0.24)
		torso.rotation.y = lerpf(torso.rotation.y, torso_yaw, 0.25)
		torso.rotation.z = lerpf(torso.rotation.z, lean * deg_to_rad(20.0), 0.26)

	if head:
		var torso_y: float = torso.rotation.y if torso else 0.0
		var torso_x: float = torso.rotation.x if torso else 0.0
		var idle_scan_yaw: float = sin(idle_time * 0.75) * 0.042 if (not moving and not airborne and not scoped and absf(h_yaw_src) < 0.15) else 0.0
		var idle_nod: float = sin(idle_time * 1.9) * 0.012 if (not moving and not airborne) else 0.0
		var stride_head_bob: float = -absf(cos(phase)) * (0.045 if sprint_blend > 0.3 else 0.018) if (moving and not airborne) else 0.0
		var head_yaw: float = clampf((h_yaw_src - torso_y) * 0.90 + turn_lead * 0.35 + idle_scan_yaw, -1.18, 1.18)
		var air_pitch: float = clampf(-vel_y * 0.03, -0.18, 0.18) if airborne else 0.0
		var head_pitch: float = -clampf(h_pitch_src * 0.72, -0.62, 0.62) - torso_x * 0.48 + stride_head_bob + idle_nod + reload_dip + head_impulse_x + air_pitch
		var head_roll: float = -lean * deg_to_rad(8.0) - clampf(strafe_x, -1.0, 1.0) * deg_to_rad(2.5) + (reload_dip * 0.35)
		head.rotation.x = lerpf(head.rotation.x, head_pitch, 0.28)
		head.rotation.y = lerpf(head.rotation.y, head_yaw, 0.30)
		head.rotation.z = lerpf(head.rotation.z, head_roll, 0.26)

	var hip_crouch: float = deg_to_rad(-54.0) if crouching else 0.0
	var knee_crouch: float = deg_to_rad(88.0) if crouching else deg_to_rad(5.0)
	var stance_splay: float = deg_to_rad(8.0) if (absf(lean) > 0.1 or not moving) else deg_to_rad(2.5)
	var arm_yaw_aim: float = clampf(aim_yaw_rel * 0.25, -0.35, 0.35)

	if airborne:
		var rise_t: float = clampf((vel_y + 2.0) / 6.0, 0.0, 1.0)
		l_leg.rotation.x = lerpf(l_leg.rotation.x, lerpf(deg_to_rad(-36.0), deg_to_rad(-68.0), rise_t), 0.26)
		r_leg.rotation.x = lerpf(r_leg.rotation.x, lerpf(deg_to_rad(-32.0), deg_to_rad(-18.0), rise_t), 0.26)
		l_leg.rotation.z = lerpf(l_leg.rotation.z, deg_to_rad(-6.0), 0.22)
		r_leg.rotation.z = lerpf(r_leg.rotation.z, deg_to_rad(6.0), 0.22)
		if l_knee:
			l_knee.rotation.x = lerpf(l_knee.rotation.x, lerpf(deg_to_rad(66.0), deg_to_rad(98.0), rise_t), 0.26)
		if r_knee:
			r_knee.rotation.x = lerpf(r_knee.rotation.x, lerpf(deg_to_rad(60.0), deg_to_rad(38.0), rise_t), 0.26)
		if l_ank:
			l_ank.rotation.x = lerpf(l_ank.rotation.x, deg_to_rad(-16.0), 0.24)
		if r_ank:
			r_ank.rotation.x = lerpf(r_ank.rotation.x, deg_to_rad(-12.0), 0.24)
		if armed:
			var aim_shoulder_air: float = deg_to_rad(-30.0) - clampf(aim_pitch * 0.50, -0.45, 0.45)
			r_arm.rotation = Vector3(aim_shoulder_air, arm_yaw_aim, deg_to_rad(6.0))
			l_arm.rotation = Vector3(deg_to_rad(-36.0) - clampf(aim_pitch * 0.4, -0.4, 0.4), deg_to_rad(-24.0) + arm_yaw_aim, deg_to_rad(-16.0))
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-76.0), 0.25)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-82.0), 0.25)
		else:
			l_arm.rotation = Vector3(lerpf(deg_to_rad(-20.0), deg_to_rad(-72.0), rise_t), 0.0, deg_to_rad(-24.0))
			r_arm.rotation = Vector3(lerpf(deg_to_rad(-20.0), deg_to_rad(28.0), rise_t), 0.0, deg_to_rad(24.0))
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-55.0), 0.24)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-55.0), 0.24)
	elif moving:
		var stride_amp: float = lerpf(0.48, 0.82, sprint_blend) * walk_blend * (0.72 if crouching else 1.0)
		var swing: float = sin(phase) * stride_amp
		l_leg.rotation = Vector3(hip_crouch - swing, 0.0, -stance_splay * 0.5)
		r_leg.rotation = Vector3(hip_crouch + swing, 0.0, stance_splay * 0.5)
		var lk_flex: float = clampf(knee_crouch + (maxf(0.0, cos(phase) * 0.55 - sin(phase) * 0.35)) * lerpf(0.65, 1.15, sprint_blend) * walk_blend, 0.04, 1.75)
		var rk_flex: float = clampf(knee_crouch + (maxf(0.0, -cos(phase) * 0.55 + sin(phase) * 0.35)) * lerpf(0.65, 1.15, sprint_blend) * walk_blend, 0.04, 1.75)
		if l_knee:
			l_knee.rotation.x = lk_flex
		if r_knee:
			r_knee.rotation.x = rk_flex
		if l_ank:
			l_ank.rotation.x = clampf(-(l_leg.rotation.x + lk_flex) * 0.45, -0.55, 0.45)
		if r_ank:
			r_ank.rotation.x = clampf(-(r_leg.rotation.x + rk_flex) * 0.45, -0.55, 0.45)

		if armed:
			var aim_shoulder_x: float = deg_to_rad(-36.0 if scoped else -22.0) - clampf(aim_pitch * 0.55, -0.5, 0.5)
			r_arm.rotation = Vector3(aim_shoulder_x + swing * 0.07, arm_yaw_aim, 0.0)
			l_arm.rotation = Vector3(deg_to_rad(-34.0) - swing * 0.07 - clampf(aim_pitch * 0.4, -0.4, 0.4), deg_to_rad(-26.0) + arm_yaw_aim, deg_to_rad(-14.0))
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-95.0 if scoped else -72.0), 0.25)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-82.0), 0.25)
		else:
			l_arm.rotation = Vector3(swing * 0.78, 0.0, deg_to_rad(-5.0))
			r_arm.rotation = Vector3(-swing * 0.78, 0.0, deg_to_rad(5.0))
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-28.0) - sprint_blend * deg_to_rad(56.0) - maxf(0.0, -swing) * 0.35, 0.28)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-28.0) - sprint_blend * deg_to_rad(56.0) - maxf(0.0, swing) * 0.35, 0.28)
	else:
		# Turn-in-place foot shuffle + weight-shifted lean stance
		var t_shuffle: float = clampf(absf(turn_rate) / 4.0, 0.0, 1.0)
		var step_osc: float = sin(phase) * 0.26 * t_shuffle
		var l_lean_hip: float = deg_to_rad(-16.0) * maxf(0.0, lean)
		var r_lean_hip: float = deg_to_rad(-16.0) * maxf(0.0, -lean)
		var l_lean_knee: float = deg_to_rad(26.0) * maxf(0.0, lean)
		var r_lean_knee: float = deg_to_rad(26.0) * maxf(0.0, -lean)
		l_leg.rotation.x = lerpf(l_leg.rotation.x, hip_crouch + l_lean_hip - step_osc, 0.24)
		r_leg.rotation.x = lerpf(r_leg.rotation.x, hip_crouch + r_lean_hip + step_osc, 0.24)
		l_leg.rotation.z = lerpf(l_leg.rotation.z, -stance_splay - absf(lean) * 0.08, 0.22)
		r_leg.rotation.z = lerpf(r_leg.rotation.z, stance_splay + absf(lean) * 0.08, 0.22)
		var lk_idle: float = knee_crouch + l_lean_knee + maxf(0.0, step_osc) * 1.15
		var rk_idle: float = knee_crouch + r_lean_knee + maxf(0.0, -step_osc) * 1.15
		if l_knee:
			l_knee.rotation.x = lerpf(l_knee.rotation.x, lk_idle, 0.24)
		if r_knee:
			r_knee.rotation.x = lerpf(r_knee.rotation.x, rk_idle, 0.24)
		if l_ank:
			l_ank.rotation.x = clampf(-(l_leg.rotation.x + lk_idle) * 0.65, -0.6, 0.4)
		if r_ank:
			r_ank.rotation.x = clampf(-(r_leg.rotation.x + rk_idle) * 0.65, -0.6, 0.4)

		if armed:
			var aim_shoulder_x: float = deg_to_rad(-38.0 if scoped else -22.0) - clampf(aim_pitch * 0.55, -0.5, 0.5)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, aim_shoulder_x, 0.26)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, arm_yaw_aim, 0.26)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, 0.0, 0.26)
			l_arm.rotation.x = lerpf(l_arm.rotation.x, deg_to_rad(-32.0) - clampf(aim_pitch * 0.4, -0.4, 0.4), 0.26)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, deg_to_rad(-26.0) + arm_yaw_aim, 0.26)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-14.0), 0.26)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-98.0 if scoped else -72.0), 0.26)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-82.0), 0.26)
		else:
			var sw: float = sin(idle_time * 1.6) * 0.035
			l_arm.rotation.x = lerpf(l_arm.rotation.x, sw, 0.2)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, 0.0, 0.2)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-5.0), 0.2)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, -sw, 0.2)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, 0.0, 0.2)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, deg_to_rad(5.0), 0.2)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-16.0), 0.2)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-16.0), 0.2)

	if w_mount and is_instance_valid(w_mount):
		if armed:
			var sum_x: float = (pelvis.rotation.x if pelvis else 0.0) + (torso.rotation.x if torso else 0.0) + r_arm.rotation.x + (r_elb.rotation.x if r_elb else 0.0)
			w_mount.rotation.x = -sum_x + deg_to_rad(36.0 * clampf(equip_frac, 0.0, 1.0)) - clampf(aim_pitch * 0.35, -0.45, 0.45)
		else:
			w_mount.rotation.x = 0.0

class CharacterSelectUI:
	extends CanvasLayer

	signal character_chosen(id: String)

	func _ready() -> void:
		layer = 25
		process_mode = Node.PROCESS_MODE_ALWAYS

		var bg := ColorRect.new()
		bg.color = Color(0.04, 0.06, 0.10, 0.85)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(580, 360)
		center.add_child(panel)

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 24)
		margin.add_theme_constant_override("margin_top", 20)
		margin.add_theme_constant_override("margin_right", 24)
		margin.add_theme_constant_override("margin_bottom", 20)
		panel.add_child(margin)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 12)
		margin.add_child(vbox)

		var title := Label.new()
		title.text = "BHOPAL ROYALE — SELECT YOUR FIGHTER"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 24)
		title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
		vbox.add_child(title)

		var sub := Label.new()
		sub.text = "Drop over Bhopal, loot weapons & vehicles, survive the shrinking zone!"
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", Color(0.8, 0.85, 0.92))
		vbox.add_child(sub)

		for id in Characters.get_ids():
			var data := Characters.get_data(id)
			var btn := Button.new()
			btn.text = "%s  —  %s  [%s]" % [data["display_name"], data["description"], data["perk_label"]]
			btn.custom_minimum_size = Vector2(520, 48)
			btn.pressed.connect(func(): _on_select(id))
			vbox.add_child(btn)

	func _on_select(id: String) -> void:
		character_chosen.emit(id)
		queue_free()

static var _blood_mgr: BloodFXManager = null

static func spawn_blood(scene_root: Node, hit_pos: Vector3, hit_normal: Vector3 = Vector3.UP, is_headshot: bool = false) -> void:
	if not scene_root or not is_instance_valid(scene_root):
		return
	if not _blood_mgr or not is_instance_valid(_blood_mgr):
		_blood_mgr = BloodFXManager.new()
		_blood_mgr.name = "SharedBloodFXPool"
		scene_root.add_child(_blood_mgr)
	_blood_mgr.trigger(hit_pos, hit_normal, is_headshot)

class BloodFXManager:
	extends Node3D

	const POOL_SIZE := 10
	const DROPS_PER_BURST := 7
	const BURST_DURATION := 0.36

	var _bursts: Array = []
	var _idx: int = 0

	func _ready() -> void:
		var drop_mesh := SphereMesh.new()
		drop_mesh.radius = 0.045
		drop_mesh.height = 0.09
		drop_mesh.radial_segments = 6
		drop_mesh.rings = 4
		var mist_mesh := SphereMesh.new()
		mist_mesh.radius = 0.14
		mist_mesh.height = 0.28
		mist_mesh.radial_segments = 8
		mist_mesh.rings = 5
		var drop_mat := StandardMaterial3D.new()
		drop_mat.albedo_color = Color(0.68, 0.03, 0.04, 0.95)
		drop_mat.roughness = 0.35
		drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mist_mat := StandardMaterial3D.new()
		mist_mat.albedo_color = Color(0.48, 0.02, 0.03, 0.55)
		mist_mat.roughness = 0.85
		mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		for _b in range(POOL_SIZE):
			var root := Node3D.new()
			root.visible = false
			add_child(root)
			var drops: Array = []
			var vels: Array = []
			for _d in range(DROPS_PER_BURST):
				var mi := MeshInstance3D.new()
				mi.mesh = drop_mesh
				mi.material_override = drop_mat
				root.add_child(mi)
				drops.append(mi)
				vels.append(Vector3.ZERO)
			var mist := MeshInstance3D.new()
			mist.mesh = mist_mesh
			mist.material_override = mist_mat
			root.add_child(mist)
			_bursts.append({
				"root": root,
				"drops": drops,
				"vels": vels,
				"mist": mist,
				"timer": 0.0,
				"hs": false
			})

	func trigger(hit_pos: Vector3, hit_normal: Vector3, is_headshot: bool) -> void:
		if _bursts.is_empty():
			return
		var b: Dictionary = _bursts[_idx]
		_idx = (_idx + 1) % _bursts.size()
		var root: Node3D = b["root"]
		root.global_position = hit_pos
		root.visible = true
		b["timer"] = BURST_DURATION
		b["hs"] = is_headshot

		var nrm := hit_normal.normalized() if hit_normal.length_squared() > 0.01 else Vector3.UP
		var speed_mult := 1.45 if is_headshot else 1.0
		var drops: Array = b["drops"]
		var vels: Array = b["vels"]
		for i in range(drops.size()):
			var mi: MeshInstance3D = drops[i]
			mi.position = Vector3.ZERO
			mi.scale = Vector3.ONE * (1.35 if is_headshot else 1.0)
			var jitter := Vector3(randf_range(-0.85, 0.85), randf_range(-0.25, 0.95), randf_range(-0.85, 0.85))
			vels[i] = (nrm * 0.9 + jitter).normalized() * randf_range(2.2, 4.6) * speed_mult
		var mist: MeshInstance3D = b["mist"]
		mist.position = nrm * 0.05
		mist.scale = Vector3.ONE * (0.9 if is_headshot else 0.65)

	func _process(delta: float) -> void:
		for b in _bursts:
			var t: float = float(b["timer"])
			if t <= 0.0:
				continue
			t -= delta
			b["timer"] = t
			var root: Node3D = b["root"]
			if t <= 0.0:
				root.visible = false
				continue
			var frac: float = clampf(t / BURST_DURATION, 0.0, 1.0)
			var drops: Array = b["drops"]
			var vels: Array = b["vels"]
			var base_s := (1.35 if bool(b["hs"]) else 1.0) * (0.35 + 0.65 * frac)
			for i in range(drops.size()):
				var v: Vector3 = vels[i]
				v.y -= 9.8 * delta
				vels[i] = v
				var mi: MeshInstance3D = drops[i]
				mi.position += v * delta
				mi.scale = Vector3.ONE * base_s
			var mist: MeshInstance3D = b["mist"]
			var grow := 1.0 + (1.0 - frac) * (1.8 if bool(b["hs"]) else 1.2)
			mist.scale = Vector3.ONE * grow * frac
