class_name AvatarHead
extends RefCounted
# Sculpted head for the custom avatars, built from real adult proportions
# (head space: y up from the neck pivot, +z = face). Profiles below are the
# midline front depth, back depth and half width per height, smoothed with
# Catmull-Rom; facial features (nose, lips, sockets, cheekbones, brow ridge,
# chin) are added as smooth bumps on the front of the surface.
# UVs: u = 0.5 is dead front, v = 0 at Y0 (neck) .. 1 at Y1 (crown) — the
# head texture is painted in the same (x, y) space (see paint()).

const Y0 := -0.065
const Y1 := 0.256
const RINGS := 64
const SEGS := 64

# [y, value] tables (male); female variants scale / tweak these.
const FRONT_Z := [[-0.065, 0.046], [-0.02, 0.047], [0.012, 0.050], [0.024, 0.058], [0.034, 0.080], [0.044, 0.090],
	[0.056, 0.091], [0.068, 0.089], [0.080, 0.090], [0.095, 0.092], [0.115, 0.092], [0.126, 0.089], [0.138, 0.085],
	[0.152, 0.089], [0.166, 0.093], [0.188, 0.093], [0.208, 0.086], [0.226, 0.069], [0.240, 0.048], [0.250, 0.026], [0.256, 0.0]]
const BACK_Z := [[-0.065, -0.050], [0.0, -0.050], [0.04, -0.055], [0.07, -0.071], [0.10, -0.089], [0.13, -0.100],
	[0.16, -0.105], [0.19, -0.102], [0.215, -0.090], [0.235, -0.068], [0.248, -0.042], [0.256, 0.0]]
const HALF_W := [[-0.065, 0.047], [0.0, 0.0455], [0.024, 0.047], [0.042, 0.056], [0.066, 0.0625], [0.09, 0.064],
	[0.115, 0.067], [0.145, 0.070], [0.175, 0.073], [0.20, 0.072], [0.222, 0.064], [0.240, 0.047], [0.250, 0.027], [0.256, 0.0]]
# Front superellipse exponent: < 2 = tapered (V jaw / chin), > 2 = fuller.
const P_FRONT := [[-0.065, 2.0], [0.02, 2.0], [0.04, 1.45], [0.06, 1.55], [0.085, 1.9], [0.12, 2.3], [0.16, 2.5], [0.20, 2.4], [0.256, 2.0]]

static var _cache: Dictionary = {}

static func _g(a: float, b: float) -> float:
	return exp(-a * a - b * b)

static func _cr(tbl: Array, y: float) -> float:
	var n := tbl.size()
	if y <= tbl[0][0]:
		return tbl[0][1]
	if y >= tbl[n - 1][0]:
		return tbl[n - 1][1]
	var i := 0
	while i < n - 2 and y > tbl[i + 1][0]:
		i += 1
	var y1: float = tbl[i][0]
	var y2: float = tbl[i + 1][0]
	var p1: float = tbl[i][1]
	var p2: float = tbl[i + 1][1]
	var p0: float = tbl[maxi(i - 1, 0)][1]
	var p3: float = tbl[mini(i + 2, n - 1)][1]
	var t := (y - y1) / maxf(y2 - y1, 1e-6)
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

# Per-gender shape parameters.
static func _shape(fem: bool) -> Dictionary:
	if fem:
		return {"s": 0.955, "jaw": 0.88, "chin": 0.72, "brow": 0.30, "nose": 0.72, "lips": 1.30, "cheek": 1.25, "neck": 0.84}
	return {"s": 1.0, "jaw": 1.0, "chin": 1.0, "brow": 1.0, "nose": 1.0, "lips": 1.0, "cheek": 1.0, "neck": 1.0}

# Base (feature-less) surface point at height y, angle phi (0 = front).
static func base_point(y: float, phi: float, sh: Dictionary) -> Vector3:
	var fz: float = _cr(FRONT_Z, y)
	var bz: float = _cr(BACK_Z, y)
	var hw: float = _cr(HALF_W, y)
	# Narrower lower face / neck on the female head.
	var jaw_k: float = lerpf(1.0, float(sh["jaw"]), smoothstep(0.11, 0.05, y) * smoothstep(-0.01, 0.03, y))
	var neck_k: float = lerpf(1.0, float(sh["neck"]), smoothstep(0.035, 0.0, y))
	hw *= jaw_k * neck_k
	fz *= lerpf(1.0, float(sh["neck"]), smoothstep(0.03, 0.0, y))
	bz *= lerpf(1.0, float(sh["neck"]), smoothstep(0.03, 0.0, y))
	var sx := sin(phi)
	var cz := cos(phi)
	var p: float = _cr(P_FRONT, y) if cz >= 0.0 else 2.2
	var ax := signf(sx) * pow(absf(sx), 2.0 / p)
	var az := signf(cz) * pow(absf(cz), 2.0 / p)
	var z := az * (fz if cz >= 0.0 else -bz)
	return Vector3(ax * hw, y, z)

# Forward relief of the face at (x, y) (metres, added to z on the front).
static func relief(x: float, y: float, sh: Dictionary) -> float:
	var ax := absf(x)
	var d := 0.0
	# Eye sockets and the brow ridge above them.
	d -= 0.0105 * _g((ax - 0.031) / 0.017, (y - 0.138) / 0.0125)
	d += 0.0050 * float(sh["brow"]) * _g((ax - 0.028) / 0.028, (y - 0.157) / 0.0085)
	# Cheekbones, and the soft hollow under them (more on the male face).
	d += 0.0068 * float(sh["cheek"]) * _g((ax - 0.050) / 0.017, (y - 0.121) / 0.016)
	d -= 0.0030 * (2.0 - float(sh["cheek"])) * _g((ax - 0.046) / 0.014, (y - 0.090) / 0.014)
	# Nose: bridge -> tip -> columella, with nostril wings.
	var nk: float = sh["nose"]
	var hn: float = 0.0
	if y > 0.100:
		hn = lerpf(0.0235, 0.0035, smoothstep(0.100, 0.150, y)) * smoothstep(0.155, 0.143, y)
		hn += 0.003 * _g(0.0, (y - 0.125) / 0.012) # gentle dorsum
	else:
		hn = 0.0235 * smoothstep(0.088, 0.100, y)
	var sn: float = lerpf(0.0125, 0.0068, smoothstep(0.100, 0.143, y)) * (0.92 if nk < 1.0 else 1.0)
	d += hn * nk * exp(-pow(x / sn, 2.0))
	d += 0.0072 * nk * _g((ax - 0.0145 * nk) / 0.0062, (y - 0.0965) / 0.0062)
	d -= 0.0022 * _g((ax - 0.020) / 0.004, (y - 0.0985) / 0.008) # alar crease
	# Philtrum groove, lips and the corner of the mouth.
	var lk: float = sh["lips"]
	d += 0.0040 * lk * _g(x / 0.020, (y - 0.0805) / 0.0075)
	d += 0.0058 * lk * _g(x / 0.0205, (y - 0.0735) / 0.0055)
	d -= 0.0034 * _g(x / 0.024, (y - 0.0680) / 0.0028)
	d += 0.0068 * lk * _g(x / 0.0190, (y - 0.0618) / 0.0062)
	d -= 0.0018 * _g((ax - 0.026) / 0.004, (y - 0.068) / 0.004)
	# Chin and the groove above it.
	var ck: float = sh["chin"]
	d -= 0.0030 * _g(x / 0.020, (y - 0.0540) / 0.0045)
	d += 0.0060 * ck * _g(x / (0.0175 * lerpf(0.85, 1.0, ck)), (y - 0.0440) / 0.010)
	# Jaw line: a slight ridge along the mandible towards the ear.
	d += 0.0035 * (2.0 - ck) * 0.5 * _g((ax - 0.052) / 0.010, (y - 0.056) / 0.010)
	return d

static func surface(y: float, phi: float, sh: Dictionary) -> Vector3:
	var p := base_point(y, phi, sh)
	var cz := cos(phi)
	if cz > 0.0:
		var w: float = pow(cz, 0.6)
		var r := relief(p.x, y, sh) * w
		p.z += r
		p.x += r * signf(p.x) * 0.25 * absf(sin(phi))
	return p * float(sh["s"])

static func mesh(fem: bool) -> ArrayMesh:
	var key := "avhead_%s" % ("f" if fem else "m")
	if _cache.has(key):
		return _cache[key]
	var sh := _shape(fem)
	var pos_grid: Array = []
	var uv_grid: Array = []
	for r in RINGS:
		var v := float(r) / float(RINGS - 1)
		# Denser rings through the face.
		var y := lerpf(Y0, Y1, v)
		var row_p: Array = []
		var row_uv: Array = []
		for s in SEGS:
			var u := float(s) / float(SEGS)
			var phi := (u - 0.5) * TAU
			row_p.append(surface(y, phi, sh))
			row_uv.append(Vector2(u_warp(u), v))
		pos_grid.append(row_p)
		uv_grid.append(row_uv)
	var m := Characters._mesh_from_grid(pos_grid, uv_grid, [], true, false, true)
	_cache[key] = m
	return m

# Point on the face nearest to (x, y), for placing eyes / ears.
static func face_point(x: float, y: float, fem: bool) -> Vector3:
	var sh := _shape(fem)
	var best := Vector3.ZERO
	var bd := 1e9
	for i in 181:
		var phi := lerpf(-PI * 0.5, PI * 0.5, float(i) / 180.0)
		var p := surface(y / float(sh["s"]), phi, sh)
		var dd := absf(p.x - x)
		if dd < bd:
			bd = dd
			best = p
	return best

# ---------------------------------------------------------------- hair shell
# Hairline height for angle phi (0 = front, PI = nape).
static func hairline(phi: float, fem: bool) -> float:
	var a := absf(phi)
	var tbl := [[0.0, 0.214], [0.42, 0.211], [0.72, 0.199], [1.05, 0.180], [1.35, 0.170], [1.55, 0.172], [1.80, 0.140], [2.20, 0.090], [2.70, 0.058], [PI, 0.050]]
	if fem:
		tbl = [[0.0, 0.211], [0.42, 0.208], [0.72, 0.197], [1.05, 0.176], [1.35, 0.160], [1.55, 0.150], [1.80, 0.110], [2.20, 0.070], [2.70, 0.045], [PI, 0.040]]
	return _cr(tbl, a)

# Scalp hair as a shell over the skull: thick on top, thin above the ears,
# tucked under the skin below the hairline so the edge reads as a hairline.
static func hair_mesh(fem: bool, style: String) -> ArrayMesh:
	var key := "avhair_%s_%s" % ["f" if fem else "m", style]
	if _cache.has(key):
		return _cache[key]
	var sh := _shape(fem)
	var c := Vector3(0, 0.135, -0.008)
	var y_lo := 0.02
	var rows := 40
	var pos_grid: Array = []
	var uv_grid: Array = []
	for r in rows:
		var v := float(r) / float(rows - 1)
		var y := lerpf(y_lo, Y1, v)
		var row_p: Array = []
		var row_uv: Array = []
		for s in SEGS:
			var u := float(s) / float(SEGS)
			var phi := (u - 0.5) * TAU
			var p := base_point(y, phi, sh)
			var a := absf(phi)
			var top: float = smoothstep(0.12, 0.24, y)
			var t: float
			match style:
				"fade":
					t = lerpf(0.0018, 0.0060, top)
				"sidepart":
					t = lerpf(0.0045, 0.015, top) + 0.006 * _g((phi + 0.5) / 0.5, (y - 0.225) / 0.02)
				"long", "bob":
					t = lerpf(0.0075, 0.0135, top)
				_:
					t = lerpf(0.0040, 0.0110, top) + (0.003 * _g(a / 0.6, (y - 0.215) / 0.02))
			if a > 1.3 and a < 1.9 and not fem:
				t *= 0.75 # trimmed above the ears
			var hl := hairline(phi, fem)
			var on := smoothstep(hl - 0.003, hl + 0.004, y)
			# Thin at the hairline, full volume ~2 cm in: no bowl-cut lip.
			var ramp := smoothstep(hl - 0.002, hl + 0.022, y)
			var off := lerpf(-0.026, t * lerpf(0.22, 1.0, ramp), on) # deep inside below the hairline (eye sockets)
			var n := (p - c)
			n.y *= 0.6
			n = n.normalized()
			var q := p + n * off
			# Fringe: falls a little forward over the hairline.
			if a < 0.8 and style != "fade":
				q.z += 0.002 * on * _g(0.0, (y - hl - 0.016) / 0.01)
			row_p.append(q * float(sh["s"]))
			row_uv.append(Vector2(u, v))
		pos_grid.append(row_p)
		uv_grid.append(row_uv)
	var m := Characters._mesh_from_grid(pos_grid, uv_grid, [], false, false, true)
	_cache[key] = m
	return m

# ---------------------------------------------------------------- painting
# Skin texture for the head (w x h, RGB8). Called from worker threads.
static func paint(fem: bool, skin: Color, hair: Color, beard: int, buzz: bool, size: int = 256, width: int = 384) -> Image:
	var sh := _shape(fem)
	var img := Image.create(width, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.frequency = 0.05
	var lip_col := skin.lerp(Color(0.70, 0.30, 0.33), 0.50) if fem else skin.lerp(Color(0.56, 0.30, 0.27), 0.34)
	var blush := skin.lerp(Color(0.88, 0.46, 0.44), 0.20 if fem else 0.09)
	var shade := skin.darkened(0.22)
	var deep := skin.darkened(0.45)
	var brow_col := hair.lerp(skin, 0.18)
	var lash := hair.darkened(0.35)
	for py in size:
		var v := float(py) / float(size - 1)
		var y := lerpf(Y0, Y1, v)
		for px in width:
			var u := u_unwarp(float(px) / float(width - 1))
			var phi := (u - 0.5) * TAU
			var bp := base_point(y, phi, sh)
			var x := bp.x
			var ax := absf(x)
			var front := cos(phi) > 0.0
			var nv := noise.get_noise_2d(float(px), float(py))
			var col := skin.lightened(clampf(nv * 0.03, -0.025, 0.025))
			if front:
				# Warmth on cheeks / nose, cooler jaw (male shave tone)
				col = col.lerp(blush, clampf(_g((ax - 0.045) / 0.022, (y - 0.112) / 0.020) * 0.8 + _g(x / 0.012, (y - 0.104) / 0.012) * 0.5, 0.0, 0.8))
				# Form shading: eye sockets, under the brow, sides of the nose,
				# nasolabial fold, under the lower lip, under the chin.
				col = col.lerp(shade, clampf(_g((ax - 0.031) / 0.019, (y - 0.141) / 0.010) * 0.38, 0.0, 0.4))
				col = col.lerp(shade, clampf(_g((ax - 0.011) / 0.005, (y - 0.124) / 0.020) * 0.30, 0.0, 0.3))
				col = col.lerp(shade, clampf(_g((ax - 0.021 - (0.086 - y) * 0.35) / 0.004, (y - 0.083) / 0.014) * 0.22, 0.0, 0.25))
				col = col.lerp(deep, clampf(_g((ax - 0.0125) / 0.0042, (y - 0.0925) / 0.0028) * 0.75, 0.0, 0.75)) # nostrils
				col = col.lerp(shade, clampf(_g(x / 0.020, (y - 0.0555) / 0.004) * 0.30, 0.0, 0.3))
				col = col.lerp(skin.lightened(0.07), clampf(_g(x / 0.006, (y - 0.118) / 0.020) * 0.45, 0.0, 0.45)) # bridge highlight
				# Lips
				# Lips: crisp shapes (cupid's bow on top, fuller lower lip).
				var lw: float = 0.0235 * (1.05 if fem else 1.0)
				var xn: float = clampf(ax / lw, 0.0, 1.5)
				var up_top: float = 0.0068 + 0.0080 * (1.0 - xn * xn) + 0.0012 * _g((ax - 0.006) / 0.004, 0.0) - 0.0010 * _g(x / 0.003, 0.0)
				var lo_bot: float = 0.0068 - 0.0095 * (1.0 - xn * xn) * (1.12 if fem else 1.0)
				var dy: float = y - 0.0680
				var lips: float = smoothstep(up_top + 0.0007, up_top - 0.0007, dy + 0.0068) * smoothstep(lo_bot - 0.0007, lo_bot + 0.0007, dy + 0.0068) * smoothstep(1.02, 0.9, xn)
				col = col.lerp(lip_col, clampf(lips * 0.9, 0.0, 0.9))
				col = col.lerp(lip_col.lightened(0.10), clampf(lips * _g(x / 0.010, (y - 0.0625) / 0.0018) * 0.5, 0.0, 0.5))
				col = col.lerp(deep, clampf(_g(x / 0.022, (y - 0.0680) / 0.0016) * smoothstep(0.026, 0.018, ax) * 0.85, 0.0, 0.85))
				# Eyes: upper-lid crease / lash line (almond, outer corner lifted)
				var ex := ax - 0.031
				var eye_y := 0.138 + ex * 0.10
				var lid_curve := 0.0042 * (1.0 - pow(clampf(ex / 0.0135, -1.0, 1.0), 2.0))
				var in_eye := smoothstep(0.0145, 0.0115, absf(ex))
				col = col.lerp(lash, clampf(_g(0.0, (y - (eye_y + lid_curve)) / (0.0011 if not fem else 0.0015)) * in_eye * (0.85 if fem else 0.65), 0.0, 0.9))
				col = col.lerp(shade, clampf(_g(0.0, (y - (eye_y + lid_curve * 1.6 + 0.0045)) / 0.0016) * in_eye * 0.25, 0.0, 0.3)) # soft crease
				col = col.lerp(shade, clampf(_g(0.0, (y - (eye_y - lid_curve * 0.8 - 0.0015)) / 0.0014) * in_eye * 0.30, 0.0, 0.3)) # lower lid
				col = col.lerp(shade, clampf(_g(ex / 0.012, (y - eye_y + 0.010) / 0.005) * 0.14, 0.0, 0.14)) # under-eye
				# Eyebrows: tapered, hair-textured
				var bx := ax - 0.032
				var brow_y := 0.1585 + (0.0055 if fem else 0.0035) * exp(-pow((bx - 0.009) / 0.011, 2.0)) - maxf(bx - 0.009, 0.0) * (0.20 if fem else 0.12) + 0.0008
				var bthick := (0.0026 if fem else 0.0036) * clampf(1.0 - (bx + 0.016) / 0.040, 0.25, 1.0)
				var in_brow := smoothstep(-0.0205, -0.0165, bx) * smoothstep(0.0215, 0.0165, bx)
				var strands := 0.75 + 0.25 * sin(float(px) * 2.3 + float(py) * 0.9)
				col = col.lerp(brow_col, clampf(_g(0.0, (y - brow_y) / bthick) * in_brow * strands * 1.1, 0.0, 0.92))
			# Ears are separate meshes: soft shadow where they meet the head
			col = col.lerp(shade, clampf(_g((absf(phi) - 1.62) / 0.12, (y - 0.122) / 0.022) * 0.35, 0.0, 0.35))
			# Under the jaw / neck shadow
			col = col.lerp(shade, clampf(smoothstep(0.045, 0.015, y) * smoothstep(-0.04, 0.0, y) * 0.28 * (1.0 if front else 0.5), 0.0, 0.3))
			# Hair under the hair shell (no skin gaps at the hairline)
			var hl := hairline(phi, fem)
			var ha := smoothstep(hl - 0.006, hl + 0.004, y)
			if buzz:
				ha *= 0.85
			col = col.lerp(hair.lerp(skin, 0.12), ha)
			# Facial hair
			if not fem and beard > 0 and front:
				var fh := 0.0
				var stache := _g(x / 0.026, (y - 0.0805) / 0.0058) * smoothstep(0.030, 0.022, ax)
				var jaw := smoothstep(0.108, 0.090, y) * smoothstep(0.020, 0.036, y) * smoothstep(0.070, 0.058, ax + (0.1 - y) * 0.0)
				var mouth_gap := _g(x / 0.022, (y - 0.068) / 0.010)
				match beard:
					1: fh = maxf(jaw * (1.0 - mouth_gap) * 0.35, stache * 0.35)
					2: fh = stache * 0.95
					3: fh = clampf(maxf(jaw * (1.0 - mouth_gap * 0.85), stache) * 0.95, 0.0, 0.95)
				fh *= 0.85 + 0.15 * nv
				col = col.lerp(hair.lerp(skin, 0.15 if beard == 1 else 0.0), clampf(fh, 0.0, 0.95))
			img.set_pixel(px, py, col)
	img.generate_mipmaps()
	return img

# Texture u warp: the face gets ~1.6x the texels of the back of the head.
static func u_warp(u: float) -> float:
	var t := (u - 0.5) * 2.0 # -1..1, 0 = front
	return 0.5 + 0.5 * signf(t) * sin(absf(t) * PI * 0.5)

static func u_unwarp(s: float) -> float:
	var g := clampf((s - 0.5) * 2.0, -1.0, 1.0)
	return 0.5 + 0.5 * signf(g) * asin(absf(g)) * 2.0 / PI
