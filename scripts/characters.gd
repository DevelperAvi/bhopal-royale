extends Node
class_name Characters

const PELVIS_STAND_Y := 0.91
const TORSO_OFFSET_Y := 0.29

const ROSTER := {
	"nawab_e_bhopal": {
		"display_name": "Nawab-e-Bhopal",
		"description": "Tailored midnight bandhgala, antique brass, royal cap & aviators",
		"color_primary": Color(0.07, 0.10, 0.20),
		"color_secondary": Color(0.76, 0.61, 0.24),
		"skin_tone": Color(0.67, 0.49, 0.36),
		"hair_tone": Color(0.09, 0.08, 0.07),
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
		"description": "Handloom ivory chikankari kurta, burgundy pashmina shawl & spectacles",
		"color_primary": Color(0.83, 0.79, 0.70),
		"color_secondary": Color(0.46, 0.11, 0.14),
		"skin_tone": Color(0.60, 0.43, 0.31),
		"hair_tone": Color(0.24, 0.22, 0.22),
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
		"description": "Layered retro terracotta linen shirt, handlebar mustache & Bhopal topi",
		"color_primary": Color(0.54, 0.20, 0.24),
		"color_secondary": Color(0.16, 0.48, 0.54),
		"skin_tone": Color(0.69, 0.51, 0.38),
		"hair_tone": Color(0.08, 0.07, 0.06),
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
		"description": "Forest-brass athletic track kit, sweatband & field hockey stick",
		"color_primary": Color(0.07, 0.25, 0.16),
		"color_secondary": Color(0.78, 0.64, 0.22),
		"skin_tone": Color(0.56, 0.39, 0.28),
		"hair_tone": Color(0.06, 0.05, 0.05),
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

static var _normal_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}

static func get_ids() -> Array:
	return ROSTER.keys()

static func get_data(id: String) -> Dictionary:
	if Avatar.is_look(id):
		return Avatar.data_for(id)
	return ROSTER.get(id, ROSTER["nawab_e_bhopal"])

static func _get_normal_tex(kind: String) -> ImageTexture:
	if _normal_cache.has(kind):
		return _normal_cache[kind]
	var size := 128
	var h := PackedFloat32Array()
	h.resize(size * size)
	var noise := FastNoiseLite.new()
	noise.seed = kind.hash()
	if kind == "skin":
		noise.frequency = 0.28
		noise.fractal_octaves = 3
	elif kind == "leather":
		noise.frequency = 0.22
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	elif kind == "hair":
		noise.frequency = 0.18
	else:
		noise.frequency = 0.32
	for y in range(size):
		for x in range(size):
			var v := 0.0
			if kind == "weave":
				var warp := sin(float(x) * PI * 0.5) * 0.45
				var weft := sin(float(y) * PI * 0.5) * 0.45
				var checker := 1.0 if ((x / 2 + y / 2) % 2 == 0) else -1.0
				v = (warp + weft) * 0.35 + checker * 0.12 + noise.get_noise_2d(float(x), float(y)) * 0.15
			elif kind == "hair":
				v = sin(float(x) * 1.4 + noise.get_noise_2d(float(x) * 0.5, float(y) * 0.08) * 3.0) * 0.5
			elif kind == "ballistic":
				var grid := (sin(float(x) * 1.05) * sin(float(y) * 1.05)) * 0.35
				v = grid + noise.get_noise_2d(float(x), float(y)) * 0.22
			else:
				v = noise.get_noise_2d(float(x), float(y)) * 0.5
			h[y * size + x] = v

	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var strength := 1.1 if kind == "skin" else (2.2 if kind == "leather" else 1.8)
	for y in range(size):
		var ym := (y - 1 + size) % size
		var yp := (y + 1) % size
		for x in range(size):
			var xm := (x - 1 + size) % size
			var xp := (x + 1) % size
			var dx := (h[y * size + xp] - h[y * size + xm]) * strength
			var dy := (h[yp * size + x] - h[ym * size + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_normal_cache[kind] = tex
	return tex

static func _mat(color: Color, metallic: float = 0.04, roughness: float = 0.72, emission_energy: float = 0.0, normal_kind: String = "", normal_scale: float = 0.35) -> StandardMaterial3D:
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
	if normal_kind != "":
		m.normal_enabled = true
		m.normal_texture = _get_normal_tex(normal_kind)
		m.normal_scale = normal_scale
		m.uv1_scale = Vector3(4.0, 4.0, 4.0)
	return m

static func _skin_mat(skin_col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = skin_col
	m.metallic = 0.0
	m.roughness = 0.56
	m.normal_enabled = true
	m.normal_texture = _get_normal_tex("skin")
	m.normal_scale = 0.20
	m.uv1_scale = Vector3(3.0, 3.0, 3.0)
	m.rim_enabled = true
	m.disable_receive_shadows = true # avoid jagged self-shadow acne on small parts
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.rim = 0.22
	m.rim_tint = 0.72
	return m

static func _cloth_mat(color: Color, roughness: float = 0.88, scale_uv: float = 6.0) -> StandardMaterial3D:
	var m := _mat(color, 0.0, roughness, 0.0, "weave", 0.34)
	m.uv1_scale = Vector3(scale_uv, scale_uv, scale_uv)
	return m

static func _leather_mat(color: Color, roughness: float = 0.44) -> StandardMaterial3D:
	var m := _mat(color, 0.06, roughness, 0.0, "leather", 0.40)
	m.uv1_scale = Vector3(4.0, 4.0, 4.0)
	return m

static func _hair_mat(color: Color) -> StandardMaterial3D:
	var m := _mat(color, 0.08, 0.72, 0.0, "hair", 0.42)
	m.uv1_scale = Vector3(5.0, 5.0, 5.0)
	return m

static func _build_head_skin_mat(id: String, skin_col: Color, hair_col: Color) -> StandardMaterial3D:
	var key := "head_mat_" + id
	if _mat_cache.has(key):
		return _mat_cache[key]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = id.hash() + 99
	noise.frequency = 0.07 # was 0.26: high-frequency blotches read as dirt

	var lip_col := skin_col.lerp(Color(0.46, 0.22, 0.20), 0.36)
	var cheek_col := skin_col.lerp(Color(0.76, 0.42, 0.34), 0.14)
	var shadow_col := skin_col.darkened(0.16)
	var is_poet := (id == "poetic_lyricist")
	var is_nawab := (id == "nawab_e_bhopal")
	var is_athlete := (id == "lake_city_athlete")
	var is_comedy := (id == "comedy_king")

	# NOTE: mesh UVs have u = 0.5 at dead front (+Z), u = 0/1 at dead back (-Z), v = 0 at neck bottom, v = 1 at crown
	for py in range(size):
		var v := float(py) / float(size - 1)
		for px in range(size):
			var u := float(px) / float(size - 1)
			var du := u - 0.5 # [-0.5, 0.5], 0 = dead front
			var adu := absf(du)
			var nval := noise.get_noise_2d(float(px) * 1.4, float(py) * 1.4)
			var col := skin_col.lightened(clampf(nval * 0.016, -0.018, 0.018))

			# Natural facial tonal variation: cheek warmth, under-jaw shadow, orbital tint, nose sculpting
			var cheek_w := exp(-pow((v - 0.44) / 0.06, 2.0) - pow((adu - 0.085) / 0.045, 2.0))
			col = col.lerp(cheek_col, clampf(cheek_w * 0.45, 0.0, 0.45))

			var orbit_w := exp(-pow((v - 0.515) / 0.042, 2.0) - pow((adu - 0.058) / 0.032, 2.0))
			col = col.lerp(shadow_col, clampf(orbit_w * 0.55, 0.0, 0.55))

			# Soft nose-bridge highlight + alar/under-tip nasal shadow for strong 3D front read
			var nose_hi := exp(-pow((v - 0.465) / 0.048, 2.0) - pow(adu / 0.014, 2.0))
			col = col.lerp(skin_col.lightened(0.11), clampf(nose_hi * 0.45, 0.0, 0.45))
			var nose_side := exp(-pow((v - 0.435) / 0.038, 2.0) - pow((adu - 0.022) / 0.010, 2.0))
			var nose_sub := exp(-pow((v - 0.402) / 0.014, 2.0) - pow(adu / 0.022, 2.0))
			col = col.lerp(shadow_col, clampf((nose_side * 0.20 + nose_sub * 0.30), 0.0, 0.30)) # 3D nose now

			var neck_shadow := exp(-pow((v - 0.17) / 0.048, 2.0)) * clampf(1.0 - adu * 1.8, 0.15, 1.0)
			col = col.lerp(shadow_col, clampf(neck_shadow * 0.52, 0.0, 0.52))

			# Natural lips gradient
			var u_lip := exp(-pow((v - 0.360) / 0.011, 2.0) - pow(adu / 0.034, 2.0))
			var l_lip := exp(-pow((v - 0.332) / 0.013, 2.0) - pow(adu / 0.031, 2.0))
			var mouth_line := exp(-pow((v - 0.347) / 0.0045, 2.0) - pow(adu / 0.036, 2.0))
			col = col.lerp(lip_col, clampf((u_lip + l_lip) * 0.72, 0.0, 0.72))
			col = col.lerp(skin_col.darkened(0.38), clampf(mouth_line * 0.70, 0.0, 0.70))

			# Natural hairline wrapping cleanly around temples & down back of nape (v down to 0.14 at back!)
			var base_hair_v := 0.775 if is_poet else 0.735 # real forehead above the brows
			# Temple dip + low nape curve at back (adu -> 0.5)
			var temple_dip := exp(-pow((adu - 0.165) / 0.048, 2.0)) * 0.06
			var back_drop := smoothstep(0.18, 0.44, adu) * 0.47
			var hair_thresh := base_hair_v - temple_dip - back_drop + nval * 0.014
			# Sideburns down to mid-ear (adu ~ 0.19..0.24, v ~ 0.36..0.55)
			var sideburn := exp(-pow((adu - 0.21) / 0.025, 2.0)) * smoothstep(0.35, 0.40, v) * smoothstep(0.62, 0.54, v)
			var hair_alpha := smoothstep(hair_thresh - 0.025, hair_thresh + 0.025, v)
			hair_alpha = maxf(hair_alpha, sideburn * 0.85)

			# Facial hair: stubble / beard / mustache mapped naturally to jaw & upper lip!
			var fh_alpha := 0.0
			if is_nawab:
				# Groomed boxed beard fade + upper lip royal mustache + chin soul patch
				var jaw_stubble := smoothstep(0.42, 0.37, v) * smoothstep(0.20, 0.25, v) * smoothstep(0.24, 0.17, adu)
				var stache := exp(-pow((v - 0.384) / 0.011, 2.0) - pow(adu / 0.044, 2.0))
				var goatee := exp(-pow((v - 0.285) / 0.036, 2.0) - pow(adu / 0.040, 2.0))
				fh_alpha = clampf(maxf(jaw_stubble * 0.24, maxf(stache * 0.90, goatee * 0.82)), 0.0, 0.92)
			elif is_poet:
				# Veteran salt-and-pepper trimmed chin/jaw beard & classic mustache
				var chin_beard := smoothstep(0.34, 0.29, v) * smoothstep(0.20, 0.24, v) * smoothstep(0.20, 0.13, adu)
				var stache_p := exp(-pow((v - 0.383) / 0.010, 2.0) - pow(adu / 0.040, 2.0))
				fh_alpha = clampf(maxf(chin_beard * 0.74, stache_p * 0.82), 0.0, 0.88)
			elif is_comedy:
				# Clean jaw + bold upper lip mustache base
				fh_alpha = exp(-pow((v - 0.384) / 0.013, 2.0) - pow(adu / 0.048, 2.0)) * 0.88
			elif is_athlete:
				# Crisp athletic 5-o'clock jaw stubble
				var ath_stubble := smoothstep(0.38, 0.33, v) * smoothstep(0.21, 0.25, v) * smoothstep(0.22, 0.16, adu)
				fh_alpha = ath_stubble * 0.12

			if hair_alpha > 0.01:
				var h_var := hair_col.lightened(clampf(nval * 0.08, -0.05, 0.05))
				col = col.lerp(h_var, clampf(hair_alpha, 0.0, 1.0))
			if fh_alpha > 0.01:
				var fh_var := hair_col.lightened(clampf(nval * 0.10, -0.05, 0.08))
				col = col.lerp(fh_var, fh_alpha)

			img.set_pixel(px, py, col)

	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.0
	m.roughness = 0.58
	# No skin normal map on the head: at UV scale 1 its bumps became
	# centimetre-sized lumps that read as blotches across the face.
	m.uv1_scale = Vector3(1.0, 1.0, 1.0)
	# Small faces got jagged self-shadow acne from the sun shadow map.
	m.disable_receive_shadows = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP # soft, skin-like light falloff
	m.rim_enabled = true
	m.rim = 0.20
	m.rim_tint = 0.72
	_mat_cache[key] = m
	return m

static func _fabric_mat(id: String, base_col: Color, accent_col: Color) -> StandardMaterial3D:
	var key := "garment_mat_v2_" + id
	if _mat_cache.has(key):
		return _mat_cache[key]
	var size := 384
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	h.resize(size * size)
	var noise := FastNoiseLite.new()
	noise.seed = id.hash() + 17
	noise.frequency = 0.18
	var skin: Color = get_data(id).get("skin_tone", Color(0.64, 0.46, 0.34))

	# u = 0.5 dead center front chest (+Z), v = 0 waist bottom -> v = 1 neck base
	for py in range(size):
		var v := float(py) / float(size - 1)
		for px in range(size):
			var u := float(px) / float(size - 1)
			var du := u - 0.5
			var adu := absf(du)
			var weave := sin(float(px) * 1.5) * sin(float(py) * 1.5) * 0.018
			var fold := sin(v * 24.0 + noise.get_noise_2d(float(px) * 0.12, float(py) * 0.12) * 3.0) * 0.015 * smoothstep(0.6, 0.15, v)
			var nval := noise.get_noise_2d(float(px), float(py)) * 0.024
			var col := base_col.lightened(clampf(weave + fold + nval, -0.05, 0.05))
			var hv := weave * 7.0 + fold * 11.0

			if id == "comedy_king":
				# Vintage diamond shirt print + smooth anti-aliased open henley undershirt & lapels
				var tile := 48
				var dx: float = absf(float(px % tile) - float(tile) * 0.5)
				var dy: float = absf(float(py % tile) - float(tile) * 0.5)
				if dx + dy < 10.5 and (dx + dy) > 3.5:
					col = base_col.lerp(accent_col, 0.70).lightened(weave)
				elif absf((dx + dy) - 16.0) < 1.3:
					col = base_col.lerp(Color(0.80, 0.64, 0.30), 0.52)

				var v_open := clampf((v - 0.58) / 0.42, 0.0, 1.0)
				var inner_w := 0.006 + v_open * 0.044
				var lapel_w := inner_w + 0.014 + v_open * 0.024
				var edge := 0.0045
				var tee_mask := smoothstep(inner_w + edge, inner_w - edge, adu) * smoothstep(0.555, 0.575, v)
				var lapel_mask := smoothstep(lapel_w + edge, lapel_w - edge, adu) * smoothstep(0.545, 0.570, v) * (1.0 - tee_mask)
				if tee_mask > 0.01:
					var tee_col := Color(0.88, 0.87, 0.83).lerp(skin, smoothstep(0.89, 0.94, v))
					col = col.lerp(tee_col, tee_mask)
					hv -= 0.25 * tee_mask
				if lapel_mask > 0.01:
					col = col.lerp(accent_col.lightened(weave), lapel_mask)
					hv += 0.35 * lapel_mask
				if adu < 0.007 and v <= 0.57:
					col = col.darkened(0.16)
					hv += 0.18
				if du > 0.068 and du < 0.132 and v > 0.58 and v < 0.71:
					col = col.lerp(Color(0.82, 0.68, 0.28), smoothstep(0.692, 0.700, v)) if v > 0.692 else col.darkened(0.08)
					hv += 0.15

			elif id == "poetic_lyricist":
				# Ivory handloom kurta + smooth anti-aliased draped burgundy Kashmiri shawl
				var dx_p := (px % 24) - 12
				var dy_p := (py % 24) - 12
				if dx_p * dx_p + dy_p * dy_p <= 7:
					col = base_col.lightened(0.055)
				if adu < 0.024 and v > 0.48:
					col = base_col.lerp(Color(0.76, 0.62, 0.24), 0.28 * smoothstep(0.024, 0.014, adu))
					hv += 0.12
				var sash_c := lerpf(0.035, -0.072, v)
				var dist_sash := absf(du - sash_c)
				var sash_m := smoothstep(0.068, 0.061, dist_sash)
				var sh_cap_m := smoothstep(-0.025, -0.04, du) * smoothstep(-0.22, -0.19, du) * smoothstep(0.75, 0.78, v)
				var total_shawl := maxf(sash_m, sh_cap_m)
				if total_shawl > 0.01:
					var sh_col := accent_col.lightened(clampf(weave + fold * 1.4, -0.05, 0.06))
					var border_m := exp(-pow((dist_sash - 0.058) / 0.0045, 2.0)) * sash_m
					sh_col = sh_col.lerp(Color(0.76, 0.62, 0.24), clampf(border_m * 0.90, 0.0, 0.90))
					col = col.lerp(sh_col, total_shawl)
					hv += 0.42 * total_shawl

			elif id == "lake_city_athlete":
				var zip_m := smoothstep(0.010, 0.005, adu)
				var band_m := smoothstep(0.026, 0.020, absf(v - 0.68)) * smoothstep(0.22, 0.19, adu)
				col = col.lerp(accent_col.lightened(weave), clampf(maxf(zip_m, band_m), 0.0, 1.0))
				hv += maxf(zip_m * 0.42, band_m * 0.24)
				var raglan_m := smoothstep(0.009, 0.004, absf(adu - (0.08 + v * 0.08)))
				col = col.lerp(base_col.darkened(0.28), raglan_m * 0.85)
				hv -= 0.18 * raglan_m

			else:
				var dx_n: int = abs((px % 32) - 16)
				var dy_n: int = abs((py % 32) - 16)
				if dx_n + dy_n == 10:
					col = base_col.lerp(accent_col, 0.16)
				var plak_m := smoothstep(0.017, 0.012, adu)
				col = col.lerp(accent_col.darkened(0.12), plak_m)
				hv += 0.32 * plak_m
				if du > 0.065 and du < 0.125 and v > 0.66 and v < 0.72:
					col = Color(0.50, 0.09, 0.12)
					hv += 0.28

			img.set_pixel(px, py, col)
			h[py * size + px] = hv

	img.generate_mipmaps()
	var albedo_tex := ImageTexture.create_from_image(img)

	# Build paired 256x256 height-derived garment normal map
	var n_img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		var ym := maxi(0, y - 1)
		var yp := mini(size - 1, y + 1)
		for x in range(size):
			var xm := (x - 1 + size) % size
			var xp := (x + 1) % size
			var dx := (h[y * size + xp] - h[y * size + xm]) * 1.4
			var dy := (h[yp * size + x] - h[ym * size + x]) * 1.4
			var n := Vector3(-dx, -dy, 1.0).normalized()
			n_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	n_img.generate_mipmaps()
	var n_tex := ImageTexture.create_from_image(n_img)

	var m := StandardMaterial3D.new()
	m.albedo_texture = albedo_tex
	m.roughness = 0.86
	m.metallic = 0.02
	m.normal_enabled = true
	m.normal_texture = n_tex
	m.normal_scale = 0.42
	m.uv1_scale = Vector3(1.0, 1.0, 1.0)
	_mat_cache[key] = m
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

static func _cyl(r_top: float, r_bot: float, h: float, segs: int = 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	return c

static func _sphere(r: float, segs: int = 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = 10
	return s

static func _capsule(r: float, h: float, segs: int = 16) -> CapsuleMesh:
	var cap := CapsuleMesh.new()
	cap.radius = r
	cap.height = h
	cap.radial_segments = segs
	cap.rings = 6
	return cap

static func _mesh_from_grid(pos_grid: Array, uv_grid: Array, col_grid: Array = [], cap_bot: bool = true, cap_top: bool = true, closed_u: bool = true) -> ArrayMesh:
	var num_rings := pos_grid.size()
	var radial_segs: int = (pos_grid[0] as Array).size()
	var use_cols := not col_grid.is_empty()
	var span_segs := radial_segs if closed_u else (radial_segs - 1)

	var nrm_grid: Array = []
	for r in range(num_rings):
		var row := []
		for s in range(radial_segs):
			row.append(Vector3.ZERO)
		nrm_grid.append(row)

	for r in range(num_rings - 1):
		var ring_a: Array = pos_grid[r]
		var ring_b: Array = pos_grid[r + 1]
		for s in range(span_segs):
			var sn := (s + 1) % radial_segs
			var p00: Vector3 = ring_a[s]
			var p10: Vector3 = ring_a[sn]
			var p01: Vector3 = ring_b[s]
			var p11: Vector3 = ring_b[sn]
			var fn1 := (p10 - p00).cross(p01 - p00)
			var fn2 := (p11 - p10).cross(p01 - p10)
			if fn1.length_squared() > 1e-10:
				nrm_grid[r][s] += fn1
				nrm_grid[r][sn] += fn1
				nrm_grid[r + 1][s] += fn1
			if fn2.length_squared() > 1e-10:
				nrm_grid[r][sn] += fn2
				nrm_grid[r + 1][sn] += fn2
				nrm_grid[r + 1][s] += fn2

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r in range(num_rings - 1):
		var p_a: Array = pos_grid[r]
		var p_b: Array = pos_grid[r + 1]
		var u_a: Array = uv_grid[r]
		var u_b: Array = uv_grid[r + 1]
		var n_a: Array = nrm_grid[r]
		var n_b: Array = nrm_grid[r + 1]
		for s in range(span_segs):
			var sn := (s + 1) % radial_segs
			var p00: Vector3 = p_a[s]
			var p10: Vector3 = p_a[sn]
			var p01: Vector3 = p_b[s]
			var p11: Vector3 = p_b[sn]
			var uv00: Vector2 = u_a[s]
			var uv10: Vector2 = u_a[sn]
			var uv01: Vector2 = u_b[s]
			var uv11: Vector2 = u_b[sn]
			if closed_u and sn == 0:
				uv10.x = 1.0
				uv11.x = 1.0
			var n00: Vector3 = (n_a[s] as Vector3).normalized()
			var n10: Vector3 = (n_a[sn] as Vector3).normalized()
			var n01: Vector3 = (n_b[s] as Vector3).normalized()
			var n11: Vector3 = (n_b[sn] as Vector3).normalized()
			var c00: Color = col_grid[r][s] if use_cols else Color.WHITE
			var c10: Color = col_grid[r][sn] if use_cols else Color.WHITE
			var c01: Color = col_grid[r + 1][s] if use_cols else Color.WHITE
			var c11: Color = col_grid[r + 1][sn] if use_cols else Color.WHITE

			var _emit := func(pos: Vector3, nrm: Vector3, uv: Vector2, col: Color) -> void:
				st.set_normal(nrm if nrm.length_squared() > 1e-6 else Vector3.UP)
				st.set_uv(uv)
				if use_cols:
					st.set_color(col)
				st.add_vertex(pos)

			_emit.call(p00, n00, uv00, c00)
			_emit.call(p01, n01, uv01, c01)
			_emit.call(p10, n10, uv10, c10)

			_emit.call(p10, n10, uv10, c10)
			_emit.call(p01, n01, uv01, c01)
			_emit.call(p11, n11, uv11, c11)

	if cap_bot and closed_u:
		var bot_ring: Array = pos_grid[0]
		var center_b := Vector3.ZERO
		for p in bot_ring:
			center_b += p
		center_b /= float(radial_segs)
		var c_b: Color = col_grid[0][0] if use_cols else Color.WHITE
		for s in range(radial_segs):
			var sn := (s + 1) % radial_segs
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.5, 0.0))
			if use_cols: st.set_color(c_b)
			st.add_vertex(center_b)
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.5, 0.0))
			if use_cols: st.set_color(c_b)
			st.add_vertex(bot_ring[s])
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.5, 0.0))
			if use_cols: st.set_color(c_b)
			st.add_vertex(bot_ring[sn])

	if cap_top and closed_u:
		var top_ring: Array = pos_grid[num_rings - 1]
		var center_t := Vector3.ZERO
		for p in top_ring:
			center_t += p
		center_t /= float(radial_segs)
		var c_t: Color = col_grid[num_rings - 1][0] if use_cols else Color.WHITE
		for s in range(radial_segs):
			var sn := (s + 1) % radial_segs
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 1.0))
			if use_cols: st.set_color(c_t)
			st.add_vertex(center_t)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 1.0))
			if use_cols: st.set_color(c_t)
			st.add_vertex(top_ring[sn])
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 1.0))
			if use_cols: st.set_color(c_t)
			st.add_vertex(top_ring[s])

	st.index()
	st.generate_tangents()
	return st.commit()

static func _loft_mesh(cache_key: String, rings: Array, radial_segs: int = 24, cap_bot: bool = true, cap_top: bool = true) -> ArrayMesh:
	if cache_key != "" and _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]
	var pos_grid: Array = []
	var uv_grid: Array = []
	var nr := rings.size()
	for r in range(nr):
		var d: Dictionary = rings[r]
		var y: float = float(d.get("y", 0.0))
		var rx: float = float(d.get("rx", 0.1))
		var rzf: float = float(d.get("rz_f", d.get("rz", rx)))
		var rzb: float = float(d.get("rz_b", d.get("rz", rx)))
		var xo: float = float(d.get("x_off", 0.0))
		var zo: float = float(d.get("z_off", 0.0))
		var sq: float = clampf(float(d.get("sq", 0.0)), 0.0, 0.45)
		var p_exp: float = lerpf(2.0, 3.6, sq)
		var row_p: Array = []
		var row_uv: Array = []
		var v_coord := float(r) / float(maxi(1, nr - 1))
		for s in range(radial_segs):
			var u_coord := float(s) / float(radial_segs)
			# Convention: u = 0.5 is dead front (+Z), u = 0/1 seam is dead back (-Z)
			var phi := (u_coord - 0.5) * TAU
			var sx := sin(phi)
			var cz := cos(phi)
			var rz := rzf if cz >= 0.0 else rzb
			var ax := signf(sx) * pow(absf(sx), 2.0 / p_exp)
			var az := signf(cz) * pow(absf(cz), 2.0 / p_exp)
			row_p.append(Vector3(xo + ax * rx, y, zo + az * rz))
			row_uv.append(Vector2(u_coord, v_coord))
		pos_grid.append(row_p)
		uv_grid.append(row_uv)
	var mesh := _mesh_from_grid(pos_grid, uv_grid, [], cap_bot, cap_top, true)
	if cache_key != "":
		_mesh_cache[cache_key] = mesh
	return mesh

static func _build_open_skirt_mesh(cache_key: String, bot_y: float = -0.44, top_y: float = -0.22, trim_band: bool = false) -> ArrayMesh:
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]
	# Curved open-front wrap skirt shell around hips/upper thighs (leaves front walking vent)
	var radial_segs := 24
	var rows_y := [bot_y, (bot_y + top_y) * 0.5, top_y]
	if trim_band:
		rows_y = [bot_y - 0.014, bot_y + 0.002]
	var pos_grid: Array = []
	var uv_grid: Array = []
	for r in range(rows_y.size()):
		var y: float = float(rows_y[r])
		var flare := lerpf(1.10, 1.0, float(r) / float(maxi(1, rows_y.size() - 1)))
		var rx := 0.162 * flare
		var rz := 0.106 * flare
		var row_p: Array = []
		var row_uv: Array = []
		# Wrap from front-right (+18 deg) through back (-Z) to front-left (+342 deg)
		for s in range(radial_segs):
			var t := float(s) / float(radial_segs - 1)
			var phi := lerpf(deg_to_rad(14.0), deg_to_rad(346.0), t)
			var pleat := 1.0 + sin(t * TAU * 4.0) * 0.025 * flare
			row_p.append(Vector3(sin(phi) * rx * pleat, y, cos(phi) * rz * pleat))
			row_uv.append(Vector2(t, float(r) / float(maxi(1, rows_y.size() - 1))))
		pos_grid.append(row_p)
		uv_grid.append(row_uv)
	var mesh := _mesh_from_grid(pos_grid, uv_grid, [], false, false, false)
	_mesh_cache[cache_key] = mesh
	return mesh

static func _build_human_head_mesh(cache_key: String, jaw_w: float = 1.0, brow_str: float = 1.0) -> ArrayMesh:
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]

	var n_rings := 40
	var n_segs := 42
	var pos_grid: Array = []
	var uv_grid: Array = []

	for r in range(n_rings):
		var v := float(r) / float(n_rings - 1)
		var row_p: Array = []
		var row_uv: Array = []

		var y := -0.025 + v * 0.275
		var rx := 0.055
		var rzf := 0.055
		var rzb := 0.058
		var zo := 0.0

		if v < 0.16:
			var t := v / 0.16
			rx = lerpf(0.059, 0.051, t)
			rzf = lerpf(0.056, 0.049, t)
			rzb = lerpf(0.060, 0.056, t)
			zo = lerpf(0.008, -0.004, t)
		elif v < 0.30:
			var t := (v - 0.16) / 0.14
			var st_val := smoothstep(0.0, 1.0, t)
			rx = lerpf(0.051, 0.061 * jaw_w, st_val)
			rzf = lerpf(0.049, 0.085, st_val)
			rzb = lerpf(0.056, 0.072, st_val)
			zo = lerpf(-0.004, 0.001, st_val)
		elif v < 0.64:
			var t := (v - 0.30) / 0.34
			rx = lerpf(0.061 * jaw_w, 0.075, smoothstep(0.0, 0.85, t))
			rzf = lerpf(0.085, 0.090, t)
			rzb = lerpf(0.072, 0.103, smoothstep(0.0, 1.0, t))
			zo = lerpf(0.001, -0.005, t)
		else:
			var t := (v - 0.64) / 0.36
			var dome := cos(t * PI * 0.5)
			var dome_smooth := pow(maxf(dome, 0.02), 0.70)
			rx = 0.075 * dome_smooth
			rzf = 0.090 * dome_smooth
			rzb = 0.103 * dome_smooth
			zo = lerpf(-0.005, -0.008, t)
			y = 0.151 + sin(t * PI * 0.5) * 0.099

		for s in range(n_segs):
			var u := float(s) / float(n_segs)
			# u = 0.5 is dead front (+Z, phi = 0); u = 0/1 seam is dead back (-Z)
			var phi := (u - 0.5) * TAU
			var sx := sin(phi)
			var cz := cos(phi)
			var rz := rzf if cz >= 0.0 else rzb

			var bx := sx * rx
			var bz := cz * rz + zo
			var by := y

			var aphi := absf(phi)
			var d_rad := 0.0

			# Taper chin cleanly into mandible instead of wide flat square chin
			var chin_taper := smoothstep(0.45, 0.0, aphi) * smoothstep(0.32, 0.22, v) * smoothstep(0.16, 0.24, v)
			bx *= (1.0 - chin_taper * 0.22)

			var gonial := exp(-pow((v - 0.31) / 0.070, 2.0) - pow((aphi - 1.05) / 0.34, 2.0))
			d_rad += gonial * 0.004 * jaw_w

			var chin := exp(-pow((v - 0.288) / 0.036, 2.0) - pow(aphi / 0.22, 2.0))
			d_rad += chin * 0.0065

			var temple := exp(-pow((v - 0.56) / 0.07, 2.0) - pow((aphi - 0.90) / 0.28, 2.0))
			d_rad -= temple * 0.004

			var brow := exp(-pow((v - (0.565 - aphi * 0.018)) / 0.028, 2.0) - pow(aphi / 0.52, 2.0))
			d_rad += brow * 0.0065 * brow_str

			# Deep natural eye sockets centered at phi = +/- 0.36
			var socket := exp(-pow((v - 0.515) / 0.042, 2.0) - pow((aphi - 0.36) / 0.19, 2.0))
			d_rad -= socket * 0.0145

			var cheek := exp(-pow((v - 0.442) / 0.045, 2.0) - pow((aphi - 0.56) / 0.23, 2.0))
			d_rad += cheek * 0.006
			var buccal := exp(-pow((v - 0.355) / 0.044, 2.0) - pow((aphi - 0.56) / 0.21, 2.0))
			d_rad -= buccal * 0.0035

			var nose_bridge := exp(-pow((v - 0.48) / 0.062, 2.0) - pow(aphi / 0.115, 2.0))
			var nose_tip := exp(-pow((v - 0.422) / 0.030, 2.0) - pow(aphi / 0.135, 2.0))
			var nostril := exp(-pow((v - 0.410) / 0.020, 2.0) - pow((aphi - 0.145) / 0.075, 2.0))
			var under_nose := exp(-pow((v - 0.388) / 0.015, 2.0) - pow(aphi / 0.18, 2.0))
			d_rad += nose_bridge * 0.011 + nose_tip * 0.019 + nostril * 0.006 - under_nose * 0.004

			var mouth_mound := exp(-pow((v - 0.345) / 0.045, 2.0) - pow(aphi / 0.32, 2.0))
			var u_lip := exp(-pow((v - 0.360) / 0.011, 2.0) - pow(aphi / 0.21, 2.0))
			var lip_seam := exp(-pow((v - 0.347) / 0.008, 2.0) - pow(aphi / 0.23, 2.0))
			var l_lip := exp(-pow((v - 0.332) / 0.012, 2.0) - pow(aphi / 0.19, 2.0))
			d_rad += mouth_mound * 0.005 + u_lip * 0.004 - lip_seam * 0.0045 + l_lip * 0.0045

			bx += sx * d_rad * 0.42
			bz += cz * d_rad

			row_p.append(Vector3(bx, by, bz))
			row_uv.append(Vector2(u, v))
		pos_grid.append(row_p)
		uv_grid.append(row_uv)

	var mesh := _mesh_from_grid(pos_grid, uv_grid, [], false, true, true)
	_mesh_cache[cache_key] = mesh
	return mesh

static func _build_anatomical_torso_mesh(id: String) -> ArrayMesh:
	var key := "torso_v2_" + id
	var is_athlete := (id == "lake_city_athlete")
	var is_nawab := (id == "nawab_e_bhopal")
	var chest_rx := 0.180 if is_athlete else (0.175 if is_nawab else 0.172)
	var waist_rx := 0.136 if is_athlete else 0.142
	var rings := [
		{"y": -0.30, "rx": 0.152, "rz_f": 0.098, "rz_b": 0.102, "z_off": -0.004, "sq": 0.12},
		{"y": -0.22, "rx": 0.146, "rz_f": 0.094, "rz_b": 0.096, "z_off": 0.000,  "sq": 0.14},
		{"y": -0.11, "rx": waist_rx, "rz_f": 0.090, "rz_b": 0.088, "z_off": 0.004, "sq": 0.16},
		{"y":  0.00, "rx": waist_rx + 0.012, "rz_f": 0.102, "rz_b": 0.096, "z_off": 0.005, "sq": 0.18},
		{"y":  0.11, "rx": chest_rx, "rz_f": 0.120, "rz_b": 0.108, "z_off": 0.002, "sq": 0.20},
		{"y":  0.20, "rx": chest_rx + 0.014, "rz_f": 0.110, "rz_b": 0.105, "z_off": -0.004, "sq": 0.18},
		{"y":  0.26, "rx": 0.162, "rz_f": 0.086, "rz_b": 0.088, "z_off": -0.008, "sq": 0.10},
		{"y":  0.33, "rx": 0.070, "rz_f": 0.066, "rz_b": 0.068, "z_off": -0.004, "sq": 0.05}
	]
	return _loft_mesh(key, rings, 30, true, true)

static func _build_arm_limb(pivot_pos: Vector3, sleeve_col: Color, trim_col: Color, skin_col: Color, is_athlete: bool, side_sign: float, id: String = "") -> Dictionary:
	var shoulder := Node3D.new()
	shoulder.position = pivot_pos

	var upper_col := sleeve_col
	var forearm_col := skin_col if id == "comedy_king" else (sleeve_col.darkened(0.06) if not is_athlete else sleeve_col)
	var cuff_col := sleeve_col if id == "comedy_king" else trim_col

	# Spherical rounded deltoid cap curving smoothly into bicep/tricep (NO flat top cylinder disc!)
	var upper_rings := [
		{"y": -0.285, "rx": 0.041, "rz_f": 0.041, "rz_b": 0.042, "sq": 0.04},
		{"y": -0.190, "rx": 0.046, "rz_f": 0.048, "rz_b": 0.049, "sq": 0.06},
		{"y": -0.095, "rx": 0.050, "rz_f": 0.052, "rz_b": 0.052, "sq": 0.08},
		{"y": -0.020, "rx": 0.056, "rz_f": 0.058, "rz_b": 0.060, "sq": 0.08},
		{"y":  0.015, "rx": 0.052, "rz_f": 0.054, "rz_b": 0.055, "sq": 0.06},
		{"y":  0.040, "rx": 0.041, "rz_f": 0.042, "rz_b": 0.042, "sq": 0.04},
		{"y":  0.056, "rx": 0.022, "rz_f": 0.022, "rz_b": 0.022, "sq": 0.02},
		{"y":  0.063, "rx": 0.004, "rz_f": 0.004, "rz_b": 0.004, "sq": 0.0}
	]
	shoulder.add_child(_mesh_part(_loft_mesh("arm_upper_v2", upper_rings, 20, true, true), Vector3.ZERO, _cloth_mat(upper_col)))

	if id == "nawab_e_bhopal" or is_athlete:
		shoulder.add_child(_mesh_part(_cyl(0.053, 0.051, 0.016, 18), Vector3(0, -0.08, 0), _mat(trim_col, 0.55 if id == "nawab_e_bhopal" else 0.15, 0.42)))

	var elbow := Node3D.new()
	elbow.name = "Elbow"
	elbow.position = Vector3(0, -0.275, 0)
	shoulder.add_child(elbow)

	# Rounded elbow dome + tapered forearm down to slim wrist
	var fore_rings := [
		{"y": -0.258, "rx": 0.028, "rz_f": 0.023, "rz_b": 0.023, "sq": 0.12},
		{"y": -0.230, "rx": 0.030, "rz_f": 0.025, "rz_b": 0.025, "sq": 0.12},
		{"y": -0.145, "rx": 0.037, "rz_f": 0.035, "rz_b": 0.035, "sq": 0.08},
		{"y": -0.055, "rx": 0.044, "rz_f": 0.045, "rz_b": 0.046, "sq": 0.08},
		{"y":  0.000, "rx": 0.041, "rz_f": 0.041, "rz_b": 0.042, "sq": 0.04},
		{"y":  0.028, "rx": 0.031, "rz_f": 0.031, "rz_b": 0.031, "sq": 0.02},
		{"y":  0.042, "rx": 0.010, "rz_f": 0.010, "rz_b": 0.010, "sq": 0.0}
	]
	var fore_mat: Material = _skin_mat(skin_col) if id == "comedy_king" else _cloth_mat(forearm_col)
	elbow.add_child(_mesh_part(_loft_mesh("arm_fore_v2", fore_rings, 20, true, true), Vector3.ZERO, fore_mat))

	if id == "comedy_king":
		# Rolled shirt cuff cleanly capping forearm below elbow
		elbow.add_child(_mesh_part(_cyl(0.047, 0.047, 0.046, 18), Vector3(0, -0.008, 0), _cloth_mat(cuff_col)))
		elbow.add_child(_mesh_part(_sphere(0.044, 14), Vector3(0, 0.010, 0), _cloth_mat(cuff_col), Vector3.ZERO, Vector3(1.0, 0.72, 1.0)))
	else:
		elbow.add_child(_mesh_part(_cyl(0.033, 0.032, 0.026, 16), Vector3(0, -0.228, 0), _mat(cuff_col, 0.45 if id == "nawab_e_bhopal" else 0.15, 0.42)))

	if side_sign < 0.0:
		elbow.add_child(_mesh_part(_cyl(0.032, 0.032, 0.015, 16), Vector3(0, -0.215, 0), _leather_mat(Color(0.14, 0.12, 0.11))))
		elbow.add_child(_mesh_part(_cyl(0.012, 0.012, 0.008, 14), Vector3(-0.029, -0.215, 0.008), _mat(Color(0.82, 0.70, 0.30), 0.85, 0.22), Vector3(0, 0, 90)))

	# Sculpted palm, curved 4-finger cluster & articulated thumb
	var palm_col := Color(0.13, 0.13, 0.15) if is_athlete else (Color(0.20, 0.12, 0.09) if id == "nawab_e_bhopal" else skin_col)
	var hand_mat := _leather_mat(palm_col, 0.55) if (is_athlete or id == "nawab_e_bhopal") else _skin_mat(skin_col)
	var finger_mat := _skin_mat(skin_col)
	var palm_rings := [
		{"y":  0.000, "rx": 0.021, "rz_f": 0.030, "rz_b": 0.030, "sq": 0.20},
		{"y": -0.042, "rx": 0.015, "rz_f": 0.036, "rz_b": 0.036, "sq": 0.28},
		{"y": -0.074, "rx": 0.013, "rz_f": 0.034, "rz_b": 0.034, "sq": 0.30}
	]
	elbow.add_child(_mesh_part(_loft_mesh("hand_palm_v2", palm_rings, 14, true, true), Vector3(0, -0.252, 0.004), hand_mat))
	var fin_rings := [
		{"y":  0.000, "rx": 0.011, "rz_f": 0.031, "rz_b": 0.031, "sq": 0.32},
		{"y": -0.034, "rx": 0.009, "rz_f": 0.029, "rz_b": 0.029, "z_off": 0.006, "sq": 0.30},
		{"y": -0.066, "rx": 0.006, "rz_f": 0.024, "rz_b": 0.024, "z_off": 0.012, "sq": 0.22}
	]
	elbow.add_child(_mesh_part(_loft_mesh("hand_fingers_v2", fin_rings, 14, true, true), Vector3(side_sign * -0.004, -0.322, 0.008), finger_mat, Vector3(0, 0, side_sign * -6)))
	elbow.add_child(_mesh_part(_capsule(0.009, 0.046, 10), Vector3(-side_sign * 0.015, -0.298, 0.036), finger_mat, Vector3(28, 0, side_sign * 16)))

	return {"shoulder": shoulder, "elbow": elbow}

static func _build_footwear(id: String, ankle: Node3D, shoe_col: Color, trim_col: Color, is_athlete: bool) -> void:
	var sole_col := Color(0.84, 0.84, 0.86) if is_athlete else Color(0.11, 0.11, 0.12)
	var tread_col := Color(0.06, 0.06, 0.07)
	var shoe_mat := _leather_mat(shoe_col, 0.36 if id == "nawab_e_bhopal" else 0.48) if not is_athlete else _cloth_mat(shoe_col, 0.65)
	var sole_mat := _mat(sole_col, 0.02, 0.78)
	var tread_mat := _mat(tread_col, 0.02, 0.90)

	var cuff_rings := [
		{"y": -0.048, "rx": 0.046, "rz_f": 0.064, "rz_b": 0.055, "sq": 0.18},
		{"y": -0.012, "rx": 0.043, "rz_f": 0.051, "rz_b": 0.049, "sq": 0.12},
		{"y":  0.022, "rx": 0.044, "rz_f": 0.049, "rz_b": 0.047, "sq": 0.10}
	]
	ankle.add_child(_mesh_part(_loft_mesh("boot_shaft_v2", cuff_rings, 16, true, true), Vector3.ZERO, shoe_mat))

	var upper_rings := [
		{"y": -0.058, "rx": 0.048, "rz_f": 0.142, "rz_b": 0.060, "z_off": 0.032, "sq": 0.24},
		{"y": -0.040, "rx": 0.045, "rz_f": 0.129, "rz_b": 0.056, "z_off": 0.026, "sq": 0.22},
		{"y": -0.024, "rx": 0.039, "rz_f": 0.092, "rz_b": 0.050, "z_off": 0.016, "sq": 0.18},
		{"y": -0.012, "rx": 0.033, "rz_f": 0.060, "rz_b": 0.045, "z_off": 0.008, "sq": 0.14}
	]
	ankle.add_child(_mesh_part(_loft_mesh("boot_upper_v2", upper_rings, 18, true, true), Vector3.ZERO, shoe_mat))

	var sole_rings := [
		{"y": -0.070, "rx": 0.050, "rz_f": 0.149, "rz_b": 0.064, "z_off": 0.033, "sq": 0.26},
		{"y": -0.058, "rx": 0.049, "rz_f": 0.146, "rz_b": 0.062, "z_off": 0.032, "sq": 0.25}
	]
	ankle.add_child(_mesh_part(_loft_mesh("boot_sole_v2", sole_rings, 18, true, true), Vector3.ZERO, sole_mat))
	ankle.add_child(_mesh_part(_box(Vector3(0.088, 0.012, 0.062)), Vector3(0, -0.065, -0.022), tread_mat))

	if is_athlete:
		for sx in [-0.046, 0.046]:
			ankle.add_child(_mesh_part(_box(Vector3(0.005, 0.015, 0.092)), Vector3(sx, -0.040, 0.038), _mat(trim_col, 0.2, 0.45), Vector3(-12, 0, 0)))
	elif id == "nawab_e_bhopal":
		ankle.add_child(_mesh_part(_cyl(0.046, 0.046, 0.015, 16), Vector3(0, -0.012, 0.004), _mat(trim_col, 0.85, 0.24)))
	else:
		for lz in [0.052, 0.075, 0.098]:
			ankle.add_child(_mesh_part(_box(Vector3(0.046, 0.006, 0.008)), Vector3(0, -0.026 + (lz - 0.052) * -0.18, lz), _mat(Color(0.20, 0.18, 0.16), 0.05, 0.8)))

static func _pant_stripe_mat(id: String, pant_col: Color, trim_col: Color) -> StandardMaterial3D:
	var key := "pant_mat_" + id
	if _mat_cache.has(key):
		return _mat_cache[key]
	if id != "lake_city_athlete" and id != "nawab_e_bhopal":
		return _cloth_mat(pant_col, 0.86)
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var stripe_w := 0.040 if id == "lake_city_athlete" else 0.018
	for py in range(size):
		for px in range(size):
			var u := float(px) / float(size - 1)
			var col := pant_col
			# Outer side seam sits near u = 0.25 (+X) and u = 0.75 (-X)
			var d_side := minf(absf(u - 0.25), absf(u - 0.75))
			var m := smoothstep(stripe_w, stripe_w * 0.55, d_side)
			col = col.lerp(trim_col, m * 0.90)
			img.set_pixel(px, py, col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.86
	mat.normal_enabled = true
	mat.normal_texture = _get_normal_tex("weave")
	mat.normal_scale = 0.34
	_mat_cache[key] = mat
	return mat

static func _build_leg_limb(pivot_pos: Vector3, pant_col: Color, trim_col: Color, shoe_col: Color, is_athlete: bool, id: String = "") -> Dictionary:
	var hip := Node3D.new()
	hip.position = pivot_pos
	var pant_mat := _pant_stripe_mat(id, pant_col, trim_col)
	var pant_dark := _pant_stripe_mat(id, pant_col.darkened(0.06), trim_col)

	var thigh_rings := [
		{"y": -0.425, "rx": 0.055, "rz_f": 0.056, "rz_b": 0.055, "sq": 0.08},
		{"y": -0.310, "rx": 0.063, "rz_f": 0.066, "rz_b": 0.063, "sq": 0.08},
		{"y": -0.165, "rx": 0.074, "rz_f": 0.080, "rz_b": 0.078, "sq": 0.10},
		{"y": -0.040, "rx": 0.083, "rz_f": 0.088, "rz_b": 0.090, "sq": 0.12},
		{"y":  0.032, "rx": 0.078, "rz_f": 0.082, "rz_b": 0.086, "sq": 0.08}
	]
	hip.add_child(_mesh_part(_loft_mesh("leg_thigh_v2", thigh_rings, 20, true, true), Vector3.ZERO, pant_mat))

	var knee := Node3D.new()
	knee.name = "Knee"
	knee.position = Vector3(0, -0.42, 0)
	hip.add_child(knee)

	if not is_athlete:
		knee.add_child(_mesh_part(_capsule(0.039, 0.078, 12), Vector3(0, -0.008, 0.036), _leather_mat(pant_col.darkened(0.28), 0.58), Vector3.ZERO, Vector3(1.0, 0.85, 0.58)))

	var shin_rings := [
		{"y": -0.395, "rx": 0.043, "rz_f": 0.044, "rz_b": 0.044, "sq": 0.10},
		{"y": -0.345, "rx": 0.041, "rz_f": 0.041, "rz_b": 0.043, "sq": 0.08},
		{"y": -0.215, "rx": 0.050, "rz_f": 0.047, "rz_b": 0.056, "sq": 0.08},
		{"y": -0.095, "rx": 0.056, "rz_f": 0.053, "rz_b": 0.066, "sq": 0.08},
		{"y":  0.025, "rx": 0.054, "rz_f": 0.056, "rz_b": 0.053, "sq": 0.08}
	]
	knee.add_child(_mesh_part(_loft_mesh("leg_shin_v2", shin_rings, 20, true, true), Vector3.ZERO, pant_dark))

	var ankle := Node3D.new()
	ankle.name = "Ankle"
	ankle.position = Vector3(0, -0.40, 0)
	knee.add_child(ankle)
	_build_footwear(id, ankle, shoe_col, trim_col, is_athlete)

	return {"hip": hip, "knee": knee, "ankle": ankle}

static func _build_backpack(id: String, data: Dictionary, torso: Node3D) -> void:
	var is_nawab := (id == "nawab_e_bhopal")
	var is_poet := (id == "poetic_lyricist")
	var is_comedy := (id == "comedy_king")
	var secondary: Color = data["color_secondary"]

	var pack_col := Color(0.11, 0.13, 0.19) if is_nawab else (Color(0.28, 0.19, 0.12) if is_poet else (Color(0.14, 0.25, 0.28) if is_comedy else Color(0.10, 0.20, 0.14)))
	var pack_m := _mat(pack_col, 0.06, 0.78, 0.0, "ballistic", 0.42)
	var pack_dark := _mat(pack_col.darkened(0.22), 0.05, 0.82, 0.0, "ballistic", 0.42)
	var strap_m := _mat(Color(0.10, 0.10, 0.11), 0.08, 0.78, 0.0, "weave", 0.35)
	var metal_m := _mat(Color(0.55, 0.56, 0.58), 0.82, 0.30)
	var trim_m := _mat(secondary, 0.45 if is_nawab else 0.15, 0.45)

	# Contoured slim webbing shoulder harness straps hugging upper torso naturally
	for sx in [-1.0, 1.0]:
		torso.add_child(_mesh_part(_box(Vector3(0.022, 0.010, 0.18)), Vector3(sx * 0.105, 0.245, -0.01), strap_m, Vector3(-14, 0, sx * -10)))
		torso.add_child(_mesh_part(_box(Vector3(0.020, 0.23, 0.010)), Vector3(sx * 0.105, 0.095, 0.104), strap_m, Vector3(5, 0, 0)))
		torso.add_child(_mesh_part(_box(Vector3(0.025, 0.015, 0.013)), Vector3(sx * 0.105, 0.070, 0.109), metal_m))
	torso.add_child(_mesh_part(_box(Vector3(0.19, 0.010, 0.010)), Vector3(0, 0.070, 0.109), strap_m))

	var pack_rings := [
		{"y": -0.18, "rx": 0.128, "rz_f": 0.052, "rz_b": 0.080, "sq": 0.32},
		{"y": -0.08, "rx": 0.136, "rz_f": 0.058, "rz_b": 0.090, "sq": 0.34},
		{"y":  0.08, "rx": 0.132, "rz_f": 0.056, "rz_b": 0.088, "sq": 0.32},
		{"y":  0.18, "rx": 0.118, "rz_f": 0.048, "rz_b": 0.074, "sq": 0.26},
		{"y":  0.22, "rx": 0.092, "rz_f": 0.036, "rz_b": 0.054, "sq": 0.20}
	]
	torso.add_child(_mesh_part(_loft_mesh("backpack_main_v2", pack_rings, 20, true, true), Vector3(0, 0.03, -0.150), pack_m))
	torso.add_child(_mesh_part(_box(Vector3(0.075, 0.028, 0.018)), Vector3(0, 0.260, -0.152), strap_m))

	torso.add_child(_mesh_part(_box(Vector3(0.19, 0.145, 0.042)), Vector3(0, -0.02, -0.240), pack_dark))
	torso.add_child(_mesh_part(_box(Vector3(0.195, 0.015, 0.045)), Vector3(0, 0.03, -0.242), trim_m))
	for sx in [-0.072, 0.072]:
		torso.add_child(_mesh_part(_box(Vector3(0.020, 0.28, 0.012)), Vector3(sx, 0.03, -0.238), strap_m))
		torso.add_child(_mesh_part(_box(Vector3(0.026, 0.020, 0.018)), Vector3(sx, 0.09, -0.240), metal_m))

	torso.add_child(_mesh_part(_cyl(0.032, 0.030, 0.125, 12), Vector3(-0.150, -0.02, -0.162), pack_dark))
	torso.add_child(_mesh_part(_cyl(0.017, 0.017, 0.024, 10), Vector3(-0.150, 0.054, -0.162), metal_m))
	torso.add_child(_mesh_part(_box(Vector3(0.046, 0.145, 0.082)), Vector3(0.150, -0.02, -0.162), pack_dark))

	torso.add_child(_mesh_part(_cyl(0.040, 0.040, 0.27, 12), Vector3(0, -0.165, -0.172), pack_dark if not is_nawab else _cloth_mat(Color(0.45, 0.09, 0.12)), Vector3(0, 0, 90)))
	for sx in [-0.088, 0.088]:
		torso.add_child(_mesh_part(_cyl(0.043, 0.043, 0.016, 12), Vector3(sx, -0.165, -0.172), strap_m, Vector3(0, 0, 90)))

	if is_poet:
		torso.add_child(_mesh_part(_cyl(0.028, 0.028, 0.28, 10), Vector3(0, 0.235, -0.170), _cloth_mat(Color(0.84, 0.79, 0.68)), Vector3(0, 0, 90)))
	elif is_nawab:
		torso.add_child(_mesh_part(_box(Vector3(0.20, 0.018, 0.025)), Vector3(0, 0.145, -0.234), trim_m))

static func armor_tier(val: float) -> int:
	if val <= 0.5:
		return 0
	if val <= 35.0:
		return 1
	if val <= 65.0:
		return 2
	return 3

static func update_armor_visuals(parts: Dictionary, armor_lvl: int, helmet_lvl: int) -> void:
	if not parts or parts.is_empty():
		return
	var vest_nodes: Dictionary = parts.get("vest_nodes", {})
	for k in vest_nodes:
		var vn: Node3D = vest_nodes[k] as Node3D
		if vn and is_instance_valid(vn):
			vn.visible = (int(k) == clampi(armor_lvl, 0, 3))
	var helm_nodes: Dictionary = parts.get("helmet_nodes", {})
	for k in helm_nodes:
		var hn: Node3D = helm_nodes[k] as Node3D
		if hn and is_instance_valid(hn):
			hn.visible = (int(k) == clampi(helmet_lvl, 0, 3))
	var hat_grp: Node3D = parts.get("hat_group", null) as Node3D
	if hat_grp and is_instance_valid(hat_grp):
		hat_grp.visible = (helmet_lvl <= 0)

static func _build_armor_visuals(torso: Node3D, head_pivot: Node3D, parts: Dictionary) -> void:
	var vest_nodes: Dictionary = {}
	var helm_nodes: Dictionary = {}

	var kevlar_l1 := _mat(Color(0.14, 0.17, 0.23), 0.10, 0.68, 0.0, "ballistic", 0.40)
	var tac_l2 := _mat(Color(0.22, 0.26, 0.20), 0.12, 0.66, 0.0, "ballistic", 0.45)
	var heavy_l3 := _mat(Color(0.14, 0.15, 0.18), 0.35, 0.48, 0.0, "ballistic", 0.38)
	var steel_trim := _mat(Color(0.28, 0.31, 0.35), 0.72, 0.32)
	var pouch_m := _mat(Color(0.18, 0.21, 0.17), 0.08, 0.74, 0.0, "weave", 0.35)
	var strap_m := _mat(Color(0.08, 0.08, 0.10), 0.10, 0.78)

	# --- Level 1 Vest: Slim Concealable Kevlar Patrol Carrier ---
	var v1 := Node3D.new()
	v1.visible = false
	torso.add_child(v1)
	var v1_rings := [
		{"y": -0.06, "rx": 0.166, "rz_f": 0.118, "rz_b": 0.114, "sq": 0.22},
		{"y":  0.10, "rx": 0.188, "rz_f": 0.134, "rz_b": 0.122, "sq": 0.24},
		{"y":  0.21, "rx": 0.178, "rz_f": 0.124, "rz_b": 0.116, "sq": 0.20}
	]
	v1.add_child(_mesh_part(_loft_mesh("vest_l1_v2", v1_rings, 24, true, true), Vector3.ZERO, kevlar_l1))
	for sx in [-0.11, 0.11]:
		v1.add_child(_mesh_part(_box(Vector3(0.048, 0.020, 0.19)), Vector3(sx, 0.248, 0.0), strap_m, Vector3(-8, 0, sx * -12)))
	v1.add_child(_mesh_part(_box(Vector3(0.10, 0.032, 0.012)), Vector3(0, 0.15, 0.135), strap_m))
	vest_nodes[1] = v1

	# --- Level 2 Vest: Tactical MOLLE Plate Carrier + Triple AR Shingle ---
	var v2 := Node3D.new()
	v2.visible = false
	torso.add_child(v2)
	var v2_rings := [
		{"y": -0.09, "rx": 0.172, "rz_f": 0.122, "rz_b": 0.118, "sq": 0.24},
		{"y":  0.08, "rx": 0.194, "rz_f": 0.140, "rz_b": 0.126, "sq": 0.26},
		{"y":  0.22, "rx": 0.182, "rz_f": 0.126, "rz_b": 0.118, "sq": 0.22}
	]
	v2.add_child(_mesh_part(_loft_mesh("vest_l2_v2", v2_rings, 24, true, true), Vector3.ZERO, tac_l2))
	for sx in [-0.115, 0.115]:
		v2.add_child(_mesh_part(_box(Vector3(0.056, 0.024, 0.20)), Vector3(sx, 0.252, 0.0), tac_l2, Vector3(-8, 0, sx * -12)))
	v2.add_child(_mesh_part(_box(Vector3(0.22, 0.25, 0.026)), Vector3(0, 0.07, 0.136), tac_l2))
	for my in [0.15, 0.09, 0.03]:
		v2.add_child(_mesh_part(_box(Vector3(0.20, 0.014, 0.012)), Vector3(0, my, 0.150), strap_m))
	for px in [-0.070, 0.0, 0.070]:
		v2.add_child(_mesh_part(_box(Vector3(0.055, 0.105, 0.034)), Vector3(px, -0.05, 0.154), pouch_m))
	vest_nodes[2] = v2

	# --- Level 3 Vest: Heavy 6B43 Ballistic Armor + Collar Yoke & Deltoid Guards ---
	var v3 := Node3D.new()
	v3.visible = false
	torso.add_child(v3)
	var v3_rings := [
		{"y": -0.10, "rx": 0.180, "rz_f": 0.130, "rz_b": 0.124, "sq": 0.28},
		{"y":  0.09, "rx": 0.202, "rz_f": 0.148, "rz_b": 0.134, "sq": 0.30},
		{"y":  0.23, "rx": 0.190, "rz_f": 0.132, "rz_b": 0.126, "sq": 0.26}
	]
	v3.add_child(_mesh_part(_loft_mesh("vest_l3_v2", v3_rings, 24, true, true), Vector3.ZERO, heavy_l3))
	v3.add_child(_mesh_part(_box(Vector3(0.23, 0.26, 0.032)), Vector3(0, 0.08, 0.146), steel_trim))
	for sx in [-1.0, 1.0]:
		v3.add_child(_mesh_part(_box(Vector3(0.028, 0.058, 0.14)), Vector3(sx * 0.090, 0.280, -0.01), heavy_l3, Vector3(0, 0, sx * -16)))
		v3.add_child(_mesh_part(_box(Vector3(0.078, 0.032, 0.18)), Vector3(sx * 0.152, 0.250, 0.0), heavy_l3, Vector3(0, 0, sx * -18)))
	v3.add_child(_mesh_part(_box(Vector3(0.17, 0.062, 0.030)), Vector3(0, 0.284, -0.082), heavy_l3, Vector3(14, 0, 0)))
	for px in [-0.076, 0.0, 0.076]:
		v3.add_child(_mesh_part(_box(Vector3(0.060, 0.115, 0.038)), Vector3(px, -0.05, 0.164), pouch_m))
		v3.add_child(_mesh_part(_box(Vector3(0.062, 0.016, 0.041)), Vector3(px, -0.01, 0.166), steel_trim))
	v3.add_child(_mesh_part(_box(Vector3(0.105, 0.030, 0.015)), Vector3(0, 0.18, 0.164), _mat(Color(0.76, 0.61, 0.24), 0.72, 0.30)))
	vest_nodes[3] = v3

	var _helmet_shell := func(key: String, pad: float) -> ArrayMesh:
		var rings := [
			{"y": 0.125, "rx": 0.080 + pad, "rz_f": 0.042,       "rz_b": 0.110 + pad, "z_off": -0.018, "sq": 0.12},
			{"y": 0.166, "rx": 0.084 + pad, "rz_f": 0.090 + pad, "rz_b": 0.114 + pad, "z_off": -0.008, "sq": 0.14},
			{"y": 0.200, "rx": 0.081 + pad, "rz_f": 0.088 + pad, "rz_b": 0.110 + pad, "z_off": -0.006, "sq": 0.14},
			{"y": 0.236, "rx": 0.066 + pad * 0.85, "rz_f": 0.073 + pad * 0.85, "rz_b": 0.090 + pad * 0.85, "z_off": -0.008, "sq": 0.10},
			{"y": 0.260 + pad * 0.65, "rx": 0.028, "rz_f": 0.034, "rz_b": 0.040, "z_off": -0.008, "sq": 0.06}
		]
		return _loft_mesh(key, rings, 24, false, true)

	# --- Level 1 Helmet: Close-Fitting MICH-2001 Open-Face Helmet ---
	var h1 := Node3D.new()
	h1.visible = false
	head_pivot.add_child(h1)
	var h1_shell := _mat(Color(0.32, 0.34, 0.31), 0.16, 0.50, 0.0, "ballistic", 0.30)
	h1.add_child(_mesh_part(_helmet_shell.call("helm_l1_v2", 0.010), Vector3.ZERO, h1_shell))
	for sx in [-1.0, 1.0]:
		h1.add_child(_mesh_part(_box(Vector3(0.013, 0.060, 0.072)), Vector3(sx * 0.086, 0.145, -0.015), strap_m))
		h1.add_child(_mesh_part(_box(Vector3(0.009, 0.092, 0.014)), Vector3(sx * 0.060, 0.098, 0.012), strap_m, Vector3(14, 0, sx * 18)))
	h1.add_child(_mesh_part(_box(Vector3(0.075, 0.012, 0.016)), Vector3(0, 0.052, 0.042), strap_m))
	helm_nodes[1] = h1

	# --- Level 2 Helmet: ACH / PASGT Ballistic Kevlar + NVG Mount ---
	var h2 := Node3D.new()
	h2.visible = false
	head_pivot.add_child(h2)
	var h2_shell := _mat(Color(0.22, 0.26, 0.19), 0.12, 0.64, 0.0, "weave", 0.45)
	h2.add_child(_mesh_part(_helmet_shell.call("helm_l2_v2", 0.014), Vector3.ZERO, h2_shell))
	h2.add_child(_mesh_part(_box(Vector3(0.140, 0.015, 0.044)), Vector3(0, 0.184, 0.094), h2_shell, Vector3(14, 0, 0)))
	h2.add_child(_mesh_part(_box(Vector3(0.034, 0.038, 0.016)), Vector3(0, 0.210, 0.102), steel_trim, Vector3(-16, 0, 0)))
	for sx in [-1.0, 1.0]:
		h2.add_child(_mesh_part(_box(Vector3(0.014, 0.072, 0.084)), Vector3(sx * 0.090, 0.142, -0.018), h2_shell, Vector3(0, 0, sx * -6)))
		h2.add_child(_mesh_part(_box(Vector3(0.009, 0.092, 0.014)), Vector3(sx * 0.062, 0.098, 0.012), strap_m, Vector3(14, 0, sx * 18)))
	helm_nodes[2] = h2

	# --- Level 3 Helmet: Spetsnaz Altyn K6-3 Titanium Helmet & Armored Visor ---
	var h3 := Node3D.new()
	h3.visible = false
	head_pivot.add_child(h3)
	var h3_shell := _mat(Color(0.16, 0.18, 0.21), 0.55, 0.36)
	var h3_visor := _mat(Color(0.21, 0.23, 0.26), 0.65, 0.32)
	var slit_m := _mat(Color(0.02, 0.03, 0.04), 0.88, 0.08)
	h3.add_child(_mesh_part(_helmet_shell.call("helm_l3_v2", 0.019), Vector3.ZERO, h3_shell))
	var visor_rings := [
		{"y": 0.072, "rx": 0.086, "rz_f": 0.110, "rz_b": 0.042, "z_off": 0.008, "sq": 0.24},
		{"y": 0.130, "rx": 0.092, "rz_f": 0.114, "rz_b": 0.048, "z_off": 0.006, "sq": 0.24},
		{"y": 0.182, "rx": 0.088, "rz_f": 0.104, "rz_b": 0.045, "z_off": 0.002, "sq": 0.20}
	]
	h3.add_child(_mesh_part(_loft_mesh("helm_l3_visor_v2", visor_rings, 22, true, true), Vector3.ZERO, h3_visor))
	h3.add_child(_mesh_part(_box(Vector3(0.110, 0.020, 0.024)), Vector3(0, 0.144, 0.112), slit_m))
	h3.add_child(_mesh_part(_box(Vector3(0.124, 0.010, 0.026)), Vector3(0, 0.160, 0.112), steel_trim))
	h3.add_child(_mesh_part(_box(Vector3(0.124, 0.010, 0.026)), Vector3(0, 0.128, 0.112), steel_trim))
	for sx in [-1.0, 1.0]:
		h3.add_child(_mesh_part(_cyl(0.021, 0.021, 0.020, 12), Vector3(sx * 0.094, 0.140, -0.004), steel_trim, Vector3(0, 0, 90)))
	helm_nodes[3] = h3

	parts["vest_nodes"] = vest_nodes
	parts["helmet_nodes"] = helm_nodes

static func build_character_rig(id: String, parent: Node3D) -> Dictionary:
	for child in parent.get_children():
		child.queue_free()
	if Avatar.is_look(id):
		return Avatar.build_rig(id, parent)

	var data := get_data(id)
	var parts := {}
	var skin: Color = data.get("skin_tone", Color(0.64, 0.46, 0.34))
	var hair_col: Color = data.get("hair_tone", Color(0.08, 0.07, 0.06))
	var primary: Color = data["color_primary"]
	var secondary: Color = data["color_secondary"]
	var torso_mat := _fabric_mat(id, primary, secondary)
	var is_athlete := (id == "lake_city_athlete")
	var is_nawab := (id == "nawab_e_bhopal")
	var is_poet := (id == "poetic_lyricist")
	var is_comedy := (id == "comedy_king")

	# Pelvis pivot (world y = 0.91m -> 1.80m human proportion)
	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, PELVIS_STAND_Y, 0)
	parent.add_child(pelvis)
	parts["pelvis"] = pelvis

	var pant_col := Color(0.15, 0.15, 0.17) if is_comedy else (Color(0.82, 0.78, 0.69) if is_poet else (Color(0.16, 0.17, 0.22) if is_nawab else primary.darkened(0.18)))
	var pelvis_rings := [
		{"y": -0.065, "rx": 0.138, "rz_f": 0.088, "rz_b": 0.098, "sq": 0.10},
		{"y":  0.015, "rx": 0.148, "rz_f": 0.096, "rz_b": 0.102, "sq": 0.14},
		{"y":  0.085, "rx": 0.146, "rz_f": 0.095, "rz_b": 0.098, "sq": 0.14}
	]
	pelvis.add_child(_mesh_part(_loft_mesh("pelvis_v2", pelvis_rings, 24, true, true), Vector3.ZERO, _cloth_mat(pant_col)))

	# Torso pivot relative to pelvis (world y = 1.20m)
	var torso := Node3D.new()
	torso.position = Vector3(0, TORSO_OFFSET_Y, 0)
	pelvis.add_child(torso)
	parts["torso"] = torso

	torso.add_child(_mesh_part(_build_anatomical_torso_mesh(id), Vector3.ZERO, torso_mat))

	# Tailored collar per outfit
	if is_nawab:
		torso.add_child(_mesh_part(_cyl(0.064, 0.070, 0.056, 20), Vector3(0, 0.312, -0.002), _cloth_mat(primary)))
		torso.add_child(_mesh_part(_cyl(0.066, 0.067, 0.012, 20), Vector3(0, 0.336, -0.002), _mat(secondary, 0.78, 0.26)))
	elif is_poet:
		torso.add_child(_mesh_part(_cyl(0.063, 0.069, 0.050, 20), Vector3(0, 0.308, -0.002), _cloth_mat(primary)))
		torso.add_child(_mesh_part(_cyl(0.064, 0.066, 0.010, 20), Vector3(0, 0.329, -0.002), _mat(Color(0.76, 0.62, 0.26), 0.35, 0.45)))
	elif is_athlete:
		torso.add_child(_mesh_part(_cyl(0.065, 0.071, 0.055, 20), Vector3(0, 0.312, -0.002), _cloth_mat(primary)))
		torso.add_child(_mesh_part(_cyl(0.066, 0.067, 0.010, 20), Vector3(0, 0.335, -0.002), _mat(secondary, 0.20, 0.45)))
	else:
		torso.add_child(_mesh_part(_cyl(0.062, 0.068, 0.038, 20), Vector3(0, 0.305, -0.002), _cloth_mat(Color(0.86, 0.85, 0.82))))

	# Contoured lofted waist belt matching exact torso waist squircle
	var belt_col := Color(0.42, 0.08, 0.11) if is_nawab else (Color(0.28, 0.16, 0.09) if is_poet else Color(0.11, 0.10, 0.09))
	var belt_rings := [
		{"y": -0.245, "rx": 0.149, "rz_f": 0.096, "rz_b": 0.098, "sq": 0.14},
		{"y": -0.205, "rx": 0.147, "rz_f": 0.095, "rz_b": 0.096, "sq": 0.14}
	]
	torso.add_child(_mesh_part(_loft_mesh("waist_belt_v2", belt_rings, 24, true, true), Vector3.ZERO, _leather_mat(belt_col)))
	torso.add_child(_mesh_part(_box(Vector3(0.048, 0.038, 0.014)), Vector3(0, -0.225, 0.096), _mat(Color(0.78, 0.65, 0.24), 0.85, 0.24)))
	for sx in [-1.0, 1.0]:
		torso.add_child(_mesh_part(_box(Vector3(0.026, 0.060, 0.052)), Vector3(sx * 0.152, -0.23, 0.012), _leather_mat(Color(0.12, 0.12, 0.13))))

	_build_backpack(id, data, torso)

	# Head + Neck attached cleanly at top of trapezius (world y = 1.54m)
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, 0.34, 0)
	torso.add_child(head_pivot)
	parts["head"] = head_pivot

	var jaw_w := 1.03 if is_nawab else (0.97 if is_poet else (1.00 if is_comedy else 0.99))
	var brow_s := 1.12 if is_nawab else (1.08 if is_poet else 0.96)
	var head_mesh := _build_human_head_mesh("head_v2_" + id, jaw_w, brow_s)
	head_pivot.add_child(_mesh_part(head_mesh, Vector3.ZERO, _build_head_skin_mat(id, skin, hair_col)))

	var ear_mat := _skin_mat(skin.darkened(0.06))
	var ear_inner := _skin_mat(skin.darkened(0.18))
	for side in [-1.0, 1.0]:
		head_pivot.add_child(_mesh_part(_sphere(0.021, 12), Vector3(side * 0.074, 0.134, -0.008), ear_mat, Vector3(-10, side * -18, 0), Vector3(0.32, 1.02, 0.66)))
		head_pivot.add_child(_mesh_part(_sphere(0.011, 10), Vector3(side * 0.076, 0.132, -0.006), ear_inner, Vector3(-10, side * -18, 0), Vector3(0.24, 0.82, 0.48)))

	var sclera_m := _mat(Color(0.89, 0.87, 0.84), 0.0, 0.25)
	var iris_m := _mat(Color(0.14, 0.08, 0.05), 0.12, 0.16)
	var pupil_m := _mat(Color(0.02, 0.02, 0.02), 0.2, 0.10)
	var lid_m := _skin_mat(skin.darkened(0.14))
	var brow_m := _hair_mat(hair_col)
	for side in [-1.0, 1.0]:
		var ex: float = side * 0.029
		var ey := 0.144
		var ez := 0.074
		head_pivot.add_child(_mesh_part(_sphere(0.0126, 14), Vector3(ex, ey, ez), sclera_m, Vector3.ZERO, Vector3(1.12, 0.84, 0.82)))
		head_pivot.add_child(_mesh_part(_sphere(0.0068, 12), Vector3(ex, ey, ez + 0.0068), iris_m, Vector3.ZERO, Vector3(1.0, 1.0, 0.55)))
		head_pivot.add_child(_mesh_part(_sphere(0.0032, 8), Vector3(ex, ey, ez + 0.0098), pupil_m))
		head_pivot.add_child(_mesh_part(_capsule(0.0038, 0.022, 10), Vector3(ex, ey + 0.0064, ez + 0.0064), lid_m, Vector3(12, side * -14, 90 - side * 5)))
		head_pivot.add_child(_mesh_part(_capsule(0.0036, 0.027, 10), Vector3(ex, ey + 0.0180, ez + 0.0122), brow_m, Vector3(0, side * -12, 90 - side * 7)))
	# Sculpted nose (bridge, tip, nostril wings) and lips: real 3D features
	# instead of painted shading.
	var nose_m := _skin_mat(skin.lightened(0.02))
	var nostril_m := _skin_mat(skin.darkened(0.10))
	head_pivot.add_child(_mesh_part(_sphere(0.0105, 12), Vector3(0, 0.114, 0.083), nose_m, Vector3(-14, 0, 0), Vector3(0.78, 2.3, 0.95)))
	head_pivot.add_child(_mesh_part(_sphere(0.0112, 12), Vector3(0, 0.094, 0.0905), nose_m, Vector3.ZERO, Vector3(1.0, 0.88, 0.95)))
	for side2 in [-1.0, 1.0]:
		head_pivot.add_child(_mesh_part(_sphere(0.0078, 10), Vector3(side2 * 0.0105, 0.0905, 0.084), nostril_m, Vector3.ZERO, Vector3(1.0, 0.8, 0.9)))
	var lip_m := _skin_mat(skin.lerp(Color(0.52, 0.22, 0.21), 0.52))
	head_pivot.add_child(_mesh_part(_capsule(0.0046, 0.032, 10), Vector3(0, 0.0735, 0.0845), lip_m, Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.75)))
	head_pivot.add_child(_mesh_part(_capsule(0.0052, 0.028, 10), Vector3(0, 0.0655, 0.083), lip_m, Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.8)))

	# Arms tucked neatly onto rounded clavicle/shoulder socket (x = +/- 0.175)
	var sleeve_col := primary
	var trim_col := secondary
	var l_arm_dict := _build_arm_limb(Vector3(-0.175, 0.206, -0.004), sleeve_col, trim_col, skin, is_athlete, -1.0, id)
	torso.add_child(l_arm_dict["shoulder"])
	parts["left_arm"] = l_arm_dict["shoulder"]
	parts["left_elbow"] = l_arm_dict["elbow"]

	var r_arm_dict := _build_arm_limb(Vector3(0.175, 0.206, -0.004), sleeve_col, trim_col, skin, is_athlete, 1.0, id)
	torso.add_child(r_arm_dict["shoulder"])
	parts["right_arm"] = r_arm_dict["shoulder"]
	parts["right_elbow"] = r_arm_dict["elbow"]

	var shoe_col := Color(0.11, 0.19, 0.13) if is_athlete else (Color(0.42, 0.21, 0.10) if is_poet else (Color(0.08, 0.08, 0.10) if is_nawab else Color(0.22, 0.12, 0.12)))
	var l_leg_dict := _build_leg_limb(Vector3(-0.088, -0.02, 0), pant_col, secondary, shoe_col, is_athlete, id)
	pelvis.add_child(l_leg_dict["hip"])
	parts["left_leg"] = l_leg_dict["hip"]
	parts["left_knee"] = l_leg_dict["knee"]
	parts["left_ankle"] = l_leg_dict["ankle"]

	var r_leg_dict := _build_leg_limb(Vector3(0.088, -0.02, 0), pant_col, secondary, shoe_col, is_athlete, id)
	pelvis.add_child(r_leg_dict["hip"])
	parts["right_leg"] = r_leg_dict["hip"]
	parts["right_knee"] = r_leg_dict["knee"]
	parts["right_ankle"] = r_leg_dict["ankle"]

	var hat_group := Node3D.new()
	hat_group.name = "HatGroup"
	head_pivot.add_child(hat_group)
	parts["hat_group"] = hat_group

	_build_headwear(id, data, head_pivot, hat_group)
	_build_torso_extras(id, data, torso)
	_build_armor_visuals(torso, head_pivot, parts)

	var weapon_mount := Node3D.new()
	weapon_mount.position = Vector3(0.0, -0.285, 0.036)
	r_arm_dict["elbow"].add_child(weapon_mount)
	parts["weapon_mount"] = weapon_mount

	return parts

static func _build_scalp_hair(id: String, receded: bool = false) -> ArrayMesh:
	var key := "hair_scalp_v2_" + id
	var front_z := 0.064 if receded else 0.084
	var rings := [
		{"y": 0.078, "rx": 0.058, "rz_f": -0.025, "rz_b": 0.078, "z_off": -0.008, "sq": 0.06},
		{"y": 0.125, "rx": 0.075, "rz_f": -0.015, "rz_b": 0.103, "z_off": -0.008, "sq": 0.08},
		{"y": 0.165, "rx": 0.079, "rz_f": 0.044,  "rz_b": 0.107, "z_off": -0.006, "sq": 0.10},
		{"y": 0.198, "rx": 0.077, "rz_f": front_z, "rz_b": 0.104, "z_off": -0.006, "sq": 0.10},
		{"y": 0.232, "rx": 0.063, "rz_f": 0.073,  "rz_b": 0.088, "z_off": -0.007, "sq": 0.08},
		{"y": 0.256, "rx": 0.026, "rz_f": 0.034,  "rz_b": 0.040, "z_off": -0.007, "sq": 0.04}
	]
	return _loft_mesh(key, rings, 24, false, true)

static func _build_headwear(id: String, data: Dictionary, head_pivot: Node3D, hat_group: Node3D = null) -> void:
	var hat_target: Node3D = hat_group if hat_group != null else head_pivot
	var hair_col: Color = data.get("hair_tone", Color(0.08, 0.07, 0.06))
	var hair_m := _hair_mat(hair_col)

	match data["accessory"]:
		"shades":
			var gold_m := _mat(data["color_secondary"], 0.88, 0.22)
			var ruby_m := _mat(Color(0.62, 0.08, 0.12), 0.35, 0.22, 0.18)
			var lens_m := _mat(Color(0.05, 0.07, 0.11, 0.92), 0.78, 0.08)
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, false), Vector3.ZERO, hair_m))

			var cap_rings := [
				{"y": 0.195, "rx": 0.081, "rz_f": 0.094, "rz_b": 0.107, "z_off": -0.005, "sq": 0.14},
				{"y": 0.250, "rx": 0.075, "rz_f": 0.087, "rz_b": 0.101, "z_off": -0.006, "sq": 0.14},
				{"y": 0.278, "rx": 0.046, "rz_f": 0.056, "rz_b": 0.066, "z_off": -0.006, "sq": 0.10}
			]
			hat_target.add_child(_mesh_part(_loft_mesh("nawab_cap_v2", cap_rings, 22, true, true), Vector3.ZERO, _cloth_mat(data["color_primary"])))
			hat_target.add_child(_mesh_part(_cyl(0.080, 0.082, 0.015, 22), Vector3(0, 0.205, -0.005), gold_m, Vector3.ZERO, Vector3(1.0, 1.0, 1.15)))
			hat_target.add_child(_mesh_part(_box(Vector3(0.020, 0.024, 0.012)), Vector3(0, 0.232, 0.092), gold_m))
			hat_target.add_child(_mesh_part(_sphere(0.0065, 10), Vector3(0, 0.232, 0.100), ruby_m))
			hat_target.add_child(_mesh_part(_cyl(0.003, 0.011, 0.048, 8), Vector3(0, 0.266, 0.088), gold_m, Vector3(-16, 0, 0)))

			for side in [-1.0, 1.0]:
				head_pivot.add_child(_mesh_part(_cyl(0.021, 0.017, 0.005, 16), Vector3(side * 0.029, 0.142, 0.088), lens_m, Vector3(90, 0, side * -6)))
				head_pivot.add_child(_mesh_part(_cyl(0.023, 0.019, 0.003, 16), Vector3(side * 0.029, 0.142, 0.086), gold_m, Vector3(90, 0, side * -6)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.004, 0.004, 0.090)), Vector3(side * 0.068, 0.146, 0.042), gold_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.026, 0.004, 0.005)), Vector3(0, 0.152, 0.090), gold_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.018, 0.004, 0.005)), Vector3(0, 0.143, 0.090), gold_m))

		"shawl":
			var frame_m := _mat(Color(0.24, 0.15, 0.09), 0.55, 0.28)
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, true), Vector3.ZERO, hair_m))
			for side in [-1.0, 1.0]:
				var rim := TorusMesh.new()
				rim.inner_radius = 0.0155
				rim.outer_radius = 0.0190
				head_pivot.add_child(_mesh_part(rim, Vector3(side * 0.029, 0.144, 0.087), frame_m, Vector3(90, 0, 0)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.004, 0.004, 0.088)), Vector3(side * 0.068, 0.146, 0.042), frame_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.018, 0.004, 0.005)), Vector3(0, 0.145, 0.088), frame_m))

		"mustache":
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, false), Vector3.ZERO, hair_m))
			# Signature curled handlebar mustache hugging upper lip cleanly
			head_pivot.add_child(_mesh_part(_capsule(0.0065, 0.030, 10), Vector3(0, 0.081, 0.090), hair_m, Vector3(0, 0, 90)))
			for side in [-1.0, 1.0]:
				head_pivot.add_child(_mesh_part(_capsule(0.0048, 0.024, 10), Vector3(side * 0.022, 0.084, 0.085), hair_m, Vector3(0, side * -26, side * 50)))
			var topi_rings := [
				{"y": 0.180, "rx": 0.079, "rz_f": 0.092, "rz_b": 0.105, "z_off": -0.005, "sq": 0.12},
				{"y": 0.232, "rx": 0.074, "rz_f": 0.085, "rz_b": 0.098, "z_off": -0.005, "sq": 0.12},
				{"y": 0.250, "rx": 0.055, "rz_f": 0.065, "rz_b": 0.075, "z_off": -0.005, "sq": 0.10}
			]
			hat_target.add_child(_mesh_part(_loft_mesh("comedy_topi_v3", topi_rings, 22, true, true), Vector3.ZERO, _cloth_mat(Color(0.88, 0.86, 0.80)), Vector3(-4, 0, 3)))
			hat_target.add_child(_mesh_part(_cyl(0.078, 0.080, 0.015, 22), Vector3(0, 0.190, -0.005), _cloth_mat(data["color_secondary"]), Vector3(-4, 0, 3), Vector3(1.0, 1.0, 1.15)))

		"hockey_stick":
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, false), Vector3.ZERO, hair_m))
			hat_target.add_child(_mesh_part(_capsule(0.032, 0.088, 12), Vector3(0, 0.236, 0.002), hair_m, Vector3(84, 0, 0), Vector3(1.42, 1.0, 0.50)))
			hat_target.add_child(_mesh_part(_cyl(0.081, 0.081, 0.022, 22), Vector3(0, 0.184, -0.004), _cloth_mat(data["color_primary"]), Vector3(-8, 0, 0), Vector3(1.0, 1.0, 1.15)))
			hat_target.add_child(_mesh_part(_cyl(0.082, 0.082, 0.007, 22), Vector3(0, 0.184, -0.004), _mat(data["color_secondary"], 0.15, 0.5), Vector3(-8, 0, 0), Vector3(1.0, 1.0, 1.15)))

static func _build_torso_extras(id: String, data: Dictionary, torso: Node3D) -> void:
	match data["accessory"]:
		"shawl":
			var gold_b := _mat(Color(0.76, 0.62, 0.24), 0.35, 0.45)
			var kurta_m := _cloth_mat(data["color_primary"], 0.88)
			# Curved open-front pleated chikankari kurta lower hem
			torso.add_child(_mesh_part(_build_open_skirt_mesh("poet_skirt_v2", -0.43, -0.22, false), Vector3.ZERO, kurta_m))
			torso.add_child(_mesh_part(_build_open_skirt_mesh("poet_skirt_trim_v2", -0.43, -0.22, true), Vector3.ZERO, gold_b))
			# Soft shoulder cloth fold hugging left trapezius smoothly (front/back sash painted directly on torso garment texture)
			torso.add_child(_mesh_part(_capsule(0.034, 0.13, 14), Vector3(-0.105, 0.255, 0.002), _cloth_mat(data["color_secondary"], 0.90), Vector3(90, 0, 12), Vector3(1.3, 1.0, 0.52)))
			torso.add_child(_mesh_part(_cyl(0.0055, 0.0055, 0.085, 8), Vector3(0.092, 0.11, 0.120), _mat(Color(0.80, 0.66, 0.22), 0.85, 0.22), Vector3(0, 0, 8)))

		"hockey_stick":
			var gold_a := _mat(data["color_secondary"], 0.22, 0.48)
			torso.add_child(_mesh_part(_cyl(0.020, 0.020, 0.010, 12), Vector3(0.095, 0.18, 0.118), _mat(Color(0.84, 0.68, 0.22), 0.88, 0.22), Vector3(90, 0, 0)))

			var stick := Node3D.new()
			stick.position = Vector3(0.04, 0.04, -0.268)
			stick.rotation_degrees = Vector3(0, 0, -28)
			stick.add_child(_mesh_part(_cyl(0.015, 0.015, 0.84, 10), Vector3(0, 0.04, 0), _mat(Color(0.14, 0.15, 0.16), 0.25, 0.42)))
			stick.add_child(_mesh_part(_cyl(0.017, 0.017, 0.23, 10), Vector3(0, 0.33, 0), gold_a))
			stick.add_child(_mesh_part(_box(Vector3(0.125, 0.042, 0.024)), Vector3(0.058, -0.38, 0), _mat(Color(0.10, 0.10, 0.12), 0.2, 0.45), Vector3(0, 0, -18)))
			torso.add_child(stick)

	if id == "nawab_e_bhopal":
		var coat_mat := _cloth_mat(data["color_primary"], 0.80)
		var gold_trim := _mat(data["color_secondary"], 0.84, 0.24)
		var crimson_silk := _cloth_mat(Color(0.48, 0.08, 0.11), 0.72)
		# Curved open-front pleated sherwani lower coat hem
		torso.add_child(_mesh_part(_build_open_skirt_mesh("nawab_skirt_v2", -0.45, -0.22, false), Vector3.ZERO, coat_mat))
		torso.add_child(_mesh_part(_build_open_skirt_mesh("nawab_skirt_trim_v2", -0.45, -0.22, true), Vector3.ZERO, gold_trim))
		for side in [-1.0, 1.0]:
			torso.add_child(_mesh_part(_box(Vector3(0.075, 0.014, 0.062)), Vector3(side * 0.138, 0.255, -0.002), gold_trim, Vector3(0, 0, side * -14)))
		for by in [0.18, 0.09, 0.00, -0.09, -0.18]:
			torso.add_child(_mesh_part(_sphere(0.009, 10), Vector3(0, by, 0.118 - absf(by) * 0.04), gold_trim))
		torso.add_child(_mesh_part(_box(Vector3(0.042, 0.15, 0.020)), Vector3(-0.145, -0.32, 0.064), crimson_silk, Vector3(0, 0, 8)))
		torso.add_child(_mesh_part(_box(Vector3(0.044, 0.016, 0.022)), Vector3(-0.154, -0.39, 0.064), gold_trim, Vector3(0, 0, 8)))

	if id == "comedy_king":
		var brass_btn := _mat(Color(0.80, 0.66, 0.26), 0.78, 0.28)
		for by in [-0.01, -0.09, -0.17]:
			torso.add_child(_mesh_part(_sphere(0.0075, 8), Vector3(0, by, 0.106), brass_btn))

static func build_weapon_mesh(weapon_id: String) -> Node3D:
	# Detailed models live in weapon_models.gd (merged meshes, same MuzzlePoint).
	return WeaponModels.build(weapon_id)

static func build_weapon_set(mount: Node3D) -> Dictionary:
	var nodes := {}
	var supp_mat := _mat(Color(0.07, 0.07, 0.09), 0.85, 0.25)
	var rdot_mat := _mat(Color(0.10, 0.11, 0.13), 0.80, 0.30)
	var rdot_lens := _mat(Color(0.15, 0.85, 1.0), 0.9, 0.1, 1.4)
	for key in ["assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg"]:
		var w_node: Node3D = build_weapon_mesh(key)
		var mpt: Node3D = w_node.get_node_or_null("MuzzlePoint")
		if mpt and key != "shotgun":
			var supp := _mesh_part(_cyl(0.022, 0.022, 0.18, 10), mpt.position + Vector3(0, 0, 0.06), supp_mat, Vector3(90, 0, 0))
			supp.name = "SuppressorMesh"
			supp.visible = false
			w_node.add_child(supp)
		var rdot := _mesh_part(_box(Vector3(0.036, 0.038, 0.068)), Vector3(0, 0.074, 0.14), rdot_mat)
		rdot.name = "RedDotMesh"
		rdot.visible = false
		var rglass := _mesh_part(_box(Vector3(0.024, 0.022, 0.008)), Vector3(0, 0.012, 0.0), rdot_lens)
		rdot.add_child(rglass)
		w_node.add_child(rdot)
		nodes[key] = w_node
		mount.add_child(w_node)
		w_node.visible = false
	return nodes

static func build_parachute_rig(id: String) -> Node3D:
	# Continuous ram-air wing in parachute_model.gd (same CanopyPivot contract).
	var data := get_data(id)
	return ParachuteModel.build(data["color_primary"], data["color_secondary"])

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
	if w_mount:
		w_mount.transform = Transform3D(Basis.IDENTITY, HAND_PT) # _apply_hold may have moved it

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
			pelvis.position = Vector3(0.0, 0.40 + sin(idle_time * 2.5) * 0.04, 0.0)
			pelvis.rotation = Vector3(lerpf(pelvis.rotation.x, swim_pitch, 0.2), sin(phase) * (0.14 if moving else 0.0), 0.0)
		if torso:
			torso.position = Vector3(0.0, TORSO_OFFSET_Y, 0.0)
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
			pelvis.position = Vector3(0.0, 0.36, 0.0)
			pelvis.rotation = Vector3(deg_to_rad(46.0), 0.0, 0.0)
		if torso:
			torso.position = Vector3(0.0, TORSO_OFFSET_Y, 0.0)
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
			if model_root:
				model_root.position.y = 0.0
			var sway: float = sin(idle_time * 2.8) * 0.06
			var pull_l: float = clampf(-strafe_x, 0.0, 1.0) * deg_to_rad(24.0)
			var pull_r: float = clampf(strafe_x, 0.0, 1.0) * deg_to_rad(24.0)
			if pelvis:
				pelvis.position = Vector3(0.0, PELVIS_STAND_Y, 0.0)
				pelvis.rotation = Vector3(deg_to_rad(-5.0), 0.0, sway * 0.5)
			if torso:
				torso.position = Vector3(0.0, TORSO_OFFSET_Y, 0.0)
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
			var dive_tuck: float = clampf(speed_ratio, 0.0, 1.0)
			var flutter: float = sin(idle_time * 10.5) * 0.07
			if model_root:
				model_root.position.y = 0.0
			if pelvis:
				pelvis.position = Vector3(0.0, 0.95, 0.0)
				pelvis.rotation = Vector3(deg_to_rad(lerpf(66.0, 82.0, dive_tuck)), 0.0, clampf(strafe_x * 0.22, -0.35, 0.35))
			if torso:
				torso.position = Vector3(0.0, TORSO_OFFSET_Y, 0.0)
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
			pelvis.position = Vector3(0, 0.46, 0)
			pelvis.rotation = Vector3(deg_to_rad(-6.0), 0.0, 0.0)
		if torso:
			torso.position = Vector3(0, TORSO_OFFSET_Y, 0)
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
			pelvis.position = Vector3(lerpf(pelvis.position.x, -lean * 0.04, 0.22), lerpf(pelvis.position.y, 0.20, 0.28), 0.0)
			pelvis.rotation = Vector3(lerpf(pelvis.rotation.x, p_pitch, 0.28), lerpf(pelvis.rotation.y, 0.0, 0.2), lerpf(pelvis.rotation.z, prone_roll, 0.24))
		if torso:
			torso.position = Vector3(lerpf(torso.position.x, -lean * 0.06, 0.24), TORSO_OFFSET_Y, 0.0)
			var pr_arch: float = deg_to_rad(-24.0) + sin(idle_time * 2.0) * 0.015
			torso.rotation = Vector3(lerpf(torso.rotation.x, pr_arch, 0.24), clampf(aim_yaw_rel * 0.28, -0.38, 0.38), lean * deg_to_rad(14.0))
		if head:
			var pr_hy: float = clampf(h_yaw_src * 0.62, -0.85, 0.85)
			var pr_hp: float = deg_to_rad(-48.0) - clampf(h_pitch_src * 0.48, -0.40, 0.40) + reload_dip * 0.6 + head_impulse_x
			head.rotation.x = lerpf(head.rotation.x, pr_hp, 0.28)
			head.rotation.y = lerpf(head.rotation.y, pr_hy, 0.28)
			head.rotation.z = lerpf(head.rotation.z, -lean * deg_to_rad(10.0) - crawl * 0.06, 0.26)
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
		_apply_hold(parts, model_root, armed, aim_yaw_rel, aim_pitch, scoped, 0.0, equip_frac, reload_frac, true)
		return

	if sitting:
		if model_root:
			model_root.position.y = lerpf(model_root.position.y, 0.0, 0.25)
			model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 0.25)
		var breath: float = sin(idle_time * 1.9) * 0.015
		if pelvis:
			pelvis.position = Vector3(lerpf(pelvis.position.x, -lean * 0.04, 0.22), lerpf(pelvis.position.y, 0.24, 0.24), 0.0)
			pelvis.rotation = Vector3(lerpf(pelvis.rotation.x, deg_to_rad(-14.0), 0.22), lerpf(pelvis.rotation.y, 0.0, 0.2), lerpf(pelvis.rotation.z, -lean * deg_to_rad(5.0), 0.22))
		if torso:
			torso.position = Vector3(lerpf(torso.position.x, -lean * 0.12, 0.24), TORSO_OFFSET_Y, 0.0)
			var sit_torso_yaw: float = clampf(aim_yaw_rel * 0.45 + (h_yaw_src - aim_yaw_rel) * 0.24, -0.68, 0.68)
			torso.rotation = Vector3(lerpf(torso.rotation.x, deg_to_rad(14.0) + breath, 0.22), sit_torso_yaw, lean * deg_to_rad(16.0))
		if head:
			var sit_hy: float = clampf(h_yaw_src * 0.78, -1.10, 1.10)
			var sit_hp: float = -clampf(h_pitch_src * 0.62, -0.55, 0.55) - deg_to_rad(6.0) + reload_dip + head_impulse_x
			head.rotation.x = lerpf(head.rotation.x, sit_hp, 0.28)
			head.rotation.y = lerpf(head.rotation.y, sit_hy, 0.28)
			head.rotation.z = lerpf(head.rotation.z, -lean * deg_to_rad(7.0), 0.26)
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
		_apply_hold(parts, model_root, armed, aim_yaw_rel, aim_pitch, scoped, 0.0, equip_frac, reload_frac, false)
		return

	# Standing / Walking / Running / Crouching / Jumping / Turning / Leaning
	if model_root:
		model_root.position.y = lerpf(model_root.position.y, 0.0, 0.25)
		model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 0.25)

	var sprint_blend: float = clampf((speed_ratio - 1.05) / 0.60, 0.0, 1.0)
	var walk_blend: float = clampf(speed_ratio, 0.0, 1.0) if moving else 0.0
	var lean_dip: float = absf(lean) * 0.045
	var base_hip_y: float = (0.58 if crouching else PELVIS_STAND_Y) - lean_dip
	var bob_y: float = 0.0
	if airborne:
		bob_y = 0.03
	elif moving:
		bob_y = absf(sin(phase)) * (0.055 if sprint_blend > 0.3 else 0.024)
	else:
		bob_y = sin(idle_time * 2.1) * 0.008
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
		var breath_x: float = sin(idle_time * 2.1) * 0.014 if (not moving and not airborne) else 0.0
		var look_follow_yaw: float = (h_yaw_src - aim_yaw_rel) * 0.28
		var torso_yaw: float = clampf(aim_yaw_rel * 0.50 + look_follow_yaw + turn_lead * 0.65 + float(parts.get("_blade", 0.0)), -0.78, 0.78) - twist_pelvis * 0.75
		torso.position.x = lerpf(torso.position.x, -lean * 0.14, 0.26)
		torso.position.y = TORSO_OFFSET_Y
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
	var knee_crouch: float = deg_to_rad(88.0) if crouching else deg_to_rad(4.0)
	var stance_splay: float = deg_to_rad(4.8) if (absf(lean) > 0.1 or not moving) else deg_to_rad(2.0)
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
		l_leg.rotation.x = lerpf(l_leg.rotation.x, hip_crouch - swing, 0.34)
		l_leg.rotation.y = lerpf(l_leg.rotation.y, 0.0, 0.30)
		l_leg.rotation.z = lerpf(l_leg.rotation.z, -stance_splay * 0.5, 0.28)
		r_leg.rotation.x = lerpf(r_leg.rotation.x, hip_crouch + swing, 0.34)
		r_leg.rotation.y = lerpf(r_leg.rotation.y, 0.0, 0.30)
		r_leg.rotation.z = lerpf(r_leg.rotation.z, stance_splay * 0.5, 0.28)
		var lk_flex: float = clampf(knee_crouch + (maxf(0.0, cos(phase) * 0.55 - sin(phase) * 0.35)) * lerpf(0.65, 1.15, sprint_blend) * walk_blend, 0.04, 1.75)
		var rk_flex: float = clampf(knee_crouch + (maxf(0.0, -cos(phase) * 0.55 + sin(phase) * 0.35)) * lerpf(0.65, 1.15, sprint_blend) * walk_blend, 0.04, 1.75)
		if l_knee:
			l_knee.rotation.x = lerpf(l_knee.rotation.x, lk_flex, 0.36)
		if r_knee:
			r_knee.rotation.x = lerpf(r_knee.rotation.x, rk_flex, 0.36)
		if l_ank:
			l_ank.rotation.x = lerpf(l_ank.rotation.x, clampf(-(l_leg.rotation.x + lk_flex) * 0.45, -0.55, 0.45), 0.34)
		if r_ank:
			r_ank.rotation.x = lerpf(r_ank.rotation.x, clampf(-(r_leg.rotation.x + rk_flex) * 0.45, -0.55, 0.45), 0.34)

		if armed:
			var aim_shoulder_x: float = deg_to_rad(-36.0 if scoped else -22.0) - clampf(aim_pitch * 0.55, -0.5, 0.5)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, aim_shoulder_x + swing * 0.07, 0.32)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, arm_yaw_aim, 0.30)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, 0.0, 0.30)
			l_arm.rotation.x = lerpf(l_arm.rotation.x, deg_to_rad(-34.0) - swing * 0.07 - clampf(aim_pitch * 0.4, -0.4, 0.4), 0.32)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, deg_to_rad(-26.0) + arm_yaw_aim, 0.30)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-14.0), 0.30)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-95.0 if scoped else -72.0), 0.25)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-82.0), 0.25)
		else:
			l_arm.rotation.x = lerpf(l_arm.rotation.x, swing * 0.78, 0.32)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, 0.0, 0.28)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-10.0), 0.28)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, -swing * 0.78, 0.32)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, 0.0, 0.28)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, deg_to_rad(10.0), 0.28)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-28.0) - sprint_blend * deg_to_rad(56.0) - maxf(0.0, -swing) * 0.35, 0.28)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-28.0) - sprint_blend * deg_to_rad(56.0) - maxf(0.0, swing) * 0.35, 0.28)
	else:
		var t_shuffle: float = clampf(absf(turn_rate) / 4.0, 0.0, 1.0)
		var step_osc: float = sin(phase) * 0.26 * t_shuffle
		var l_lean_hip: float = deg_to_rad(-16.0) * maxf(0.0, lean)
		var r_lean_hip: float = deg_to_rad(-16.0) * maxf(0.0, -lean)
		var l_lean_knee: float = deg_to_rad(26.0) * maxf(0.0, lean)
		var r_lean_knee: float = deg_to_rad(26.0) * maxf(0.0, -lean)
		l_leg.rotation.x = lerpf(l_leg.rotation.x, hip_crouch + l_lean_hip - step_osc, 0.24)
		r_leg.rotation.x = lerpf(r_leg.rotation.x, hip_crouch + r_lean_hip + step_osc, 0.24)
		l_leg.rotation.z = lerpf(l_leg.rotation.z, -stance_splay - absf(lean) * 0.06, 0.22)
		r_leg.rotation.z = lerpf(r_leg.rotation.z, stance_splay + absf(lean) * 0.06, 0.22)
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
			r_arm.rotation.z = lerpf(r_arm.rotation.z, deg_to_rad(6.0), 0.26)
			l_arm.rotation.x = lerpf(l_arm.rotation.x, deg_to_rad(-32.0) - clampf(aim_pitch * 0.4, -0.4, 0.4), 0.26)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, deg_to_rad(-26.0) + arm_yaw_aim, 0.26)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-14.0), 0.26)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-98.0 if scoped else -72.0), 0.26)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-82.0), 0.26)
		else:
			var sw: float = sin(idle_time * 1.6) * 0.030
			l_arm.rotation.x = lerpf(l_arm.rotation.x, deg_to_rad(-4.0) + sw, 0.2)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, 0.0, 0.2)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-10.0), 0.2)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, deg_to_rad(-4.0) - sw, 0.2)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, 0.0, 0.2)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, deg_to_rad(10.0), 0.2)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-18.0), 0.2)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-18.0), 0.2)

	if w_mount and is_instance_valid(w_mount):
		if armed:
			var sum_x: float = (pelvis.rotation.x if pelvis else 0.0) + (torso.rotation.x if torso else 0.0) + r_arm.rotation.x + (r_elb.rotation.x if r_elb else 0.0)
			w_mount.rotation.x = -sum_x + deg_to_rad(36.0 * clampf(equip_frac, 0.0, 1.0)) - clampf(aim_pitch * 0.35, -0.45, 0.45)
		else:
			w_mount.rotation.x = 0.0
	_apply_hold(parts, model_root, armed, aim_yaw_rel, aim_pitch, scoped, 0.0 if airborne else sprint_blend * walk_blend, equip_frac, reload_frac, false)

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

# ---------------------------------------------------------------------------
# Per-weapon holding pose.
# The gun sits in an "aim frame" at the right shoulder (model-space yaw = aim,
# pitch = aim pitch). Each hand gets a target palm position AND orientation in
# gun space; two-bone IK brings the wrist there and the wrist joint turns the
# hand so it wraps the part it holds:
#   right hand  palm on the right side of the pistol grip, fingers curling
#               down-forward round its front, thumb over the top
#   left hand   long guns: palm up under the handguard/pump, fingers along it;
#               pistol: palm on the left side of the grip over the right fingers
# Gun-local points match weapon_models.gd (z along the barrel, y up).
#   butt   stock butt-pad centre, set into the shoulder pocket
#   grip   pistol-grip centre
#   sup    support rail [palm y, z_near, z_far]; sx = palm x
#   mag    where the left palm goes mid-reload
#   blade  torso turn (left shoulder forward) for a shouldered long gun
const HOLD := {
	"assault_rifle": {"butt": Vector3(0, -0.010, -0.30), "grip": Vector3(0, -0.074, 0.030), "sup": Vector3(-0.050, 0.33, 0.50), "sx": -0.010, "mag": Vector3(-0.040, -0.110, 0.200), "blade": 0.42},
	"smg": {"butt": Vector3(0, -0.015, -0.24), "grip": Vector3(0, -0.074, -0.025), "sup": Vector3(-0.052, 0.15, 0.25), "sx": -0.010, "mag": Vector3(-0.036, -0.120, 0.083), "blade": 0.36},
	"shotgun": {"butt": Vector3(0, -0.030, -0.31), "grip": Vector3(0, -0.072, -0.050), "sup": Vector3(-0.060, 0.34, 0.43), "sx": -0.008, "mag": Vector3(-0.030, -0.050, 0.13), "blade": 0.42},
	"sniper": {"butt": Vector3(0, -0.035, -0.36), "grip": Vector3(0, -0.072, -0.045), "sup": Vector3(-0.060, 0.15, 0.34), "sx": -0.010, "mag": Vector3(-0.036, -0.060, 0.03), "blade": 0.46},
	"dmr": {"butt": Vector3(0, -0.020, -0.33), "grip": Vector3(0, -0.074, 0.030), "sup": Vector3(-0.050, 0.35, 0.54), "sx": -0.010, "mag": Vector3(-0.040, -0.100, 0.195), "blade": 0.44},
	"lmg": {"butt": Vector3(0, -0.020, -0.35), "grip": Vector3(0, -0.074, -0.040), "sup": Vector3(-0.054, 0.37, 0.55), "sx": -0.010, "mag": Vector3(-0.060, -0.110, 0.12), "blade": 0.48},
	"pistol": {"grip": Vector3(0, -0.066, -0.030), "sup": Vector3(-0.072, -0.022, -0.022), "sx": -0.034, "mag": Vector3(-0.034, -0.110, -0.04), "blade": 0.0},
}
const HAND_PT := Vector3(0.0, -0.285, 0.036) # palm centre in elbow space (= weapon mount)
const WRIST_PT := Vector3(0.0, -0.250, 0.004) # wrist pivot in elbow space
const PALM_FROM_WRIST := Vector3(0.0, -0.058, 0.004) # palm centre in wrist space
const GRIP_HALF := 0.036 # grip half width + half palm thickness

static func current_weapon_id(w_mount: Node3D) -> String:
	if w_mount == null:
		return ""
	for c in w_mount.get_children():
		if c is Node3D and (c as Node3D).visible and HOLD.has(String(c.name)):
			return String(c.name)
	return ""

# Hand basis (in gun space) from where the palm faces and where the fingers
# point. Hand-local: X across the palm (palm faces -X on the right hand, +X on
# the left), -Y = fingers, +Z = thumb side.
static func _hand_basis(palm_n: Vector3, fingers: Vector3, side: float) -> Basis:
	var x := (palm_n * -side).normalized()
	var f := (fingers - x * fingers.dot(x)).normalized()
	var y := -f
	return Basis(x, y, x.cross(y))

# Two-bone IK: turn `shoulder` and hinge `elbow` (local X) so the elbow-space
# point `eff` lands on target_g; pole_g = world direction the elbow bulges to.
static func _ik_arm(shoulder: Node3D, elbow: Node3D, target_g: Vector3, pole_g: Vector3, eff: Vector3) -> Basis:
	var parent := shoulder.get_parent() as Node3D
	var s_g := shoulder.global_position
	var a: float = elbow.position.length()
	var b: float = eff.length()
	var alpha: float = atan2(eff.z, -eff.y)
	var v := target_g - s_g
	var d: float = clampf(v.length(), absf(a - b) + 0.02, a + b - 0.002)
	var cos_in: float = clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0)
	var bend: float = PI - acos(cos_in)
	var h_loc := Vector3(0.0, -a - b * cos(bend), b * sin(bend))
	var x1 := h_loc.normalized()
	var e := Vector3(0, -1, 0)
	var y1 := (e - x1 * e.dot(x1)).normalized()
	var z1 := x1.cross(y1)
	var X1 := v.normalized()
	var Y1 := pole_g - X1 * pole_g.dot(X1)
	if Y1.length_squared() < 1e-6:
		Y1 = Vector3(0, -1, 0) - X1 * X1.y
	Y1 = Y1.normalized()
	var Z1 := X1.cross(Y1)
	var r_g := Basis(X1, Y1, Z1) * Basis(x1, y1, z1).transposed()
	var pb := parent.global_basis.orthonormalized() if parent else Basis.IDENTITY
	elbow.rotation = Vector3(-(bend - alpha), 0.0, 0.0)
	return pb.inverse() * r_g

static func _blend_basis(node: Node3D, target_local: Basis, w: float) -> void:
	if w >= 0.999:
		node.basis = target_local
	else:
		var q0 := node.basis.orthonormalized().get_rotation_quaternion()
		node.basis = Basis(q0.slerp(target_local.get_rotation_quaternion(), w))

# Put one hand on the gun: IK to the wrist, then turn the wrist. hand_g is the
# hand's world basis, palm_g the world palm-centre target.
static func _place_hand(shoulder: Node3D, elbow: Node3D, wrist: Node3D, palm_g: Vector3, hand_g: Basis, pole_g: Vector3, w: float) -> void:
	var elb_fk: float = elbow.rotation.x
	var eff: Vector3 = WRIST_PT if wrist else HAND_PT
	var target: Vector3 = palm_g - hand_g * PALM_FROM_WRIST if wrist else palm_g
	var sh_local := _ik_arm(shoulder, elbow, target, pole_g, eff)
	_blend_basis(shoulder, sh_local, w)
	elbow.rotation.x = lerpf(elb_fk, elbow.rotation.x, w)
	if wrist:
		var wl: Basis = elbow.global_basis.orthonormalized().inverse() * hand_g
		_blend_basis(wrist, wl, w)

# Pose both arms + the gun for the weapon in the right hand. Called last, after
# the stance code has set torso/pelvis (the FK arm pose is the blend source).
static func _apply_hold(parts: Dictionary, model_root: Node3D, armed: bool, aim_yaw_rel: float, aim_pitch: float, scoped: bool, sprint: float, equip_frac: float, reload_frac: float, prone: bool) -> void:
	var w_mount: Node3D = parts.get("weapon_mount") as Node3D
	var l_arm: Node3D = parts.get("left_arm") as Node3D
	var r_arm: Node3D = parts.get("right_arm") as Node3D
	var l_elb: Node3D = parts.get("left_elbow") as Node3D
	var r_elb: Node3D = parts.get("right_elbow") as Node3D
	var l_wr: Node3D = parts.get("left_wrist") as Node3D
	var r_wr: Node3D = parts.get("right_wrist") as Node3D
	if w_mount == null or l_elb == null or r_elb == null or model_root == null:
		return
	var wid: String = current_weapon_id(w_mount) if armed else ""
	var w: float = lerpf(float(parts.get("_hold_w", 0.0)), 1.0 if wid != "" else 0.0, 0.2)
	parts["_hold_w"] = w
	var spec: Dictionary = HOLD.get(wid, {})
	var long_gun: bool = spec.has("butt")
	parts["_blade"] = float(spec.get("blade", 0.0)) * w * (1.0 - sprint) * (0.0 if prone else 1.0)
	if wid == "" or w < 0.01:
		w_mount.position = HAND_PT
		for wr in [l_wr, r_wr]:
			if wr:
				(wr as Node3D).basis = (wr as Node3D).basis.slerp(Basis.IDENTITY, 0.25)
		return
	var mb := model_root.global_basis.orthonormalized()
	var pitch: float = clampf(aim_pitch, -0.9, 0.9) * (0.5 if prone else 0.9)
	var aim_b := mb * Basis.from_euler(Vector3(-pitch, clampf(aim_yaw_rel, -0.9, 0.9), 0.0))
	var sh_g := r_arm.global_position
	# Lowered amount: sprinting, drawing the weapon (equip_frac 1 = just drawn).
	var low: float = clampf(maxf(sprint, equip_frac), 0.0, 1.0)
	var reload_k: float = sin(clampf(reload_frac, 0.0, 1.0) * PI)
	var grip: Vector3 = spec["grip"]
	var gun_b: Basis
	var r_palm_g: Vector3
	if long_gun:
		var pocket := Vector3(-0.065, -0.03, 0.05) if scoped else Vector3(-0.045, -0.065, 0.055)
		var cant: float = 0.0 if scoped else 0.06
		var ready_b := aim_b * Basis.from_euler(Vector3(0.0, 0.0, -cant))
		# Sprint / draw: muzzle down and across the chest.
		var port_b := mb * Basis.from_euler(Vector3(0.62, -0.75, 0.35))
		gun_b = Basis(ready_b.get_rotation_quaternion().slerp(port_b.get_rotation_quaternion(), low))
		gun_b = gun_b * Basis.from_euler(Vector3(0.10 * reload_k, 0.0, 0.32 * reload_k)) # tip to see the mag
		var butt_g: Vector3 = sh_g + aim_b * pocket
		var origin_ready: Vector3 = butt_g - gun_b * (spec["butt"] as Vector3)
		var grip_ready: Vector3 = origin_ready + gun_b * grip
		var grip_port: Vector3 = sh_g + mb * Vector3(-0.07, -0.30, 0.17)
		r_palm_g = grip_ready.lerp(grip_port, low)
	else:
		# Pistol: two-handed isosceles out in front; sprint = one hand, low.
		var aim_pt: Vector3 = sh_g + aim_b * (Vector3(-0.16, -0.045, 0.43) if scoped else Vector3(-0.15, -0.10, 0.38))
		var low_pt: Vector3 = sh_g + mb * Vector3(0.04, -0.47, 0.10)
		r_palm_g = aim_pt.lerp(low_pt, low)
		var low_b := mb * Basis.from_euler(Vector3(1.15, 0.0, 0.0))
		gun_b = Basis(aim_b.get_rotation_quaternion().slerp(low_b.get_rotation_quaternion(), low))
		gun_b = gun_b * Basis.from_euler(Vector3(-0.35 * reload_k, 0.0, 0.25 * reload_k))
	# r_palm_g so far = where the grip centre goes; gun origin follows from it.
	var gun_origin: Vector3 = r_palm_g - gun_b * grip

	# Right hand: palm against the grip's right side, fingers round its front.
	var down_fwd := Vector3(0.0, -0.60, 0.80)
	var r_hand := gun_b * _hand_basis(Vector3(-0.92, 0.0, 0.38), Vector3(-0.40, -0.46, 0.79), 1.0)
	var r_palm: Vector3 = gun_origin + gun_b * (grip + Vector3(GRIP_HALF - 0.004, 0.026, -0.014))
	_place_hand(r_arm, r_elb, r_wr, r_palm, r_hand, mb * Vector3(0.65, -1.0, -0.25), w)
	# The mount hangs off the right forearm: set it only after that arm moved.
	w_mount.global_transform = Transform3D(gun_b, gun_origin)

	# Left hand.
	var support_on: float = 1.0
	if not long_gun:
		support_on = 1.0 - clampf(low * 1.6, 0.0, 1.0) # one-handed while sprinting
	var lw: float = w * support_on
	if lw <= 0.01:
		if l_wr:
			l_wr.basis = l_wr.basis.slerp(Basis.IDENTITY, 0.25)
		return
	var sup: Vector3 = spec["sup"]
	var l_palm_l: Vector3
	var l_hand_l: Basis
	if long_gun:
		# Farthest point along the rail the arm still reaches comfortably.
		var reach: float = (l_elb.position.length() + WRIST_PT.length()) * 0.96
		var l_sh := l_arm.global_position
		l_hand_l = _hand_basis(Vector3(0.30, 0.95, 0.0), Vector3(0.35, 0.0, 0.94), -1.0)
		var off: Vector3 = l_hand_l * PALM_FROM_WRIST
		l_palm_l = Vector3(spec["sx"], sup.x, sup.y)
		for i in 9:
			var p := Vector3(spec["sx"], sup.x, lerpf(sup.z, sup.y, float(i) / 8.0))
			if (gun_origin + gun_b * (p - off)).distance_to(l_sh) <= reach:
				l_palm_l = p
				break
	else:
		l_hand_l = _hand_basis(Vector3(1, 0, 0), down_fwd + Vector3(0, -0.15, 0), -1.0)
		l_palm_l = grip + Vector3(spec["sx"] - 0.002, -0.008, 0.006)
	if reload_k > 0.0:
		l_palm_l = l_palm_l.lerp(spec["mag"], reload_k)
		var mag_hand := _hand_basis(Vector3(1, 0, 0), Vector3(0, -0.4, 0.9), -1.0)
		l_hand_l = Basis(l_hand_l.get_rotation_quaternion().slerp(mag_hand.get_rotation_quaternion(), reload_k))
	_place_hand(l_arm, l_elb, l_wr, gun_origin + gun_b * l_palm_l, gun_b * l_hand_l, mb * Vector3(-0.55, -1.0, 0.05), lw)
