extends Node
class_name Characters

const ROSTER := {
	"nawab_e_bhopal": {
		"display_name": "Nawab-e-Bhopal",
		"description": "Royal navy sherwani + gold buttons + aviators",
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
				# Nawab rich woven brocade
				if (x + y) % 12 < 2:
					col = base_col.lightened(0.06)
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

static func _build_arm_limb(pivot_pos: Vector3, sleeve_col: Color, trim_col: Color, skin_col: Color, is_athlete: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos

	# Shoulder pad / cap
	pivot.add_child(_mesh_part(_sphere(0.11, 10), Vector3(0, -0.02, 0), _mat(sleeve_col, 0.05, 0.7), Vector3.ZERO, Vector3(1.0, 0.85, 1.0)))
	# Upper sleeve
	pivot.add_child(_mesh_part(_cyl(0.09, 0.08, 0.30, 10), Vector3(0, -0.17, 0), _mat(sleeve_col, 0.05, 0.7)))
	# Stripe/cuff accent
	pivot.add_child(_mesh_part(_cyl(0.084, 0.082, 0.04, 10), Vector3(0, -0.31, 0), _mat(trim_col, 0.2, 0.45)))
	# Forearm
	var forearm_col := sleeve_col.darkened(0.12) if not is_athlete else sleeve_col
	pivot.add_child(_mesh_part(_cyl(0.078, 0.064, 0.24, 10), Vector3(0, -0.43, 0), _mat(forearm_col, 0.05, 0.7)))
	# Hand / tactical glove
	var hand_col := Color(0.14, 0.14, 0.16) if is_athlete else skin_col
	pivot.add_child(_mesh_part(_sphere(0.068, 10), Vector3(0, -0.57, 0), _mat(hand_col, 0.05, 0.65), Vector3.ZERO, Vector3(0.95, 1.1, 0.9)))
	return pivot

static func _build_leg_limb(pivot_pos: Vector3, pant_col: Color, trim_col: Color, shoe_col: Color, is_athlete: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos

	# Thigh
	pivot.add_child(_mesh_part(_cyl(0.115, 0.098, 0.34, 10), Vector3(0, -0.16, 0), _mat(pant_col, 0.05, 0.75)))
	# Knee pad / athletic stripe
	if is_athlete:
		pivot.add_child(_mesh_part(_box(Vector3(0.03, 0.56, 0.05)), Vector3(0.10 if pivot_pos.x > 0 else -0.10, -0.28, 0), _mat(trim_col)))
	else:
		pivot.add_child(_mesh_part(_box(Vector3(0.14, 0.09, 0.05)), Vector3(0, -0.34, 0.07), _mat(pant_col.darkened(0.25), 0.1, 0.7)))
	# Shin
	pivot.add_child(_mesh_part(_cyl(0.095, 0.075, 0.30, 10), Vector3(0, -0.46, 0), _mat(pant_col.darkened(0.08), 0.05, 0.75)))
	# Boot / Sneaker upper
	pivot.add_child(_mesh_part(_box(Vector3(0.16, 0.11, 0.25)), Vector3(0, -0.63, 0.04), _mat(shoe_col, 0.1, 0.55)))
	# Sole
	var sole_col := Color(0.92, 0.92, 0.92) if is_athlete else Color(0.06, 0.06, 0.07)
	pivot.add_child(_mesh_part(_box(Vector3(0.17, 0.04, 0.27)), Vector3(0, -0.68, 0.04), _mat(sole_col, 0.05, 0.8)))
	return pivot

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

	# Torso pivot at chest center
	var torso := Node3D.new()
	torso.position = Vector3(0, 1.15, 0)
	parent.add_child(torso)
	parts["torso"] = torso

	# Chest & tapered waist
	torso.add_child(_mesh_part(_box(Vector3(0.68, 0.50, 0.38)), Vector3(0, 0.14, 0), torso_mat))
	torso.add_child(_mesh_part(_box(Vector3(0.58, 0.34, 0.34)), Vector3(0, -0.22, 0), torso_mat))
	# Collar
	torso.add_child(_mesh_part(_cyl(0.18, 0.20, 0.10, 12), Vector3(0, 0.42, 0), _mat(secondary if id == "nawab_e_bhopal" else primary.lightened(0.12))))
	# Tactical belt + buckle
	torso.add_child(_mesh_part(_box(Vector3(0.61, 0.08, 0.37)), Vector3(0, -0.35, 0), _mat(Color(0.12, 0.10, 0.09), 0.2, 0.5)))
	torso.add_child(_mesh_part(_box(Vector3(0.12, 0.09, 0.04)), Vector3(0, -0.35, 0.18), _mat(Color(0.85, 0.72, 0.22), 0.85, 0.25)))
	# Parachute tactical backpack on back (-Z)
	torso.add_child(_mesh_part(_box(Vector3(0.42, 0.52, 0.18)), Vector3(0, 0.06, -0.26), _mat(Color(0.16, 0.18, 0.16), 0.1, 0.8)))
	torso.add_child(_mesh_part(_box(Vector3(0.32, 0.14, 0.06)), Vector3(0, -0.10, -0.36), _mat(secondary, 0.15, 0.55)))

	# Head + Neck
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, 1.66, 0)
	parent.add_child(head_pivot)
	parts["head"] = head_pivot

	head_pivot.add_child(_mesh_part(_cyl(0.11, 0.13, 0.14, 10), Vector3(0, 0.02, 0), _mat(skin.darkened(0.06), 0.0, 0.7)))
	head_pivot.add_child(_mesh_part(_sphere(0.24, 14), Vector3(0, 0.22, 0), _mat(skin, 0.0, 0.65), Vector3.ZERO, Vector3(0.95, 1.08, 0.98)))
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

	# Arms
	var sleeve_col := secondary if id == "comedy_king" else primary
	var trim_col := secondary
	var left_arm := _build_arm_limb(Vector3(-0.43, 1.50, 0), sleeve_col, trim_col, skin, is_athlete)
	parent.add_child(left_arm)
	parts["left_arm"] = left_arm

	var right_arm := _build_arm_limb(Vector3(0.43, 1.50, 0), sleeve_col, trim_col, skin, is_athlete)
	parent.add_child(right_arm)
	parts["right_arm"] = right_arm

	# Legs
	var pant_col := Color(0.14, 0.14, 0.18) if id == "comedy_king" else (Color(0.90, 0.87, 0.78) if id == "poetic_lyricist" else primary.darkened(0.15))
	var shoe_col := Color(0.10, 0.18, 0.12) if is_athlete else (Color(0.45, 0.22, 0.10) if id == "poetic_lyricist" else Color(0.10, 0.08, 0.08))
	var left_leg := _build_leg_limb(Vector3(-0.17, 0.76, 0), pant_col, secondary, shoe_col, is_athlete)
	parent.add_child(left_leg)
	parts["left_leg"] = left_leg

	var right_leg := _build_leg_limb(Vector3(0.17, 0.76, 0), pant_col, secondary, shoe_col, is_athlete)
	parent.add_child(right_leg)
	parts["right_leg"] = right_leg

	_build_headwear(id, data, head_pivot)
	_build_torso_extras(id, data, torso)

	var weapon_mount := Node3D.new()
	weapon_mount.position = Vector3(0.0, -0.56, 0.14)
	right_arm.add_child(weapon_mount)
	parts["weapon_mount"] = weapon_mount

	return parts

static func _build_headwear(id: String, data: Dictionary, head_pivot: Node3D) -> void:
	var dark_hair := _mat(Color(0.07, 0.06, 0.05), 0.1, 0.7)
	match data["accessory"]:
		"shades":
			# Swept royal hair + gold kalgi crest
			head_pivot.add_child(_mesh_part(_sphere(0.245, 12), Vector3(0, 0.28, -0.02), dark_hair, Vector3.ZERO, Vector3(0.98, 0.65, 1.02)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.05, 0.10, 0.04)), Vector3(0, 0.44, 0.14), _mat(data["color_secondary"], 0.85, 0.25)))
			# Gold-rimmed aviator sunglasses
			for side in [-1, 1]:
				head_pivot.add_child(_mesh_part(_cyl(0.062, 0.055, 0.02, 12), Vector3(side * 0.085, 0.245, 0.245), _mat(Color(0.06, 0.07, 0.10), 0.6, 0.15), Vector3(90, 0, 0)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.02, 0.015, 0.22)), Vector3(side * 0.19, 0.25, 0.12), _mat(data["color_secondary"], 0.85, 0.2)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.08, 0.018, 0.02)), Vector3(0, 0.26, 0.248), _mat(data["color_secondary"], 0.85, 0.2)))
			# Royal mustache & goatee
			head_pivot.add_child(_mesh_part(_box(Vector3(0.14, 0.03, 0.03)), Vector3(0, 0.14, 0.235), dark_hair))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.08, 0.06, 0.04)), Vector3(0, 0.04, 0.215), dark_hair))
		"shawl":
			head_pivot.add_child(_mesh_part(_sphere(0.242, 12), Vector3(0, 0.27, -0.03), _mat(Color(0.16, 0.14, 0.14)), Vector3.ZERO, Vector3(0.97, 0.62, 1.0)))
			# Round intellectual spectacles
			for side in [-1, 1]:
				var rim := TorusMesh.new()
				rim.inner_radius = 0.042
				rim.outer_radius = 0.055
				head_pivot.add_child(_mesh_part(rim, Vector3(side * 0.085, 0.245, 0.24), _mat(Color(0.18, 0.12, 0.08), 0.6, 0.3), Vector3(90, 0, 0)))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.06, 0.015, 0.018)), Vector3(0, 0.25, 0.242), _mat(Color(0.18, 0.12, 0.08), 0.6, 0.3)))
		"mustache":
			# Nehru/Bhopal Topi cap
			head_pivot.add_child(_mesh_part(_cyl(0.22, 0.235, 0.14, 14), Vector3(0, 0.41, 0.0), _mat(Color(0.92, 0.90, 0.82), 0.05, 0.7), Vector3(-6, 0, 5)))
			head_pivot.add_child(_mesh_part(_cyl(0.238, 0.238, 0.03, 14), Vector3(0, 0.355, 0.0), _mat(data["color_secondary"], 0.2, 0.4), Vector3(-6, 0, 5)))
			# Iconic curled handlebar mustache
			head_pivot.add_child(_mesh_part(_box(Vector3(0.14, 0.038, 0.04)), Vector3(0, 0.14, 0.24), dark_hair))
			for side in [-1, 1]:
				head_pivot.add_child(_mesh_part(_cyl(0.016, 0.022, 0.10, 8), Vector3(side * 0.10, 0.155, 0.235), dark_hair, Vector3(0, 0, side * -55)))
		"hockey_stick":
			head_pivot.add_child(_mesh_part(_sphere(0.242, 12), Vector3(0, 0.28, -0.02), dark_hair, Vector3.ZERO, Vector3(0.98, 0.65, 1.02)))
			# Athletic sweatband with gold stripe
			head_pivot.add_child(_mesh_part(_cyl(0.245, 0.245, 0.07, 14), Vector3(0, 0.33, 0.0), _mat(data["color_primary"], 0.1, 0.65)))
			head_pivot.add_child(_mesh_part(_cyl(0.248, 0.248, 0.022, 14), Vector3(0, 0.33, 0.0), _mat(data["color_secondary"], 0.2, 0.45)))

	if id == "poetic_lyricist":
		head_pivot.add_child(_mesh_part(_box(Vector3(0.11, 0.025, 0.03)), Vector3(0, 0.14, 0.232), _mat(Color(0.16, 0.14, 0.14))))

static func _build_torso_extras(id: String, data: Dictionary, torso: Node3D) -> void:
	match data["accessory"]:
		"shawl":
			# Draped Kashmiri maroon shawl with gold border
			torso.add_child(_mesh_part(_box(Vector3(0.72, 0.16, 0.42)), Vector3(0, 0.34, 0.0), _mat(data["color_secondary"], 0.05, 0.8), Vector3(0, 0, -14)))
			torso.add_child(_mesh_part(_box(Vector3(0.22, 0.72, 0.42)), Vector3(-0.22, 0.02, 0.02), _mat(data["color_secondary"], 0.05, 0.8), Vector3(0, 0, -16)))
			torso.add_child(_mesh_part(_box(Vector3(0.03, 0.72, 0.43)), Vector3(-0.12, 0.02, 0.02), _mat(Color(0.88, 0.72, 0.22), 0.5, 0.4), Vector3(0, 0, -16)))
			# Gold fountain pen in chest pocket
			torso.add_child(_mesh_part(_cyl(0.015, 0.015, 0.16, 8), Vector3(0.18, 0.18, 0.21), _mat(Color(0.92, 0.80, 0.20), 0.85, 0.2), Vector3(0, 0, 12)))
		"hockey_stick":
			# Gold athletic chest band + curved hockey stick strapped across back
			torso.add_child(_mesh_part(_box(Vector3(0.69, 0.08, 0.39)), Vector3(0, 0.20, 0), _mat(data["color_secondary"])))
			var stick := Node3D.new()
			stick.position = Vector3(0.05, 0.10, -0.37)
			stick.rotation_degrees = Vector3(0, 0, -28)
			stick.add_child(_mesh_part(_cyl(0.032, 0.032, 1.15, 8), Vector3(0, 0.05, 0), _mat(Color(0.55, 0.36, 0.16), 0.1, 0.5)))
			stick.add_child(_mesh_part(_cyl(0.035, 0.035, 0.32, 8), Vector3(0, 0.46, 0), _mat(data["color_secondary"], 0.1, 0.7)))
			# Curved blade hook
			stick.add_child(_mesh_part(_box(Vector3(0.20, 0.07, 0.045)), Vector3(0.09, -0.52, 0), _mat(Color(0.12, 0.12, 0.14), 0.2, 0.45), Vector3(0, 0, -18)))
			torso.add_child(stick)

	if id == "nawab_e_bhopal":
		# Flared sherwani lower coat + gold buttons + royal sash
		torso.add_child(_mesh_part(_box(Vector3(0.64, 0.32, 0.40)), Vector3(0, -0.52, -0.01), _mat(data["color_primary"], 0.08, 0.6)))
		torso.add_child(_mesh_part(_box(Vector3(0.10, 0.68, 0.03)), Vector3(0, 0.05, 0.20), _mat(data["color_secondary"], 0.5, 0.35)))
		for by in [0.28, 0.14, 0.0, -0.14, -0.28]:
			torso.add_child(_mesh_part(_sphere(0.026, 8), Vector3(0, by, 0.215), _mat(data["color_secondary"], 0.9, 0.2)))
		torso.add_child(_mesh_part(_box(Vector3(0.11, 0.06, 0.03)), Vector3(0.18, 0.24, 0.20), _mat(Color(0.75, 0.12, 0.15))))

	if id == "comedy_king":
		# Crisp white undershirt V + cyan open lapel stripes
		torso.add_child(_mesh_part(_box(Vector3(0.16, 0.32, 0.03)), Vector3(0, 0.22, 0.19), _mat(Color(0.95, 0.95, 0.96))))
		for side in [-1, 1]:
			torso.add_child(_mesh_part(_box(Vector3(0.08, 0.34, 0.035)), Vector3(side * 0.11, 0.21, 0.195), _mat(data["color_secondary"])))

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
	for key in ["assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg"]:
		nodes[key] = build_weapon_mesh(key)
		mount.add_child(nodes[key])
		nodes[key].visible = false
	return nodes

static func build_parachute_rig(id: String) -> Node3D:
	var data := get_data(id)
	var root := Node3D.new()
	root.position = Vector3(0, 2.55, 0)

	# Curved multi-panel canopy
	var canopy := _mesh_part(_sphere(1.45, 16), Vector3(0, 0.25, 0), _mat(data["color_secondary"], 0.05, 0.55), Vector3.ZERO, Vector3(1.15, 0.42, 0.85))
	root.add_child(canopy)
	var stripe := _mesh_part(_sphere(1.47, 16), Vector3(0, 0.26, 0), _mat(data["color_primary"], 0.05, 0.55), Vector3.ZERO, Vector3(0.45, 0.43, 0.87))
	root.add_child(stripe)

	# 4 shroud suspension cords connecting canopy to player shoulders
	var cord_mat := _mat(Color(0.88, 0.88, 0.88), 0.1, 0.7)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var top_pt := Vector3(sx * 1.15, 0.10, sz * 0.72)
			var bot_pt := Vector3(sx * 0.25, -1.20, sz * 0.16)
			var mid := (top_pt + bot_pt) * 0.5
			var cord_len := top_pt.distance_to(bot_pt)
			var cord := MeshInstance3D.new()
			cord.mesh = _cyl(0.012, 0.012, cord_len, 6)
			cord.material_override = cord_mat
			cord.position = mid
			var dir := (top_pt - bot_pt).normalized()
			cord.basis = Basis(Quaternion(Vector3.UP, dir))
			root.add_child(cord)
	return root

static func animate(parts: Dictionary, phase: float, speed_ratio: float, moving: bool, skydiving: bool, armed: bool = false, crouching: bool = false, proning: bool = false, scoped: bool = false, equip_frac: float = 0.0) -> void:
	if not parts.has("left_arm") or not is_instance_valid(parts["left_arm"]):
		return
	var model_root: Node3D = parts["torso"].get_parent() as Node3D if parts.has("torso") else null

	if skydiving:
		if model_root:
			model_root.position.y = 0.0
			model_root.rotation.x = 0.0
		parts["left_arm"].rotation = Vector3(deg_to_rad(-125), 0.0, deg_to_rad(-18))
		parts["right_arm"].rotation = Vector3(deg_to_rad(-125), 0.0, deg_to_rad(18))
		parts["left_leg"].rotation.x = deg_to_rad(-18)
		parts["right_leg"].rotation.x = deg_to_rad(18)
		if parts.has("torso"):
			parts["torso"].rotation.x = deg_to_rad(10)
		if parts.has("weapon_mount"):
			parts["weapon_mount"].rotation.x = 0.0
		return

	if proning:
		if model_root:
			model_root.position.y = 0.25
			model_root.rotation.x = deg_to_rad(-82.0)
		parts["left_leg"].rotation.x = sin(phase) * 0.15 if moving else 0.0
		parts["right_leg"].rotation.x = -sin(phase) * 0.15 if moving else 0.0
		if armed:
			parts["right_arm"].rotation = Vector3(deg_to_rad(-22.0), 0.0, 0.0)
			parts["left_arm"].rotation = Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(-14.0))
		else:
			parts["left_arm"].rotation = Vector3(deg_to_rad(-40.0) + (sin(phase) * 0.25 if moving else 0.0), 0.0, 0.0)
			parts["right_arm"].rotation = Vector3(deg_to_rad(-40.0) - (sin(phase) * 0.25 if moving else 0.0), 0.0, 0.0)
		if parts.has("weapon_mount"):
			parts["weapon_mount"].rotation.x = -parts["right_arm"].rotation.x + deg_to_rad(82.0)
		return

	if model_root:
		model_root.position.y = lerp(model_root.position.y, -0.32 if crouching else 0.0, 0.25)
		model_root.rotation.x = lerp(model_root.rotation.x, 0.0, 0.25)

	if parts.has("torso"):
		var lean_deg := 14.0 if crouching else (6.0 if moving else 0.0)
		parts["torso"].rotation.x = lerp(parts["torso"].rotation.x, deg_to_rad(lean_deg), 0.2)

	var leg_base := deg_to_rad(-22.0) if crouching else 0.0
	if moving:
		var swing: float = sin(phase) * 0.65 * clamp(speed_ratio, 0.3, 1.8)
		parts["left_leg"].rotation.x = leg_base + swing
		parts["right_leg"].rotation.x = leg_base - swing
		if armed:
			var aim_pitch := deg_to_rad(-54.0 if scoped else -38.0)
			parts["right_arm"].rotation = Vector3(aim_pitch + swing * 0.10, 0.0, 0.0)
			parts["left_arm"].rotation = Vector3(deg_to_rad(-40.0) + swing * 0.10, 0.0, deg_to_rad(-16.0))
		else:
			parts["left_arm"].rotation = Vector3(-swing * 0.75, 0.0, 0.0)
			parts["right_arm"].rotation = Vector3(swing * 0.75, 0.0, 0.0)
	else:
		parts["left_leg"].rotation.x = lerp(parts["left_leg"].rotation.x, leg_base, 0.2)
		parts["right_leg"].rotation.x = lerp(parts["right_leg"].rotation.x, leg_base, 0.2)
		if armed:
			var aim_pitch := deg_to_rad(-56.0 if scoped else -36.0)
			parts["right_arm"].rotation.x = lerp(parts["right_arm"].rotation.x, aim_pitch, 0.25)
			parts["right_arm"].rotation.z = 0.0
			parts["left_arm"].rotation.x = lerp(parts["left_arm"].rotation.x, deg_to_rad(-40.0), 0.25)
			parts["left_arm"].rotation.z = lerp(parts["left_arm"].rotation.z, deg_to_rad(-16.0), 0.25)
		else:
			parts["left_arm"].rotation.x = lerp(parts["left_arm"].rotation.x, 0.0, 0.2)
			parts["left_arm"].rotation.z = lerp(parts["left_arm"].rotation.z, 0.0, 0.2)
			parts["right_arm"].rotation.x = lerp(parts["right_arm"].rotation.x, 0.0, 0.2)
			parts["right_arm"].rotation.z = lerp(parts["right_arm"].rotation.z, 0.0, 0.2)

	if parts.has("weapon_mount") and is_instance_valid(parts["weapon_mount"]):
		if armed:
			parts["weapon_mount"].rotation.x = -parts["right_arm"].rotation.x + deg_to_rad(38.0 * clamp(equip_frac, 0.0, 1.0))
		else:
			parts["weapon_mount"].rotation.x = 0.0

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
