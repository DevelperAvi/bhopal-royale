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
		"hair_tone": Color(0.22, 0.20, 0.20),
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

static func get_ids() -> Array:
	return ROSTER.keys()

static func get_data(id: String) -> Dictionary:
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
	var strength := 1.3 if kind == "skin" else (2.4 if kind == "leather" else 1.9)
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

static func _skin_mat(skin_col: Color, vertex_albedo: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE if vertex_albedo else skin_col
	if vertex_albedo:
		m.vertex_color_use_as_albedo = true
	m.metallic = 0.0
	m.roughness = 0.56
	m.normal_enabled = true
	m.normal_texture = _get_normal_tex("skin")
	m.normal_scale = 0.22
	m.uv1_scale = Vector3(3.0, 3.0, 3.0)
	m.rim_enabled = true
	m.rim = 0.22
	m.rim_tint = 0.72
	return m

static func _cloth_mat(color: Color, roughness: float = 0.88, scale_uv: float = 6.0) -> StandardMaterial3D:
	var m := _mat(color, 0.0, roughness, 0.0, "weave", 0.36)
	m.uv1_scale = Vector3(scale_uv, scale_uv, scale_uv)
	return m

static func _leather_mat(color: Color, roughness: float = 0.44) -> StandardMaterial3D:
	var m := _mat(color, 0.06, roughness, 0.0, "leather", 0.42)
	m.uv1_scale = Vector3(4.0, 4.0, 4.0)
	return m

static func _hair_mat(color: Color) -> StandardMaterial3D:
	var m := _mat(color, 0.08, 0.68, 0.0, "hair", 0.45)
	m.uv1_scale = Vector3(5.0, 5.0, 5.0)
	return m

static func _fabric_mat(id: String, base_col: Color, accent_col: Color) -> StandardMaterial3D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = id.hash() + 17
	noise.frequency = 0.22
	for y in range(128):
		for x in range(128):
			var weave := sin(float(x) * 1.2) * sin(float(y) * 1.2) * 0.025 + noise.get_noise_2d(float(x), float(y)) * 0.03
			var col := base_col.lightened(clampf(weave, -0.05, 0.05))
			if id == "comedy_king":
				# Refined vintage terracotta/teal diamond print (subtle, non-neon)
				var dx: int = abs((x % 32) - 16)
				var dy: int = abs((y % 32) - 16)
				if dx + dy < 7 and (dx + dy) > 2:
					col = base_col.lerp(accent_col, 0.72)
				elif dx + dy == 11:
					col = base_col.lerp(Color(0.80, 0.64, 0.30), 0.55)
			elif id == "poetic_lyricist":
				# Subtle handloom chikankari threadwork + slub linen grain
				var dx_p := (x % 16) - 8
				var dy_p := (y % 16) - 8
				if dx_p * dx_p + dy_p * dy_p <= 5:
					col = base_col.lightened(0.065)
				elif y % 24 == 0:
					col = base_col.darkened(0.04)
			elif id == "lake_city_athlete":
				# Technical athletic micro-mesh with subtle brass side stripe
				if x < 10 or x > 117:
					col = accent_col
				elif (x + y) % 4 == 0:
					col = base_col.darkened(0.04)
			else:
				# Nawab tailored navy wool-silk jacquard weave
				var dx_n: int = abs((x % 24) - 12)
				var dy_n: int = abs((y % 24) - 12)
				if dx_n + dy_n == 7:
					col = base_col.lerp(accent_col, 0.16)
				elif (x + y) % 6 == 0:
					col = base_col.lightened(0.03)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.86
	m.metallic = 0.02
	m.normal_enabled = true
	m.normal_texture = _get_normal_tex("weave")
	m.normal_scale = 0.34
	m.uv1_scale = Vector3(2.2, 2.2, 2.2)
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

static func _mesh_from_grid(pos_grid: Array, uv_grid: Array, col_grid: Array = [], cap_bot: bool = true, cap_top: bool = true) -> ArrayMesh:
	var num_rings := pos_grid.size()
	var radial_segs: int = (pos_grid[0] as Array).size()
	var use_cols := not col_grid.is_empty()

	# Accumulate smooth vertex normals over the wrapped radial grid
	var nrm_grid: Array = []
	for r in range(num_rings):
		var row := []
		for s in range(radial_segs):
			row.append(Vector3.ZERO)
		nrm_grid.append(row)

	for r in range(num_rings - 1):
		var ring_a: Array = pos_grid[r]
		var ring_b: Array = pos_grid[r + 1]
		for s in range(radial_segs):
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
		for s in range(radial_segs):
			var sn := (s + 1) % radial_segs
			var p00: Vector3 = p_a[s]
			var p10: Vector3 = p_a[sn]
			var p01: Vector3 = p_b[s]
			var p11: Vector3 = p_b[sn]
			var uv00: Vector2 = u_a[s]
			var uv10: Vector2 = u_a[sn]
			var uv01: Vector2 = u_b[s]
			var uv11: Vector2 = u_b[sn]
			# Ensure UV u wraps cleanly for seam triangles
			if sn == 0:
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
				if nrm.length_squared() > 1e-6:
					st.set_normal(nrm)
				else:
					st.set_normal(Vector3.UP)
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

	if cap_bot:
		var bot_ring: Array = pos_grid[0]
		var center_b := Vector3.ZERO
		for p in bot_ring:
			center_b += p
		center_b /= float(radial_segs)
		var c_b: Color = col_grid[0][0] if use_cols else Color.WHITE
		for s in range(radial_segs):
			var sn := (s + 1) % radial_segs
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.5, 0.5))
			if use_cols: st.set_color(c_b)
			st.add_vertex(center_b)
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.5, 0.0))
			if use_cols: st.set_color(c_b)
			st.add_vertex(bot_ring[s])
			st.set_normal(Vector3.DOWN); st.set_uv(Vector2(0.5, 0.0))
			if use_cols: st.set_color(c_b)
			st.add_vertex(bot_ring[sn])

	if cap_top:
		var top_ring: Array = pos_grid[num_rings - 1]
		var center_t := Vector3.ZERO
		for p in top_ring:
			center_t += p
		center_t /= float(radial_segs)
		var c_t: Color = col_grid[num_rings - 1][0] if use_cols else Color.WHITE
		for s in range(radial_segs):
			var sn := (s + 1) % radial_segs
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.5))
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
			# phi = 0 is +Z front face, +PI/2 is +X, -PI/2 is -X, PI is -Z back
			var phi := u_coord * TAU
			var sx := sin(phi)
			var cz := cos(phi)
			var rz := rzf if cz >= 0.0 else rzb
			# Superellipse blend for tailored/anatomical cross-section
			var ax := signf(sx) * pow(absf(sx), 2.0 / p_exp)
			var az := signf(cz) * pow(absf(cz), 2.0 / p_exp)
			row_p.append(Vector3(xo + ax * rx, y, zo + az * rz))
			row_uv.append(Vector2(u_coord, v_coord))
		pos_grid.append(row_p)
		uv_grid.append(row_uv)
	var mesh := _mesh_from_grid(pos_grid, uv_grid, [], cap_bot, cap_top)
	if cache_key != "":
		_mesh_cache[cache_key] = mesh
	return mesh

static func _build_human_head_mesh(cache_key: String, skin_col: Color, jaw_w: float = 1.0, brow_str: float = 1.0) -> ArrayMesh:
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]

	var n_rings := 38
	var n_segs := 40
	var pos_grid: Array = []
	var uv_grid: Array = []
	var col_grid: Array = []

	var lip_col := skin_col.lerp(Color(0.46, 0.22, 0.20), 0.36)
	var crease_col := skin_col.darkened(0.14)
	var highlight_col := skin_col.lightened(0.05)

	for r in range(n_rings):
		var v := float(r) / float(n_rings - 1)
		var row_p: Array = []
		var row_uv: Array = []
		var row_c: Array = []

		# Vertical position: neck base -0.025 -> chin 0.055 -> nose 0.125 -> eyes 0.148 -> crown 0.250
		var y := -0.025 + v * 0.275
		# Base cranium + neck + jaw envelope
		var rx := 0.056
		var rzf := 0.056
		var rzb := 0.058
		var zo := 0.0

		if v < 0.16:
			# Cylindrical neck rising cleanly with gentle sternocleidomastoid taper
			var t := v / 0.16
			rx = lerpf(0.060, 0.053, t)
			rzf = lerpf(0.058, 0.052, t)
			rzb = lerpf(0.060, 0.055, t)
			zo = lerpf(0.008, -0.004, t)
		elif v < 0.28:
			# Submental shelf under chin opening outward to jaw & chin
			var t := (v - 0.16) / 0.12
			var st_val := smoothstep(0.0, 1.0, t)
			rx = lerpf(0.053, 0.063 * jaw_w, st_val)
			rzf = lerpf(0.052, 0.088, st_val)
			rzb = lerpf(0.055, 0.072, st_val)
			zo = lerpf(-0.004, 0.002, st_val)
		elif v < 0.62:
			# Mid-face (jaw -> cheekbones -> eyes -> brow -> temples)
			var t := (v - 0.28) / 0.34
			rx = lerpf(0.063 * jaw_w, 0.076, smoothstep(0.0, 0.85, t))
			rzf = lerpf(0.088, 0.092, t)
			rzb = lerpf(0.072, 0.104, smoothstep(0.0, 1.0, t))
			zo = lerpf(0.002, -0.005, t)
		else:
			# Cranial vault closing cleanly at top of skull
			var t := (v - 0.62) / 0.38
			var dome := cos(t * PI * 0.5)
			var dome_smooth := pow(maxf(dome, 0.02), 0.72)
			rx = 0.076 * dome_smooth
			rzf = 0.092 * dome_smooth
			rzb = 0.104 * dome_smooth
			zo = lerpf(-0.005, -0.008, t)
			y = 0.145 + sin(t * PI * 0.5) * 0.105

		for s in range(n_segs):
			var u := float(s) / float(n_segs)
			# phi in [-PI, PI], 0 = dead front (+Z)
			var phi := u * TAU
			if phi > PI:
				phi -= TAU
			var sx := sin(phi)
			var cz := cos(phi)
			var rz := rzf if cz >= 0.0 else rzb

			# Slight submental tuck under neck on sides/front (v in 0.15..0.24)
			var bx := sx * rx
			var bz := cz * rz + zo
			var by := y

			# Facial sculpting only on front hemisphere and mid-band
			var aphi := absf(phi)
			var d_rad := 0.0
			var vcol := skin_col

			# Jawline definition (mandible angle)
			var gonial := exp(-pow((v - 0.31) / 0.075, 2.0) - pow((aphi - 1.02) / 0.38, 2.0))
			d_rad += gonial * 0.006 * jaw_w

			# Chin prominence
			var chin := exp(-pow((v - 0.295) / 0.042, 2.0) - pow(aphi / 0.28, 2.0))
			d_rad += chin * 0.008

			# Temple slight hollow
			var temple := exp(-pow((v - 0.56) / 0.07, 2.0) - pow((aphi - 0.88) / 0.28, 2.0))
			d_rad -= temple * 0.0045

			# Brow ridge arch above eye sockets
			var brow := exp(-pow((v - (0.565 - aphi * 0.02)) / 0.030, 2.0) - pow(aphi / 0.55, 2.0))
			d_rad += brow * 0.0075 * brow_str

			# Deep recessed eye sockets (orbital cavities) -> prevents bug-eyed look!
			var eye_phi := 0.36
			var socket := exp(-pow((v - 0.515) / 0.044, 2.0) - pow((aphi - eye_phi) / 0.20, 2.0))
			d_rad -= socket * 0.0155
			vcol = vcol.lerp(crease_col, clampf(socket * 0.72, 0.0, 0.72))

			# Zygomatic cheekbones + subtle adult buccal hollow below
			var cheek := exp(-pow((v - 0.445) / 0.048, 2.0) - pow((aphi - 0.56) / 0.24, 2.0))
			d_rad += cheek * 0.0065
			vcol = vcol.lerp(highlight_col, clampf(cheek * 0.35, 0.0, 0.35))
			var buccal := exp(-pow((v - 0.355) / 0.048, 2.0) - pow((aphi - 0.58) / 0.22, 2.0))
			d_rad -= buccal * 0.0038
			vcol = vcol.lerp(crease_col, clampf(buccal * 0.32, 0.0, 0.32))

			# Nose bridge, nasal tip, and alar nostril flares
			var nose_bridge := exp(-pow((v - 0.48) / 0.065, 2.0) - pow(aphi / 0.11, 2.0))
			var nose_tip := exp(-pow((v - 0.422) / 0.032, 2.0) - pow(aphi / 0.135, 2.0))
			var nostril := exp(-pow((v - 0.410) / 0.022, 2.0) - pow((aphi - 0.145) / 0.075, 2.0))
			var under_nose := exp(-pow((v - 0.388) / 0.016, 2.0) - pow(aphi / 0.18, 2.0))
			d_rad += nose_bridge * 0.011 + nose_tip * 0.020 + nostril * 0.0065 - under_nose * 0.004
			vcol = vcol.lerp(crease_col, clampf(under_nose * 0.55, 0.0, 0.55))

			# Mouth mound, upper lip bow, lip crease, lower lip
			var mouth_mound := exp(-pow((v - 0.345) / 0.048, 2.0) - pow(aphi / 0.34, 2.0))
			var u_lip := exp(-pow((v - 0.362) / 0.012, 2.0) - pow(aphi / 0.23, 2.0))
			var lip_seam := exp(-pow((v - 0.347) / 0.009, 2.0) - pow(aphi / 0.25, 2.0))
			var l_lip := exp(-pow((v - 0.332) / 0.013, 2.0) - pow(aphi / 0.21, 2.0))
			d_rad += mouth_mound * 0.0055 + u_lip * 0.0045 - lip_seam * 0.0050 + l_lip * 0.0048
			var lip_blend := clampf((u_lip + l_lip) * 0.78, 0.0, 0.85)
			vcol = vcol.lerp(lip_col, lip_blend)
			vcol = vcol.lerp(crease_col, clampf(lip_seam * 0.65, 0.0, 0.65))

			# Subtle neck AO under jaw
			if v < 0.22:
				var neck_ao := exp(-pow((v - 0.17) / 0.055, 2.0))
				vcol = vcol.lerp(crease_col, neck_ao * 0.48)

			# Apply facial normal-ish radial offset mostly along forward/side vector
			bx += sx * d_rad * 0.45
			bz += cz * d_rad

			row_p.append(Vector3(bx, by, bz))
			row_uv.append(Vector2(u, v))
			row_c.append(vcol)
		pos_grid.append(row_p)
		uv_grid.append(row_uv)
		col_grid.append(row_c)

	var mesh := _mesh_from_grid(pos_grid, uv_grid, col_grid, false, true)
	_mesh_cache[cache_key] = mesh
	return mesh

static func _build_anatomical_torso_mesh(id: String) -> ArrayMesh:
	var key := "torso_" + id
	var is_athlete := (id == "lake_city_athlete")
	var is_nawab := (id == "nawab_e_bhopal")
	var chest_rx := 0.184 if is_athlete else (0.178 if is_nawab else 0.174)
	var waist_rx := 0.138 if is_athlete else 0.144
	var rings := [
		{"y": -0.30, "rx": 0.156, "rz_f": 0.100, "rz_b": 0.104, "z_off": -0.004, "sq": 0.14},
		{"y": -0.22, "rx": 0.148, "rz_f": 0.095, "rz_b": 0.098, "z_off": 0.000,  "sq": 0.14},
		{"y": -0.11, "rx": waist_rx, "rz_f": 0.092, "rz_b": 0.090, "z_off": 0.004,  "sq": 0.16},
		{"y":  0.00, "rx": waist_rx + 0.012, "rz_f": 0.102, "rz_b": 0.096, "z_off": 0.005, "sq": 0.18},
		{"y":  0.11, "rx": chest_rx, "rz_f": 0.122, "rz_b": 0.110, "z_off": 0.002, "sq": 0.22},
		{"y":  0.20, "rx": chest_rx + 0.010, "rz_f": 0.112, "rz_b": 0.106, "z_off": -0.004, "sq": 0.20},
		{"y":  0.27, "rx": 0.142, "rz_f": 0.088, "rz_b": 0.090, "z_off": -0.008, "sq": 0.12},
		{"y":  0.33, "rx": 0.072, "rz_f": 0.068, "rz_b": 0.070, "z_off": -0.004, "sq": 0.06}
	]
	return _loft_mesh(key, rings, 28, true, true)

static func _build_arm_limb(pivot_pos: Vector3, sleeve_col: Color, trim_col: Color, skin_col: Color, is_athlete: bool, side_sign: float, id: String = "") -> Dictionary:
	var shoulder := Node3D.new()
	shoulder.position = pivot_pos

	var upper_col := sleeve_col
	var forearm_col := skin_col if id == "comedy_king" else (sleeve_col.darkened(0.06) if not is_athlete else sleeve_col)
	var cuff_col := sleeve_col if id == "comedy_king" else trim_col

	var upper_rings := [
		{"y":  0.035, "rx": 0.056, "rz_f": 0.056, "rz_b": 0.058, "sq": 0.08},
		{"y": -0.010, "rx": 0.060, "rz_f": 0.062, "rz_b": 0.064, "sq": 0.10},
		{"y": -0.095, "rx": 0.052, "rz_f": 0.055, "rz_b": 0.055, "sq": 0.08},
		{"y": -0.190, "rx": 0.048, "rz_f": 0.050, "rz_b": 0.052, "sq": 0.06},
		{"y": -0.285, "rx": 0.043, "rz_f": 0.043, "rz_b": 0.044, "sq": 0.04}
	]
	var upper_mesh := _loft_mesh("arm_upper_v1", upper_rings, 18, true, true)
	shoulder.add_child(_mesh_part(upper_mesh, Vector3.ZERO, _cloth_mat(upper_col)))

	if id == "nawab_e_bhopal" or is_athlete:
		shoulder.add_child(_mesh_part(_cyl(0.056, 0.054, 0.018, 18), Vector3(0, -0.08, 0), _mat(trim_col, 0.55 if id == "nawab_e_bhopal" else 0.15, 0.42)))

	var elbow := Node3D.new()
	elbow.name = "Elbow"
	elbow.position = Vector3(0, -0.275, 0)
	shoulder.add_child(elbow)

	var fore_rings := [
		{"y":  0.025, "rx": 0.042, "rz_f": 0.042, "rz_b": 0.043, "sq": 0.05},
		{"y": -0.055, "rx": 0.046, "rz_f": 0.047, "rz_b": 0.048, "sq": 0.08},
		{"y": -0.145, "rx": 0.038, "rz_f": 0.036, "rz_b": 0.036, "sq": 0.08},
		{"y": -0.235, "rx": 0.031, "rz_f": 0.026, "rz_b": 0.026, "sq": 0.12},
		{"y": -0.258, "rx": 0.029, "rz_f": 0.024, "rz_b": 0.024, "sq": 0.12}
	]
	var fore_mesh := _loft_mesh("arm_fore_v1", fore_rings, 18, true, true)
	var fore_mat: Material = _skin_mat(skin_col) if id == "comedy_king" else _cloth_mat(forearm_col)
	elbow.add_child(_mesh_part(fore_mesh, Vector3.ZERO, fore_mat))

	if id == "comedy_king":
		# Rolled shirt cuff just below elbow
		elbow.add_child(_mesh_part(_cyl(0.049, 0.046, 0.038, 16), Vector3(0, -0.03, 0), _cloth_mat(cuff_col)))
	else:
		# Tailored wrist cuff trim
		elbow.add_child(_mesh_part(_cyl(0.034, 0.033, 0.028, 16), Vector3(0, -0.228, 0), _mat(cuff_col, 0.45 if id == "nawab_e_bhopal" else 0.15, 0.42)))

	# Wrist watch on left forearm
	if side_sign < 0.0:
		elbow.add_child(_mesh_part(_cyl(0.033, 0.033, 0.016, 16), Vector3(0, -0.215, 0), _leather_mat(Color(0.14, 0.12, 0.11))))
		elbow.add_child(_mesh_part(_cyl(0.013, 0.013, 0.008, 14), Vector3(-0.030, -0.215, 0.008), _mat(Color(0.82, 0.70, 0.30), 0.85, 0.22), Vector3(0, 0, 90)))

	# Sculpted palm, curved 4-finger cluster & articulated thumb
	var palm_col := Color(0.13, 0.13, 0.15) if is_athlete else (Color(0.20, 0.12, 0.09) if id == "nawab_e_bhopal" else skin_col)
	var hand_mat := _leather_mat(palm_col, 0.55) if (is_athlete or id == "nawab_e_bhopal") else _skin_mat(skin_col)
	var finger_mat := _skin_mat(skin_col)
	var palm_rings := [
		{"y":  0.000, "rx": 0.022, "rz_f": 0.032, "rz_b": 0.032, "sq": 0.20},
		{"y": -0.042, "rx": 0.016, "rz_f": 0.038, "rz_b": 0.038, "sq": 0.28},
		{"y": -0.075, "rx": 0.014, "rz_f": 0.036, "rz_b": 0.036, "sq": 0.30}
	]
	elbow.add_child(_mesh_part(_loft_mesh("hand_palm_v1", palm_rings, 14, true, true), Vector3(0, -0.252, 0.004), hand_mat))
	# Grouped articulated fingers gently curled
	var fin_rings := [
		{"y":  0.000, "rx": 0.012, "rz_f": 0.033, "rz_b": 0.033, "sq": 0.32},
		{"y": -0.035, "rx": 0.010, "rz_f": 0.031, "rz_b": 0.031, "z_off": 0.006, "sq": 0.30},
		{"y": -0.068, "rx": 0.007, "rz_f": 0.025, "rz_b": 0.025, "z_off": 0.012, "sq": 0.22}
	]
	elbow.add_child(_mesh_part(_loft_mesh("hand_fingers_v1", fin_rings, 14, true, true), Vector3(side_sign * -0.004, -0.324, 0.008), finger_mat, Vector3(0, 0, side_sign * -6)))
	# Thumb
	elbow.add_child(_mesh_part(_capsule(0.010, 0.048, 10), Vector3(-side_sign * 0.016, -0.300, 0.038), finger_mat, Vector3(28, 0, side_sign * 16)))

	return {"shoulder": shoulder, "elbow": elbow}

static func _build_footwear(id: String, ankle: Node3D, shoe_col: Color, trim_col: Color, is_athlete: bool) -> void:
	var sole_col := Color(0.84, 0.84, 0.86) if is_athlete else Color(0.11, 0.11, 0.12)
	var tread_col := Color(0.06, 0.06, 0.07)
	var shoe_mat := _leather_mat(shoe_col, 0.36 if id == "nawab_e_bhopal" else 0.48) if not is_athlete else _cloth_mat(shoe_col, 0.65)
	var sole_mat := _mat(sole_col, 0.02, 0.78)
	var tread_mat := _mat(tread_col, 0.02, 0.90)

	# Contoured ankle boot shaft & padded collar
	var cuff_rings := [
		{"y": -0.048, "rx": 0.048, "rz_f": 0.066, "rz_b": 0.056, "sq": 0.18},
		{"y": -0.012, "rx": 0.044, "rz_f": 0.052, "rz_b": 0.050, "sq": 0.12},
		{"y":  0.022, "rx": 0.045, "rz_f": 0.050, "rz_b": 0.048, "sq": 0.10}
	]
	ankle.add_child(_mesh_part(_loft_mesh("boot_shaft_v1", cuff_rings, 16, true, true), Vector3(0, 0.0, 0), shoe_mat))

	# Sculpted shoe/boot upper (heel -> instep arch -> tapered toe box along +Z)
	var upper_rings := [
		{"y": -0.058, "rx": 0.049, "rz_f": 0.145, "rz_b": 0.062, "z_off": 0.032, "sq": 0.24},
		{"y": -0.040, "rx": 0.046, "rz_f": 0.132, "rz_b": 0.058, "z_off": 0.026, "sq": 0.22},
		{"y": -0.024, "rx": 0.040, "rz_f": 0.095, "rz_b": 0.052, "z_off": 0.016, "sq": 0.18},
		{"y": -0.012, "rx": 0.034, "rz_f": 0.062, "rz_b": 0.046, "z_off": 0.008, "sq": 0.14}
	]
	ankle.add_child(_mesh_part(_loft_mesh("boot_upper_v1", upper_rings, 18, true, true), Vector3.ZERO, shoe_mat))

	# Midsole & lugged outsole sitting cleanly at y = -0.070 (ground contact y = 0.0)
	var sole_rings := [
		{"y": -0.070, "rx": 0.052, "rz_f": 0.152, "rz_b": 0.066, "z_off": 0.033, "sq": 0.26},
		{"y": -0.058, "rx": 0.051, "rz_f": 0.149, "rz_b": 0.064, "z_off": 0.032, "sq": 0.25}
	]
	ankle.add_child(_mesh_part(_loft_mesh("boot_sole_v1", sole_rings, 18, true, true), Vector3.ZERO, sole_mat))
	ankle.add_child(_mesh_part(_box(Vector3(0.092, 0.012, 0.065)), Vector3(0, -0.065, -0.022), tread_mat))

	if is_athlete:
		for sx in [-0.047, 0.047]:
			ankle.add_child(_mesh_part(_box(Vector3(0.005, 0.016, 0.095)), Vector3(sx, -0.040, 0.038), _mat(trim_col, 0.2, 0.45), Vector3(-12, 0, 0)))
	elif id == "nawab_e_bhopal":
		# Polished brass Jodhpur strap buckle
		ankle.add_child(_mesh_part(_cyl(0.047, 0.047, 0.016, 16), Vector3(0, -0.012, 0.004), _mat(trim_col, 0.85, 0.24)))
	else:
		# Subtle cross-lace bars across vamp
		for lz in [0.052, 0.075, 0.098]:
			ankle.add_child(_mesh_part(_box(Vector3(0.048, 0.006, 0.009)), Vector3(0, -0.026 + (lz - 0.052) * -0.18, lz), _mat(Color(0.20, 0.18, 0.16), 0.05, 0.8)))

static func _build_leg_limb(pivot_pos: Vector3, pant_col: Color, trim_col: Color, shoe_col: Color, is_athlete: bool, id: String = "") -> Dictionary:
	var hip := Node3D.new()
	hip.position = pivot_pos
	var pant_mat := _cloth_mat(pant_col, 0.86)
	var pant_dark := _cloth_mat(pant_col.darkened(0.08), 0.88)

	# Muscular anatomical thigh (0 -> -0.425m)
	var thigh_rings := [
		{"y":  0.035, "rx": 0.088, "rz_f": 0.088, "rz_b": 0.094, "sq": 0.10},
		{"y": -0.040, "rx": 0.086, "rz_f": 0.090, "rz_b": 0.092, "sq": 0.12},
		{"y": -0.165, "rx": 0.076, "rz_f": 0.082, "rz_b": 0.080, "sq": 0.10},
		{"y": -0.310, "rx": 0.064, "rz_f": 0.068, "rz_b": 0.064, "sq": 0.08},
		{"y": -0.425, "rx": 0.056, "rz_f": 0.058, "rz_b": 0.056, "sq": 0.08}
	]
	hip.add_child(_mesh_part(_loft_mesh("leg_thigh_v1", thigh_rings, 20, true, true), Vector3.ZERO, pant_mat))

	if is_athlete:
		hip.add_child(_mesh_part(_box(Vector3(0.014, 0.34, 0.022)), Vector3(0.084 if pivot_pos.x > 0 else -0.084, -0.19, 0.0), _mat(trim_col, 0.15, 0.55)))
	elif id == "nawab_e_bhopal":
		hip.add_child(_mesh_part(_box(Vector3(0.008, 0.34, 0.014)), Vector3(0.082 if pivot_pos.x > 0 else -0.082, -0.19, 0.0), _mat(trim_col, 0.72, 0.30)))

	# Knee joint (-0.42m from hip)
	var knee := Node3D.new()
	knee.name = "Knee"
	knee.position = Vector3(0, -0.42, 0)
	hip.add_child(knee)

	# Contoured tactical knee pad for non-trackwear fighters
	if not is_athlete:
		knee.add_child(_mesh_part(_capsule(0.042, 0.082, 12), Vector3(0, -0.008, 0.036), _leather_mat(pant_col.darkened(0.28), 0.58), Vector3.ZERO, Vector3(1.0, 0.85, 0.60)))
	else:
		knee.add_child(_mesh_part(_box(Vector3(0.014, 0.34, 0.022)), Vector3(0.060 if pivot_pos.x > 0 else -0.060, -0.18, 0.0), _mat(trim_col, 0.15, 0.55)))

	# Sculpted gastrocnemius calf tapering down to slim ankle (-0.40m)
	var shin_rings := [
		{"y":  0.025, "rx": 0.055, "rz_f": 0.058, "rz_b": 0.054, "sq": 0.08},
		{"y": -0.095, "rx": 0.058, "rz_f": 0.054, "rz_b": 0.068, "sq": 0.08},
		{"y": -0.215, "rx": 0.051, "rz_f": 0.048, "rz_b": 0.058, "sq": 0.08},
		{"y": -0.345, "rx": 0.042, "rz_f": 0.042, "rz_b": 0.044, "sq": 0.08},
		{"y": -0.395, "rx": 0.044, "rz_f": 0.045, "rz_b": 0.045, "sq": 0.10}
	]
	knee.add_child(_mesh_part(_loft_mesh("leg_shin_v1", shin_rings, 20, true, true), Vector3.ZERO, pant_dark))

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

	# Shoulder harness straps hugging clavicles & chest naturally
	for sx in [-1.0, 1.0]:
		torso.add_child(_mesh_part(_box(Vector3(0.036, 0.016, 0.22)), Vector3(sx * 0.115, 0.255, -0.01), strap_m, Vector3(-12, 0, sx * -10)))
		torso.add_child(_mesh_part(_box(Vector3(0.034, 0.27, 0.014)), Vector3(sx * 0.115, 0.095, 0.112), strap_m, Vector3(4, 0, 0)))
		torso.add_child(_mesh_part(_box(Vector3(0.038, 0.022, 0.018)), Vector3(sx * 0.115, 0.07, 0.118), metal_m))
	torso.add_child(_mesh_part(_box(Vector3(0.22, 0.016, 0.014)), Vector3(0, 0.07, 0.118), strap_m))

	# Ergonomic contoured 30L tactical daypack hugging upper back
	var pack_rings := [
		{"y": -0.18, "rx": 0.132, "rz_f": 0.055, "rz_b": 0.082, "sq": 0.32},
		{"y": -0.08, "rx": 0.140, "rz_f": 0.062, "rz_b": 0.092, "sq": 0.34},
		{"y":  0.08, "rx": 0.136, "rz_f": 0.060, "rz_b": 0.090, "sq": 0.32},
		{"y":  0.18, "rx": 0.122, "rz_f": 0.050, "rz_b": 0.076, "sq": 0.26},
		{"y":  0.22, "rx": 0.095, "rz_f": 0.038, "rz_b": 0.055, "sq": 0.20}
	]
	torso.add_child(_mesh_part(_loft_mesh("backpack_main_v1", pack_rings, 20, true, true), Vector3(0, 0.03, -0.152), pack_m))
	torso.add_child(_mesh_part(_box(Vector3(0.08, 0.032, 0.020)), Vector3(0, 0.265, -0.155), strap_m))

	# Rear organizer pocket & twin compression webbing straps
	torso.add_child(_mesh_part(_box(Vector3(0.20, 0.15, 0.045)), Vector3(0, -0.02, -0.245), pack_dark))
	torso.add_child(_mesh_part(_box(Vector3(0.205, 0.016, 0.048)), Vector3(0, 0.03, -0.246), trim_m))
	for sx in [-0.075, 0.075]:
		torso.add_child(_mesh_part(_box(Vector3(0.022, 0.29, 0.014)), Vector3(sx, 0.03, -0.242), strap_m))
		torso.add_child(_mesh_part(_box(Vector3(0.028, 0.022, 0.020)), Vector3(sx, 0.09, -0.245), metal_m))

	# Side canteen pouch & rolled waterproof tarp below
	torso.add_child(_mesh_part(_cyl(0.034, 0.032, 0.13, 12), Vector3(-0.155, -0.02, -0.165), pack_dark))
	torso.add_child(_mesh_part(_cyl(0.018, 0.018, 0.026, 10), Vector3(-0.155, 0.058, -0.165), metal_m))
	torso.add_child(_mesh_part(_box(Vector3(0.048, 0.15, 0.085)), Vector3(0.155, -0.02, -0.165), pack_dark))

	torso.add_child(_mesh_part(_cyl(0.042, 0.042, 0.28, 12), Vector3(0, -0.165, -0.175), pack_dark if not is_nawab else _cloth_mat(Color(0.45, 0.09, 0.12)), Vector3(0, 0, 90)))
	for sx in [-0.09, 0.09]:
		torso.add_child(_mesh_part(_cyl(0.045, 0.045, 0.018, 12), Vector3(sx, -0.165, -0.175), strap_m, Vector3(0, 0, 90)))

	# Character signature detail on pack
	if is_poet:
		torso.add_child(_mesh_part(_cyl(0.030, 0.030, 0.30, 10), Vector3(0, 0.24, -0.175), _cloth_mat(Color(0.84, 0.79, 0.68)), Vector3(0, 0, 90)))
	elif is_nawab:
		torso.add_child(_mesh_part(_box(Vector3(0.22, 0.020, 0.028)), Vector3(0, 0.15, -0.238), trim_m))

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
		{"y": -0.06, "rx": 0.168, "rz_f": 0.118, "rz_b": 0.114, "sq": 0.24},
		{"y":  0.10, "rx": 0.192, "rz_f": 0.136, "rz_b": 0.122, "sq": 0.26},
		{"y":  0.21, "rx": 0.182, "rz_f": 0.124, "rz_b": 0.116, "sq": 0.22}
	]
	v1.add_child(_mesh_part(_loft_mesh("vest_l1_v1", v1_rings, 24, true, true), Vector3.ZERO, kevlar_l1))
	for sx in [-0.115, 0.115]:
		v1.add_child(_mesh_part(_box(Vector3(0.052, 0.022, 0.20)), Vector3(sx, 0.255, 0.0), strap_m, Vector3(-6, 0, sx * -10)))
	v1.add_child(_mesh_part(_box(Vector3(0.11, 0.036, 0.014)), Vector3(0, 0.16, 0.136), strap_m))
	vest_nodes[1] = v1

	# --- Level 2 Vest: Tactical MOLLE Plate Carrier + Triple AR Shingle ---
	var v2 := Node3D.new()
	v2.visible = false
	torso.add_child(v2)
	var v2_rings := [
		{"y": -0.09, "rx": 0.175, "rz_f": 0.124, "rz_b": 0.118, "sq": 0.26},
		{"y":  0.08, "rx": 0.198, "rz_f": 0.142, "rz_b": 0.128, "sq": 0.28},
		{"y":  0.22, "rx": 0.186, "rz_f": 0.128, "rz_b": 0.120, "sq": 0.24}
	]
	v2.add_child(_mesh_part(_loft_mesh("vest_l2_v1", v2_rings, 24, true, true), Vector3.ZERO, tac_l2))
	for sx in [-0.12, 0.12]:
		v2.add_child(_mesh_part(_box(Vector3(0.062, 0.028, 0.22)), Vector3(sx, 0.260, 0.0), tac_l2, Vector3(-6, 0, sx * -10)))
	# Beveled front SAPI plate pocket + PALS webbing
	v2.add_child(_mesh_part(_box(Vector3(0.24, 0.26, 0.028)), Vector3(0, 0.07, 0.138), tac_l2))
	for my in [0.15, 0.09, 0.03]:
		v2.add_child(_mesh_part(_box(Vector3(0.22, 0.014, 0.012)), Vector3(0, my, 0.152), strap_m))
	for px in [-0.075, 0.0, 0.075]:
		v2.add_child(_mesh_part(_box(Vector3(0.058, 0.11, 0.036)), Vector3(px, -0.05, 0.156), pouch_m))
	vest_nodes[2] = v2

	# --- Level 3 Vest: Heavy 6B43 Ballistic Armor + Collar Yoke & Deltoid Guards ---
	var v3 := Node3D.new()
	v3.visible = false
	torso.add_child(v3)
	var v3_rings := [
		{"y": -0.10, "rx": 0.184, "rz_f": 0.132, "rz_b": 0.125, "sq": 0.30},
		{"y":  0.09, "rx": 0.208, "rz_f": 0.150, "rz_b": 0.135, "sq": 0.32},
		{"y":  0.23, "rx": 0.196, "rz_f": 0.134, "rz_b": 0.128, "sq": 0.28}
	]
	v3.add_child(_mesh_part(_loft_mesh("vest_l3_v1", v3_rings, 24, true, true), Vector3.ZERO, heavy_l3))
	v3.add_child(_mesh_part(_box(Vector3(0.25, 0.27, 0.034)), Vector3(0, 0.08, 0.148), steel_trim))
	# Side & rear neck ballistic collar yoke (open in front so chin moves freely)
	for sx in [-1.0, 1.0]:
		v3.add_child(_mesh_part(_box(Vector3(0.032, 0.065, 0.15)), Vector3(sx * 0.095, 0.285, -0.01), heavy_l3, Vector3(0, 0, sx * -16)))
		v3.add_child(_mesh_part(_box(Vector3(0.085, 0.038, 0.20)), Vector3(sx * 0.16, 0.255, 0.0), heavy_l3, Vector3(0, 0, sx * -18)))
	v3.add_child(_mesh_part(_box(Vector3(0.18, 0.068, 0.032)), Vector3(0, 0.290, -0.085), heavy_l3, Vector3(14, 0, 0)))
	for px in [-0.082, 0.0, 0.082]:
		v3.add_child(_mesh_part(_box(Vector3(0.064, 0.12, 0.042)), Vector3(px, -0.05, 0.168), pouch_m))
		v3.add_child(_mesh_part(_box(Vector3(0.066, 0.018, 0.045)), Vector3(px, -0.01, 0.170), steel_trim))
	v3.add_child(_mesh_part(_box(Vector3(0.11, 0.034, 0.016)), Vector3(0, 0.18, 0.168), _mat(Color(0.76, 0.61, 0.24), 0.72, 0.30)))
	vest_nodes[3] = v3

	# --- Helper for Sleek Anatomically-Fitted Helmet Shell ---
	var _helmet_shell := func(key: String, pad: float) -> ArrayMesh:
		var rings := [
			{"y": 0.115, "rx": 0.082 + pad, "rz_f": 0.045,       "rz_b": 0.112 + pad, "z_off": -0.020, "sq": 0.12},
			{"y": 0.158, "rx": 0.086 + pad, "rz_f": 0.092 + pad, "rz_b": 0.116 + pad, "z_off": -0.008, "sq": 0.14},
			{"y": 0.195, "rx": 0.083 + pad, "rz_f": 0.090 + pad, "rz_b": 0.112 + pad, "z_off": -0.006, "sq": 0.14},
			{"y": 0.232, "rx": 0.068 + pad * 0.85, "rz_f": 0.075 + pad * 0.85, "rz_b": 0.092 + pad * 0.85, "z_off": -0.008, "sq": 0.10},
			{"y": 0.258 + pad * 0.7, "rx": 0.030, "rz_f": 0.036, "rz_b": 0.042, "z_off": -0.008, "sq": 0.06}
		]
		return _loft_mesh(key, rings, 24, false, true)

	# --- Level 1 Helmet: Close-Fitting MICH-2001 Open-Face Helmet ---
	var h1 := Node3D.new()
	h1.visible = false
	head_pivot.add_child(h1)
	var h1_shell := _mat(Color(0.36, 0.38, 0.34), 0.18, 0.48, 0.0, "ballistic", 0.30)
	h1.add_child(_mesh_part(_helmet_shell.call("helm_l1_v1", 0.011), Vector3.ZERO, h1_shell))
	for sx in [-1.0, 1.0]:
		h1.add_child(_mesh_part(_box(Vector3(0.014, 0.065, 0.075)), Vector3(sx * 0.088, 0.138, -0.015), strap_m))
		# Chinstrap along jawline
		h1.add_child(_mesh_part(_box(Vector3(0.010, 0.095, 0.016)), Vector3(sx * 0.062, 0.095, 0.012), strap_m, Vector3(14, 0, sx * 18)))
	h1.add_child(_mesh_part(_box(Vector3(0.08, 0.014, 0.018)), Vector3(0, 0.050, 0.042), strap_m))
	helm_nodes[1] = h1

	# --- Level 2 Helmet: ACH / PASGT Ballistic Kevlar + NVG Mount ---
	var h2 := Node3D.new()
	h2.visible = false
	head_pivot.add_child(h2)
	var h2_shell := _mat(Color(0.22, 0.26, 0.19), 0.12, 0.64, 0.0, "weave", 0.45)
	h2.add_child(_mesh_part(_helmet_shell.call("helm_l2_v1", 0.015), Vector3.ZERO, h2_shell))
	h2.add_child(_mesh_part(_box(Vector3(0.145, 0.016, 0.048)), Vector3(0, 0.178, 0.098), h2_shell, Vector3(12, 0, 0)))
	h2.add_child(_mesh_part(_box(Vector3(0.036, 0.040, 0.018)), Vector3(0, 0.205, 0.106), steel_trim, Vector3(-16, 0, 0)))
	for sx in [-1.0, 1.0]:
		h2.add_child(_mesh_part(_box(Vector3(0.016, 0.075, 0.088)), Vector3(sx * 0.092, 0.135, -0.018), h2_shell, Vector3(0, 0, sx * -6)))
		h2.add_child(_mesh_part(_box(Vector3(0.010, 0.095, 0.016)), Vector3(sx * 0.064, 0.095, 0.012), strap_m, Vector3(14, 0, sx * 18)))
	helm_nodes[2] = h2

	# --- Level 3 Helmet: Spetsnaz Altyn K6-3 Titanium Helmet & Armored Visor ---
	var h3 := Node3D.new()
	h3.visible = false
	head_pivot.add_child(h3)
	var h3_shell := _mat(Color(0.16, 0.18, 0.21), 0.55, 0.36)
	var h3_visor := _mat(Color(0.21, 0.23, 0.26), 0.65, 0.32)
	var slit_m := _mat(Color(0.02, 0.03, 0.04), 0.88, 0.08)
	h3.add_child(_mesh_part(_helmet_shell.call("helm_l3_v1", 0.020), Vector3.ZERO, h3_shell))
	# Wraparound titanium face shield
	var visor_rings := [
		{"y": 0.072, "rx": 0.088, "rz_f": 0.112, "rz_b": 0.042, "z_off": 0.008, "sq": 0.24},
		{"y": 0.130, "rx": 0.094, "rz_f": 0.116, "rz_b": 0.048, "z_off": 0.006, "sq": 0.24},
		{"y": 0.182, "rx": 0.090, "rz_f": 0.106, "rz_b": 0.045, "z_off": 0.002, "sq": 0.20}
	]
	h3.add_child(_mesh_part(_loft_mesh("helm_l3_visor_v1", visor_rings, 22, true, true), Vector3.ZERO, h3_visor))
	# Armored glass viewport slit + steel frame & ear pivots
	h3.add_child(_mesh_part(_box(Vector3(0.112, 0.020, 0.024)), Vector3(0, 0.144, 0.114), slit_m))
	h3.add_child(_mesh_part(_box(Vector3(0.126, 0.010, 0.026)), Vector3(0, 0.160, 0.114), steel_trim))
	h3.add_child(_mesh_part(_box(Vector3(0.126, 0.010, 0.026)), Vector3(0, 0.128, 0.114), steel_trim))
	for sx in [-1.0, 1.0]:
		h3.add_child(_mesh_part(_cyl(0.022, 0.022, 0.022, 12), Vector3(sx * 0.096, 0.140, -0.004), steel_trim, Vector3(0, 0, 90)))
	helm_nodes[3] = h3

	parts["vest_nodes"] = vest_nodes
	parts["helmet_nodes"] = helm_nodes

static func build_character_rig(id: String, parent: Node3D) -> Dictionary:
	for child in parent.get_children():
		child.queue_free()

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

	# Pelvis pivot (world y = 0.91m -> total height ~1.80m human)
	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, PELVIS_STAND_Y, 0)
	parent.add_child(pelvis)
	parts["pelvis"] = pelvis

	var pant_col := Color(0.15, 0.15, 0.17) if is_comedy else (Color(0.82, 0.78, 0.69) if is_poet else (Color(0.16, 0.17, 0.22) if is_nawab else primary.darkened(0.18)))
	var pelvis_rings := [
		{"y": -0.06, "rx": 0.146, "rz_f": 0.092, "rz_b": 0.104, "sq": 0.14},
		{"y":  0.02, "rx": 0.158, "rz_f": 0.100, "rz_b": 0.108, "sq": 0.16},
		{"y":  0.09, "rx": 0.154, "rz_f": 0.098, "rz_b": 0.102, "sq": 0.14}
	]
	pelvis.add_child(_mesh_part(_loft_mesh("pelvis_v1", pelvis_rings, 22, true, true), Vector3.ZERO, _cloth_mat(pant_col)))

	# Thoracic torso pivot relative to pelvis (world y = 0.91 + 0.29 = 1.20m)
	var torso := Node3D.new()
	torso.position = Vector3(0, TORSO_OFFSET_Y, 0)
	pelvis.add_child(torso)
	parts["torso"] = torso

	torso.add_child(_mesh_part(_build_anatomical_torso_mesh(id), Vector3.ZERO, torso_mat))

	# Collar geometry tailored per character
	if is_nawab:
		torso.add_child(_mesh_part(_cyl(0.066, 0.072, 0.060, 20), Vector3(0, 0.315, -0.002), _cloth_mat(primary)))
		torso.add_child(_mesh_part(_cyl(0.068, 0.069, 0.014, 20), Vector3(0, 0.340, -0.002), _mat(secondary, 0.78, 0.26)))
	elif is_poet:
		torso.add_child(_mesh_part(_cyl(0.065, 0.071, 0.052, 20), Vector3(0, 0.310, -0.002), _cloth_mat(primary)))
		torso.add_child(_mesh_part(_cyl(0.066, 0.068, 0.012, 20), Vector3(0, 0.332, -0.002), _mat(Color(0.76, 0.62, 0.26), 0.35, 0.45)))
	elif is_athlete:
		torso.add_child(_mesh_part(_cyl(0.067, 0.073, 0.058, 20), Vector3(0, 0.314, -0.002), _cloth_mat(primary)))
		torso.add_child(_mesh_part(_cyl(0.068, 0.069, 0.012, 20), Vector3(0, 0.338, -0.002), _mat(secondary, 0.20, 0.45)))
	else:
		# Crew-neck cotton tee + folded shirt collar
		torso.add_child(_mesh_part(_cyl(0.064, 0.072, 0.044, 20), Vector3(0, 0.308, -0.002), _cloth_mat(Color(0.86, 0.85, 0.82))))

	# Leather tactical/dress belt + buckle + hip pouches
	var belt_col := Color(0.42, 0.08, 0.11) if is_nawab else (Color(0.28, 0.16, 0.09) if is_poet else Color(0.11, 0.10, 0.09))
	torso.add_child(_mesh_part(_cyl(0.146, 0.149, 0.042, 22), Vector3(0, -0.225, 0), _leather_mat(belt_col), Vector3.ZERO, Vector3(1.02, 1.0, 0.68)))
	torso.add_child(_mesh_part(_box(Vector3(0.052, 0.044, 0.018)), Vector3(0, -0.225, 0.098), _mat(Color(0.78, 0.65, 0.24), 0.85, 0.24)))
	for sx in [-1.0, 1.0]:
		torso.add_child(_mesh_part(_box(Vector3(0.032, 0.065, 0.055)), Vector3(sx * 0.162, -0.23, 0.015), _leather_mat(Color(0.12, 0.12, 0.13))))

	_build_backpack(id, data, torso)

	# Head + Neck attached cleanly at top of trapezius (world y = 1.54m)
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0, 0.34, 0)
	torso.add_child(head_pivot)
	parts["head"] = head_pivot

	var jaw_w := 1.04 if is_nawab else (0.98 if is_poet else (1.02 if is_comedy else 1.00))
	var brow_s := 1.15 if is_nawab else (1.10 if is_poet else 0.95)
	var head_mesh := _build_human_head_mesh("head_" + id, skin, jaw_w, brow_s)
	head_pivot.add_child(_mesh_part(head_mesh, Vector3.ZERO, _skin_mat(skin, true)))

	# Sculpted Ears with helix angle & subtle inner concha shadow
	var ear_mat := _skin_mat(skin.darkened(0.06))
	var ear_inner := _skin_mat(skin.darkened(0.18))
	for side in [-1.0, 1.0]:
		head_pivot.add_child(_mesh_part(_sphere(0.022, 12), Vector3(side * 0.075, 0.135, -0.008), ear_mat, Vector3(-10, side * -18, 0), Vector3(0.32, 1.05, 0.68)))
		head_pivot.add_child(_mesh_part(_sphere(0.012, 10), Vector3(side * 0.077, 0.133, -0.006), ear_inner, Vector3(-10, side * -18, 0), Vector3(0.25, 0.85, 0.50)))

	# Recessed Realistic Eyes inside orbital sockets + upper eyelid fold + brows
	var sclera_m := _mat(Color(0.89, 0.87, 0.84), 0.0, 0.25)
	var iris_m := _mat(Color(0.15, 0.09, 0.06), 0.12, 0.16)
	var pupil_m := _mat(Color(0.02, 0.02, 0.02), 0.2, 0.10)
	var lid_m := _skin_mat(skin.darkened(0.14))
	var brow_m := _hair_mat(hair_col)
	for side in [-1.0, 1.0]:
		var ex: float = side * 0.0285
		var ey := 0.144
		var ez := 0.074
		# Eyeball seated inside socket
		head_pivot.add_child(_mesh_part(_sphere(0.0115, 14), Vector3(ex, ey, ez), sclera_m, Vector3.ZERO, Vector3(1.05, 0.90, 0.85)))
		head_pivot.add_child(_mesh_part(_sphere(0.0065, 12), Vector3(ex, ey, ez + 0.0062), iris_m, Vector3.ZERO, Vector3(1.0, 1.0, 0.55)))
		head_pivot.add_child(_mesh_part(_sphere(0.0032, 8), Vector3(ex, ey, ez + 0.0092), pupil_m))
		# Upper eyelid crease wrapping eyeball -> eliminates cartoonish round-eye stare!
		head_pivot.add_child(_mesh_part(_capsule(0.0042, 0.022, 10), Vector3(ex, ey + 0.0068, ez + 0.0065), lid_m, Vector3(12, side * -14, 90 - side * 5)))
		# Eyebrow matching brow ridge
		head_pivot.add_child(_mesh_part(_capsule(0.0040, 0.028, 10), Vector3(ex, ey + 0.0185, ez + 0.0125), brow_m, Vector3(0, side * -12, 90 - side * 7)))

	# Arms tucked realistically at anatomical shoulder height
	var sleeve_col := primary
	var trim_col := secondary
	var l_arm_dict := _build_arm_limb(Vector3(-0.205, 0.215, -0.004), sleeve_col, trim_col, skin, is_athlete, -1.0, id)
	torso.add_child(l_arm_dict["shoulder"])
	parts["left_arm"] = l_arm_dict["shoulder"]
	parts["left_elbow"] = l_arm_dict["elbow"]

	var r_arm_dict := _build_arm_limb(Vector3(0.205, 0.215, -0.004), sleeve_col, trim_col, skin, is_athlete, 1.0, id)
	torso.add_child(r_arm_dict["shoulder"])
	parts["right_arm"] = r_arm_dict["shoulder"]
	parts["right_elbow"] = r_arm_dict["elbow"]

	# Legs & Footwear
	var shoe_col := Color(0.11, 0.19, 0.13) if is_athlete else (Color(0.42, 0.21, 0.10) if is_poet else (Color(0.08, 0.08, 0.10) if is_nawab else Color(0.22, 0.12, 0.12)))
	var l_leg_dict := _build_leg_limb(Vector3(-0.095, -0.02, 0), pant_col, secondary, shoe_col, is_athlete, id)
	pelvis.add_child(l_leg_dict["hip"])
	parts["left_leg"] = l_leg_dict["hip"]
	parts["left_knee"] = l_leg_dict["knee"]
	parts["left_ankle"] = l_leg_dict["ankle"]

	var r_leg_dict := _build_leg_limb(Vector3(0.095, -0.02, 0), pant_col, secondary, shoe_col, is_athlete, id)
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

static func _build_scalp_hair(id: String, hair_col: Color, receded: bool = false) -> ArrayMesh:
	var key := "hair_scalp_" + id
	var front_z := 0.068 if receded else 0.086
	var rings := [
		{"y": 0.125, "rx": 0.076, "rz_f": -0.015, "rz_b": 0.104, "z_off": -0.008, "sq": 0.08},
		{"y": 0.165, "rx": 0.080, "rz_f": 0.045,  "rz_b": 0.107, "z_off": -0.006, "sq": 0.10},
		{"y": 0.198, "rx": 0.078, "rz_f": front_z, "rz_b": 0.104, "z_off": -0.006, "sq": 0.10},
		{"y": 0.232, "rx": 0.064, "rz_f": 0.074,  "rz_b": 0.088, "z_off": -0.007, "sq": 0.08},
		{"y": 0.256, "rx": 0.028, "rz_f": 0.036,  "rz_b": 0.042, "z_off": -0.007, "sq": 0.04}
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
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, hair_col, false), Vector3.ZERO, hair_m))
			# Sideburns & sculpted groomed imperial mustache + neatly trimmed beard
			for side in [-1.0, 1.0]:
				head_pivot.add_child(_mesh_part(_box(Vector3(0.008, 0.052, 0.020)), Vector3(side * 0.071, 0.135, 0.024), hair_m))
				head_pivot.add_child(_mesh_part(_capsule(0.006, 0.032, 8), Vector3(side * 0.016, 0.104, 0.088), hair_m, Vector3(0, side * -22, 90 - side * 12)))
			head_pivot.add_child(_mesh_part(_capsule(0.011, 0.034, 10), Vector3(0, 0.062, 0.084), hair_m, Vector3(12, 0, 0)))

			# Refined royal velvet Nawabi cap + woven gold band + subtle antique gold kalgi brooch
			var cap_rings := [
				{"y": 0.195, "rx": 0.082, "rz_f": 0.095, "rz_b": 0.108, "z_off": -0.005, "sq": 0.14},
				{"y": 0.250, "rx": 0.076, "rz_f": 0.088, "rz_b": 0.102, "z_off": -0.006, "sq": 0.14},
				{"y": 0.278, "rx": 0.048, "rz_f": 0.058, "rz_b": 0.068, "z_off": -0.006, "sq": 0.10}
			]
			hat_target.add_child(_mesh_part(_loft_mesh("nawab_cap_v1", cap_rings, 22, true, true), Vector3.ZERO, _cloth_mat(data["color_primary"])))
			hat_target.add_child(_mesh_part(_cyl(0.081, 0.083, 0.016, 22), Vector3(0, 0.205, -0.005), gold_m, Vector3.ZERO, Vector3(1.0, 1.0, 1.15)))
			# Sleek kalgi jewel clasp in front
			hat_target.add_child(_mesh_part(_box(Vector3(0.022, 0.026, 0.014)), Vector3(0, 0.232, 0.094), gold_m))
			hat_target.add_child(_mesh_part(_sphere(0.007, 10), Vector3(0, 0.232, 0.102), ruby_m))
			hat_target.add_child(_mesh_part(_cyl(0.003, 0.012, 0.052, 8), Vector3(0, 0.268, 0.090), gold_m, Vector3(-16, 0, 0)))

			# Fitted thin-wire aviator sunglasses resting properly on nose bridge & ears
			for side in [-1.0, 1.0]:
				head_pivot.add_child(_mesh_part(_cyl(0.022, 0.018, 0.005, 16), Vector3(side * 0.029, 0.142, 0.088), lens_m, Vector3(90, 0, side * -6)))
				head_pivot.add_child(_mesh_part(_cyl(0.024, 0.020, 0.003, 16), Vector3(side * 0.029, 0.142, 0.086), gold_m, Vector3(90, 0, side * -6)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.004, 0.004, 0.092)), Vector3(side * 0.068, 0.146, 0.042), gold_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.026, 0.004, 0.005)), Vector3(0, 0.152, 0.090), gold_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.018, 0.004, 0.005)), Vector3(0, 0.143, 0.090), gold_m))

		"shawl":
			var frame_m := _mat(Color(0.24, 0.15, 0.09), 0.55, 0.28)
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, hair_col, true), Vector3.ZERO, hair_m))
			# Sideburns & veteran salt-and-pepper beard + mustache
			for side in [-1.0, 1.0]:
				head_pivot.add_child(_mesh_part(_box(Vector3(0.008, 0.050, 0.022)), Vector3(side * 0.071, 0.132, 0.020), hair_m))
				head_pivot.add_child(_mesh_part(_capsule(0.005, 0.026, 8), Vector3(side * 0.014, 0.104, 0.087), hair_m, Vector3(0, side * -20, 90 - side * 8)))
			head_pivot.add_child(_mesh_part(_capsule(0.015, 0.040, 10), Vector3(0, 0.064, 0.082), hair_m, Vector3(10, 0, 0)))
			# Classic round tortoise-shell reading spectacles
			for side in [-1.0, 1.0]:
				var rim := TorusMesh.new()
				rim.inner_radius = 0.016
				rim.outer_radius = 0.020
				head_pivot.add_child(_mesh_part(rim, Vector3(side * 0.029, 0.144, 0.087), frame_m, Vector3(90, 0, 0)))
				head_pivot.add_child(_mesh_part(_box(Vector3(0.004, 0.004, 0.090)), Vector3(side * 0.068, 0.146, 0.042), frame_m))
			head_pivot.add_child(_mesh_part(_box(Vector3(0.018, 0.004, 0.005)), Vector3(0, 0.145, 0.088), frame_m))

		"mustache":
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, hair_col, false), Vector3.ZERO, hair_m))
			# Signature sculpted curled handlebar mustache
			head_pivot.add_child(_mesh_part(_capsule(0.008, 0.036, 10), Vector3(0, 0.104, 0.090), hair_m, Vector3(0, 0, 90)))
			for side in [-1.0, 1.0]:
				head_pivot.add_child(_mesh_part(_capsule(0.0055, 0.028, 10), Vector3(side * 0.024, 0.108, 0.084), hair_m, Vector3(0, side * -26, side * 52)))
			# Embroidered white & teal Lucknowi velvet Topi
			var topi_rings := [
				{"y": 0.195, "rx": 0.079, "rz_f": 0.092, "rz_b": 0.105, "z_off": -0.005, "sq": 0.12},
				{"y": 0.242, "rx": 0.074, "rz_f": 0.086, "rz_b": 0.098, "z_off": -0.005, "sq": 0.12},
				{"y": 0.258, "rx": 0.056, "rz_f": 0.066, "rz_b": 0.076, "z_off": -0.005, "sq": 0.10}
			]
			hat_target.add_child(_mesh_part(_loft_mesh("comedy_topi_v1", topi_rings, 22, true, true), Vector3.ZERO, _cloth_mat(Color(0.88, 0.86, 0.80)), Vector3(-4, 0, 3)))
			hat_target.add_child(_mesh_part(_cyl(0.078, 0.080, 0.014, 22), Vector3(0, 0.205, -0.005), _cloth_mat(data["color_secondary"]), Vector3(-4, 0, 3), Vector3(1.0, 1.0, 1.15)))

		"hockey_stick":
			head_pivot.add_child(_mesh_part(_build_scalp_hair(id, hair_col, false), Vector3.ZERO, hair_m))
			# Athletic swept hair crest & nape taper + performance sweatband
			hat_target.add_child(_mesh_part(_capsule(0.036, 0.095, 12), Vector3(0, 0.236, 0.002), hair_m, Vector3(84, 0, 0), Vector3(1.45, 1.0, 0.52)))
			hat_target.add_child(_mesh_part(_cyl(0.082, 0.082, 0.024, 22), Vector3(0, 0.184, -0.004), _cloth_mat(data["color_primary"]), Vector3(-8, 0, 0), Vector3(1.0, 1.0, 1.15)))
			hat_target.add_child(_mesh_part(_cyl(0.083, 0.083, 0.008, 22), Vector3(0, 0.184, -0.004), _mat(data["color_secondary"], 0.15, 0.5), Vector3(-8, 0, 0), Vector3(1.0, 1.0, 1.15)))

static func _build_torso_extras(id: String, data: Dictionary, torso: Node3D) -> void:
	match data["accessory"]:
		"shawl":
			var shawl_m := _cloth_mat(data["color_secondary"], 0.90)
			var gold_b := _mat(Color(0.76, 0.62, 0.24), 0.35, 0.45)
			var kurta_m := _cloth_mat(data["color_primary"], 0.88)
			# Tailored split chikankari kurta skirt below waist (world y ~ 0.91 -> 0.72)
			torso.add_child(_mesh_part(_box(Vector3(0.31, 0.18, 0.095)), Vector3(0, -0.35, -0.055), kurta_m))
			torso.add_child(_mesh_part(_box(Vector3(0.315, 0.016, 0.098)), Vector3(0, -0.435, -0.055), gold_b))
			for side in [-1.0, 1.0]:
				torso.add_child(_mesh_part(_box(Vector3(0.145, 0.18, 0.090)), Vector3(side * 0.082, -0.35, 0.048), kurta_m))
				torso.add_child(_mesh_part(_box(Vector3(0.148, 0.016, 0.094)), Vector3(side * 0.082, -0.435, 0.048), gold_b))

			# Smooth lofted Kashmiri pashmina shawl draped over left shoulder, chest, and back
			var shawl_sh_rings := [
				{"y": -0.02, "rx": 0.16, "rz_f": 0.125, "rz_b": 0.125, "sq": 0.16},
				{"y":  0.03, "rx": 0.13, "rz_f": 0.118, "rz_b": 0.118, "sq": 0.14}
			]
			torso.add_child(_mesh_part(_loft_mesh("poet_shawl_top_v1", shawl_sh_rings, 18, true, true), Vector3(-0.02, 0.22, -0.002), shawl_m, Vector3(0, 0, -14)))
			var drape_rings := [
				{"y": -0.26, "rx": 0.058, "rz_f": 0.020, "rz_b": 0.018, "sq": 0.26},
				{"y":  0.00, "rx": 0.068, "rz_f": 0.022, "rz_b": 0.020, "sq": 0.24},
				{"y":  0.22, "rx": 0.062, "rz_f": 0.020, "rz_b": 0.018, "sq": 0.22}
			]
			var drape_m := _loft_mesh("poet_shawl_drape_v1", drape_rings, 16, true, true)
			torso.add_child(_mesh_part(drape_m, Vector3(-0.082, 0.02, 0.106), shawl_m, Vector3(4, 12, -16)))
			torso.add_child(_mesh_part(_box(Vector3(0.012, 0.44, 0.014)), Vector3(-0.035, 0.01, 0.122), gold_b, Vector3(4, 12, -16)))
			torso.add_child(_mesh_part(drape_m, Vector3(-0.078, 0.05, -0.104), shawl_m, Vector3(-4, -10, 14)))

			# Fountain pen clip in chest pocket
			torso.add_child(_mesh_part(_cyl(0.006, 0.006, 0.095, 8), Vector3(0.095, 0.11, 0.126), _mat(Color(0.80, 0.66, 0.22), 0.85, 0.22), Vector3(0, 0, 8)))

		"hockey_stick":
			var gold_a := _mat(data["color_secondary"], 0.22, 0.48)
			# Athletic track jacket front zip & brass piping
			torso.add_child(_mesh_part(_box(Vector3(0.014, 0.48, 0.016)), Vector3(0, 0.02, 0.122), gold_a))
			torso.add_child(_mesh_part(_box(Vector3(0.34, 0.028, 0.23)), Vector3(0, 0.12, 0.005), gold_a))
			torso.add_child(_mesh_part(_cyl(0.022, 0.022, 0.012, 12), Vector3(0.095, 0.18, 0.124), _mat(Color(0.84, 0.68, 0.22), 0.88, 0.22), Vector3(90, 0, 0)))

			# Composite field hockey stick mounted across back pack
			var stick := Node3D.new()
			stick.position = Vector3(0.04, 0.04, -0.275)
			stick.rotation_degrees = Vector3(0, 0, -28)
			stick.add_child(_mesh_part(_cyl(0.016, 0.016, 0.86, 10), Vector3(0, 0.04, 0), _mat(Color(0.14, 0.15, 0.16), 0.25, 0.42)))
			stick.add_child(_mesh_part(_cyl(0.018, 0.018, 0.24, 10), Vector3(0, 0.34, 0), gold_a))
			stick.add_child(_mesh_part(_box(Vector3(0.13, 0.044, 0.026)), Vector3(0.06, -0.39, 0), _mat(Color(0.10, 0.10, 0.12), 0.2, 0.45), Vector3(0, 0, -18)))
			torso.add_child(stick)

	if id == "nawab_e_bhopal":
		var coat_mat := _cloth_mat(data["color_primary"], 0.80)
		var gold_trim := _mat(data["color_secondary"], 0.84, 0.24)
		var crimson_silk := _cloth_mat(Color(0.48, 0.08, 0.11), 0.72)
		# Tailored split sherwani coat lower panels with gold hem trim
		torso.add_child(_mesh_part(_box(Vector3(0.32, 0.20, 0.098)), Vector3(0, -0.36, -0.056), coat_mat))
		torso.add_child(_mesh_part(_box(Vector3(0.325, 0.018, 0.102)), Vector3(0, -0.455, -0.056), gold_trim))
		for side in [-1.0, 1.0]:
			torso.add_child(_mesh_part(_box(Vector3(0.15, 0.20, 0.092)), Vector3(side * 0.085, -0.36, 0.048), coat_mat))
			torso.add_child(_mesh_part(_box(Vector3(0.154, 0.018, 0.096)), Vector3(side * 0.085, -0.455, 0.048), gold_trim))
			torso.add_child(_mesh_part(_box(Vector3(0.095, 0.018, 0.075)), Vector3(side * 0.155, 0.255, -0.002), gold_trim, Vector3(0, 0, side * -14)))
		# Center antique brass button placket
		torso.add_child(_mesh_part(_box(Vector3(0.036, 0.46, 0.018)), Vector3(0, 0.02, 0.120), gold_trim))
		for by in [0.18, 0.09, 0.00, -0.09, -0.18]:
			torso.add_child(_mesh_part(_sphere(0.011, 10), Vector3(0, by, 0.129), gold_trim))
		# Crimson silk pocket square + left hip sash tail
		torso.add_child(_mesh_part(_box(Vector3(0.055, 0.032, 0.016)), Vector3(0.095, 0.135, 0.122), crimson_silk))
		torso.add_child(_mesh_part(_box(Vector3(0.050, 0.16, 0.026)), Vector3(-0.152, -0.32, 0.068), crimson_silk, Vector3(0, 0, 8)))
		torso.add_child(_mesh_part(_box(Vector3(0.052, 0.018, 0.028)), Vector3(-0.162, -0.395, 0.068), gold_trim, Vector3(0, 0, 8)))

	if id == "comedy_king":
		var teal_m := _cloth_mat(data["color_secondary"])
		var brass_btn := _mat(Color(0.80, 0.66, 0.26), 0.78, 0.28)
		# Open linen camp-collar over white crew tee + tailored buttons
		torso.add_child(_mesh_part(_box(Vector3(0.085, 0.21, 0.018)), Vector3(0, 0.14, 0.120), _cloth_mat(Color(0.88, 0.87, 0.84))))
		for side in [-1.0, 1.0]:
			torso.add_child(_mesh_part(_box(Vector3(0.048, 0.22, 0.022)), Vector3(side * 0.058, 0.135, 0.122), teal_m, Vector3(0, 0, side * -8)))
		for by in [0.00, -0.08, -0.16]:
			torso.add_child(_mesh_part(_sphere(0.009, 8), Vector3(0, by, 0.118), brass_btn))
		torso.add_child(_mesh_part(_box(Vector3(0.052, 0.030, 0.016)), Vector3(0.105, 0.115, 0.120), _cloth_mat(Color(0.84, 0.68, 0.26))))

static func build_weapon_mesh(weapon_id: String) -> Node3D:
	var root := Node3D.new()
	var gunmetal := _mat(Color(0.16, 0.17, 0.19), 0.75, 0.35)
	var dark_steel := _mat(Color(0.08, 0.08, 0.10), 0.85, 0.25)
	var wood := _mat(Color(0.40, 0.23, 0.12), 0.05, 0.55, 0.0, "leather", 0.2)
	var optic_lens := _mat(Color(0.2, 0.75, 1.0), 0.8, 0.1, 0.6)

	match weapon_id:
		"assault_rifle":
			root.add_child(_mesh_part(_box(Vector3(0.052, 0.075, 0.38)), Vector3(0, 0.0, 0.16), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.044, 0.058, 0.24)), Vector3(0, 0.0, 0.44), dark_steel))
			root.add_child(_mesh_part(_cyl(0.014, 0.014, 0.22, 8), Vector3(0, 0.008, 0.64), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.040, 0.13, 0.18)), Vector3(0, -0.015, -0.08), dark_steel))
			root.add_child(_mesh_part(_box(Vector3(0.036, 0.16, 0.060)), Vector3(0, -0.11, 0.24), dark_steel, Vector3(14, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.032, 0.095, 0.042)), Vector3(0, -0.075, 0.06), dark_steel, Vector3(-18, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.038, 0.042, 0.080)), Vector3(0, 0.058, 0.14), dark_steel))
			root.add_child(_mesh_part(_sphere(0.009, 8), Vector3(0, 0.058, 0.15), _mat(Color(1.0, 0.2, 0.15), 0.0, 0.2, 2.0)))
			var muzzle := Node3D.new()
			muzzle.name = "MuzzlePoint"
			muzzle.position = Vector3(0, 0.008, 0.76)
			root.add_child(muzzle)
		"sniper":
			root.add_child(_mesh_part(_box(Vector3(0.048, 0.072, 0.50)), Vector3(0, -0.008, 0.20), wood))
			root.add_child(_mesh_part(_box(Vector3(0.042, 0.105, 0.21)), Vector3(0, -0.025, -0.13), wood))
			root.add_child(_mesh_part(_cyl(0.014, 0.018, 0.56, 10), Vector3(0, 0.016, 0.66), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.034, 0.034, 0.060)), Vector3(0, 0.016, 0.95), gunmetal))
			root.add_child(_mesh_part(_cyl(0.024, 0.024, 0.30, 12), Vector3(0, 0.072, 0.22), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.028, 0.028, 0.035, 12), Vector3(0, 0.072, 0.38), optic_lens, Vector3(90, 0, 0)))
			for side in [-1, 1]:
				root.add_child(_mesh_part(_cyl(0.008, 0.008, 0.15, 6), Vector3(side * 0.05, -0.075, 0.50), dark_steel, Vector3(0, 0, side * 22)))
			var muzzle := Node3D.new()
			muzzle.name = "MuzzlePoint"
			muzzle.position = Vector3(0, 0.016, 0.98)
			root.add_child(muzzle)
		"shotgun":
			root.add_child(_mesh_part(_box(Vector3(0.054, 0.080, 0.28)), Vector3(0, 0.0, 0.10), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.042, 0.095, 0.20)), Vector3(0, -0.025, -0.10), wood, Vector3(-10, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.018, 0.018, 0.44, 10), Vector3(0, 0.020, 0.42), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.014, 0.014, 0.36, 8), Vector3(0, -0.012, 0.38), gunmetal, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.048, 0.046, 0.14)), Vector3(0, -0.016, 0.38), wood))
			var muzzle := Node3D.new()
			muzzle.name = "MuzzlePoint"
			muzzle.position = Vector3(0, 0.020, 0.65)
			root.add_child(muzzle)
		"smg":
			root.add_child(_mesh_part(_box(Vector3(0.048, 0.068, 0.24)), Vector3(0, 0.0, 0.09), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.038, 0.12, 0.075)), Vector3(0, -0.068, 0.04), dark_steel, Vector3(10, 0, 0)))
			root.add_child(_mesh_part(_box(Vector3(0.034, 0.085, 0.15)), Vector3(0, -0.016, -0.12), dark_steel))
			root.add_child(_mesh_part(_cyl(0.013, 0.013, 0.13, 8), Vector3(0, 0.0, 0.38), dark_steel, Vector3(90, 0, 0)))
			var muzzle_smg := Node3D.new()
			muzzle_smg.name = "MuzzlePoint"
			muzzle_smg.position = Vector3(0, 0.0, 0.46)
			root.add_child(muzzle_smg)
		"dmr":
			root.add_child(_mesh_part(_box(Vector3(0.050, 0.074, 0.44)), Vector3(0, 0.0, 0.18), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.042, 0.095, 0.20)), Vector3(0, -0.018, -0.11), wood))
			root.add_child(_mesh_part(_cyl(0.015, 0.017, 0.46, 10), Vector3(0, 0.016, 0.54), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.020, 0.020, 0.20, 10), Vector3(0, 0.062, 0.27), dark_steel, Vector3(90, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.024, 0.024, 0.026, 10), Vector3(0, 0.062, 0.36), optic_lens, Vector3(90, 0, 0)))
			var muzzle_dmr := Node3D.new()
			muzzle_dmr.name = "MuzzlePoint"
			muzzle_dmr.position = Vector3(0, 0.016, 0.78)
			root.add_child(muzzle_dmr)
		"pistol":
			root.add_child(_mesh_part(_box(Vector3(0.038, 0.052, 0.18)), Vector3(0, 0.024, 0.05), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.032, 0.105, 0.058)), Vector3(0, -0.058, -0.03), dark_steel, Vector3(8, 0, 0)))
			root.add_child(_mesh_part(_cyl(0.012, 0.012, 0.085, 8), Vector3(0, 0.024, 0.22), dark_steel, Vector3(90, 0, 0)))
			var muzzle_pst := Node3D.new()
			muzzle_pst.name = "MuzzlePoint"
			muzzle_pst.position = Vector3(0, 0.024, 0.27)
			root.add_child(muzzle_pst)
		"lmg":
			root.add_child(_mesh_part(_box(Vector3(0.058, 0.084, 0.44)), Vector3(0, 0.008, 0.18), gunmetal))
			root.add_child(_mesh_part(_box(Vector3(0.046, 0.105, 0.20)), Vector3(0, -0.025, -0.14), dark_steel))
			root.add_child(_mesh_part(_box(Vector3(0.052, 0.14, 0.085)), Vector3(0, -0.12, 0.09), dark_steel))
			root.add_child(_mesh_part(_cyl(0.017, 0.019, 0.50, 10), Vector3(0, 0.016, 0.58), dark_steel, Vector3(90, 0, 0)))
			for side in [-1, 1]:
				root.add_child(_mesh_part(_cyl(0.008, 0.008, 0.16, 6), Vector3(side * 0.05, -0.075, 0.50), dark_steel, Vector3(0, 0, side * 22)))
			var muzzle_lmg := Node3D.new()
			muzzle_lmg.name = "MuzzlePoint"
			muzzle_lmg.position = Vector3(0, 0.016, 0.85)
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
	var data := get_data(id)
	var root := Node3D.new()
	root.position = Vector3.ZERO

	var canopy_pivot := Node3D.new()
	canopy_pivot.name = "CanopyPivot"
	canopy_pivot.position = Vector3(0.0, 1.42, 0.0)
	root.add_child(canopy_pivot)

	var pri_mat := _mat(data["color_primary"], 0.04, 0.56)
	var sec_mat := _mat(data["color_secondary"], 0.04, 0.56)
	var intake_mat := _mat(Color(0.05, 0.06, 0.08), 0.05, 0.85)
	var cord_mat := _mat(Color(0.90, 0.92, 0.95), 0.08, 0.68)
	var strap_mat := _mat(Color(0.14, 0.15, 0.17), 0.10, 0.72)
	var toggle_mat := _mat(Color(0.96, 0.58, 0.12), 0.05, 0.40)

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

		var intake := MeshInstance3D.new()
		intake.mesh = intake_mesh
		intake.material_override = intake_mat
		intake.position = Vector3(cell_x, cell_y - 0.02, -0.78)
		intake.rotation.z = cell_roll
		canopy_pivot.add_child(intake)

		if ci < 3:
			var seam_x := (fi + 0.5) * 0.52
			var seam_y := canopy_y + 0.28 - pow(fi + 0.5, 2.0) * 0.045
			var seam := MeshInstance3D.new()
			seam.mesh = seam_mesh
			seam.material_override = intake_mat
			seam.position = Vector3(seam_x, seam_y - 0.02, 0.02)
			seam.rotation.z = -(fi + 0.5) * deg_to_rad(7.5)
			canopy_pivot.add_child(seam)

	var stab_mesh := BoxMesh.new()
	stab_mesh.size = Vector3(0.05, 0.44, 1.38)
	for sx in [-1.0, 1.0]:
		var stab := MeshInstance3D.new()
		stab.mesh = stab_mesh
		stab.material_override = pri_mat
		stab.position = Vector3(sx * 1.88, canopy_y - 0.24, 0.06)
		stab.rotation.z = deg_to_rad(-sx * 24.0)
		canopy_pivot.add_child(stab)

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
		var shoulder_pt := Vector3(sx * 0.14, 0.0, 0.0)
		var split_pt := Vector3(sx * 0.36, 0.82, 0.0)
		_add_cord.call(split_pt, shoulder_pt, 0.018, strap_mat)

		for rib_x in [0.54, 1.46]:
			for rib_z in [-0.48, 0.46]:
				var rib_y := canopy_y + 0.22 - pow(rib_x / 0.52, 2.0) * 0.042
				_add_cord.call(Vector3(sx * rib_x, rib_y, rib_z), split_pt, 0.010, cord_mat)

		var brake_top := Vector3(sx * 1.15, canopy_y + 0.06, 0.68)
		var hand_pt := Vector3(sx * 0.26, 0.40, 0.12)
		_add_cord.call(brake_top, hand_pt, 0.008, cord_mat)
		var toggle := MeshInstance3D.new()
		toggle.mesh = _cyl(0.020, 0.020, 0.095, 6)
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
		var torso_yaw: float = clampf(aim_yaw_rel * 0.50 + look_follow_yaw + turn_lead * 0.65, -0.78, 0.78) - twist_pelvis * 0.75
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
	var stance_splay: float = deg_to_rad(5.5) if (absf(lean) > 0.1 or not moving) else deg_to_rad(2.0)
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
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-7.0), 0.28)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, -swing * 0.78, 0.32)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, 0.0, 0.28)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, deg_to_rad(7.0), 0.28)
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
			r_arm.rotation.z = lerpf(r_arm.rotation.z, 0.0, 0.26)
			l_arm.rotation.x = lerpf(l_arm.rotation.x, deg_to_rad(-32.0) - clampf(aim_pitch * 0.4, -0.4, 0.4), 0.26)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, deg_to_rad(-26.0) + arm_yaw_aim, 0.26)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-14.0), 0.26)
			if r_elb:
				r_elb.rotation.x = lerpf(r_elb.rotation.x, deg_to_rad(-98.0 if scoped else -72.0), 0.26)
			if l_elb:
				l_elb.rotation.x = lerpf(l_elb.rotation.x, deg_to_rad(-82.0), 0.26)
		else:
			var sw: float = sin(idle_time * 1.6) * 0.030
			l_arm.rotation.x = lerpf(l_arm.rotation.x, sw, 0.2)
			l_arm.rotation.y = lerpf(l_arm.rotation.y, 0.0, 0.2)
			l_arm.rotation.z = lerpf(l_arm.rotation.z, deg_to_rad(-8.0), 0.2)
			r_arm.rotation.x = lerpf(r_arm.rotation.x, -sw, 0.2)
			r_arm.rotation.y = lerpf(r_arm.rotation.y, 0.0, 0.2)
			r_arm.rotation.z = lerpf(r_arm.rotation.z, deg_to_rad(8.0), 0.2)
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
