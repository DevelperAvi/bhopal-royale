class_name VehicleModels
extends RefCounted
# Procedural vehicle models: smooth lofted bodies, lathed tyres and alloys,
# glass greenhouses, lamps and trim, merged into ONE mesh per model (a few
# material surfaces) and cached, so a car costs ~10 draw calls, not ~80.
#
# Designs are inspired by vehicles common on Indian roads (boxy 4x4,
# full-size SUVs, a compact SUV, sport / street / naked bikes, an electric
# retro scooter, the CNG auto-rickshaw). No maker names or logos are used;
# display names are this game's own and live only in MODELS below.
#
# Axes: +Z = forward, +X = the vehicle's left (driver sits on -X: India is
# right-hand drive), Y = up, ground at y = 0.

const MODELS := {
	# ---- 4-wheelers (physics class "bhopal_jeep") ----
	"thar": {"class": "bhopal_jeep", "title": "RAIDER 4X4", "tag": "OFF-ROAD KING",
		"desc": "Boxy hard-top 4x4 on chunky tyres — goes anywhere round the Upper Lake.",
		"speed": 25.0, "armor": 1000.0, "power": 1700.0,
		"paints": [Color(0.55, 0.06, 0.06), Color(0.10, 0.20, 0.13), Color(0.80, 0.68, 0.48), Color(0.30, 0.31, 0.33), Color(0.04, 0.04, 0.05)]},
	"scorpio": {"class": "bhopal_jeep", "title": "STINGER SUV", "tag": "BIG DADDY",
		"desc": "Tall, square-shouldered 7-seater with a wall of chrome up front.",
		"speed": 26.0, "armor": 1050.0, "power": 1750.0,
		"paints": [Color(0.03, 0.03, 0.035), Color(0.70, 0.71, 0.73), Color(0.92, 0.92, 0.90), Color(0.45, 0.06, 0.05), Color(0.12, 0.19, 0.14)]},
	"harrier": {"class": "bhopal_jeep", "title": "FALCON SUV", "tag": "FASTEST CAR",
		"desc": "Low, wide coupe-SUV with a floating black roof and a full-width light bar.",
		"speed": 28.0, "armor": 950.0, "power": 1800.0,
		"paints": [Color(0.62, 0.10, 0.08), Color(0.90, 0.90, 0.88), Color(0.36, 0.37, 0.38), Color(0.85, 0.62, 0.10), Color(0.03, 0.03, 0.04)]},
	"safari": {"class": "bhopal_jeep", "title": "VOYAGER 7", "tag": "TOUGHEST",
		"desc": "Long three-row SUV with a stepped roof — the most armour on the road.",
		"speed": 26.5, "armor": 1100.0, "power": 1800.0,
		"paints": [Color(0.55, 0.45, 0.30), Color(0.92, 0.93, 0.92), Color(0.08, 0.13, 0.28), Color(0.03, 0.03, 0.04)]},
	"nexon": {"class": "bhopal_jeep", "title": "VOLT COMPACT", "tag": "CITY SUV",
		"desc": "Compact SUV with a sloping contrast roof — quick and easy in the old-city lanes.",
		"speed": 27.5, "armor": 820.0, "power": 1550.0,
		"paints": [Color(0.62, 0.08, 0.10), Color(0.30, 0.18, 0.40), Color(0.10, 0.36, 0.50), Color(0.40, 0.41, 0.42), Color(0.92, 0.92, 0.90)]},
	# ---- 2-wheelers (physics class "motorcycle") ----
	"karizma": {"class": "motorcycle", "title": "BLAZE 210R", "tag": "SPORT TOURER",
		"desc": "Fully-faired sport tourer with a sharp twin-LED face.",
		"speed": 31.0, "armor": 420.0, "power": 900.0,
		"paints": [Color(0.75, 0.62, 0.10), Color(0.62, 0.05, 0.06), Color(0.05, 0.05, 0.06)]},
	"cbz": {"class": "motorcycle", "title": "STREAK 160", "tag": "STREET SPORT",
		"desc": "Muscular commuter-sport bike with a bikini fairing and tank shrouds.",
		"speed": 28.5, "armor": 440.0, "power": 860.0,
		"paints": [Color(0.70, 0.07, 0.06), Color(0.08, 0.22, 0.55), Color(0.06, 0.06, 0.07)]},
	"xtreme": {"class": "motorcycle", "title": "FLASH 160R", "tag": "QUICK OFF THE LINE",
		"desc": "Lean naked streetfighter with an all-LED face and a stubby tail.",
		"speed": 29.5, "armor": 410.0, "power": 900.0,
		"paints": [Color(0.10, 0.30, 0.70), Color(0.62, 0.07, 0.06), Color(0.85, 0.86, 0.86)]},
	"duke": {"class": "motorcycle", "title": "RAZOR 390", "tag": "FASTEST",
		"desc": "Orange-framed naked bike with gold forks — the top-speed king.",
		"speed": 32.0, "armor": 380.0, "power": 960.0,
		"paints": [Color(0.95, 0.38, 0.02), Color(0.10, 0.10, 0.11), Color(0.92, 0.92, 0.92)]},
	"chetak": {"class": "motorcycle", "title": "CHANDNI e-SCOOTER", "tag": "SILENT RUNNER",
		"desc": "Curvy metal-bodied electric scooter — light, nimble, near-silent.",
		"speed": 22.0, "armor": 380.0, "power": 700.0,
		"paints": [Color(0.16, 0.36, 0.42), Color(0.80, 0.72, 0.55), Color(0.62, 0.10, 0.12), Color(0.88, 0.88, 0.86)]},
	# ---- 3-wheeler (physics class "auto_rickshaw") ----
	"auto": {"class": "auto_rickshaw", "title": "AUTO-RICKSHAW", "tag": "CITY RUNNER",
		"desc": "Bhopal's green-and-yellow CNG auto: nimble through the Chowk lanes and gullies.",
		"speed": 19.5, "armor": 550.0, "power": 760.0,
		"paints": [Color(0.06, 0.42, 0.16)]},
}

# Order used when spawning a mixed fleet (index -> model, same on every peer).
const SPAWN_ORDER := ["thar", "karizma", "auto", "nexon", "duke", "scorpio", "chetak", "harrier", "cbz", "safari", "xtreme"]
const CLASS_DEFAULT := {"bhopal_jeep": "thar", "motorcycle": "karizma", "auto_rickshaw": "auto"}

static func model_for_class(cls: String) -> String:
	return CLASS_DEFAULT.get(cls, "")

# =====================================================================
# Materials (shared by every vehicle; paint + tail lamp are per-instance
# overrides set by the vehicle)
# =====================================================================
static var _mat_cache := {}

static func mat(key: String) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	match key:
		"paint":
			m.albedo_color = Color(0.5, 0.5, 0.5); m.metallic = 0.55; m.roughness = 0.26
		"accent":
			m.albedo_color = Color(0.92, 0.92, 0.90); m.metallic = 0.3; m.roughness = 0.3
		"black": # textured-plastic cladding, bumpers
			m.albedo_color = Color(0.045, 0.045, 0.05); m.roughness = 0.8
		"gloss": # piano black: roof, pillars, grille surrounds
			m.albedo_color = Color(0.015, 0.015, 0.018); m.metallic = 0.35; m.roughness = 0.14
		"chrome":
			m.albedo_color = Color(0.88, 0.89, 0.92); m.metallic = 1.0; m.roughness = 0.1
		"satin": # brushed / silver skid plates, roof rails
			m.albedo_color = Color(0.62, 0.64, 0.67); m.metallic = 0.85; m.roughness = 0.38
		"glass":
			m.albedo_color = Color(0.06, 0.08, 0.10, 0.62); m.metallic = 0.7; m.roughness = 0.04
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"lamp": # headlamp lens / reflector
			m.albedo_color = Color(0.92, 0.95, 1.0); m.metallic = 0.6; m.roughness = 0.08
			m.emission_enabled = true; m.emission = Color(0.95, 0.97, 1.0); m.emission_energy_multiplier = 0.9
		"drl": # LED daytime running light strips
			m.albedo_color = Color(1, 1, 1)
			m.emission_enabled = true; m.emission = Color(0.92, 0.96, 1.0); m.emission_energy_multiplier = 3.0
		"tail":
			m.albedo_color = Color(0.55, 0.02, 0.03); m.roughness = 0.2
			m.emission_enabled = true; m.emission = Color(0.95, 0.05, 0.05); m.emission_energy_multiplier = 1.2
		"amber":
			m.albedo_color = Color(0.95, 0.5, 0.05); m.roughness = 0.2
			m.emission_enabled = true; m.emission = Color(1.0, 0.55, 0.05); m.emission_energy_multiplier = 0.6
		"interior":
			m.albedo_color = Color(0.11, 0.105, 0.10); m.roughness = 0.85
		"seat": # tan / leather
			m.albedo_color = Color(0.30, 0.20, 0.13); m.roughness = 0.65
		"rubber":
			m.albedo_color = Color(0.035, 0.035, 0.038); m.roughness = 0.93
		"alloy":
			m.albedo_color = Color(0.74, 0.76, 0.79); m.metallic = 0.9; m.roughness = 0.28
		"darkalloy": # gunmetal / machined two-tone
			m.albedo_color = Color(0.16, 0.17, 0.19); m.metallic = 0.85; m.roughness = 0.3
		"disc":
			m.albedo_color = Color(0.55, 0.56, 0.58); m.metallic = 0.95; m.roughness = 0.35
		"engine": # bike engine castings
			m.albedo_color = Color(0.20, 0.20, 0.22); m.metallic = 0.75; m.roughness = 0.4
		"orange": # trellis frame, KTM-style wheels
			m.albedo_color = Color(0.95, 0.38, 0.02); m.metallic = 0.4; m.roughness = 0.3
		"gold": # USD fork tubes
			m.albedo_color = Color(0.85, 0.62, 0.18); m.metallic = 1.0; m.roughness = 0.2
		"plate":
			m.albedo_color = Color(0.95, 0.95, 0.92); m.roughness = 0.5
		"yellow": # auto canopy / CNG yellow
			m.albedo_color = Color(0.97, 0.78, 0.06); m.metallic = 0.1; m.roughness = 0.45
		"canvas": # rexine hood
			m.albedo_color = Color(0.05, 0.05, 0.05); m.roughness = 0.9
		_:
			m.albedo_color = Color(1, 0, 1)
	_mat_cache[key] = m
	return m

static var _paint_cache := {}
static func paint_mat(c: Color) -> Material:
	var k := c.to_html()
	if not _paint_cache.has(k):
		var m: StandardMaterial3D = (mat("paint") as StandardMaterial3D).duplicate()
		m.albedo_color = c
		# Dark and white paints read better a little less metallic.
		var lum := c.get_luminance()
		if lum < 0.08 or lum > 0.8:
			m.metallic = 0.3
		_paint_cache[k] = m
	return _paint_cache[k]

# =====================================================================
# Mesh builder
# =====================================================================
class MB:
	var tools := {}
	var order: Array = []
	var xf := Transform3D.IDENTITY

	func st(key: String) -> SurfaceTool:
		if not tools.has(key):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = s
			order.append(key)
		return tools[key]

	# One triangle with vertex normals (local space, transformed by xf).
	# Winding is fixed up from the normals (checked against rendered output).
	func tri(key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
		var s := st(key)
		var pa := xf * a
		var pb := xf * b
		var pc := xf * c
		var bas := xf.basis
		var ma := (bas * na).normalized()
		var mb_ := (bas * nb).normalized()
		var mc := (bas * nc).normalized()
		if (pb - pa).cross(pc - pa).dot(ma + mb_ + mc) > 0.0:
			var tp := pb; pb = pc; pc = tp
			var tn := mb_; mb_ = mc; mc = tn
		s.set_normal(ma); s.set_uv(Vector2.ZERO); s.add_vertex(pa)
		s.set_normal(mb_); s.set_uv(Vector2.ZERO); s.add_vertex(pb)
		s.set_normal(mc); s.set_uv(Vector2.ZERO); s.add_vertex(pc)

	# Primitive meshes come indexed while loft/lathe triangles are not; mixing
	# the two in one SurfaceTool keeps only the first index list (most of the
	# surface vanished). De-index primitives before appending.
	func prim(key: String, m: Mesh, t: Transform3D) -> void:
		var tmp := SurfaceTool.new()
		tmp.create_from(m, 0)
		tmp.deindex()
		st(key).append_from(tmp.commit(), 0, xf * t)

	func box(key: String, size: Vector3, pos: Vector3, rot_deg := Vector3.ZERO) -> void:
		var b := BoxMesh.new()
		b.size = size
		prim(key, b, Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos))

	func cyl(key: String, r_top: float, r_bot: float, h: float, pos: Vector3, rot_deg := Vector3.ZERO, segs := 16) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r_top
		c.bottom_radius = r_bot
		c.height = h
		c.radial_segments = segs
		c.rings = 1
		prim(key, c, Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos))

	# Cylinder whose axis is along X (wheels, lamps facing sideways) or Z (lamps facing forward).
	func disc_z(key: String, r: float, h: float, pos: Vector3, segs := 18) -> void:
		cyl(key, r, r, h, pos, Vector3(90, 0, 0), segs)

	# Cylinder whose axis is along X (sideways: hubs, sprockets, covers).
	func disc_x(key: String, r: float, h: float, pos: Vector3, segs := 16) -> void:
		cyl(key, r, r, h, pos, Vector3(0, 0, 90), segs)

	func sphere(key: String, r: float, pos: Vector3, scale := Vector3.ONE, segs := 12) -> void:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = segs
		s.rings = maxi(segs / 2, 4)
		prim(key, s, Transform3D(Basis.from_scale(scale), pos))

	func torus(key: String, r_in: float, r_out: float, pos: Vector3, rot_deg := Vector3.ZERO, segs := 20) -> void:
		var t := TorusMesh.new()
		t.inner_radius = r_in
		t.outer_radius = r_out
		t.rings = segs
		t.ring_segments = 8
		prim(key, t, Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos))

	# Round tube from a to b.
	func tube(key: String, a: Vector3, b: Vector3, r: float, segs := 8) -> void:
		var d := b - a
		var l := d.length()
		if l < 0.001:
			return
		var y := d / l
		var ref := Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT
		var x := y.cross(ref).normalized()
		var z := x.cross(y)
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = l
		c.radial_segments = segs
		c.rings = 1
		prim(key, c, Transform3D(Basis(x, y, z), (a + b) * 0.5))

	# Rectangular bar from a to b; w = width across, t = thickness; `up` picks the bar's roll.
	func bar(key: String, a: Vector3, b: Vector3, w: float, t: float, up := Vector3.RIGHT) -> void:
		var d := b - a
		var l := d.length()
		if l < 0.001:
			return
		var y := d / l
		var x := up - y * up.dot(y)
		if x.length() < 0.01:
			x = Vector3.FORWARD - y * Vector3.FORWARD.dot(y)
		x = x.normalized()
		var z := x.cross(y)
		var bm := BoxMesh.new()
		bm.size = Vector3(t, l, w)
		prim(key, bm, Transform3D(Basis(x, y, z), (a + b) * 0.5))

	# Loft along Z through rounded-trapezoid sections:
	#   [z, y0 (bottom), y1 (top), half-width at bottom, half-width at top, top corner r, bottom corner r]
	func loft(key: String, secs: Array, caps := true, nt := 4, nb := 2) -> void:
		var rings: Array = []
		var cens: Array = []
		for s in secs:
			rings.append(VehicleModels.ring(s, nt, nb))
			cens.append(Vector3(0.0, (float(s[1]) + float(s[2])) * 0.5, float(s[0])))
		var m := rings.size()
		var n := (rings[0] as PackedVector3Array).size()
		var norms: Array = []
		for k in m:
			var rk: PackedVector3Array = rings[k]
			var rp: PackedVector3Array = rings[maxi(k - 1, 0)]
			var rn: PackedVector3Array = rings[mini(k + 1, m - 1)]
			var cen: Vector3 = cens[k]
			var nr := PackedVector3Array()
			nr.resize(n)
			for i in n:
				var dp := rk[(i + 1) % n] - rk[(i - 1 + n) % n]
				var dz := rn[i] - rp[i]
				var nn := dp.cross(dz)
				var radial := rk[i] - cen
				if nn.length_squared() < 1e-12:
					nn = radial
				nn = nn.normalized()
				if nn.dot(radial) < 0.0:
					nn = -nn
				nr[i] = nn
			norms.append(nr)
		for k in m - 1:
			var r0: PackedVector3Array = rings[k]
			var r1: PackedVector3Array = rings[k + 1]
			var n0: PackedVector3Array = norms[k]
			var n1: PackedVector3Array = norms[k + 1]
			for i in n:
				var j := (i + 1) % n
				tri(key, r0[i], r0[j], r1[j], n0[i], n0[j], n1[j])
				tri(key, r0[i], r1[j], r1[i], n0[i], n1[j], n1[i])
		if caps:
			for e in [0, m - 1]:
				var r: PackedVector3Array = rings[e]
				var c := Vector3.ZERO
				for p in r:
					c += p
				c /= float(n)
				var cn := Vector3(0, 0, -1.0 if e == 0 else 1.0)
				for i in n:
					tri(key, c, r[i], r[(i + 1) % n], cn, cn, cn)

	# Rounded box (chamfered ends), centred on pos.
	func rbox(key: String, size: Vector3, r: float, pos: Vector3, rot_deg := Vector3.ZERO) -> void:
		var old := xf
		xf = xf * Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos)
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		var hz := size.z * 0.5
		var c := minf(r, minf(hz, minf(hx, hy)) * 0.9)
		loft(key, [
			[-hz, -hy + c * 0.5, hy - c * 0.5, hx - c * 0.5, hx - c * 0.5, r * 0.6, r * 0.6],
			[-hz + c, -hy, hy, hx, hx, r, r],
			[hz - c, -hy, hy, hx, hx, r, r],
			[hz, -hy + c * 0.5, hy - c * 0.5, hx - c * 0.5, hx - c * 0.5, r * 0.6, r * 0.6]])
		xf = old

	# Surface of revolution about the X axis through `center`.
	# prof: Vector2(radius, x) points; walk it so that the outside is on the
	# right-hand side of the walking direction in (x, r) — e.g. a tyre: left
	# sidewall outward, across the tread, right sidewall inward.
	# Angles: 0 = straight up, +90 deg = forward (+Z).
	func lathe(key: String, prof: Array, segs: int, center := Vector3.ZERO, a0 := 0.0, a1 := TAU) -> void:
		var np := prof.size()
		# per-segment normals in (r, x)
		var sn: Array = []
		for i in np - 1:
			var p: Vector2 = prof[i]
			var q: Vector2 = prof[i + 1]
			var t := (q - p).normalized()
			sn.append(Vector2(t.y, -t.x)) # (r, x) components
		for s in segs:
			var u0 := a0 + (a1 - a0) * float(s) / float(segs)
			var u1 := a0 + (a1 - a0) * float(s + 1) / float(segs)
			for i in np - 1:
				var p: Vector2 = prof[i]
				var q: Vector2 = prof[i + 1]
				var nseg: Vector2 = sn[i]
				# smooth with neighbours when the bend is gentle
				var np_n: Vector2 = nseg
				var nq_n: Vector2 = nseg
				if i > 0 and (sn[i - 1] as Vector2).dot(nseg) > 0.75:
					np_n = ((sn[i - 1] as Vector2) + nseg).normalized()
				if i < np - 2 and (sn[i + 1] as Vector2).dot(nseg) > 0.75:
					nq_n = ((sn[i + 1] as Vector2) + nseg).normalized()
				var a := center + Vector3(p.y, p.x * cos(u0), p.x * sin(u0))
				var b := center + Vector3(q.y, q.x * cos(u0), q.x * sin(u0))
				var c := center + Vector3(q.y, q.x * cos(u1), q.x * sin(u1))
				var d := center + Vector3(p.y, p.x * cos(u1), p.x * sin(u1))
				var na := Vector3(np_n.y, np_n.x * cos(u0), np_n.x * sin(u0))
				var nb := Vector3(nq_n.y, nq_n.x * cos(u0), nq_n.x * sin(u0))
				var nc := Vector3(nq_n.y, nq_n.x * cos(u1), nq_n.x * sin(u1))
				var nd := Vector3(np_n.y, np_n.x * cos(u1), np_n.x * sin(u1))
				if p.x < 0.0005: # on the axis: one triangle
					tri(key, a, b, c, na, nb, nc)
				elif q.x < 0.0005:
					tri(key, a, b, d, na, nb, nd)
				else:
					tri(key, a, b, c, na, nb, nc)
					tri(key, a, c, d, na, nc, nd)

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		var idx := {}
		for k in order:
			(tools[k] as SurfaceTool).commit(mesh)
			var si := mesh.get_surface_count() - 1
			mesh.surface_set_material(si, VehicleModels.mat(k))
			idx[k] = si
		mesh.set_meta("surf", idx)
		return mesh

# Ring of a rounded-trapezoid section (see MB.loft).
static func ring(s: Array, nt: int, nb: int) -> PackedVector3Array:
	var z: float = s[0]
	var y0: float = s[1]
	var y1: float = s[2]
	var wb: float = maxf(float(s[3]), 0.002)
	var wt: float = maxf(float(s[4]), 0.002)
	var h := maxf(y1 - y0, 0.002)
	var rt: float = clampf(float(s[5]), 0.0005, minf(wt, h * 0.5) - 0.0002)
	var rb: float = clampf(float(s[6]) if s.size() > 6 else 0.03, 0.0005, minf(wb, h * 0.5) - 0.0002)
	rt = maxf(rt, 0.0003)
	rb = maxf(rb, 0.0003)
	var pts := PackedVector3Array()
	var arcs := [
		[Vector2(wb - rb, y0 + rb), rb, -PI * 0.5, 0.0, nb],
		[Vector2(wt - rt, y1 - rt), rt, 0.0, PI * 0.5, nt],
		[Vector2(-(wt - rt), y1 - rt), rt, PI * 0.5, PI, nt],
		[Vector2(-(wb - rb), y0 + rb), rb, PI, PI * 1.5, nb],
	]
	for a in arcs:
		var c: Vector2 = a[0]
		var r: float = a[1]
		var segs: int = a[4]
		for i in segs + 1:
			var ang: float = lerpf(a[2], a[3], float(i) / float(segs))
			pts.append(Vector3(c.x + r * cos(ang), c.y + r * sin(ang), z))
	return pts

# Piecewise-linear lookup in [[z, v], ...] (z ascending).
static func pl(keys: Array, z: float) -> float:
	if z <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if z <= float(b[0]):
			var t := (z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-5)
			return lerpf(a[1], b[1], t)
	return keys[keys.size() - 1][1]

# =====================================================================
# Wheels
# =====================================================================
static var _wheel_cache := {}

# Tyre + rim facing +X (outboard). style: "car5", "car_twin", "offroad",
# "bike3", "bike_spoke6", "scooter", "auto".
static func wheel_mesh(radius: float, width: float, style: String) -> ArrayMesh:
	var key := "%s_%.3f_%.3f" % [style, radius, width]
	if _wheel_cache.has(key):
		return _wheel_cache[key]
	var mb := MB.new()
	var R := radius
	var hw := width * 0.5
	var bike := style.begins_with("bike") or style == "scooter"
	var rr: float = R * (0.70 if bike else (0.60 if style == "offroad" else 0.64))
	if style == "scooter" or style == "auto":
		rr = R * 0.62
	var segs := 28
	# Tyre: rounded carcass. Bikes get a round crown.
	var tyre: Array
	if bike:
		tyre = [Vector2(rr, -hw * 0.55), Vector2(R * 0.88, -hw), Vector2(R * 0.97, -hw * 0.75),
			Vector2(R, -hw * 0.25), Vector2(R, hw * 0.25), Vector2(R * 0.97, hw * 0.75), Vector2(R * 0.88, hw), Vector2(rr, hw * 0.55)]
	else:
		var sh := 0.035 if style != "offroad" else 0.05
		tyre = [Vector2(rr, -hw * 0.9), Vector2(R * 0.9, -hw), Vector2(R - sh, -hw * 0.97), Vector2(R, -hw * 0.75),
			Vector2(R, hw * 0.75), Vector2(R - sh, hw * 0.97), Vector2(R * 0.9, hw), Vector2(rr, hw * 0.9)]
	mb.lathe("rubber", tyre, segs)
	if style == "offroad":
		# Chunky shoulder blocks so the A/T tyre reads (and its spin shows).
		for i in 18:
			var a := TAU * float(i) / 18.0
			for sx in [-1.0, 1.0]:
				mb.box("rubber", Vector3(hw * 0.5, 0.035, R * 0.22), Vector3(sx * hw * 0.62, R * cos(a), R * sin(a)), Vector3(rad_to_deg(a), 0, 0))
	elif not bike:
		# Tread grooves (thin dark rings)
		for gx in [-hw * 0.35, hw * 0.35]:
			mb.lathe("gloss", [Vector2(R + 0.002, gx - 0.008), Vector2(R + 0.002, gx + 0.008)], segs)
	var rim_key := "darkalloy" if style == "offroad" or style == "car_twin" else "alloy"
	if style == "bike3" or style == "bike_orange":
		rim_key = "orange" if style == "bike_orange" else "gloss"
	if style == "auto":
		rim_key = "yellow"
	var face := hw * (0.35 if bike else 0.62)
	# Rim lip and barrel
	var lip := 0.038 if bike else 0.022 # bikes: a clearly visible rim band
	mb.lathe(rim_key, [Vector2(rr + 0.008, face + 0.012), Vector2(rr - 0.012, face + 0.012), Vector2(rr - lip, face - 0.01)], segs)
	if bike: # same band on the far face, so the rim reads from both sides
		mb.lathe(rim_key, [Vector2(rr - lip, -face + 0.01), Vector2(rr - 0.012, -face - 0.012), Vector2(rr + 0.008, -face - 0.012)], segs)
	mb.lathe(rim_key, [Vector2(rr - 0.012, -face - 0.01), Vector2(rr - 0.012, face - 0.01)], segs) # barrel (inside)
	# Deep dark dish behind the spokes
	mb.lathe("gloss", [Vector2(rr - 0.012, -face * 0.6), Vector2(0.0, -face * 0.6)], segs)
	# Brake disc (behind the spokes on cars, outboard carrier on bikes)
	var disc_r: float = R * (0.46 if bike else 0.5)
	if style == "scooter":
		disc_r = R * 0.5
	var dx := -face * 0.25 if not bike else face * 0.55
	mb.lathe("disc", [Vector2(disc_r, dx), Vector2(disc_r * 0.6, dx)], segs)
	mb.lathe("disc", [Vector2(disc_r * 0.6, dx - 0.004), Vector2(disc_r, dx - 0.004)], segs)
	if bike:
		for i in 6: # disc carrier bolts
			var a := TAU * float(i) / 6.0
			mb.disc_x("disc", 0.008, 0.012, Vector3(dx + 0.004, disc_r * 0.62 * cos(a), disc_r * 0.62 * sin(a)))
	# Spokes
	var n_sp := 5
	var twin := false
	match style:
		"car_twin": n_sp = 5; twin = true
		"offroad": n_sp = 6
		"bike3", "bike_orange": n_sp = 3; twin = true
		"bike_spoke6": n_sp = 6
		"scooter": n_sp = 5
		"auto": n_sp = 0
	var hub_r := R * 0.14
	for i in n_sp:
		var a := TAU * float(i) / float(n_sp)
		var offs: Array = [-0.11, 0.11] if twin else [0.0]
		for o in offs:
			var aa: float = a + float(o)
			var p0 := Vector3(face + 0.004, hub_r * cos(a), hub_r * sin(a))
			var p1 := Vector3(face - 0.004, (rr - 0.02) * cos(aa), (rr - 0.02) * sin(aa))
			var sw: float = (R * (0.07 if twin else 0.12)) if not bike else R * 0.05
			mb.bar(rim_key, p0, p1, sw, 0.03 if not bike else 0.022, Vector3.RIGHT)
	if style == "auto":
		# Pressed-steel wheel: flat dish with holes ring
		mb.lathe(rim_key, [Vector2(rr - 0.012, face), Vector2(hub_r, face + 0.01)], segs)
		for i in 6:
			var a := TAU * float(i) / 6.0
			mb.disc_x("gloss", 0.025, 0.012, Vector3(face + 0.012, (rr * 0.6) * cos(a), (rr * 0.6) * sin(a)))
	# Hub cap + lug nuts
	mb.lathe(rim_key, [Vector2(hub_r, face + 0.01), Vector2(hub_r * 0.7, face + 0.025), Vector2(0.0, face + 0.028)], 14)
	if not bike:
		for i in 5:
			var a := TAU * float(i) / 5.0
			mb.disc_x(rim_key, 0.011, 0.018, Vector3(face + 0.02, hub_r * 0.62 * cos(a), hub_r * 0.62 * sin(a)))
	var m := mb.commit()
	_wheel_cache[key] = m
	return m

# =====================================================================
# Model builds (cached): returns
# {mesh, wheels:[{pos, r, w, steer, drive, style}], seat, cam, exit,
#  lamps:[pos], col_size, col_pos, smoke, half:Vector2}
# =====================================================================
static var _model_cache := {}

static func build(id: String) -> Dictionary:
	if _model_cache.has(id):
		return _model_cache[id]
	var mb := MB.new()
	var info: Dictionary
	match id:
		"thar": info = _car(mb, _spec_thar())
		"scorpio": info = _car(mb, _spec_scorpio())
		"harrier": info = _car(mb, _spec_harrier())
		"safari": info = _car(mb, _spec_safari())
		"nexon": info = _car(mb, _spec_nexon())
		"karizma", "cbz", "xtreme", "duke": info = _bike(mb, id)
		"chetak": info = _scooter(mb)
		"auto": info = _auto(mb)
		_:
			info = _car(mb, _spec_thar())
	info["mesh"] = mb.commit()
	_model_cache[id] = info
	return info

# ---------------------------------------------------------------------
# Car specs (metres; real-world dimensions)
# ---------------------------------------------------------------------
static func _base_spec() -> Dictionary:
	return {
		"L": 4.6, "W": 1.89, "H": 1.75, "wb": 2.74, "track": 1.60, "R": 0.37, "tw": 0.25,
		"fo": 0.88,          # front overhang (bumper to front axle)
		"clr": 0.30,         # sill bottom
		"belt": 1.10,        # waist / window line
		"hood_f": 1.00,      # hood height at the nose
		"hood_len": 1.25,    # nose to windshield base
		"ws_run": 0.70,      # windshield horizontal run
		"rear_run": 0.20,    # rear window horizontal run (0 = vertical tailgate)
		"rear_inset": 0.10,  # roof end distance from the tail
		"roof_step": 0.0,    # raised rear roof (stepped)
		"tumble": 0.13,      # greenhouse narrowing to the roof
		"shoulder_r": 0.10,  # body top corner radius
		"nose_taper": 0.10,  # plan-view taper at the nose
		"tail_taper": 0.06,
		"arch_extra": 0.05,
		"flare": 0.06,       # cladding flare width
		"roof_key": "paint", "pillar_key": "gloss",
		"rails": false, "spare": false, "step": false, "hardtop": false,
		"seat_y": 0.82,      # driver cushion top
		"wheel_style": "car5",
		"front": "harrier", "rear": "harrier",
	}

static func _spec_thar() -> Dictionary:
	var s := _base_spec()
	s.merge({"L": 3.98, "W": 1.82, "H": 1.86, "wb": 2.45, "track": 1.52, "R": 0.39, "tw": 0.27, "fo": 0.66,
		"clr": 0.40, "belt": 1.20, "hood_f": 1.13, "hood_len": 1.12, "ws_run": 0.24, "rear_run": 0.02, "rear_inset": 0.04,
		"tumble": 0.05, "shoulder_r": 0.05, "nose_taper": 0.03, "tail_taper": 0.02, "arch_extra": 0.07, "flare": 0.11,
		"roof_key": "gloss", "pillar_key": "gloss", "spare": true, "step": true, "hardtop": true,
		"square_arch": true, "nose_drop": 0.04, "seat_y": 0.98, "wheel_style": "offroad", "front": "thar", "rear": "thar"}, true)
	return s

static func _spec_scorpio() -> Dictionary:
	var s := _base_spec()
	s.merge({"L": 4.66, "W": 1.92, "H": 1.87, "wb": 2.75, "track": 1.62, "R": 0.38, "tw": 0.26, "fo": 0.86,
		"clr": 0.34, "belt": 1.17, "hood_f": 1.09, "hood_len": 1.28, "ws_run": 0.56, "rear_run": 0.10, "rear_inset": 0.12,
		"tumble": 0.10, "shoulder_r": 0.07, "nose_taper": 0.06, "rails": true, "flare": 0.07,
		"roof_key": "paint", "pillar_key": "gloss", "kink": true, "dlo_chrome": true, "belt_rise": 0.03, "nose_drop": 0.06, "seat_y": 0.95, "wheel_style": "car_twin", "front": "scorpio", "rear": "scorpio"}, true)
	return s

static func _spec_harrier() -> Dictionary:
	var s := _base_spec()
	s.merge({"L": 4.60, "W": 1.89, "H": 1.71, "wb": 2.74, "track": 1.60, "R": 0.37, "fo": 0.90,
		"clr": 0.31, "belt": 1.08, "hood_f": 1.00, "hood_len": 1.24, "ws_run": 0.74, "rear_run": 0.40, "rear_inset": 0.22,
		"tumble": 0.15, "shoulder_r": 0.11, "roof_key": "gloss", "pillar_key": "gloss", "roof_drop": 0.09, "belt_rise": 0.10, "crease2": true,
		"seat_y": 0.78, "wheel_style": "car_twin", "front": "harrier", "rear": "harrier"}, true)
	return s

static func _spec_safari() -> Dictionary:
	var s := _base_spec()
	s.merge({"L": 4.67, "W": 1.89, "H": 1.79, "wb": 2.74, "track": 1.60, "R": 0.37, "fo": 0.88,
		"clr": 0.31, "belt": 1.10, "hood_f": 1.02, "hood_len": 1.24, "ws_run": 0.72, "rear_run": 0.14, "rear_inset": 0.10,
		"roof_step": 0.05, "tumble": 0.12, "shoulder_r": 0.10, "rails": true, "roof_key": "gloss", "pillar_key": "gloss", "kink": true, "dlo_chrome": true, "belt_rise": 0.04,
		"seat_y": 0.80, "wheel_style": "car5", "front": "safari", "rear": "safari"}, true)
	return s

static func _spec_nexon() -> Dictionary:
	var s := _base_spec()
	s.merge({"L": 3.99, "W": 1.80, "H": 1.62, "wb": 2.50, "track": 1.54, "R": 0.33, "tw": 0.22, "fo": 0.74,
		"clr": 0.29, "belt": 0.98, "hood_f": 0.92, "hood_len": 1.02, "ws_run": 0.70, "rear_run": 0.52, "rear_inset": 0.30,
		"tumble": 0.15, "shoulder_r": 0.12, "nose_taper": 0.12, "tail_taper": 0.08, "flare": 0.05,
		"roof_key": "accent", "pillar_key": "gloss", "roof_drop": 0.10, "belt_rise": 0.13, "crease2": true, "seat_y": 0.66, "wheel_style": "car5", "front": "nexon", "rear": "nexon"}, true)
	return s

# ---------------------------------------------------------------------
# Generic car body
# ---------------------------------------------------------------------
static func _car(mb: MB, s: Dictionary) -> Dictionary:
	var L: float = s["L"]
	var W: float = s["W"]
	var H: float = s["H"]
	var hl := L * 0.5
	var hw := W * 0.5
	var R: float = s["R"]
	var zf: float = hl - float(s["fo"])
	var zr: float = zf - float(s["wb"])
	var tx: float = float(s["track"]) * 0.5
	var clr: float = s["clr"]
	var belt: float = s["belt"]
	var hood_f: float = s["hood_f"]
	var ra: float = R + float(s["arch_extra"])
	var z_wb: float = hl - float(s["hood_len"])       # windshield base
	var z_wt: float = z_wb - float(s["ws_run"])         # windshield top
	var z_rb: float = -hl + 0.05                        # rear glass base
	var z_rt: float = -hl + float(s["rear_inset"])      # roof rear edge
	z_rb = maxf(z_rt - float(s["rear_run"]), -hl + 0.03)
	var roof: float = H - 0.05
	var step: float = s["roof_step"]
	var drop: float = s.get("roof_drop", 0.0)        # roof falls toward the tail
	var rise: float = s.get("belt_rise", 0.0)        # window line rises toward the tail
	var nose_drop: float = s.get("nose_drop", 0.12)  # bonnet falls to the nose
	var square: bool = s.get("square_arch", false)
	var zst := lerpf(z_wt, z_rt, 0.45)               # roof step position
	var zb2 := lerpf(z_wt, z_rt, 0.30 if s["hardtop"] else 0.36)  # B-pillar
	var belt_at := func(z: float) -> float:
		return belt + rise * smoothstep(zb2, -hl + 0.3, z)
	var roof_at := func(z: float) -> float:
		var r := roof - (step if z > zst else 0.0)
		if drop > 0.0:
			r -= drop * pow(clampf((z_wt - z) / maxf(z_wt - z_rt, 0.1), 0.0, 1.0), 1.6)
		return r
	# Wheel-arch opening: round, or the 4x4's squared-off trapezoid.
	var arch_y := func(dz: float) -> float:
		var a := absf(dz)
		if a >= ra:
			return -1.0
		if square:
			return lerpf(R - 0.02, R + ra * 0.9, clampf((ra - a) / (ra * 0.42), 0.0, 1.0))
		return R + sqrt(ra * ra - dz * dz)

	# ---- lower body (bumper to bumper, with wheel arches cut out) ----
	var top_keys := [[-hl, float(belt_at.call(-hl + 0.25)) - 0.16], [-hl + 0.10, float(belt_at.call(-hl + 0.25)) - 0.02]]
	for i in 7:
		var zk := lerpf(-hl + 0.25, z_wb, float(i) / 6.0)
		top_keys.append([zk, belt_at.call(zk)])
	top_keys.append_array([[lerpf(z_wb, hl, 0.6), lerpf(belt, hood_f, 0.75)], [hl - 0.10, hood_f], [hl, hood_f - nose_drop]])
	var bot_keys := [[-hl, clr + 0.12], [-hl + 0.22, clr], [hl - 0.28, clr], [hl, clr + 0.14]]
	var w_keys := [[-hl, hw - float(s["tail_taper"]) - 0.04], [-hl + 0.18, hw - 0.01], [hl - 0.35, hw],
		[hl - 0.08, hw - float(s["nose_taper"]) * 0.7], [hl, hw - float(s["nose_taper"]) - 0.04]]
	var zs: Array = []
	var zz := -hl
	while zz < hl:
		zs.append(zz)
		zz += 0.12
	zs.append(hl)
	for k in [top_keys, bot_keys, w_keys]:
		for kk in k:
			zs.append(kk[0])
	for wz in [zf, zr]:
		for i in 17:
			var t := -PI * 0.5 + PI * float(i) / 16.0
			zs.append(wz + ra * sin(t) * 0.999)
		for c in [-0.58, 0.58]:
			zs.append(wz + ra * c)
		zs.append(wz - ra - 0.004)
		zs.append(wz + ra + 0.004)
	zs.sort()
	var secs: Array = []
	var last := -INF
	for z in zs:
		var zf_: float = z
		if zf_ - last < 0.003:
			continue
		last = zf_
		var y0 := VehicleModels.pl(bot_keys, zf_)
		for wz in [zf, zr]:
			y0 = maxf(y0, float(arch_y.call(zf_ - wz)))
		var y1 := VehicleModels.pl(top_keys, zf_)
		var w := VehicleModels.pl(w_keys, zf_)
		var end_r: float = 0.14 if (zf_ > hl - 0.12 or zf_ < -hl + 0.12) else float(s["shoulder_r"])
		secs.append([zf_, y0, y1, w, w - 0.03, end_r, 0.05])
	mb.loft("paint", secs)

	# ---- greenhouse (glass) ----
	var gw := hw - 0.07
	var gt := gw - float(s["tumble"])
	var gs := func(z: float, y1: float, wb_: float, wt_: float, r: float) -> Array:
		return [z, float(belt_at.call(z)) - 0.02, y1, wb_, wt_, r, 0.01]
	var gsecs: Array = []
	gsecs.append(gs.call(z_rb, float(belt_at.call(z_rb)) + 0.01, gw - 0.02, gw - 0.04, 0.01))
	if z_rt - z_rb > 0.04:
		var zm := lerpf(z_rb, z_rt, 0.5)
		gsecs.append(gs.call(zm, lerpf(float(belt_at.call(zm)), float(roof_at.call(z_rt)), 0.62), gw, lerpf(gw, gt, 0.6), 0.08))
	for i in 7: # roof span, sampled so the falling / stepped roofline follows
		var zr_ := lerpf(z_rt, z_wt, float(i) / 6.0)
		if step > 0.0 and absf(zr_ - zst) < 0.04:
			continue
		gsecs.append(gs.call(zr_, float(roof_at.call(zr_)) + (0.012 if i > 0 and i < 6 else 0.0), gw, gt, 0.12))
	if step > 0.0:
		gsecs.append(gs.call(zst - 0.03, float(roof_at.call(zst - 0.03)), gw, gt, 0.12))
		gsecs.append(gs.call(zst + 0.03, float(roof_at.call(zst + 0.03)), gw, gt, 0.12))
	gsecs.append(gs.call(lerpf(z_wt, z_wb, 0.5), lerpf(float(roof_at.call(z_wt)), belt, 0.5) + 0.02, gw, lerpf(gt, gw, 0.5), 0.08))
	gsecs.append(gs.call(z_wb, belt + 0.01, gw - 0.02, gw - 0.04, 0.01))
	gsecs.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	mb.loft("glass", gsecs)

	# ---- roof panel ----
	var rk: String = s["roof_key"]
	var rsecs: Array = []
	var rz0 := z_rt - 0.03
	var rz1 := z_wt + 0.03
	var n_r := 10
	for i in n_r + 1:
		var z := lerpf(rz0, rz1, float(i) / float(n_r))
		var y := float(roof_at.call(z)) + (0.018 * sin(PI * float(i) / float(n_r)))
		var wr := gt + 0.012
		if i == 0 or i == n_r:
			rsecs.append([z, y - 0.035, y + 0.005, wr - 0.02, wr - 0.04, 0.02, 0.01])
		else:
			rsecs.append([z, y - 0.035, y + 0.03, wr, wr - 0.03, 0.05, 0.01])
	mb.loft(rk, rsecs)

	# ---- pillars, window frames, trim (just outside the glass) ----
	var pk: String = s["pillar_key"]
	var side_x := func(y: float, z: float) -> float:
		var b := float(belt_at.call(z))
		return lerpf(gw, gt, clampf((y - b) / maxf(roof - b, 0.1), 0.0, 1.0)) + 0.008
	var pt := func(sx: float, z: float, top: bool) -> Vector3:
		var y: float = float(roof_at.call(z)) if top else float(belt_at.call(z))
		return Vector3(sx * float(side_x.call(y, z)), y, z)
	var zc := lerpf(z_wt, z_rt, 0.72)
	var dlo_key := "chrome" if s.get("dlo_chrome", false) else pk
	for sx in [-1.0, 1.0]:
		mb.bar(pk, pt.call(sx, z_wb + 0.02, false), pt.call(sx, z_wt, true), 0.09, 0.03)          # A
		mb.bar(pk, pt.call(sx, zb2, false), pt.call(sx, zb2, true), 0.13, 0.025)                  # B
		if L > 4.3:
			mb.bar(pk, pt.call(sx, zc, false), pt.call(sx, zc, true), 0.10, 0.025)                # C
		mb.bar(pk, pt.call(sx, z_rb + 0.03, false), pt.call(sx, z_rt + 0.02, true), 0.16 if float(s["rear_run"]) > 0.2 else 0.12, 0.028)  # D
		# Window frame along the roof edge (chrome on some SUVs)
		var n_f := 4
		for i in n_f:
			var za := lerpf(z_wt, z_rt, float(i) / n_f)
			var zb_ := lerpf(z_wt, z_rt, float(i + 1) / n_f)
			mb.bar(dlo_key, pt.call(sx, za, true) + Vector3(sx * 0.004, -0.015, 0), pt.call(sx, zb_, true) + Vector3(sx * 0.004, -0.015, 0), 0.03, 0.012, Vector3(sx, 0, 0))
		# Window bottom trim, following the rising waistline
		var wl_key := "chrome" if not s["hardtop"] else "gloss"
		mb.bar(wl_key, Vector3(sx * (gw + 0.012), float(belt_at.call(z_wb)) + 0.005, z_wb - 0.05), Vector3(sx * (gw + 0.012), float(belt_at.call(zb2)) + 0.005, zb2), 0.018, 0.012, Vector3(sx, 0, 0))
		mb.bar(wl_key, Vector3(sx * (gw + 0.012), float(belt_at.call(zb2)) + 0.005, zb2), Vector3(sx * (gw + 0.012), float(belt_at.call(z_rb + 0.05)) + 0.005, z_rb + 0.05), 0.018, 0.012, Vector3(sx, 0, 0))
		if s.get("kink", false):
			# Chrome sweep rising up the rear quarter glass
			var zk0 := lerpf(zc, z_rt, 0.35)
			var k0 := Vector3(sx * (gw + 0.014), float(belt_at.call(zk0)) + 0.005, zk0)
			var k1 := Vector3(sx * (gt + 0.045), float(roof_at.call(z_rt)) - 0.10, z_rt + 0.10)
			mb.bar("chrome", k0, k1, 0.028, 0.014, Vector3(sx, 0, 0))
		# Shoulder crease along the body side (catches the light) + lower door scallop
		var cz := [hl - 0.40, zb2, -hl + 0.30]
		for i in 2:
			var za: float = cz[i]
			var zb_: float = cz[i + 1]
			mb.bar("paint", Vector3(sx * (hw + 0.002), float(belt_at.call(za)) - 0.13, za), Vector3(sx * (hw + 0.002), float(belt_at.call(zb_)) - 0.13, zb_), 0.026, 0.012, Vector3(sx, 0, 0))
		if s.get("crease2", false):
			mb.bar("paint", Vector3(sx * (hw + 0.004), clr + 0.26, zf - ra - 0.1), Vector3(sx * (hw + 0.004), clr + 0.36, zr + ra + 0.1), 0.03, 0.014, Vector3(sx, 0, 0))
		if s["hardtop"]:
			# Hard-top side panel over the rear quarter (only a small window)
			mb.box("gloss", Vector3(0.025, roof - belt - 0.06, (zb2 - 0.08) - (z_rb + 0.02)), Vector3(sx * float(side_x.call((roof + belt) * 0.5, zb2)), (roof + belt) * 0.5 - 0.01, ((zb2 - 0.08) + (z_rb + 0.02)) * 0.5), Vector3(0, 0, sx * rad_to_deg(atan2(gw - gt, roof - belt))))
	# Windshield cowl + wipers
	mb.box("gloss", Vector3(gw * 2.0 - 0.05, 0.03, 0.12), Vector3(0, belt + 0.01, z_wb + 0.02))
	for wx in [-0.32, 0.22]:
		mb.bar("gloss", Vector3(wx, belt + 0.03, z_wb + 0.0), Vector3(wx + 0.38, belt + 0.12, z_wb - 0.12), 0.015, 0.012)

	# ---- wheel-arch cladding + liners ----
	var fl: float = s["flare"]
	for wz in [zf, zr]:
		for sx in [-1.0, 1.0]:
			var old := mb.xf
			mb.xf = old * Transform3D(Basis.from_scale(Vector3(sx, 1, 1)), Vector3.ZERO)
			var x_out := hw + fl * 0.45
			if square:
				# Liner only; the squared flare is built from flat segments below.
				mb.lathe("black", [Vector2(ra, hw - 0.02), Vector2(ra, hw - 0.42), Vector2(0.02, hw - 0.42)], 16, Vector3(0, R, wz), deg_to_rad(-96.0), deg_to_rad(96.0))
				var path := [Vector2(wz - ra - 0.01, R - 0.06), Vector2(wz - ra * 0.58, R + ra * 0.9), Vector2(wz + ra * 0.58, R + ra * 0.9), Vector2(wz + ra + 0.01, R - 0.06)]
				var cen := Vector2(wz, R)
				for i in 3:
					var a: Vector2 = path[i]
					var b: Vector2 = path[i + 1]
					var d := (b - a).normalized()
					var n := Vector2(-d.y, d.x)
					if n.dot((a + b) * 0.5 - cen) < 0.0:
						n = -n
					var a2 := a - d * 0.03 + n * fl * 0.5
					var b2 := b + d * 0.03 + n * fl * 0.5
					mb.bar("black", Vector3(x_out - 0.02, a2.y, a2.x), Vector3(x_out - 0.02, b2.y, b2.x), fl, 0.07, Vector3.RIGHT)
			else:
				var prof := [Vector2(ra + fl, hw - 0.06), Vector2(ra + fl, x_out), Vector2(ra + 0.01, x_out + 0.005),
					Vector2(ra, x_out - 0.02), Vector2(ra, hw - 0.42), Vector2(0.02, hw - 0.42)]
				mb.lathe("black", prof, 16, Vector3(0, R, wz), deg_to_rad(-96.0), deg_to_rad(96.0))
			mb.xf = old
	# Lower body cladding strip + sills
	for sx in [-1.0, 1.0]:
		var z0 := zr + ra + fl
		var z1 := zf - ra - fl
		mb.box("black", Vector3(0.05, 0.16, z1 - z0), Vector3(sx * (hw + 0.005), clr + 0.08, (z0 + z1) * 0.5))
		if s["step"]:
			mb.rbox("black", Vector3(0.20, 0.06, z1 - z0 - 0.1), 0.02, Vector3(sx * (hw + 0.06), clr - 0.04, (z0 + z1) * 0.5))
	# Underbody / floor pan (hides the see-through below the sills)
	mb.box("black", Vector3(W - 0.3, 0.04, L - 0.9), Vector3(0, clr + 0.02, 0))

	# ---- doors: shut lines, handles, mirrors ----
	var zd_f := z_wb - 0.02
	var zd_r := lerpf(z_wt, z_rt, 0.72) if L > 4.3 else zb2
	for sx in [-1.0, 1.0]:
		var xs: float = sx * (hw + 0.003)
		for zl in ([zd_f, zb2, zd_r] if L > 4.3 else [zd_f, zb2]):
			mb.box("gloss", Vector3(0.008, belt - clr - 0.2, 0.008), Vector3(xs, (belt + clr) * 0.5 + 0.04, float(zl) - 0.03))
		mb.box("gloss", Vector3(0.008, 0.008, (zd_f - (zd_r if L > 4.3 else zb2)) + 0.02), Vector3(xs, clr + 0.18, (zd_f + (zd_r if L > 4.3 else zb2)) * 0.5))
		for zh in ([zb2 + 0.12, zd_r + 0.12] if L > 4.3 else [zb2 + 0.12]):
			mb.rbox("chrome" if not s["hardtop"] else "black", Vector3(0.03, 0.035, 0.17), 0.012, Vector3(sx * (hw + 0.012), belt - 0.1, float(zh)))
		if s["hardtop"]: # exposed door hinges
			for hy in [belt - 0.12, clr + 0.3]:
				mb.box("black", Vector3(0.03, 0.06, 0.1), Vector3(sx * (hw + 0.012), hy, zd_f - 0.05))
		# Mirror on a stalk
		var mp := Vector3(sx * (hw + 0.13), belt + 0.12, z_wb - 0.12)
		mb.bar("gloss", Vector3(sx * (hw - 0.02), belt + 0.04, z_wb - 0.08), mp + Vector3(-sx * 0.05, -0.03, 0), 0.05, 0.03)
		mb.rbox("paint" if not s["hardtop"] else "gloss", Vector3(0.2, 0.12, 0.09), 0.035, mp)
		mb.box("amber", Vector3(0.12, 0.012, 0.01), mp + Vector3(0, -0.035, 0.046))
		mb.box("glass", Vector3(0.17, 0.09, 0.005), mp + Vector3(0, 0, -0.048))
	# Roof rails
	if s["rails"]:
		for sx in [-1.0, 1.0]:
			var y0r := float(roof_at.call(z_rt + 0.1)) + 0.03
			var y1r := float(roof_at.call(z_wt - 0.1)) + 0.03
			var xr: float = sx * (gt - 0.06)
			mb.bar("satin", Vector3(xr, y0r + 0.05, z_rt + 0.05), Vector3(xr, y1r + 0.05, z_wt - 0.12), 0.05, 0.03, Vector3.UP)
			for zz2 in [z_rt + 0.05, z_wt - 0.12]:
				mb.box("satin", Vector3(0.04, 0.07, 0.08), Vector3(xr, float(roof_at.call(zz2)) + 0.05, zz2))
	# Shark-fin antenna
	mb.rbox("gloss" if rk != "gloss" else "paint", Vector3(0.05, 0.06, 0.16), 0.02, Vector3(0, float(roof_at.call(z_rt + 0.15)) + 0.055, z_rt + 0.15))

	# ---- interior (visible through the tinted glass) ----
	var sy: float = s["seat_y"]
	var seat_z := lerpf(z_wb, zb2, 0.82)
	mb.rbox("interior", Vector3(gw * 2.0 - 0.1, 0.22, 0.36), 0.05, Vector3(0, belt - 0.02, z_wb - 0.16)) # dashboard
	mb.box("drl", Vector3(0.24, 0.07, 0.005), Vector3(-0.38, belt + 0.07, z_wb - 0.33)) # instrument screen
	mb.box("drl", Vector3(0.22, 0.12, 0.005), Vector3(0.02, belt + 0.06, z_wb - 0.30)) # infotainment
	for sx in [-0.38, 0.38]:
		mb.rbox("seat", Vector3(0.48, 0.12, 0.48), 0.04, Vector3(sx, sy - 0.06, seat_z))
		mb.rbox("seat", Vector3(0.46, 0.62, 0.12), 0.05, Vector3(sx, sy + 0.30, seat_z - 0.26), Vector3(-12, 0, 0))
		mb.rbox("seat", Vector3(0.24, 0.16, 0.1), 0.04, Vector3(sx, sy + 0.70, seat_z - 0.33), Vector3(-10, 0, 0)) # headrest
	mb.rbox("seat", Vector3(gw * 2.0 - 0.2, 0.12, 0.48), 0.04, Vector3(0, sy - 0.04, seat_z - 0.85))
	mb.rbox("seat", Vector3(gw * 2.0 - 0.2, 0.55, 0.12), 0.05, Vector3(0, sy + 0.26, seat_z - 1.1), Vector3(-10, 0, 0))
	# steering wheel (driver on -X)
	mb.torus("interior", 0.15, 0.185, Vector3(-0.38, sy + 0.32, seat_z + 0.42), Vector3(-65, 0, 0))
	mb.tube("interior", Vector3(-0.38, sy + 0.32, seat_z + 0.42), Vector3(-0.38, belt - 0.05, z_wb - 0.2), 0.03)

	# ---- front & rear fascias ----
	var fi := {"hl": hl, "hw": hw, "W": W, "hood_f": hood_f, "clr": clr, "belt": belt, "R": R, "zf": zf, "zr": zr,
		"roof": float(roof_at.call(z_rt)), "z_rt": z_rt}
	var lamps: Array = []
	match String(s["front"]):
		"thar": lamps = _front_thar(mb, fi)
		"scorpio": lamps = _front_scorpio(mb, fi)
		"safari": lamps = _front_tata(mb, fi, true)
		"nexon": lamps = _front_nexon(mb, fi)
		_: lamps = _front_tata(mb, fi, false)
	match String(s["rear"]):
		"thar": _rear_thar(mb, fi)
		"scorpio": _rear_scorpio(mb, fi)
		"nexon": _rear_bar(mb, fi, 0.10)
		_: _rear_bar(mb, fi, 0.0)
	# Number plates (white front, white rear) + skid plate
	mb.box("plate", Vector3(0.50, 0.12, 0.01), Vector3(0, clr + 0.22, hl + 0.006))
	mb.box("plate", Vector3(0.50, 0.12, 0.01), Vector3(0, belt - 0.36, -hl - 0.006))

	var wheels: Array = []
	for wz in [zf, zr]:
		for sx in [-1.0, 1.0]:
			wheels.append({"pos": Vector3(sx * tx, R, wz), "r": R, "w": s["tw"], "steer": wz > 0.0, "drive": true, "style": s["wheel_style"]})
	if s["spare"]:
		var sp := wheel_mesh(R * 0.92, s["tw"], "offroad")
		mb.prim("rubber", _first_surface(sp, "rubber"), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, belt - 0.12, -hl - 0.16)))
		var old := mb.xf
		mb.xf = old * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, belt - 0.12, -hl - 0.16))
		mb.lathe("black", [Vector2(R * 0.93, 0.13), Vector2(R * 0.55, 0.15), Vector2(0.0, 0.155)], 24)
		mb.xf = old
	return {
		"wheels": wheels,
		"seat": Vector3(-0.38, sy - 0.42, seat_z),
		"cam": Vector3(0, H + 0.45, 0.0),
		"exit": Vector3(-(hw + 0.9), 0.6, seat_z),
		"lamps": lamps,
		"col_size": Vector3(W - 0.04, H - clr - 0.12, L - 0.06),
		"col_pos": Vector3(0, clr + 0.12 + (H - clr - 0.12) * 0.5, 0),
		"smoke": Vector3(0, hood_f + 0.2, hl - 0.6),
		"half": Vector2(hw, hl),
		"axle_y": R,
	}

static func _first_surface(m: ArrayMesh, key: String) -> Mesh:
	# Extract one surface of a cached mesh as its own mesh (for spare wheels).
	var idx: Dictionary = m.get_meta("surf", {})
	var si: int = idx.get(key, 0)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(si))
	return out

# --- Fascias. fi: hl, hw, W, hood_f, clr, belt, R ---
static func _front_thar(mb: MB, fi: Dictionary) -> Array:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var hf: float = fi["hood_f"]
	var clr: float = fi["clr"]
	var zf := hl + 0.005
	var gy := hf - 0.24
	# Body-colour grille panel with six tall slots
	for i in 6:
		var x := -0.40 + 0.16 * float(i)
		mb.rbox("gloss", Vector3(0.08, 0.30, 0.03), 0.02, Vector3(x, gy, zf))
	# Round headlamps: chrome bezel, lens, LED DRL ring
	var lamps: Array = []
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * (hw - 0.28), gy + 0.01, zf)
		mb.torus("gloss", 0.11, 0.15, c, Vector3(90, 0, 0), 24)
		mb.disc_z("lamp", 0.115, 0.03, c + Vector3(0, 0, 0.005), 20)
		mb.torus("drl", 0.095, 0.11, c + Vector3(0, 0, 0.022), Vector3(90, 0, 0), 24)
		mb.sphere("chrome", 0.035, c + Vector3(0, 0, 0.025), Vector3(1, 1, 0.5), 10)
		mb.box("amber", Vector3(0.12, 0.05, 0.03), Vector3(sx * (hw - 0.06), hf - 0.12, hl - 0.25))
		lamps.append(c + Vector3(0, 0, 0.05))
	# Bonnet latches
	for sx in [-0.55, 0.55]:
		mb.box("black", Vector3(0.05, 0.08, 0.03), Vector3(sx, hf - 0.06, zf + 0.01))
	# Chunky black bumper with fog lamps and red tow hooks
	mb.rbox("black", Vector3(fi["W"] + 0.04, 0.26, 0.24), 0.05, Vector3(0, clr + 0.10, hl + 0.06))
	for sx in [-1.0, 1.0]:
		mb.disc_z("lamp", 0.045, 0.03, Vector3(sx * (hw - 0.22), clr + 0.12, hl + 0.18), 14)
		mb.torus("orange", 0.03, 0.05, Vector3(sx * 0.42, clr + 0.02, hl + 0.16), Vector3(0, 90, 0), 10)
	mb.box("satin", Vector3(0.9, 0.04, 0.3), Vector3(0, clr - 0.04, hl - 0.05))
	return lamps

static func _front_scorpio(mb: MB, fi: Dictionary) -> Array:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var hf: float = fi["hood_f"]
	var clr: float = fi["clr"]
	var zf := hl + 0.005
	var gy := hf - 0.25
	# Gloss-black grille with seven vertical chrome slats
	mb.rbox("gloss", Vector3(0.92, 0.36, 0.04), 0.04, Vector3(0, gy, zf))
	for i in 7:
		var x := -0.39 + 0.13 * float(i)
		mb.rbox("chrome", Vector3(0.05, 0.33, 0.04), 0.015, Vector3(x, gy, zf + 0.02))
	mb.box("chrome", Vector3(0.94, 0.025, 0.04), Vector3(0, gy + 0.19, zf + 0.015))
	var lamps: Array = []
	for sx in [-1.0, 1.0]:
		# Headlamp cluster: gloss housing, twin projectors, LED eyebrow
		var c := Vector3(sx * (hw - 0.27), gy + 0.03, zf - 0.01)
		mb.rbox("gloss", Vector3(0.36, 0.20, 0.06), 0.04, c)
		mb.disc_z("lamp", 0.05, 0.03, c + Vector3(sx * -0.08, 0, 0.03), 16)
		mb.disc_z("lamp", 0.05, 0.03, c + Vector3(sx * 0.07, 0, 0.03), 16)
		mb.box("drl", Vector3(0.30, 0.018, 0.01), c + Vector3(0, 0.08, 0.032))
		lamps.append(c + Vector3(0, 0, 0.08))
		# Bumper: vertical "sting" LED fog clusters
		mb.rbox("gloss", Vector3(0.12, 0.26, 0.05), 0.03, Vector3(sx * (hw - 0.17), clr + 0.24, hl + 0.01))
		mb.box("drl", Vector3(0.018, 0.22, 0.01), Vector3(sx * (hw - 0.13), clr + 0.24, hl + 0.04))
		mb.disc_z("lamp", 0.035, 0.02, Vector3(sx * (hw - 0.19), clr + 0.20, hl + 0.04), 12)
	mb.rbox("black", Vector3(fi["W"] - 0.3, 0.16, 0.12), 0.04, Vector3(0, clr + 0.10, hl - 0.01))
	mb.box("satin", Vector3(0.7, 0.06, 0.05), Vector3(0, clr + 0.02, hl + 0.01))
	return lamps

# Harrier / Safari style: full-width LED bar on the hood line, main lamps low in the bumper.
static func _front_tata(mb: MB, fi: Dictionary, chrome_grille: bool) -> Array:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var hf: float = fi["hood_f"]
	var clr: float = fi["clr"]
	var zf := hl + 0.005
	mb.box("drl", Vector3(fi["W"] - 0.34, 0.022, 0.012), Vector3(0, hf - 0.06, zf))
	mb.box("gloss", Vector3(fi["W"] - 0.30, 0.06, 0.02), Vector3(0, hf - 0.06, zf - 0.005))
	# Grille: gloss black with a lattice of small accents
	mb.rbox("gloss", Vector3(1.0, 0.30, 0.04), 0.05, Vector3(0, hf - 0.28, zf))
	for row in 3:
		for col in 7:
			var x := -0.39 + 0.13 * float(col) + (0.065 if row % 2 == 1 else 0.0)
			if absf(x) > 0.42:
				continue
			mb.box("chrome" if chrome_grille else "darkalloy", Vector3(0.05, 0.022, 0.012), Vector3(x, hf - 0.36 + 0.08 * float(row), zf + 0.022))
	var lamps: Array = []
	for sx in [-1.0, 1.0]:
		# Stacked main lamp units in the bumper corners
		var c := Vector3(sx * (hw - 0.22), clr + 0.38, zf - 0.02)
		mb.rbox("gloss", Vector3(0.28, 0.24, 0.06), 0.05, c)
		mb.disc_z("lamp", 0.055, 0.03, c + Vector3(0, 0.05, 0.03), 16)
		mb.disc_z("lamp", 0.045, 0.03, c + Vector3(0, -0.06, 0.03), 16)
		mb.box("drl", Vector3(0.012, 0.12, 0.01), c + Vector3(sx * 0.10, 0, 0.035))
		lamps.append(c + Vector3(0, 0, 0.08))
		mb.box("amber", Vector3(0.10, 0.02, 0.01), Vector3(sx * (hw - 0.12), hf - 0.06, zf))
	mb.rbox("black", Vector3(fi["W"] - 0.2, 0.18, 0.1), 0.04, Vector3(0, clr + 0.10, hl - 0.02))
	mb.box("satin", Vector3(0.8, 0.05, 0.05), Vector3(0, clr + 0.04, hl + 0.01))
	return lamps

static func _front_nexon(mb: MB, fi: Dictionary) -> Array:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var hf: float = fi["hood_f"]
	var clr: float = fi["clr"]
	var zf := hl + 0.005
	# Connected LED bar above a slim gloss grille ("tri-arrow" pattern)
	mb.box("drl", Vector3(fi["W"] - 0.40, 0.018, 0.012), Vector3(0, hf - 0.09, zf))
	mb.rbox("gloss", Vector3(fi["W"] - 0.36, 0.10, 0.03), 0.03, Vector3(0, hf - 0.15, zf - 0.005))
	var lamps: Array = []
	for sx in [-1.0, 1.0]:
		# Split lamps: slim DRL "eyebrow" up top, projector lower in a black pod
		mb.bar("drl", Vector3(sx * (hw - 0.10), hf - 0.10, zf - 0.04), Vector3(sx * (hw - 0.30), hf - 0.24, zf), 0.02, 0.012)
		var c := Vector3(sx * (hw - 0.26), clr + 0.30, zf - 0.01)
		mb.rbox("gloss", Vector3(0.26, 0.16, 0.06), 0.05, c)
		mb.disc_z("lamp", 0.05, 0.03, c + Vector3(0, 0, 0.03), 16)
		lamps.append(c + Vector3(0, 0, 0.08))
	# Lower grille with a honeycomb hint
	mb.rbox("gloss", Vector3(0.70, 0.16, 0.04), 0.04, Vector3(0, clr + 0.26, zf))
	for i in 9:
		mb.box("darkalloy", Vector3(0.04, 0.04, 0.012), Vector3(-0.30 + 0.075 * float(i), clr + 0.26 + (0.03 if i % 2 == 0 else -0.03), zf + 0.022), Vector3(0, 0, 45))
	mb.rbox("black", Vector3(fi["W"] - 0.2, 0.12, 0.1), 0.04, Vector3(0, clr + 0.07, hl - 0.02))
	mb.box("satin", Vector3(0.6, 0.04, 0.04), Vector3(0, clr + 0.03, hl + 0.01))
	return lamps

static func _rear_thar(mb: MB, fi: Dictionary) -> void:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var belt: float = fi["belt"]
	var clr: float = fi["clr"]
	var zr := -hl - 0.005
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * (hw - 0.10), belt - 0.22, zr)
		mb.rbox("gloss", Vector3(0.12, 0.30, 0.04), 0.02, c)
		mb.box("tail", Vector3(0.09, 0.12, 0.02), c + Vector3(0, 0.06, -0.015))
		mb.box("amber", Vector3(0.09, 0.06, 0.02), c + Vector3(0, -0.04, -0.015))
		mb.box("lamp", Vector3(0.09, 0.05, 0.02), c + Vector3(0, -0.10, -0.015))
	mb.rbox("black", Vector3(fi["W"] + 0.02, 0.22, 0.18), 0.04, Vector3(0, clr + 0.09, -hl - 0.03))
	mb.box("gloss", Vector3(0.06, 0.06, 0.12), Vector3(0, clr + 0.02, -hl - 0.1)) # tow hitch

static func _rear_scorpio(mb: MB, fi: Dictionary) -> void:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var belt: float = fi["belt"]
	var clr: float = fi["clr"]
	var zr := -hl - 0.005
	for sx in [-1.0, 1.0]:
		# Tall vertical lamps up the D-pillar
		var c := Vector3(sx * (hw - 0.08), belt - 0.04, zr + 0.03)
		mb.rbox("gloss", Vector3(0.09, 0.46, 0.05), 0.03, c)
		mb.box("tail", Vector3(0.025, 0.40, 0.02), c + Vector3(sx * -0.015, 0, -0.022))
		mb.box("tail", Vector3(0.06, 0.03, 0.02), c + Vector3(0, -0.16, -0.022))
		mb.box("amber", Vector3(0.05, 0.08, 0.02), c + Vector3(0, -0.06, -0.022))
		mb.box("tail", Vector3(0.10, 0.03, 0.01), Vector3(sx * (hw - 0.16), clr + 0.16, zr - 0.06)) # reflector
	mb.box("chrome", Vector3(0.9, 0.03, 0.02), Vector3(0, belt - 0.2, zr))
	mb.rbox("black", Vector3(fi["W"] - 0.1, 0.20, 0.12), 0.04, Vector3(0, clr + 0.10, -hl - 0.02))
	mb.box("satin", Vector3(0.7, 0.05, 0.04), Vector3(0, clr + 0.04, -hl - 0.07))

# Full-width connected LED tail bar (Harrier / Safari / Nexon).
static func _rear_bar(mb: MB, fi: Dictionary, raise: float) -> void:
	var hl: float = fi["hl"]
	var hw: float = fi["hw"]
	var belt: float = fi["belt"]
	var clr: float = fi["clr"]
	var zr := -hl - 0.005
	var y := belt - 0.08 + raise
	mb.box("gloss", Vector3(fi["W"] - 0.16, 0.08, 0.02), Vector3(0, y, zr))
	mb.box("tail", Vector3(fi["W"] - 0.22, 0.016, 0.01), Vector3(0, y + 0.01, zr - 0.012))
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * (hw - 0.12), y - 0.02, zr - 0.005)
		mb.rbox("gloss", Vector3(0.24, 0.12, 0.04), 0.03, c)
		mb.bar("tail", c + Vector3(sx * -0.1, 0.03, -0.02), c + Vector3(sx * 0.1, -0.03, -0.02), 0.022, 0.012)
		mb.box("amber", Vector3(0.06, 0.02, 0.01), c + Vector3(0, -0.045, -0.02))
		mb.box("tail", Vector3(0.10, 0.025, 0.01), Vector3(sx * (hw - 0.15), clr + 0.15, -hl - 0.06))
	mb.rbox("black", Vector3(fi["W"] - 0.12, 0.2, 0.1), 0.04, Vector3(0, clr + 0.10, -hl - 0.02))
	mb.box("satin", Vector3(0.7, 0.05, 0.04), Vector3(0, clr + 0.04, -hl - 0.06))
	mb.rbox("gloss", Vector3(fi["W"] - 0.5, 0.04, 0.16), 0.02, Vector3(0, float(fi["roof"]) + 0.02, float(fi["z_rt"]) - 0.04), Vector3(8, 0, 0)) # roof spoiler

# ---------------------------------------------------------------------
# Motorcycles. Wheel layout matches the tuned bike physics:
# front axle z = +0.76, rear z = -0.66, radius 0.31.
# ---------------------------------------------------------------------
const BIKE_R := 0.31
const BIKE_ZF := 0.76
const BIKE_ZR := -0.66

static func _bike(mb: MB, id: String) -> Dictionary:
	var R := BIKE_R
	var zf := BIKE_ZF
	var zr := BIKE_ZR
	var naked := id == "duke" or id == "xtreme"
	var head := Vector3(0, 0.98, 0.46)          # steering head
	var piv := Vector3(0, 0.42, -0.16)          # swingarm pivot
	var seat_top := 0.80
	var wstyle := "bike3"
	var frame_key := "gloss"
	match id:
		"duke": frame_key = "orange"; wstyle = "bike_orange"; seat_top = 0.82
		"karizma": seat_top = 0.80
		"cbz": wstyle = "bike_spoke6"; seat_top = 0.79
		"xtreme": seat_top = 0.80
	# --- front suspension: fork from axle to head, handlebars ---
	var fork_key := "gold" if id == "duke" else ("chrome" if id == "cbz" else "satin")
	var axle_f := Vector3(0, R, zf)
	for sx in [-1.0, 1.0]:
		var lower := axle_f + Vector3(sx * 0.085, 0.0, 0.0)
		var upper := head + Vector3(sx * 0.085, 0.06, 0.0)
		var mid := lower.lerp(upper, 0.45)
		mb.tube(fork_key, lower + Vector3(0, 0.02, 0), mid, 0.03, 10)            # stanchion / slider
		mb.tube("satin" if id != "duke" else "gloss", mid, upper, 0.026, 10)
		mb.box("gloss", Vector3(0.03, 0.08, 0.06), lower + Vector3(sx * 0.0, 0.0, 0.0))  # axle clamp
	mb.rbox("engine", Vector3(0.26, 0.04, 0.1), 0.015, head + Vector3(0, 0.08, 0))  # top clamp
	mb.rbox("engine", Vector3(0.26, 0.04, 0.1), 0.015, head + Vector3(0, -0.10, 0.02))
	# Clip-ons under the top clamp on the faired bike; risers + tubular bar on the rest.
	var clipon := id == "karizma"
	var bar_y := head.y + (0.0 if clipon else 0.10)
	var bar_z := head.z - (0.02 if clipon else 0.05)
	if clipon:
		for sx in [-1.0, 1.0]:
			mb.tube("gloss", Vector3(sx * 0.09, bar_y + 0.02, bar_z - 0.04), Vector3(sx * 0.33, bar_y - 0.02, bar_z - 0.10), 0.014)
	else:
		mb.tube("gloss", Vector3(-0.36, bar_y + 0.02, bar_z - 0.04), Vector3(0.36, bar_y + 0.02, bar_z - 0.04), 0.012)
		for sx in [-1.0, 1.0]:
			mb.tube("engine", head + Vector3(sx * 0.05, 0.09, 0.0), Vector3(sx * 0.05, bar_y + 0.02, bar_z - 0.04), 0.018) # risers
	for sx in [-1.0, 1.0]:
		mb.tube("black", Vector3(sx * 0.26, bar_y + 0.02, bar_z - 0.04), Vector3(sx * 0.37, bar_y + 0.02, bar_z - 0.04), 0.02) # grips
		mb.rbox("black", Vector3(0.06, 0.05, 0.06), 0.015, Vector3(sx * 0.21, bar_y + 0.02, bar_z - 0.04)) # switch pods
		mb.bar("satin", Vector3(sx * 0.2, bar_y + 0.04, bar_z - 0.02), Vector3(sx * 0.29, bar_y + 0.035, bar_z + 0.04), 0.012, 0.01) # levers
		if not (id == "karizma"):
			mb.tube("gloss", Vector3(sx * 0.2, bar_y + 0.05, bar_z - 0.04), Vector3(sx * 0.27, bar_y + 0.17, bar_z - 0.02), 0.008)
			mb.rbox("gloss", Vector3(0.12, 0.07, 0.03), 0.02, Vector3(sx * 0.29, bar_y + 0.19, bar_z - 0.02)) # mirrors
	# Instrument cluster
	mb.rbox("gloss", Vector3(0.16, 0.10, 0.05), 0.02, Vector3(0, bar_y + 0.06, bar_z + 0.04), Vector3(-30, 0, 0))
	mb.box("drl", Vector3(0.12, 0.06, 0.005), Vector3(0, bar_y + 0.075, bar_z + 0.016), Vector3(-30, 0, 0))
	# Front mudguard hugging the tyre
	mb.lathe("paint" if id != "duke" else "gloss", [Vector2(R + 0.028, -0.055), Vector2(R + 0.04, 0.0), Vector2(R + 0.028, 0.055)], 10, axle_f, deg_to_rad(-25.0), deg_to_rad(50.0))

	# --- frame ---
	var down := Vector3(0, 0.36, 0.28)
	if id == "duke":
		# Orange trellis: lattice of thin tubes head -> pivot, and the subframe
		var top := [head, Vector3(0, 0.80, 0.10), Vector3(0, 0.72, -0.12), piv + Vector3(0, 0.1, 0)]
		var low := [head + Vector3(0, -0.12, 0.0), Vector3(0, 0.56, 0.16), Vector3(0, 0.50, -0.04), piv]
		for sx in [-1.0, 1.0]:
			for i in 3:
				var a: Vector3 = top[i] + Vector3(sx * 0.12, 0, 0)
				var b: Vector3 = top[i + 1] + Vector3(sx * 0.12, 0, 0)
				var c: Vector3 = low[i] + Vector3(sx * 0.12, 0, 0)
				var d: Vector3 = low[i + 1] + Vector3(sx * 0.12, 0, 0)
				mb.tube(frame_key, a, b, 0.014, 6)
				mb.tube(frame_key, c, d, 0.014, 6)
				mb.tube(frame_key, a, d, 0.012, 6)
				mb.tube(frame_key, a, c, 0.012, 6)
			mb.tube(frame_key, Vector3(sx * 0.10, 0.72, -0.12), Vector3(sx * 0.07, 0.86, -0.62), 0.012, 6) # subframe
			mb.tube(frame_key, piv + Vector3(sx * 0.11, 0.1, 0), Vector3(sx * 0.07, 0.80, -0.55), 0.012, 6)
	else:
		for sx in [-1.0, 1.0]:
			mb.tube(frame_key, head + Vector3(sx * 0.05, -0.02, 0), Vector3(sx * 0.12, 0.70, -0.08), 0.022, 8)  # main spar
			mb.tube(frame_key, Vector3(sx * 0.12, 0.70, -0.08), piv + Vector3(sx * 0.12, 0.05, 0), 0.022, 8)
			mb.tube(frame_key, Vector3(sx * 0.10, 0.72, -0.10), Vector3(sx * 0.07, 0.84, -0.62), 0.014, 6)   # subframe
		mb.tube(frame_key, head + Vector3(0, -0.1, 0), down, 0.025, 8) # down tube
		mb.tube(frame_key, down, Vector3(0, 0.25, 0.0), 0.022, 8)
	# Swingarm (box section) + rear axle + chain
	var axle_r := Vector3(0, R, zr)
	for sx in [-1.0, 1.0]:
		mb.bar("gloss" if id != "duke" else "engine", piv + Vector3(sx * 0.10, 0, 0), axle_r + Vector3(sx * 0.10, 0, 0), 0.07, 0.035, Vector3.UP)
	mb.bar("gloss", piv + Vector3(0.12, 0.02, 0.04), axle_r + Vector3(0.12, 0.03, 0.0), 0.04, 0.012, Vector3.UP) # chain run
	mb.disc_x("engine", 0.13, 0.012, axle_r + Vector3(0.12, 0, 0), 18) # sprocket
	# Rear shock(s)
	if id == "cbz":
		for sx in [-1.0, 1.0]:
			var sa := axle_r + Vector3(sx * 0.11, 0.05, 0.08)
			var sb := Vector3(sx * 0.10, 0.76, -0.42)
			mb.tube("chrome", sa, sb, 0.016, 8)
			mb.tube("paint", sa.lerp(sb, 0.3), sa.lerp(sb, 0.85), 0.032, 10) # spring
	else:
		mb.tube("orange" if id == "duke" else "engine", piv + Vector3(0, 0.06, -0.06), Vector3(0, 0.70, -0.22), 0.03, 10) # mono-shock
		mb.tube("gloss", piv + Vector3(0, 0.06, -0.06), Vector3(0, 0.70, -0.22), 0.04, 6)

	# --- engine: crankcase, finned cylinder, covers, exhaust ---
	var ec := Vector3(0, 0.40, 0.08)
	mb.rbox("engine", Vector3(0.30, 0.26, 0.36), 0.06, ec)                         # crankcase
	mb.disc_x("satin", 0.10, 0.31, ec + Vector3(0, -0.02, -0.02), 20)              # side covers
	mb.disc_x("engine", 0.075, 0.33, ec + Vector3(0, 0.0, 0.10), 16)
	var cyl_base := ec + Vector3(0, 0.12, 0.10)
	var cyl_top := cyl_base + Vector3(0, 0.22, 0.09)
	for i in 6: # cooling fins
		var p := cyl_base.lerp(cyl_top, float(i) / 5.0)
		mb.rbox("engine" if id != "cbz" else "satin", Vector3(0.24 - 0.01 * float(i), 0.012, 0.20), 0.004, p, Vector3(-20, 0, 0))
	mb.rbox("engine", Vector3(0.18, 0.24, 0.16), 0.04, cyl_base.lerp(cyl_top, 0.5), Vector3(-20, 0, 0))
	if id == "duke" or id == "karizma":
		mb.rbox("gloss", Vector3(0.16, 0.20, 0.06), 0.03, Vector3(0, 0.62, 0.36)) # radiator
		mb.rbox("darkalloy", Vector3(0.18, 0.22, 0.02), 0.01, Vector3(0, 0.62, 0.40))
	# Header + silencer (right side = -X)
	var hdr_a := cyl_base + Vector3(-0.03, 0.02, 0.14)
	var hdr_b := Vector3(-0.08, 0.20, 0.12)
	mb.tube("chrome" if id == "cbz" else "darkalloy", hdr_a, hdr_b, 0.025, 8)
	mb.tube("chrome" if id == "cbz" else "darkalloy", hdr_b, Vector3(-0.14, 0.22, -0.22), 0.025, 8)
	if id == "duke":
		mb.rbox("darkalloy", Vector3(0.16, 0.18, 0.34), 0.06, Vector3(-0.15, 0.30, -0.36), Vector3(-12, 0, 0))
		mb.disc_z("gloss", 0.035, 0.02, Vector3(-0.15, 0.34, -0.54), 10)
	else:
		var sil_key := "chrome" if id == "cbz" else ("gloss" if id == "karizma" else "satin")
		mb.cyl(sil_key, 0.055, 0.075, 0.52, Vector3(-0.17, 0.36, -0.42), Vector3(-75, 0, 0), 14)
		mb.cyl("gloss", 0.06, 0.06, 0.02, Vector3(-0.17, 0.43, -0.68), Vector3(-75, 0, 0), 14)
		mb.rbox("darkalloy", Vector3(0.02, 0.1, 0.26), 0.01, Vector3(-0.235, 0.38, -0.40), Vector3(-15, 0, 0)) # heat shield
	# Foot pegs + side stand + kick/brake levers
	for sx in [-1.0, 1.0]:
		mb.tube("satin", Vector3(sx * 0.12, 0.33, -0.12), Vector3(sx * 0.24, 0.33, -0.12), 0.015)
		mb.tube("satin", Vector3(sx * 0.12, 0.40, -0.34), Vector3(sx * 0.22, 0.40, -0.36), 0.013) # pillion pegs

	# --- tank, seat, tail, bodywork ---
	var tank_z0 := -0.06
	var tank_z1 := head.z - 0.02
	var tank_top := 0.98 if naked else 0.96
	var tk: Array = []
	for i in 7:
		var t := float(i) / 6.0
		var z := lerpf(tank_z0, tank_z1, t)
		var bulge := sin(PI * clampf(t * 1.1, 0.0, 1.0))
		var tk_top := lerpf(seat_top + 0.04, tank_top, sqrt(t)) - (0.03 if i == 6 else 0.0)
		var wd := 0.10 + 0.08 * bulge + (0.03 if id == "duke" and t > 0.5 else 0.0)
		tk.append([z, 0.66 + 0.04 * t, tk_top, wd * 0.8, wd, 0.07, 0.04])
	mb.loft("paint", tk)
	mb.rbox("satin", Vector3(0.1, 0.02, 0.09), 0.01, Vector3(0, tank_top + 0.005, lerpf(tank_z0, tank_z1, 0.7))) # fuel cap
	# Seat (split on sport bikes)
	var seat: Array = []
	var s_z0 := -0.70
	var s_z1 := tank_z0 + 0.04
	for i in 6:
		var t := float(i) / 5.0
		var z := lerpf(s_z0, s_z1, t)
		var y := seat_top + 0.06 * (1.0 - t) * (1.0 if naked or id == "karizma" else 0.4)
		if naked and t < 0.45:
			y += 0.05
		var wd := 0.08 + 0.07 * sin(PI * clampf(t * 0.9 + 0.1, 0.0, 1.0))
		seat.append([z, y - 0.07, y, wd, wd - 0.02, 0.04, 0.02])
	mb.loft("black", seat)
	# Tail section rising to the rear
	var tail: Array = []
	var t_z0 := -0.98 if not naked else -0.88
	for i in 5:
		var t := float(i) / 4.0
		var z := lerpf(t_z0, -0.30, t)
		var y1 := lerpf(seat_top + (0.10 if naked else 0.06), seat_top - 0.02, t)
		var wd := lerpf(0.05, 0.13, t)
		tail.append([z, y1 - lerpf(0.07, 0.2, t), y1, wd, wd - 0.02, 0.03, 0.02])
	mb.loft("paint" if id != "duke" else "accent", tail)
	mb.box("tail", Vector3(0.12, 0.03, 0.01), Vector3(0, seat_top + (0.06 if naked else 0.03), t_z0 - 0.004)) # LED tail
	# Rear hugger / number plate holder + indicators
	mb.bar("gloss", Vector3(0, seat_top - 0.1, t_z0 + 0.06), Vector3(0, seat_top - 0.32, t_z0 - 0.10), 0.12, 0.01)
	mb.box("plate", Vector3(0.18, 0.11, 0.005), Vector3(0, seat_top - 0.30, t_z0 - 0.105), Vector3(-15, 0, 0))
	for sx in [-1.0, 1.0]:
		mb.tube("gloss", Vector3(sx * 0.03, seat_top - 0.17, t_z0 - 0.02), Vector3(sx * 0.13, seat_top - 0.17, t_z0 - 0.03), 0.008)
		mb.rbox("amber", Vector3(0.04, 0.025, 0.03), 0.01, Vector3(sx * 0.14, seat_top - 0.17, t_z0 - 0.03))
	# Grab rail
	if not naked:
		for sx in [-1.0, 1.0]:
			mb.tube("darkalloy", Vector3(sx * 0.11, seat_top - 0.02, -0.45), Vector3(sx * 0.09, seat_top + 0.01, -0.80), 0.012)
	# Rear tyre hugger
	mb.lathe("gloss", [Vector2(R + 0.03, -0.05), Vector2(R + 0.04, 0.0), Vector2(R + 0.03, 0.05)], 8, axle_r, deg_to_rad(10.0), deg_to_rad(80.0))

	var lamp_pos := head + Vector3(0, -0.06, 0.18)
	match id:
		"karizma":
			# Full fairing: nose cone, side panels, belly pan, tall visor, twin LED projectors
			# One lofted shell: side panels round the engine, wrapping the
			# tank front, narrowing to a sharp nose ahead of the forks.
			var fr: Array = []
			for i in 11:
				var t := float(i) / 10.0
				var z := lerpf(-0.02, 0.84, t)
				var y0 := lerpf(0.34, 0.74, smoothstep(0.5, 1.0, t))
				var y1 := lerpf(0.72, 0.97, t / 0.5) if t < 0.5 else lerpf(0.97, 0.86, pow((t - 0.5) / 0.5, 1.4))
				var w := lerpf(0.19, 0.23, t / 0.5) if t < 0.5 else lerpf(0.23, 0.05, pow((t - 0.5) / 0.5, 1.3))
				fr.append([z, y0, y1, w, w * 0.72, 0.07, 0.06])
			mb.loft("paint", fr)
			mb.rbox("gloss", Vector3(0.34, 0.12, 0.50), 0.05, Vector3(0, 0.27, 0.12)) # belly pan
			mb.bar("glass", Vector3(0, 0.94, 0.66), Vector3(0, 1.10, 0.50), 0.26, 0.01, Vector3.FORWARD)
			mb.bar("gloss", Vector3(0, 0.90, 0.80), Vector3(0, 0.96, 0.62), 0.08, 0.012, Vector3.RIGHT) # nose spine
			for sx in [-1.0, 1.0]:
				# Twin projectors set into the nose, LED blades sweeping back
				mb.rbox("gloss", Vector3(0.09, 0.06, 0.10), 0.02, Vector3(sx * 0.055, 0.84, 0.77), Vector3(0, sx * -20, 0))
				mb.disc_z("lamp", 0.024, 0.02, Vector3(sx * 0.055, 0.84, 0.82), 12)
				mb.bar("drl", Vector3(sx * 0.07, 0.875, 0.78), Vector3(sx * 0.19, 0.92, 0.58), 0.014, 0.008)
				mb.rbox("amber", Vector3(0.05, 0.02, 0.02), 0.008, Vector3(sx * 0.21, 0.80, 0.52))
				mb.rbox("gloss", Vector3(0.1, 0.06, 0.04), 0.02, Vector3(sx * 0.27, 0.98, 0.48)) # fairing mirrors
				mb.tube("gloss", Vector3(sx * 0.2, 0.95, 0.50), Vector3(sx * 0.25, 0.98, 0.48), 0.008)
				mb.bar("accent", Vector3(sx * 0.215, 0.50, 0.05), Vector3(sx * 0.20, 0.72, 0.52), 0.03, 0.006, Vector3(sx, 0, 0)) # decal stripe
				mb.rbox("gloss", Vector3(0.012, 0.08, 0.16), 0.01, Vector3(sx * 0.225, 0.52, 0.30)) # side vent
			lamp_pos = Vector3(0, 0.84, 0.88)
		"cbz":
			# Bikini fairing round a big headlamp + tank shrouds
			mb.rbox("paint", Vector3(0.36, 0.30, 0.16), 0.08, head + Vector3(0, -0.02, 0.10), Vector3(-20, 0, 0))
			mb.rbox("gloss", Vector3(0.26, 0.16, 0.04), 0.06, head + Vector3(0, 0.0, 0.18), Vector3(-20, 0, 0))
			mb.disc_z("lamp", 0.08, 0.02, head + Vector3(0, 0.0, 0.20), 18)
			mb.bar("glass", head + Vector3(0, 0.1, 0.14), head + Vector3(0, 0.26, 0.07), 0.24, 0.008, Vector3.FORWARD)
			for sx in [-1.0, 1.0]:
				mb.rbox("paint", Vector3(0.05, 0.22, 0.30), 0.04, Vector3(sx * 0.18, 0.78, 0.26), Vector3(0, sx * 12, 0)) # shrouds
				mb.rbox("amber", Vector3(0.05, 0.03, 0.03), 0.01, head + Vector3(sx * 0.2, -0.02, 0.14))
			lamp_pos = head + Vector3(0, 0, 0.3)
		"xtreme":
			# Compact LED headlamp with "H" DRL, small fly-screen, tank extensions
			mb.rbox("gloss", Vector3(0.20, 0.18, 0.12), 0.05, head + Vector3(0, -0.02, 0.08))
			mb.rbox("lamp", Vector3(0.14, 0.07, 0.02), 0.02, head + Vector3(0, -0.04, 0.145))
			mb.box("drl", Vector3(0.16, 0.012, 0.01), head + Vector3(0, 0.03, 0.145))
			for sx in [-1.0, 1.0]:
				mb.box("drl", Vector3(0.012, 0.1, 0.01), head + Vector3(sx * 0.085, -0.02, 0.145))
				mb.rbox("paint", Vector3(0.05, 0.2, 0.26), 0.04, Vector3(sx * 0.19, 0.80, 0.26), Vector3(0, sx * 14, 0))
				mb.rbox("amber", Vector3(0.04, 0.02, 0.02), 0.008, head + Vector3(sx * 0.15, -0.06, 0.12))
			mb.bar("paint", head + Vector3(0, 0.07, 0.11), head + Vector3(0, 0.17, 0.07), 0.18, 0.01)
			lamp_pos = head + Vector3(0, -0.04, 0.2)
		"duke":
			# Split vertical LED headlamp + sharp tank shrouds
			mb.rbox("gloss", Vector3(0.18, 0.24, 0.12), 0.04, head + Vector3(0, -0.04, 0.09))
			for sx in [-1.0, 1.0]:
				mb.bar("drl", head + Vector3(sx * 0.07, 0.07, 0.15), head + Vector3(sx * 0.05, -0.14, 0.14), 0.02, 0.01)
				mb.rbox("lamp", Vector3(0.04, 0.08, 0.02), 0.01, head + Vector3(sx * 0.025, -0.05, 0.155))
				mb.bar("paint", Vector3(sx * 0.12, 0.92, 0.30), Vector3(sx * 0.22, 0.64, 0.30), 0.22, 0.03, Vector3(0, 0, 1)) # shroud
				mb.rbox("amber", Vector3(0.04, 0.02, 0.02), 0.008, head + Vector3(sx * 0.13, -0.08, 0.12))
			mb.rbox("accent", Vector3(0.20, 0.05, 0.2), 0.02, Vector3(0, 0.99, 0.15)) # tank graphic
			lamp_pos = head + Vector3(0, -0.05, 0.25)
	var wheels := [
		{"pos": axle_f, "r": R, "w": 0.11, "steer": true, "drive": false, "style": wstyle},
		{"pos": axle_r, "r": R, "w": 0.15, "steer": false, "drive": true, "style": wstyle},
	]
	return {
		"wheels": wheels,
		"seat": Vector3(0, seat_top - 0.40, -0.24),
		"cam": Vector3(0, 1.55, -0.15),
		"exit": Vector3(0.95, 0.4, 0),
		"lamps": [lamp_pos],
		"col_size": Vector3(0.58, 0.86, 1.9),
		"col_pos": Vector3(0, 0.78, 0),
		"smoke": Vector3(0, 0.6, 0.1),
		"half": Vector2(0.35, 1.0),
		"axle_y": R,
	}

# ---------------------------------------------------------------------
# Retro electric scooter
# ---------------------------------------------------------------------
static func _scooter(mb: MB) -> Dictionary:
	var R := 0.24
	var zf := 0.68
	var zr := -0.62
	var axle_f := Vector3(0, R, zf)
	var axle_r := Vector3(0, R, zr)
	# Front apron / leg shield: curved panel rising from the floor to the handlebar
	# The apron is easier as a lofted shell along Y: build it with rotated loft.
	var old := mb.xf
	mb.xf = old * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 0))
	var sh: Array = []
	for i in 8:
		var t := float(i) / 7.0
		var y := lerpf(0.26, 1.00, t)                    # becomes the loft axis
		var zc := 0.46 + 0.10 * sin(t * PI * 0.75)       # forward bow of the apron
		var w := lerpf(0.21, 0.13, t * t)
		# section in rotated frame: loft z = -y(world)... keep simple: [axis, y0, y1, wb, wt]
		sh.append([y, -zc - 0.04, -zc + 0.05, w, w * 0.9, 0.04, 0.04])
	mb.loft("paint", sh)
	mb.xf = old
	# Floorboard
	mb.rbox("black", Vector3(0.30, 0.06, 0.62), 0.02, Vector3(0, 0.28, 0.08))
	mb.rbox("paint", Vector3(0.34, 0.08, 0.66), 0.03, Vector3(0, 0.24, 0.08))
	# Rear body: bulbous side panels with chrome strips
	var rb: Array = []
	for i in 9:
		var t := float(i) / 8.0
		var z := lerpf(-0.95, -0.12, t)
		var bul := sin(PI * clampf(t * 1.05, 0.0, 1.0))
		var y1 := lerpf(0.66, 0.74, t) + 0.04 * bul
		var w := 0.10 + 0.13 * pow(bul, 0.6)
		rb.append([z, lerpf(0.42, 0.22, t * t) , y1, w * 0.85, w * 0.8, 0.10, 0.08])
	mb.loft("paint", rb)
	for sx in [-1.0, 1.0]:
		mb.box("chrome", Vector3(0.006, 0.012, 0.6), Vector3(sx * 0.215, 0.52, -0.52), Vector3(-6, 0, 0))
	# Two-tone seat
	var st: Array = []
	for i in 6:
		var t := float(i) / 5.0
		var z := lerpf(-0.84, -0.08, t)
		var wd := 0.12 + 0.05 * sin(PI * t)
		st.append([z, 0.74, 0.80 + 0.02 * sin(PI * t), wd, wd - 0.03, 0.05, 0.02])
	mb.loft("seat", st)
	mb.tube("chrome", Vector3(-0.12, 0.83, -0.80), Vector3(0.12, 0.83, -0.80), 0.012)
	# Rear: wide LED tail lamp, grab rail, plate
	mb.rbox("tail", Vector3(0.26, 0.04, 0.03), 0.015, Vector3(0, 0.66, -0.965))
	for sx in [-1.0, 1.0]:
		mb.rbox("amber", Vector3(0.05, 0.03, 0.02), 0.01, Vector3(sx * 0.16, 0.62, -0.94))
	mb.box("plate", Vector3(0.18, 0.11, 0.005), Vector3(0, 0.50, -0.97), Vector3(-10, 0, 0))
	# Front: fork + mudguard + front fender
	var head := Vector3(0, 1.0, 0.48)
	mb.tube("satin", axle_f + Vector3(0.07, 0, 0), head + Vector3(0.0, -0.3, 0.0), 0.028, 10) # single-side link
	mb.lathe("paint", [Vector2(R + 0.04, -0.07), Vector2(R + 0.06, 0.0), Vector2(R + 0.04, 0.07)], 12, axle_f, deg_to_rad(-60.0), deg_to_rad(70.0))
	mb.tube("gloss", head + Vector3(0, -0.32, 0), head + Vector3(0, 0.02, -0.02), 0.04, 10) # steering column
	# Handlebar housing with round headlamp + LED DRL horseshoe
	mb.rbox("paint", Vector3(0.54, 0.12, 0.20), 0.05, head + Vector3(0, 0.08, -0.02))
	mb.rbox("chrome", Vector3(0.56, 0.02, 0.21), 0.01, head + Vector3(0, 0.03, -0.02))
	var lamp := head + Vector3(0, 0.08, 0.10)
	mb.disc_z("chrome", 0.085, 0.04, lamp, 22)
	mb.disc_z("lamp", 0.07, 0.03, lamp + Vector3(0, 0, 0.012), 22)
	mb.torus("drl", 0.07, 0.083, lamp + Vector3(0, 0, 0.02), Vector3(90, 0, 0), 22)
	for sx in [-1.0, 1.0]:
		mb.tube("black", head + Vector3(sx * 0.27, 0.09, -0.05), head + Vector3(sx * 0.38, 0.09, -0.05), 0.019)
		mb.tube("chrome", head + Vector3(sx * 0.22, 0.12, -0.06), head + Vector3(sx * 0.28, 0.32, -0.08), 0.008)
		mb.sphere("chrome", 0.045, head + Vector3(sx * 0.29, 0.35, -0.08), Vector3(1, 1, 0.5), 12)
		mb.rbox("amber", Vector3(0.05, 0.03, 0.03), 0.01, head + Vector3(sx * 0.24, 0.07, 0.07))
	mb.box("drl", Vector3(0.14, 0.06, 0.005), head + Vector3(0, 0.15, -0.11), Vector3(-30, 0, 0)) # TFT
	# Apron: horseshoe LED on the leg shield + chrome badge strip
	mb.torus("drl", 0.075, 0.09, Vector3(0, 0.72, 0.565), Vector3(90, 0, 0), 22)
	mb.box("chrome", Vector3(0.012, 0.32, 0.01), Vector3(0, 0.50, 0.555), Vector3(-10, 0, 0))
	# Hub motor housing + rear swing
	mb.rbox("engine", Vector3(0.14, 0.2, 0.46), 0.05, Vector3(0.12, 0.30, -0.40))
	mb.disc_x("satin", 0.10, 0.06, axle_r + Vector3(0.10, 0, 0), 18)
	mb.tube("satin", Vector3(-0.12, 0.32, -0.62), Vector3(-0.10, 0.62, -0.38), 0.02) # shock
	var wheels := [
		{"pos": axle_f, "r": R, "w": 0.10, "steer": true, "drive": false, "style": "scooter"},
		{"pos": axle_r, "r": R, "w": 0.11, "steer": false, "drive": true, "style": "scooter"},
	]
	return {
		"wheels": wheels,
		"seat": Vector3(0, 0.80 - 0.40, -0.30),
		"cam": Vector3(0, 1.5, -0.15),
		"exit": Vector3(0.9, 0.4, 0),
		"lamps": [lamp + Vector3(0, 0, 0.05)],
		"col_size": Vector3(0.6, 0.8, 1.8),
		"col_pos": Vector3(0, 0.72, -0.1),
		"smoke": Vector3(0, 0.6, -0.4),
		"half": Vector2(0.35, 0.98),
		"axle_y": R,
	}

# ---------------------------------------------------------------------
# CNG auto-rickshaw (green body, yellow canopy)
# ---------------------------------------------------------------------
static func _auto(mb: MB) -> Dictionary:
	var R := 0.27
	var zf := 0.98
	var zr := -0.72
	var tr := 0.62
	# Front cowl: lofted nose that holds the headlamp, rising to the dash
	var cowl: Array = []
	for i in 7:
		var t := float(i) / 6.0
		var z := lerpf(0.42, 1.12, t)
		var w := lerpf(0.55, 0.20, pow(t, 1.4))
		var y1 := lerpf(1.06, 0.90, t * t)
		var y0 := lerpf(0.34, 0.48, t)
		cowl.append([z, y0, y1, w, w * 0.85, 0.10, 0.05])
	mb.loft("paint", cowl)
	mb.box("yellow", Vector3(1.12, 0.03, 0.03), Vector3(0, 1.06, 0.44)) # dash edge
	# Front fender over the single wheel
	mb.lathe("paint", [Vector2(R + 0.05, -0.10), Vector2(R + 0.07, 0.0), Vector2(R + 0.05, 0.10)], 12, Vector3(0, R, zf), deg_to_rad(-80.0), deg_to_rad(75.0))
	mb.tube("satin", Vector3(0.0, R, zf), Vector3(0, 0.6, 0.94), 0.03)
	# Main tub: floor, rear body with side cut-outs, passenger compartment
	var tub: Array = []
	var keys := [[-1.12, 0.36, 0.86, 0.66], [-1.0, 0.30, 0.94, 0.68], [-0.30, 0.30, 0.94, 0.68], [0.0, 0.30, 0.62, 0.64], [0.42, 0.30, 0.56, 0.60]]
	for k in keys:
		tub.append([k[0], k[1], k[2], k[3], float(k[3]) - 0.02, 0.06, 0.05])
	mb.loft("paint", tub)
	mb.box("yellow", Vector3(1.38, 0.05, 0.84), Vector3(0, 0.95, -0.66)) # yellow waist band
	mb.box("black", Vector3(1.2, 0.05, 1.5), Vector3(0, 0.29, -0.3))
	# Rear wheel arches
	for sx in [-1.0, 1.0]:
		var o := mb.xf
		mb.xf = o * Transform3D(Basis.from_scale(Vector3(sx, 1, 1)), Vector3.ZERO)
		mb.lathe("black", [Vector2(R + 0.09, 0.62), Vector2(R + 0.09, 0.71), Vector2(R + 0.04, 0.71), Vector2(R + 0.04, 0.45)], 12, Vector3(0, R, zr), deg_to_rad(-90.0), deg_to_rad(90.0))
		mb.xf = o
	# Windshield with black frame + wiper
	mb.bar("glass", Vector3(0, 1.06, 0.48), Vector3(0, 1.58, 0.36), 0.96, 0.01, Vector3.FORWARD)
	for sx in [-1.0, 1.0]:
		mb.bar("gloss", Vector3(sx * 0.49, 1.04, 0.49), Vector3(sx * 0.49, 1.62, 0.35), 0.04, 0.04)
	mb.bar("gloss", Vector3(-0.49, 1.62, 0.35), Vector3(0.49, 1.62, 0.35), 0.05, 0.04, Vector3.UP)
	mb.bar("gloss", Vector3(0.0, 1.10, 0.49), Vector3(0.28, 1.32, 0.44), 0.012, 0.012)
	# Canopy: rexine roof (yellow top, black sides), rounded front lip
	var can: Array = []
	for i in 7:
		var t := float(i) / 6.0
		var z := lerpf(-1.10, 0.46, t)
		var y1 := 1.80 + 0.03 * sin(PI * t) - (0.06 if i == 6 else 0.0)
		can.append([z, y1 - 0.12, y1, 0.70, 0.66, 0.10, 0.03])
	mb.loft("yellow", can)
	for sx in [-1.0, 1.0]:
		mb.box("canvas", Vector3(0.02, 0.86, 0.58), Vector3(sx * 0.69, 1.30, -0.80)) # rear side curtain panels
		mb.tube("gloss", Vector3(sx * 0.66, 0.92, -1.04), Vector3(sx * 0.66, 1.70, -1.04), 0.02)
		mb.tube("gloss", Vector3(sx * 0.66, 0.92, -0.20), Vector3(sx * 0.66, 1.70, -0.24), 0.02)
		mb.tube("chrome", Vector3(sx * 0.68, 0.98, -0.52), Vector3(sx * 0.68, 0.98, 0.0), 0.016) # side grab rail
	mb.box("canvas", Vector3(1.36, 0.80, 0.02), Vector3(0, 1.34, -1.10))
	mb.box("glass", Vector3(0.6, 0.2, 0.01), Vector3(0, 1.40, -1.115))
	# Headlamp on the cowl nose, indicators, horn
	var lamp := Vector3(0, 0.84, 1.13)
	mb.disc_z("chrome", 0.11, 0.06, lamp + Vector3(0, 0, -0.02), 20)
	mb.disc_z("lamp", 0.09, 0.03, lamp, 20)
	for sx in [-1.0, 1.0]:
		mb.rbox("amber", Vector3(0.07, 0.05, 0.04), 0.015, Vector3(sx * 0.30, 0.96, 0.86))
	# Driver: seat, handlebar, fare meter; rear bench
	mb.rbox("canvas", Vector3(0.48, 0.12, 0.36), 0.04, Vector3(0, 0.53, 0.14))
	mb.rbox("canvas", Vector3(0.46, 0.32, 0.1), 0.04, Vector3(0, 0.73, -0.04), Vector3(-10, 0, 0))
	mb.tube("chrome", Vector3(-0.34, 1.0, 0.50), Vector3(0.34, 1.0, 0.50), 0.018)
	mb.tube("gloss", Vector3(0, 1.0, 0.50), Vector3(0, 0.6, 0.62), 0.03)
	for sx in [-1.0, 1.0]:
		mb.tube("black", Vector3(sx * 0.26, 1.0, 0.5), Vector3(sx * 0.36, 1.0, 0.5), 0.02)
	mb.rbox("gloss", Vector3(0.14, 0.14, 0.10), 0.02, Vector3(-0.30, 1.12, 0.52))
	mb.box("drl", Vector3(0.10, 0.04, 0.005), Vector3(-0.30, 1.14, 0.47))
	mb.rbox("canvas", Vector3(1.18, 0.14, 0.42), 0.04, Vector3(0, 0.56, -0.78))
	mb.rbox("canvas", Vector3(1.18, 0.44, 0.12), 0.05, Vector3(0, 0.82, -1.0))
	# Rear: tail lamps, plate, engine cover grille
	for sx in [-1.0, 1.0]:
		mb.rbox("tail", Vector3(0.12, 0.07, 0.03), 0.015, Vector3(sx * 0.50, 0.66, -1.13))
	mb.box("plate", Vector3(0.36, 0.16, 0.01), Vector3(0, 0.56, -1.13))
	for i in 4:
		mb.box("gloss", Vector3(0.5, 0.012, 0.01), Vector3(0, 0.74 + 0.03 * float(i), -1.125))
	var wheels := [{"pos": Vector3(0, R, zf), "r": R, "w": 0.12, "steer": true, "drive": false, "style": "auto"}]
	for sx in [-1.0, 1.0]:
		wheels.append({"pos": Vector3(sx * tr, R, zr), "r": R, "w": 0.13, "steer": false, "drive": true, "style": "auto"})
	return {
		"wheels": wheels,
		"seat": Vector3(0.0, 0.59 - 0.40, 0.10),
		"cam": Vector3(0, 1.95, 0.0),
		"exit": Vector3(1.6, 0.5, 0),
		"lamps": [lamp + Vector3(0, 0, 0.05)],
		"col_size": Vector3(1.36, 1.42, 2.3),
		"col_pos": Vector3(0, 1.02, -0.05),
		"smoke": Vector3(0, 0.9, -0.9),
		"half": Vector2(0.70, 1.15),
		"axle_y": R,
	}

# Static display copy (body + wheels), e.g. for screenshots or decoration.
static func make_display(id: String, paint := Color(0, 0, 0, 0)) -> Node3D:
	var info := build(id)
	var root := Node3D.new()
	root.name = "Display_" + id
	var body := MeshInstance3D.new()
	body.mesh = info["mesh"]
	apply_paint(body, id, paint)
	root.add_child(body)
	for w in info["wheels"]:
		var wm := MeshInstance3D.new()
		wm.mesh = wheel_mesh(float(w["r"]), float(w["w"]), String(w["style"]))
		var p: Vector3 = w["pos"]
		wm.position = p
		if p.x < -0.01:
			wm.rotation.y = PI # rims face outboard on the right side too
		root.add_child(wm)
	return root

# Paint the body (model palette colour 0 unless one is given).
static func apply_paint(body: MeshInstance3D, id: String, paint := Color(0, 0, 0, 0)) -> void:
	var idx: Dictionary = (body.mesh as ArrayMesh).get_meta("surf", {})
	if not idx.has("paint"):
		return
	var c := paint
	if c.a <= 0.0:
		var pal: Array = MODELS.get(id, {}).get("paints", [Color(0.5, 0.5, 0.5)])
		c = pal[0]
	body.set_surface_override_material(int(idx["paint"]), paint_mat(c))
