extends RefCounted
class_name RealMap

# Runtime side of the real Old Bhopal map (data from tools/osm_build.gd):
#  - water queries (swimming, boats, spawns) against the real Upper Lake /
#    Motia Talab outlines in MapData.WATER;
#  - landmark models (Taj-ul-Masajid, Moti Masjid, Jama Masjid, Sadar Manzil,
#    Gauhar Mahal, Raja Bhoj statue) at their real positions;
#  - styling of the merged building chunks;
#  - the pre-rendered minimap texture for the lobby / in-match maps.

const SCENE_PATH := "res://assets/map/old_bhopal.scn"
const MINIMAP_PATH := "res://assets/map/old_bhopal_minimap.png"

static var _water_boxes: Array = []
static var _minimap: Texture2D = null

static func half() -> float:
	return MapData.HALF

# ---------------- water ----------------
static func _boxes() -> Array:
	if _water_boxes.is_empty():
		for poly in MapData.WATER:
			var r := Rect2((poly as PackedVector2Array)[0], Vector2.ZERO)
			for p in poly:
				r = r.expand(p)
			_water_boxes.append(r)
	return _water_boxes

static func is_water(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	var boxes := _boxes()
	for i in boxes.size():
		if (boxes[i] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, MapData.WATER[i]):
			return true
	return false

# Water at p and at every point `margin` metres around it (open water).
static func is_open_water(x: float, z: float, margin: float) -> bool:
	if not is_water(x, z):
		return false
	for k in 8:
		var a := TAU * float(k) / 8.0
		if not is_water(x + cos(a) * margin, z + sin(a) * margin):
			return false
	return true

static func random_water_point(margin: float = 12.0) -> Vector3:
	var boxes := _boxes()
	if boxes.is_empty():
		return Vector3.ZERO
	# Biggest water body (Upper Lake) first.
	var best := 0
	for i in boxes.size():
		if (boxes[i] as Rect2).get_area() > (boxes[best] as Rect2).get_area():
			best = i
	var r: Rect2 = boxes[best]
	for _t in 200:
		var x := randf_range(r.position.x, r.end.x)
		var z := randf_range(r.position.y, r.end.y)
		if is_open_water(x, z, margin):
			return Vector3(x, MapData.WATER_Y, z)
	return Vector3(r.get_center().x, MapData.WATER_Y, r.get_center().y)

# Open water close to the Upper Lake shore (land within `land_within` m),
# so a boat parked here is easy to reach from the bank.
static func random_shore_water_point(margin: float = 6.0, land_within: float = 22.0) -> Vector3:
	var boxes := _boxes()
	if boxes.is_empty():
		return Vector3.ZERO
	var best := 0
	for i in boxes.size():
		if (boxes[i] as Rect2).get_area() > (boxes[best] as Rect2).get_area():
			best = i
	var r: Rect2 = boxes[best]
	for _t in 400:
		var x := randf_range(r.position.x, r.end.x)
		var z := randf_range(r.position.y, r.end.y)
		if not is_open_water(x, z, margin):
			continue
		for k in 8:
			var a := TAU * float(k) / 8.0
			if not is_water(x + cos(a) * land_within, z + sin(a) * land_within):
				return Vector3(x, MapData.WATER_Y, z)
	return random_water_point(margin * 2.0)

# ---------------- minimap ----------------
static func minimap_texture() -> Texture2D:
	if _minimap == null and ResourceLoader.exists(MINIMAP_PATH):
		_minimap = load(MINIMAP_PATH)
	return _minimap

# Draws the map so that world (-HALF,-HALF)..(HALF,HALF) fills `rect`.
static func draw_map(ci: CanvasItem, rect: Rect2, labels: bool = true, font_size: int = 11) -> void:
	var tex := minimap_texture()
	if tex:
		ci.draw_texture_rect(tex, rect, false)
	else:
		ci.draw_rect(rect, Color(0.33, 0.37, 0.27))
	# ODbL attribution on every map big enough to read it.
	if rect.size.x >= 200.0:
		_draw_credit(ci, rect)
	if not labels:
		return
	var font := ThemeDB.fallback_font
	_draw_labels(ci, rect, font, font_size)

static func _draw_credit(ci: CanvasItem, rect: Rect2) -> void:
	var af := ThemeDB.fallback_font
	var credit := "Map data © OpenStreetMap contributors"
	var cfs := 9 if rect.size.x < 600.0 else 11
	var cw := af.get_string_size(credit, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	ci.draw_rect(Rect2(rect.end - Vector2(cw + 8.0, cfs + 6.0), Vector2(cw + 8.0, cfs + 6.0)), Color(0, 0, 0, 0.45))
	ci.draw_string(af, rect.end - Vector2(cw + 4.0, 4.0), credit, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(1, 1, 1, 0.85))

static func _draw_labels(ci: CanvasItem, rect: Rect2, font: Font, font_size: int) -> void:
	# Collision-aware: landmark names first (they may shift above/below their
	# marker), then area names only where they fit. Kept inside the map.
	var sc := rect.size.x / (MapData.HALF * 2.0)
	var taken: Array = []
	var place := func(txt: String, anchor: Vector2, fs: int, offsets: Array) -> Vector2:
		var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		for off in offsets:
			var at: Vector2 = anchor + Vector2(-sz.x * 0.5, off)
			at.x = clampf(at.x, rect.position.x + 2.0, rect.end.x - sz.x - 2.0)
			var box := Rect2(at - Vector2(1, sz.y * 0.8), sz + Vector2(2, 2))
			var clash := false
			for t in taken:
				if (t as Rect2).intersects(box):
					clash = true
					break
			if not clash:
				taken.append(box)
				return at
		return Vector2(INF, INF)
	for l in MapData.LANDMARKS:
		if l["kind"] == "iqbal_maidan":
			continue
		var p: Vector2 = rect.position + ((l["pos"] as Vector2) + Vector2(MapData.HALF, MapData.HALF)) * sc
		var txt: String = String(l["name"]).to_upper()
		var at: Vector2 = place.call(txt, p, font_size, [-6.0, float(font_size) + 8.0, -float(font_size) - 10.0, float(font_size) * 2.0 + 10.0])
		if at.x == INF:
			continue
		ci.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.75))
		ci.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.90, 0.55))
	for a in MapData.AREAS:
		var p2: Vector2 = rect.position + ((a["pos"] as Vector2) + Vector2(MapData.HALF, MapData.HALF)) * sc
		var t2: String = String(a["name"]).to_upper()
		var at2: Vector2 = place.call(t2, p2, font_size - 2, [0.0, float(font_size) + 2.0, -float(font_size) - 2.0])
		if at2.x == INF:
			continue
		ci.draw_string_outline(font, at2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 2, 3, Color(0, 0, 0, 0.6))
		ci.draw_string(font, at2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size - 2, Color(0.92, 0.95, 1.0, 0.8))

# ---------------- building chunks ----------------
# Merged (non-enterable) buildings use the same facade/roof palette as the
# rest of the city, tinted per building through vertex colours.
static func style_chunks(map_root: Node) -> void:
	var pal: Dictionary = BhopalMap.create_architecture_palette()
	var facades: Array = pal["facade"]
	var roofs: Array = pal["roof"]
	var cache := {}
	for mi in map_root.find_children("chunk_*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var nm: String = m.surface_get_material(s).resource_name if m.surface_get_material(s) else ""
			if not cache.has(nm):
				var base: StandardMaterial3D = null
				if nm.begins_with("chunk_wall_"):
					base = facades[int(nm.right(1)) % facades.size()]
				elif nm == "chunk_roof":
					base = roofs[0]
				if base == null:
					continue
				var dup: StandardMaterial3D = base.duplicate()
				dup.vertex_color_use_as_albedo = true
				cache[nm] = dup
			(mi as MeshInstance3D).set_surface_override_material(s, cache[nm])

# ---------------- landmarks ----------------
class Kit:
	var parts: Dictionary = {} # material key -> SurfaceTool
	var mats: Dictionary = {}
	var shapes: Array = []     # [Shape3D, Transform3D]
	var xf: Transform3D

	func _init(origin: Transform3D) -> void:
		xf = origin

	func _st(key: String) -> SurfaceTool:
		if not parts.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			parts[key] = st
		return parts[key]

	func add(mesh: PrimitiveMesh, key: String, at: Transform3D, collide_box: Vector3 = Vector3.ZERO) -> void:
		_st(key).append_from(mesh, 0, at)
		if collide_box != Vector3.ZERO:
			var bs := BoxShape3D.new()
			bs.size = collide_box
			shapes.append([bs, at])

	func box(size: Vector3, pos: Vector3, key: String, collide: bool = true, rot_y: float = 0.0) -> void:
		var b := BoxMesh.new()
		b.size = size
		add(b, key, Transform3D(Basis(Vector3.UP, rot_y), pos), size if collide else Vector3.ZERO)

	func cyl(r_top: float, r_bot: float, h: float, pos: Vector3, key: String, sides: int = 12, collide: bool = false) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r_top
		c.bottom_radius = r_bot
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		add(c, key, Transform3D(Basis(), pos), Vector3(r_bot * 1.6, h, r_bot * 1.6) if collide else Vector3.ZERO)

	func dome(r: float, pos: Vector3, key: String, stretch: float = 1.15) -> void:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0 * stretch
		s.radial_segments = 16
		s.rings = 8
		s.is_hemisphere = true
		add(s, key, Transform3D(Basis(), pos))

	func finial(pos: Vector3, h: float) -> void:
		cyl(0.08, 0.18, h, pos + Vector3(0, h * 0.5, 0), "gold", 6)
		var s := SphereMesh.new()
		s.radius = 0.32
		s.height = 0.64
		s.radial_segments = 8
		s.rings = 4
		add(s, "gold", Transform3D(Basis(), pos + Vector3(0, h * 0.6, 0)))

	func minaret(pos: Vector3, h: float, r: float, body: String, cap: String) -> void:
		cyl(r * 0.85, r, h, pos + Vector3(0, h * 0.5, 0), body, 8, true)
		for k in [0.35, 0.62, 0.86]: # balconies
			cyl(r * 1.35, r * 1.2, 0.6, pos + Vector3(0, h * k, 0), cap, 8)
		cyl(r * 0.9, r * 0.9, 2.2, pos + Vector3(0, h + 1.1, 0), cap, 8) # kiosk
		dome(r * 0.95, pos + Vector3(0, h + 2.2, 0), cap, 1.4)
		finial(pos + Vector3(0, h + 2.2 + r * 1.2, 0), 2.0)

	func build(parent: Node3D, nm: String) -> void:
		var mesh := ArrayMesh.new()
		var si := 0
		for key in parts:
			var arrs := (parts[key] as SurfaceTool).commit_to_arrays()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			mesh.surface_set_material(si, mats[key])
			si += 1
		var mi := MeshInstance3D.new()
		mi.name = nm
		mi.mesh = mesh
		mi.set_meta("no_col", true)
		parent.add_child(mi)
		mi.transform = xf
		if not shapes.is_empty():
			var body := StaticBody3D.new()
			body.name = nm + "_Body"
			parent.add_child(body)
			body.transform = xf
			for sh in shapes:
				var cs := CollisionShape3D.new()
				cs.shape = sh[0]
				cs.transform = sh[1]
				body.add_child(cs)

static func _mat(col: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

static var _lm_mats: Dictionary = {}
static func _landmark_mats() -> Dictionary:
	if _lm_mats.is_empty():
		_lm_mats = {
			"pink": _mat(Color(0.80, 0.50, 0.46)),          # Taj-ul-Masajid pink sandstone
			"pink_dark": _mat(Color(0.62, 0.34, 0.32)),
			"white": _mat(Color(0.94, 0.93, 0.90), 0.45),   # marble domes
			"red": _mat(Color(0.62, 0.22, 0.18)),           # red sandstone
			"cream": _mat(Color(0.90, 0.84, 0.70)),
			"stone": _mat(Color(0.58, 0.55, 0.50)),
			"gold": _mat(Color(0.95, 0.74, 0.25), 0.3, 0.8),
			"bronze": _mat(Color(0.42, 0.30, 0.18), 0.35, 0.7),
			"grass": _mat(Color(0.30, 0.46, 0.22), 0.95),
		}
	return _lm_mats

static func build_landmarks(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	parent.add_child(root)
	for l in MapData.LANDMARKS:
		var p: Vector2 = l["pos"]
		var basis := Basis(Vector3.UP, float(l["angle"]))
		# Orient so local -X ("back", the qibla wall for mosques) faces west.
		var west_local := basis.inverse() * Vector3(-1, 0, 0)
		var size: Vector2 = l["size"]
		if absf(west_local.z) > absf(west_local.x):
			basis = basis * Basis(Vector3.UP, PI * 0.5)
			size = Vector2(size.y, size.x)
		if (basis * Vector3(-1, 0, 0)).x > 0.0:
			basis = basis * Basis(Vector3.UP, PI)
		var kit := Kit.new(Transform3D(basis, Vector3(p.x, 0.0, p.y)))
		kit.mats = _landmark_mats()
		match String(l["kind"]):
			"taj": _taj(kit, size)
			"moti_masjid": _moti(kit, size)
			"jama_masjid": _jama(kit, size)
			"sadar_manzil": _palace(kit, size, "red", "cream", 3)
			"gauhar_mahal": _palace(kit, size, "cream", "red", 2)
			"raja_bhoj": _statue(kit)
			"iqbal_maidan": kit.box(Vector3(size.x, 0.04, size.y), Vector3(0, -0.015, 0), "grass", false)
		kit.build(root, String(l["kind"]))

# Taj-ul-Masajid: walled courtyard, prayer hall on the west with three white
# domes, two very tall pink octagonal minarets, gate on the east.
static func _taj(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 70.0, 130.0)  # east-west
	var d := clampf(s.y, 60.0, 110.0)  # north-south
	var hall_d := 16.0
	var hx := -w * 0.5 + hall_d * 0.5
	k.box(Vector3(hall_d, 16.0, d * 0.62), Vector3(hx, 8.0, 0), "pink")
	k.box(Vector3(hall_d + 0.8, 1.0, d * 0.62 + 0.8), Vector3(hx, 16.5, 0), "pink_dark", false)
	for i in 7: # arcade arches suggested by darker panels on the courtyard face
		var z := (float(i) - 3.0) * d * 0.62 / 7.5
		k.box(Vector3(0.3, 7.0, 4.0), Vector3(hx + hall_d * 0.5 + 0.1, 4.5, z), "pink_dark", false)
	k.cyl(6.4, 6.6, 3.0, Vector3(hx, 18.5, 0), "pink")
	k.dome(6.6, Vector3(hx, 20.0, 0), "white")
	k.finial(Vector3(hx, 27.6, 0), 3.0)
	for side in [-1.0, 1.0]:
		k.cyl(4.6, 4.8, 2.5, Vector3(hx, 18.2, side * d * 0.17), "pink")
		k.dome(4.8, Vector3(hx, 19.4, side * d * 0.17), "white")
		k.finial(Vector3(hx, 25.0, side * d * 0.17), 2.4)
		k.minaret(Vector3(hx, 0, side * (d * 0.31 + 3.5)), 50.0, 3.2, "pink", "white")
	# Courtyard walls with an east gate
	var wall_h := 5.0
	k.box(Vector3(w, wall_h, 1.4), Vector3(0, wall_h * 0.5, -d * 0.5), "pink")
	k.box(Vector3(w, wall_h, 1.4), Vector3(0, wall_h * 0.5, d * 0.5), "pink")
	var gate := 10.0
	var seg := (d - gate) * 0.5
	k.box(Vector3(1.4, wall_h, seg), Vector3(w * 0.5, wall_h * 0.5, -gate * 0.5 - seg * 0.5), "pink")
	k.box(Vector3(1.4, wall_h, seg), Vector3(w * 0.5, wall_h * 0.5, gate * 0.5 + seg * 0.5), "pink")
	k.box(Vector3(3.0, 11.0, 3.0), Vector3(w * 0.5, 5.5, -gate * 0.5 - 1.5), "pink_dark")
	k.box(Vector3(3.0, 11.0, 3.0), Vector3(w * 0.5, 5.5, gate * 0.5 + 1.5), "pink_dark")
	k.box(Vector3(3.0, 2.0, gate + 6.0), Vector3(w * 0.5, 10.0, 0), "pink_dark", false)
	k.box(Vector3(14.0, 0.5, 9.0), Vector3(w * 0.1, 0.2, 0), "white") # ablution tank rim

# Moti Masjid: small white marble mosque, two dark-red minarets with gold tops.
static func _moti(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x * 0.35, 22.0, 34.0)
	var d := clampf(s.y * 0.55, 18.0, 32.0)
	k.box(Vector3(w + 8.0, 1.0, d + 6.0), Vector3(4.0, 0.5, 0), "stone")
	k.box(Vector3(10.0, 11.0, d), Vector3(-w * 0.5 + 5.0, 6.5, 0), "white")
	k.dome(5.0, Vector3(-w * 0.5 + 5.0, 12.0, 0), "white")
	k.finial(Vector3(-w * 0.5 + 5.0, 17.6, 0), 2.0)
	for side in [-1.0, 1.0]:
		k.dome(3.2, Vector3(-w * 0.5 + 5.0, 12.0, side * d * 0.3), "white")
		k.minaret(Vector3(-w * 0.5 + 5.0, 1.0, side * (d * 0.5 + 1.8)), 24.0, 1.7, "red", "gold")

# Jama Masjid: red sandstone on a raised plinth, gold-capped minarets.
static func _jama(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x * 0.8, 30.0, 56.0)
	var d := clampf(s.y * 0.8, 26.0, 42.0)
	k.box(Vector3(w, 0.9, d), Vector3(0, 0.45, 0), "stone")
	k.box(Vector3(12.0, 12.0, d * 0.8), Vector3(-w * 0.5 + 6.0, 6.9, 0), "red")
	k.dome(5.2, Vector3(-w * 0.5 + 6.0, 12.9, 0), "white")
	k.finial(Vector3(-w * 0.5 + 6.0, 18.8, 0), 2.4)
	for side in [-1.0, 1.0]:
		k.dome(3.4, Vector3(-w * 0.5 + 6.0, 12.9, side * d * 0.24), "white")
		k.minaret(Vector3(-w * 0.5 + 6.0, 0.9, side * (d * 0.4 + 2.2)), 30.0, 2.0, "red", "gold")
	k.box(Vector3(0.8, 4.0, d), Vector3(w * 0.5, 2.9, 0), "red") # low east screen wall

# Sadar Manzil / Gauhar Mahal: heritage palace block with cornices and chhatris.
static func _palace(k: Kit, s: Vector2, body: String, trim: String, floors: int) -> void:
	var w := clampf(s.x, 24.0, 50.0)
	var d := clampf(s.y, 18.0, 34.0)
	var h := float(floors) * 4.6
	k.box(Vector3(w, h, d), Vector3(0, h * 0.5, 0), body)
	for f in floors:
		k.box(Vector3(w + 0.6, 0.5, d + 0.6), Vector3(0, 4.6 * float(f + 1) - 0.25, 0), trim, false)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var c := Vector3(cx * (w * 0.5 - 2.0), h, cz * (d * 0.5 - 2.0))
			for px in [-1.0, 1.0]:
				for pz in [-1.0, 1.0]:
					k.box(Vector3(0.35, 2.4, 0.35), c + Vector3(px * 1.2, 1.2, pz * 1.2), trim, false)
			k.dome(1.8, c + Vector3(0, 2.4, 0), trim)
	k.box(Vector3(1.0, h * 0.75, 6.0), Vector3(w * 0.5 + 0.2, h * 0.375, 0), trim, false) # grand entrance

# Raja Bhoj statue: stepped plinth in the lake, bronze king with raised sword.
static func _statue(k: Kit) -> void:
	k.cyl(6.0, 6.5, 1.4, Vector3(0, 0.7, 0), "stone", 16, true)
	k.box(Vector3(4.2, 3.0, 4.2), Vector3(0, 2.9, 0), "stone")
	k.box(Vector3(3.2, 1.6, 3.2), Vector3(0, 5.2, 0), "stone")
	k.cyl(0.9, 1.1, 3.2, Vector3(0, 7.6, 0), "bronze", 10)     # torso + robes
	k.dome(0.6, Vector3(0, 9.2, 0), "bronze", 1.6)            # head + crown
	k.finial(Vector3(0, 10.0, 0), 1.0)
	var arm := CylinderMesh.new()
	arm.top_radius = 0.18
	arm.bottom_radius = 0.22
	arm.height = 1.8
	k.add(arm, "bronze", Transform3D(Basis(Vector3(0, 0, 1), -0.5), Vector3(0.9, 8.6, 0)))
	var sword := BoxMesh.new()
	sword.size = Vector3(0.12, 2.6, 0.12)
	k.add(sword, "gold", Transform3D(Basis(Vector3(0, 0, 1), -0.25), Vector3(1.6, 10.4, 0)))

# Carves the real water outlines out of the navmesh bake, so bots path
# around the Upper Lake and ponds instead of along the lake floor.
static func add_water_nav_obstacles(parent: Node3D) -> void:
	for poly in MapData.WATER:
		var ob := NavigationObstacle3D.new()
		ob.name = "WaterNavObstacle"
		var v := PackedVector3Array()
		for p in poly:
			v.append(Vector3(p.x, 0.0, p.y))
		ob.vertices = v
		ob.height = 3.0
		ob.affect_navigation_mesh = true
		ob.carve_navigation_mesh = true
		ob.avoidance_enabled = false
		parent.add_child(ob)
		ob.position = Vector3(0, -1.0, 0)
