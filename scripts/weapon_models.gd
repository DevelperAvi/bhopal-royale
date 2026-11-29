extends RefCounted
class_name WeaponModels

# Detailed procedural gun models (original designs, no third-party assets).
# Axes: +Z = muzzle direction, +Y = up, origin near the pistol grip; the
# MuzzlePoint positions match the old box models so hands, muzzle flash and
# attachments line up. All parts are merged into one mesh per material.

const T_METAL := "metal"
const T_POLY := "polymer"
const T_WOOD := "wood"
const T_TAN := "tan"
const T_LENS := "lens"
const T_BRASS := "brass"
const T_ACCENT := "accent"

static var _mats: Dictionary = {}

static func mats() -> Dictionary:
	if _mats.is_empty():
		_mats[T_METAL] = _m(Color(0.13, 0.135, 0.15), 0.85, 0.38)
		_mats[T_POLY] = _m(Color(0.075, 0.08, 0.085), 0.05, 0.72)
		_mats[T_WOOD] = _wood()
		_mats[T_TAN] = _m(Color(0.40, 0.33, 0.23), 0.05, 0.75)
		var lens := _m(Color(0.10, 0.30, 0.42), 0.9, 0.06)
		lens.emission_enabled = true
		lens.emission = Color(0.12, 0.45, 0.65)
		lens.emission_energy_multiplier = 0.35
		_mats[T_LENS] = lens
		_mats[T_BRASS] = _m(Color(0.78, 0.60, 0.28), 0.9, 0.3)
		_mats[T_ACCENT] = _m(Color(0.85, 0.62, 0.16), 0.6, 0.4)
	return _mats

static func _m(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

static func _wood() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 17
	n.frequency = 0.08
	for y in 64:
		for x in 64:
			var g := sin(float(x) * 0.55 + n.get_noise_2d(x * 0.3, y * 2.0) * 6.0) * 0.5 + 0.5
			var c := Color(0.24, 0.13, 0.07).lerp(Color(0.36, 0.21, 0.11), g)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.55
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	return m

# ---------------- kit ----------------
class Gun:
	var st: Dictionary = {}

	func _s(key: String) -> SurfaceTool:
		if not st.has(key):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[key] = s
		return st[key]

	func prim(mesh: PrimitiveMesh, key: String, xf: Transform3D) -> void:
		_s(key).append_from(mesh, 0, xf)

	func box(size: Vector3, pos: Vector3, key: String, rot_x_deg: float = 0.0) -> void:
		var b := BoxMesh.new()
		b.size = size
		prim(b, key, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(rot_x_deg)), pos))

	# Cylinder along Z from z0 to z1.
	func tube(r0: float, r1: float, z0: float, z1: float, y: float, key: String, sides: int = 12, x: float = 0.0) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r1
		c.bottom_radius = r0
		c.height = absf(z1 - z0)
		c.radial_segments = sides
		c.rings = 1
		prim(c, key, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y, (z0 + z1) * 0.5)))

	# Side silhouette (points are (z, y)) extruded across X by `width`.
	func profile(pts: PackedVector2Array, width: float, key: String, x: float = 0.0) -> void:
		if not Geometry2D.is_polygon_clockwise(pts): # one winding for all outlines
			pts = pts.duplicate()
			pts.reverse()
		# Separate surface: these vertices carry only normals, and mixing them
		# with primitive meshes (UVs, tangents) in one SurfaceTool dropped them.
		var s := _s(key + "#p")
		var hw := width * 0.5
		var idx := Geometry2D.triangulate_polygon(pts)
		var cw := Geometry2D.is_polygon_clockwise(pts)
		for side in [-1.0, 1.0]:
			var nrm := Vector3(side, 0, 0)
			for i in range(0, idx.size(), 3):
				var a: Vector2 = pts[idx[i]]
				var b: Vector2 = pts[idx[i + 1]]
				var c: Vector2 = pts[idx[i + 2]]
				_tri(s, Vector3(x + side * hw, a.y, a.x), Vector3(x + side * hw, b.y, b.x), Vector3(x + side * hw, c.y, c.x), nrm)
		var n := pts.size()
		for i in n:
			var p: Vector2 = pts[i]
			var q: Vector2 = pts[(i + 1) % n]
			var e := q - p
			if e.length() < 0.0001:
				continue
			var en := Vector2(e.y, -e.x).normalized() * (-1.0 if cw else 1.0)
			var nrm2 := Vector3(0, en.y, en.x)
			var a0 := Vector3(x - hw, p.y, p.x)
			var a1 := Vector3(x + hw, p.y, p.x)
			var b0 := Vector3(x - hw, q.y, q.x)
			var b1 := Vector3(x + hw, q.y, q.x)
			_tri(s, a0, a1, b1, nrm2)
			_tri(s, a0, b1, b0, nrm2)

	func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b
			b = c
			c = t
		for v in [a, b, c]:
			s.set_normal(n)
			s.add_vertex(v)

	func rail(z0: float, z1: float, y: float, key: String = "metal") -> void:
		box(Vector3(0.026, 0.008, z1 - z0), Vector3(0, y, (z0 + z1) * 0.5), key)
		var z := z0 + 0.006
		while z < z1 - 0.004:
			box(Vector3(0.030, 0.006, 0.005), Vector3(0, y + 0.006, z), key)
			z += 0.012

	func scope(z0: float, z1: float, y: float, r: float, bells: float) -> void:
		var L := z1 - z0
		tube(r, r, z0 + L * 0.22, z1 - L * 0.22, y, "polymer", 14)
		tube(r * 0.95, r * bells, z1 - L * 0.22, z1 - L * 0.04, y, "polymer", 14)
		tube(r * bells, r * bells, z1 - L * 0.04, z1, y, "polymer", 14)
		tube(r * 1.25, r * 0.95, z0, z0 + L * 0.12, y, "polymer", 14)
		tube(r * 0.95, r, z0 + L * 0.12, z0 + L * 0.22, y, "polymer", 14)
		tube(r * bells * 0.86, r * bells * 0.86, z1 - 0.002, z1 + 0.002, y, "lens", 14)
		tube(r * 1.1, r * 1.1, z0 - 0.002, z0 + 0.002, y, "lens", 14)
		# turrets + rings
		box(Vector3(0.014, r * 0.9, 0.022), Vector3(0, y + r * 1.25, (z0 + z1) * 0.5), "polymer")
		box(Vector3(r * 0.9, 0.014, 0.022), Vector3(r * 1.25, y, (z0 + z1) * 0.5), "polymer")
		for zr in [z0 + L * 0.3, z1 - L * 0.3]:
			box(Vector3(0.03, y - 0.05, 0.016), Vector3(0, (y + 0.05) * 0.5, zr), "metal")

	func build(nm: String) -> Node3D:
		var root := Node3D.new()
		root.name = nm
		var mesh := ArrayMesh.new()
		var m := WeaponModels.mats()
		var si := 0
		for key in st:
			var arrs := (st[key] as SurfaceTool).commit_to_arrays()
			if arrs.is_empty() or arrs[Mesh.ARRAY_VERTEX] == null:
				continue
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			mesh.surface_set_material(si, m[String(key).get_slice("#", 0)])
			si += 1
		var mi := MeshInstance3D.new()
		mi.name = "Body"
		mi.mesh = mesh
		root.add_child(mi)
		return root

static func _v(arr: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for a in arr:
		p.append(Vector2(a[0], a[1]))
	return p

static func _muzzle(root: Node3D, pos: Vector3) -> void:
	var m := Node3D.new()
	m.name = "MuzzlePoint"
	m.position = pos
	root.add_child(m)

# Shared parts
static func _pistol_grip(g: Gun, z: float, key: String = "polymer") -> void:
	g.profile(_v([[z - 0.028, -0.025], [z + 0.022, -0.025], [z + 0.006, -0.128], [z - 0.040, -0.122]]), 0.032, key)

static func _trigger(g: Gun, z: float) -> void:
	g.profile(_v([[z + 0.010, -0.030], [z + 0.060, -0.030], [z + 0.062, -0.040], [z + 0.040, -0.070], [z + 0.008, -0.062]]), 0.006, "metal")
	g.box(Vector3(0.004, 0.026, 0.006), Vector3(0, -0.044, z + 0.032), "metal", 15.0)

static func build(weapon_id: String) -> Node3D:
	var g := Gun.new()
	var muzzle := Vector3.ZERO
	match weapon_id:
		"assault_rifle": # TIGER AR-30
			g.profile(_v([[-0.03, -0.028], [0.30, -0.028], [0.30, 0.040], [0.06, 0.040], [0.04, 0.052], [-0.03, 0.052]]), 0.046, "metal")
			g.box(Vector3(0.006, 0.016, 0.07), Vector3(0.024, 0.016, 0.12), "polymer") # ejection port
			g.rail(-0.02, 0.29, 0.058)
			g.profile(_v([[0.30, -0.026], [0.56, -0.022], [0.56, 0.040], [0.30, 0.044]]), 0.052, "polymer") # handguard
			for k in 6:
				g.box(Vector3(0.054, 0.010, 0.022), Vector3(0, 0.012, 0.33 + k * 0.038), "metal")
			g.rail(0.31, 0.55, 0.050)
			g.tube(0.011, 0.011, 0.56, 0.72, 0.012, "metal", 10)
			g.box(Vector3(0.020, 0.034, 0.024), Vector3(0, 0.022, 0.585), "metal") # gas block
			g.box(Vector3(0.004, 0.040, 0.006), Vector3(0, 0.058, 0.585), "metal") # front post
			g.tube(0.017, 0.017, 0.72, 0.78, 0.012, "metal", 8)
			for k in 3:
				g.box(Vector3(0.036, 0.004, 0.006), Vector3(0, 0.020, 0.732 + k * 0.016), "polymer") # brake slots
			g.profile(_v([[0.165, -0.026], [0.215, -0.026], [0.245, -0.120], [0.230, -0.175], [0.185, -0.170], [0.190, -0.118]]), 0.030, "polymer") # curved mag
			g.box(Vector3(0.034, 0.006, 0.05), Vector3(0, -0.172, 0.208), "metal", 18.0)
			_pistol_grip(g, 0.05)
			_trigger(g, 0.05)
			g.tube(0.016, 0.016, -0.22, -0.03, 0.020, "metal", 10) # buffer tube
			g.profile(_v([[-0.30, -0.075], [-0.16, -0.020], [-0.16, 0.050], [-0.30, 0.055]]), 0.040, "polymer") # stock
			g.box(Vector3(0.044, 0.135, 0.012), Vector3(0, -0.008, -0.302), "polymer") # butt pad
			muzzle = Vector3(0, 0.012, 0.78)
		"smg": # BAZAAR SMG-25 (tan furniture)
			g.profile(_v([[-0.04, -0.030], [0.26, -0.030], [0.26, 0.036], [-0.04, 0.036]]), 0.044, "metal")
			g.rail(-0.03, 0.25, 0.042)
			g.profile(_v([[0.12, -0.030], [0.26, -0.030], [0.28, -0.018], [0.28, 0.030], [0.12, 0.030]]), 0.050, "tan")
			g.tube(0.010, 0.010, 0.26, 0.40, 0.006, "metal", 10)
			g.tube(0.018, 0.018, 0.33, 0.43, 0.006, "polymer", 10) # integral can
			g.profile(_v([[0.065, -0.028], [0.100, -0.028], [0.100, -0.175], [0.065, -0.175]]), 0.026, "polymer") # straight mag
			_pistol_grip(g, -0.005, "tan")
			_trigger(g, -0.005)
			g.profile(_v([[-0.24, -0.06], [-0.22, 0.03], [-0.04, 0.03], [-0.04, 0.0], [-0.20, -0.01], [-0.21, -0.06]]), 0.012, "metal", 0.0) # wire stock
			g.box(Vector3(0.040, 0.11, 0.012), Vector3(0, -0.012, -0.24), "tan")
			muzzle = Vector3(0, 0.006, 0.46)
		"pistol": # CHOWK P-12
			g.profile(_v([[-0.05, 0.000], [0.16, 0.000], [0.16, 0.046], [-0.04, 0.046], [-0.05, 0.040]]), 0.030, "metal") # slide
			for k in 5:
				g.box(Vector3(0.032, 0.026, 0.003), Vector3(0, 0.026, -0.035 + k * 0.007), "polymer") # serrations
			g.profile(_v([[-0.04, -0.022], [0.15, -0.022], [0.15, 0.002], [-0.04, 0.002]]), 0.028, "polymer") # frame
			g.profile(_v([[-0.040, -0.020], [0.005, -0.020], [-0.010, -0.112], [-0.055, -0.108]]), 0.030, "polymer")
			_trigger(g, -0.03)
			g.box(Vector3(0.006, 0.010, 0.008), Vector3(0, 0.050, 0.15), "metal")
			g.box(Vector3(0.020, 0.010, 0.008), Vector3(0, 0.050, -0.035), "metal")
			g.tube(0.008, 0.008, 0.16, 0.17, 0.028, "metal", 8)
			muzzle = Vector3(0, 0.028, 0.18)
		"shotgun": # GALI SG-8 pump
			g.profile(_v([[-0.02, -0.032], [0.20, -0.032], [0.20, 0.040], [-0.02, 0.046]]), 0.050, "metal")
			g.tube(0.017, 0.017, 0.20, 0.64, 0.020, "metal", 12) # barrel
			g.tube(0.014, 0.014, 0.20, 0.58, -0.016, "metal", 10) # tube magazine
			g.profile(_v([[0.30, -0.040], [0.46, -0.040], [0.46, 0.006], [0.30, 0.006]]), 0.058, "wood") # pump
			for k in 5:
				g.box(Vector3(0.060, 0.004, 0.006), Vector3(0, -0.018, 0.32 + k * 0.03), "polymer")
			g.box(Vector3(0.006, 0.010, 0.006), Vector3(0, 0.042, 0.625), "accent") # bead
			g.profile(_v([[-0.02, -0.030], [-0.02, 0.040], [-0.30, 0.020], [-0.32, -0.090], [-0.24, -0.075], [-0.08, -0.050], [-0.05, -0.110], [0.00, -0.105]]), 0.044, "wood") # stock + grip
			g.box(Vector3(0.046, 0.115, 0.016), Vector3(0, -0.035, -0.318), "polymer", -10.0)
			_trigger(g, 0.02)
			muzzle = Vector3(0, 0.020, 0.65)
		"sniper": # BHOJ SR-5 bolt action, wood stock
			g.profile(_v([[-0.36, -0.100], [-0.36, 0.030], [-0.12, 0.014], [0.05, 0.010], [0.45, 0.004], [0.45, -0.024], [0.10, -0.036], [0.02, -0.040], [-0.02, -0.105], [-0.07, -0.100], [-0.06, -0.040], [-0.20, -0.048]]), 0.050, "wood")
			g.box(Vector3(0.050, 0.135, 0.018), Vector3(0, -0.035, -0.365), "polymer")
			g.profile(_v([[-0.06, 0.006], [0.20, 0.006], [0.20, 0.044], [-0.06, 0.044]]), 0.040, "metal") # receiver
			g.tube(0.006, 0.006, -0.02, 0.02, 0.026, "metal", 8, 0.045) # bolt handle
			g.box(Vector3(0.008, 0.008, 0.012), Vector3(0.050, 0.026, 0.0), "polymer")
			g.tube(0.015, 0.012, 0.20, 0.95, 0.024, "metal", 12)
			g.tube(0.020, 0.020, 0.92, 0.98, 0.024, "metal", 10) # brake
			g.scope(0.0, 0.30, 0.088, 0.020, 1.45)
			for side in [-1.0, 1.0]: # bipod
				g.box(Vector3(0.010, 0.16, 0.010), Vector3(side * 0.03, -0.09, 0.42), "metal", -8.0)
			g.profile(_v([[0.01, -0.040], [0.05, -0.040], [0.05, -0.070], [0.01, -0.070]]), 0.030, "metal") # magwell
			_trigger(g, -0.02)
			muzzle = Vector3(0, 0.024, 0.98)
		"dmr": # LAKE DMR-20
			g.profile(_v([[-0.04, -0.030], [0.32, -0.030], [0.32, 0.044], [-0.04, 0.044]]), 0.048, "metal")
			g.rail(-0.03, 0.31, 0.050)
			g.profile(_v([[0.32, -0.026], [0.60, -0.022], [0.60, 0.040], [0.32, 0.042]]), 0.050, "tan")
			for k in 7:
				g.box(Vector3(0.052, 0.008, 0.02), Vector3(0, 0.010, 0.345 + k * 0.036), "metal")
			g.tube(0.012, 0.012, 0.60, 0.76, 0.012, "metal", 10)
			g.tube(0.018, 0.018, 0.74, 0.79, 0.012, "metal", 8)
			g.profile(_v([[0.16, -0.028], [0.22, -0.028], [0.23, -0.130], [0.17, -0.130]]), 0.032, "polymer")
			_pistol_grip(g, 0.05, "tan")
			_trigger(g, 0.05)
			g.profile(_v([[-0.34, -0.095], [-0.34, 0.050], [-0.04, 0.050], [-0.04, -0.030], [-0.14, -0.040], [-0.20, -0.095]]), 0.040, "tan") # fixed stock w/ thumbhole feel
			g.scope(0.02, 0.26, 0.088, 0.017, 1.35)
			muzzle = Vector3(0, 0.012, 0.79)
		"lmg": # NAWAB LMG-45 with box mag + bipod
			g.profile(_v([[-0.06, -0.034], [0.34, -0.034], [0.34, 0.052], [0.06, 0.060], [-0.06, 0.060]]), 0.060, "metal")
			g.profile(_v([[-0.02, 0.060], [0.20, 0.060], [0.20, 0.080], [-0.02, 0.084]]), 0.062, "metal") # feed cover
			g.box(Vector3(0.012, 0.030, 0.06), Vector3(0, 0.106, 0.30), "polymer") # carry handle post
			g.box(Vector3(0.016, 0.012, 0.20), Vector3(0, 0.126, 0.22), "polymer")
			g.profile(_v([[0.34, -0.030], [0.58, -0.026], [0.58, 0.040], [0.34, 0.046]]), 0.058, "polymer")
			g.tube(0.015, 0.015, 0.58, 0.82, 0.016, "metal", 12)
			for k in 6:
				g.box(Vector3(0.034, 0.034, 0.008), Vector3(0, 0.016, 0.60 + k * 0.035), "metal") # cooling fins
			g.tube(0.020, 0.020, 0.82, 0.86, 0.016, "metal", 8)
			g.profile(_v([[0.04, -0.034], [0.20, -0.034], [0.20, -0.170], [0.04, -0.170]]), 0.080, "tan") # ammo box
			g.box(Vector3(0.082, 0.012, 0.06), Vector3(0, -0.10, 0.12), "polymer")
			_pistol_grip(g, -0.02)
			_trigger(g, -0.02)
			g.profile(_v([[-0.36, -0.10], [-0.36, 0.055], [-0.06, 0.055], [-0.06, -0.030], [-0.22, -0.055]]), 0.046, "polymer")
			for side in [-1.0, 1.0]:
				g.box(Vector3(0.010, 0.17, 0.010), Vector3(side * 0.034, -0.08, 0.64), "metal", -10.0)
			muzzle = Vector3(0, 0.016, 0.86)
		_:
			g.box(Vector3(0.04, 0.06, 0.3), Vector3(0, 0, 0.1), "metal")
			muzzle = Vector3(0, 0, 0.3)
	var root := g.build(weapon_id)
	_muzzle(root, muzzle)
	return root
