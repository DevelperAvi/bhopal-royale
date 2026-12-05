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
	# Collision-aware: landmarks first, then water bodies, major Bhopal roads,
	# and mohalla/area labels where space permits. Kept cleanly inside rect.
	var sc: float = rect.size.x / (MapData.HALF * 2.0)
	var taken: Array[Rect2] = []
	var place := func(txt: String, anchor: Vector2, fs: int, offsets: Array) -> Vector2:
		var sz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		for off in offsets:
			var at: Vector2 = anchor + Vector2(-sz.x * 0.5, float(off))
			at.x = clampf(at.x, rect.position.x + 4.0, rect.end.x - sz.x - 4.0)
			at.y = clampf(at.y, rect.position.y + float(fs) + 2.0, rect.end.y - 4.0)
			var box := Rect2(at - Vector2(2.0, sz.y * 0.85), sz + Vector2(4.0, 4.0))
			var clash := false
			for t in taken:
				if t.intersects(box):
					clash = true
					break
			if not clash:
				taken.append(box)
				return at
		return Vector2(INF, INF)

	# 1) Heritage Landmarks + Hospital Cross / Gold Diamond map markers
	for l in MapData.LANDMARKS:
		var lpos: Vector2 = l["pos"] as Vector2
		var p: Vector2 = rect.position + (lpos + Vector2(MapData.HALF, MapData.HALF)) * sc
		var mr: float = clampf(float(font_size) * 0.34, 3.0, 5.5)
		var lkind: String = String(l.get("kind", ""))
		var txt_col := Color(1.0, 0.91, 0.56)
		if lkind == "hamidia_hospital":
			ci.draw_circle(p, mr + 1.5, Color(0.98, 0.98, 0.98, 0.98))
			ci.draw_arc(p, mr + 1.5, 0, TAU, 16, Color(0.14, 0.40, 0.72), 1.3)
			ci.draw_line(p - Vector2(mr * 0.75, 0.0), p + Vector2(mr * 0.75, 0.0), Color(0.88, 0.14, 0.14), 2.2)
			ci.draw_line(p - Vector2(0.0, mr * 0.75), p + Vector2(0.0, mr * 0.75), Color(0.88, 0.14, 0.14), 2.2)
			txt_col = Color(0.98, 0.72, 0.72)
		else:
			var dia := PackedVector2Array([
				p + Vector2(0.0, -mr), p + Vector2(mr, 0.0),
				p + Vector2(0.0, mr), p + Vector2(-mr, 0.0),
			])
			ci.draw_colored_polygon(dia, Color(1.0, 0.84, 0.28, 0.96))
			ci.draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), Color(0.18, 0.10, 0.04, 0.9), 1.3)
		var txt: String = String(l["name"]).to_upper()
		var at: Vector2 = place.call(txt, p, font_size, [-mr - 5.0, float(font_size) + mr + 4.0, -float(font_size) - mr - 7.0, float(font_size) * 2.0 + mr + 4.0])
		if at.x == INF:
			continue
		ci.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0.04, 0.05, 0.07, 0.86))
		ci.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, txt_col)

	# 2) Bhopal Lakes / Water bodies
	var w_fs: int = maxi(font_size - 1, 9)
	for w in MapData.WATER_LABELS:
		var wpos: Vector2 = w["pos"] as Vector2
		var wp: Vector2 = rect.position + (wpos + Vector2(MapData.HALF, MapData.HALF)) * sc
		var wt: String = String(w["name"])
		var wat: Vector2 = place.call(wt, wp, w_fs, [0.0, float(w_fs) + 3.0, -float(w_fs) - 3.0])
		if wat.x == INF:
			continue
		ci.draw_string_outline(font, wat, wt, HORIZONTAL_ALIGNMENT_LEFT, -1, w_fs, 3, Color(0.03, 0.10, 0.18, 0.85))
		ci.draw_string(font, wat, wt, HORIZONTAL_ALIGNMENT_LEFT, -1, w_fs, Color(0.68, 0.91, 1.0, 0.95))

	# 3) Named OSM Roads (VIP Road, Sultania Road, Sadar Manzil Road, etc.)
	if rect.size.x >= 320.0:
		var r_fs: int = maxi(font_size - 2, 8)
		for rd in MapData.ROAD_LABELS:
			var rpos: Vector2 = rd["pos"] as Vector2
			var rp: Vector2 = rect.position + (rpos + Vector2(MapData.HALF, MapData.HALF)) * sc
			var rt: String = String(rd["name"])
			var rat: Vector2 = place.call(rt, rp, r_fs, [0.0, float(r_fs) + 3.0, -float(r_fs) - 3.0])
			if rat.x == INF:
				continue
			ci.draw_string_outline(font, rat, rt, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs, 3, Color(0.08, 0.08, 0.10, 0.82))
			ci.draw_string(font, rat, rt, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs, Color(0.98, 0.94, 0.80, 0.90))

	# 4) Old Bhopal Hospitals, Markets, Transit Hubs & Mohalla / Neighborhood names
	var a_fs: int = maxi(font_size - 2, 8)
	for a in MapData.AREAS:
		var apos: Vector2 = a["pos"] as Vector2
		var p2: Vector2 = rect.position + (apos + Vector2(MapData.HALF, MapData.HALF)) * sc
		var akind: String = String(a.get("kind", "area"))
		var a_col := Color(0.92, 0.96, 1.0, 0.88)
		if akind == "hospital":
			ci.draw_circle(p2, 3.6, Color(0.98, 0.98, 0.98, 0.95))
			ci.draw_line(p2 - Vector2(2.4, 0.0), p2 + Vector2(2.4, 0.0), Color(0.86, 0.14, 0.14), 1.8)
			ci.draw_line(p2 - Vector2(0.0, 2.4), p2 + Vector2(0.0, 2.4), Color(0.86, 0.14, 0.14), 1.8)
			a_col = Color(1.0, 0.78, 0.78, 0.95)
		elif akind == "market":
			a_col = Color(1.0, 0.86, 0.55, 0.92)
		elif akind == "park":
			a_col = Color(0.66, 0.95, 0.62, 0.92)
		elif akind == "transit":
			a_col = Color(0.98, 0.78, 0.42, 0.92)
		var t2: String = String(a["name"]).to_upper()
		var at2: Vector2 = place.call(t2, p2, a_fs, [-5.0 if akind == "hospital" else 0.0, float(a_fs) + 4.0, -float(a_fs) - 4.0])
		if at2.x == INF:
			continue
		ci.draw_string_outline(font, at2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, a_fs, 3, Color(0.05, 0.06, 0.09, 0.78))
		ci.draw_string(font, at2, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, a_fs, a_col)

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
				var base: Material = null
				if nm.begins_with("chunk_wall_"):
					base = facades[int(nm.right(1)) % facades.size()]
				elif nm == "chunk_roof":
					base = roofs[0]
				if base == null:
					continue
				var dup: Material = base.duplicate()
				if dup is StandardMaterial3D:
					(dup as StandardMaterial3D).vertex_color_use_as_albedo = true
				# (The facade ShaderMaterial already multiplies by vertex colour.)
				cache[nm] = dup
			(mi as MeshInstance3D).set_surface_override_material(s, cache[nm])

	# Pro shaders on GroundLayers (procedural asphalt + lane markings, animated Bhopal water, crisp parks)
	var road_shader: Shader = load("res://assets/shaders/road.gdshader") if ResourceLoader.exists("res://assets/shaders/road.gdshader") else null
	var road_mat: ShaderMaterial = null
	if road_shader:
		road_mat = ShaderMaterial.new()
		road_mat.shader = road_shader
	var water_shader: Shader = load("res://assets/shaders/water_bhopal.gdshader") if ResourceLoader.exists("res://assets/shaders/water_bhopal.gdshader") else null
	var water_sh_mat: ShaderMaterial = null
	if water_shader:
		water_sh_mat = ShaderMaterial.new()
		water_sh_mat.shader = water_shader
	var veg_mat: Material = pal.get("veg", null)
	var gl := map_root.get_node_or_null("GroundLayers")
	if gl:
		for child in gl.get_children():
			if not (child is MeshInstance3D):
				continue
			var mi := child as MeshInstance3D
			if (mi.name == "Roads" or mi.name == "MainRoads") and road_mat:
				mi.material_override = road_mat
			elif mi.name == "Water" and water_sh_mat:
				mi.material_override = water_sh_mat
			elif mi.name == "Parks" and veg_mat:
				mi.material_override = veg_mat

# ---------------- rooftop props ----------------
# Water tanks + stair cabins saved as data by tools/osm_build.gd (RoofProps/*,
# meta "xf" = [x, y, z, yaw, scale] per instance, relative to the node).
static func build_roof_props(map_root: Node) -> void:
	var props := map_root.get_node_or_null("RoofProps")
	if props == null:
		return
	var meshes := {"tank": _tank_mesh(), "cabin": _cabin_mesh()}
	var count := 0
	for node in props.get_children():
		if not node.has_meta("xf"):
			continue
		var xs: PackedFloat32Array = node.get_meta("xf")
		var n := xs.size() / 5
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes.get(String(node.get_meta("kind")), meshes["tank"])
		mm.instance_count = n
		for i in n:
			var k := i * 5
			var b := Basis(Vector3.UP, xs[k + 3]).scaled(Vector3.ONE * xs[k + 4])
			mm.set_instance_transform(i, Transform3D(b, Vector3(xs[k], xs[k + 1], xs[k + 2])))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = String(node.name) + "_mm"
		mmi.multimesh = mm
		mmi.visibility_range_end = 150.0 # roof details cull cleanly past 150m on mobile
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as Node3D).add_child(mmi)
		count += n
	if OS.is_debug_build():
		print("ROOF props built: %d instances" % count)

# Street life saved as data by tools/osm_build.gd (StreetProps/*): shop
# shutters / awnings / signboards and power lines are scaled unit boxes with
# per-instance colour; poles, parked bikes and handcarts are small meshes.
# meta "xf" = [x, y, z, yaw, pitch, sx, sy, sz, r, g, b] per instance.
static func build_street_props(map_root: Node) -> void:
	var props := map_root.get_node_or_null("StreetProps")
	if props == null:
		return
	var meshes := {"box": _unit_box_mesh(), "sign": _sign_mesh(), "pole": _pole_mesh(), "bike": _bike_mesh(), "cart": _cart_mesh(), "lamp": _promenade_lamp_mesh(), "tree": _tree_mesh(), "ambulance": _ambulance_mesh()}
	var count := 0
	for node in props.get_children():
		if not node.has_meta("xf"):
			continue
		var kind := String(node.get_meta("kind"))
		var xs: PackedFloat32Array = node.get_meta("xf")
		var n := xs.size() / 11
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes.get(kind, meshes["box"])
		mm.instance_count = n
		for i in n:
			var k := i * 11
			# Local scale (Basis.scaled() would scale along world axes).
			var b := Basis(Vector3.UP, xs[k + 3]) * Basis(Vector3.RIGHT, xs[k + 4]) * Basis.from_scale(Vector3(xs[k + 5], xs[k + 6], xs[k + 7]))
			mm.set_instance_transform(i, Transform3D(b, Vector3(xs[k], xs[k + 1], xs[k + 2])))
			mm.set_instance_color(i, Color(xs[k + 8], xs[k + 9], xs[k + 10]))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = String(node.name) + "_mm"
		mmi.multimesh = mm
		mmi.visibility_range_end = 90.0 # culled cleanly past 90m for mobile draw budget
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as Node3D).add_child(mmi)
		count += n
	if OS.is_debug_build():
		print("STREET props built: %d instances" % count)

static func _tinted(col: Color, rough: float) -> StandardMaterial3D:
	var m := _mat(col, rough)
	m.vertex_color_use_as_albedo = true # instance colour
	return m

static func _unit_box_mesh() -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(b, 0, Transform3D())
	var m := st.commit()
	m.surface_set_material(0, _tinted(Color.WHITE, 0.8))
	return m

# Painted Old Bhopal shop signboard mesh: backing frame (UV.x=-1) + front face (UV in [0..1] facing +Z).
static func _sign_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := BoxMesh.new()
	b.size = Vector3(1.0, 1.0, 0.7)
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	tmp.append_from(b, 0, Transform3D(Basis(), Vector3(0.0, 0.0, -0.15)))
	var back_arrs := tmp.commit_to_arrays()
	var verts: PackedVector3Array = back_arrs[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = back_arrs[Mesh.ARRAY_NORMAL]
	var idxs: PackedInt32Array = back_arrs[Mesh.ARRAY_INDEX]
	for vi in idxs:
		st.set_normal(norms[vi])
		st.set_uv(Vector2(-1.0, 0.0))
		st.add_vertex(verts[vi])
	# Front sign face at z = +0.26 facing +Z (Godot clockwise winding from front +Z)
	var fz := 0.26
	var p0 := Vector3(-0.48, 0.46, fz)
	var p1 := Vector3(0.48, 0.46, fz)
	var p2 := Vector3(0.48, -0.46, fz)
	var p3 := Vector3(-0.48, -0.46, fz)
	var uvs := [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	for tri in [[p0, p1, p2, uvs[0], uvs[1], uvs[2]], [p0, p2, p3, uvs[0], uvs[2], uvs[3]]]:
		for ti in 3:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(tri[ti + 3])
			st.add_vertex(tri[ti])
	var m := st.commit()
	var smat: Material = _tinted(Color.WHITE, 0.55)
	if ResourceLoader.exists("res://assets/shaders/shop_sign.gdshader") and ResourceLoader.exists("res://assets/textures/bhopal_shop_signs.png"):
		var sh: Shader = load("res://assets/shaders/shop_sign.gdshader")
		var tx: Texture2D = load("res://assets/textures/bhopal_shop_signs.png")
		if sh and tx:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("atlas", tx)
			smat = sm
	m.surface_set_material(0, smat)
	return m

static func _pole_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := CylinderMesh.new()
	c.top_radius = 0.09
	c.bottom_radius = 0.14
	c.height = 8.0
	c.radial_segments = 6
	c.rings = 1
	st.append_from(c, 0, Transform3D(Basis(), Vector3(0, 4.0, 0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(1.4, 0.1, 0.1)
	st.append_from(arm, 0, Transform3D(Basis(), Vector3(0, 7.4, 0)))
	var m := st.commit()
	m.surface_set_material(0, _mat(Color(0.55, 0.55, 0.53), 0.9))
	return m

static func _bike_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var body := SurfaceTool.new() # tank, seat, mudguards: instance colour
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec in [[Vector3(0.28, 0.22, 0.55), Vector3(0, 0.78, 0.1)], [Vector3(0.24, 0.1, 0.6), Vector3(0, 0.84, -0.42)], [Vector3(0.22, 0.28, 0.9), Vector3(0, 0.5, 0.0)]]:
		var bx := BoxMesh.new()
		bx.size = spec[0]
		body.append_from(bx, 0, Transform3D(Basis(), spec[1]))
	body.commit(mesh)
	mesh.surface_set_material(0, _tinted(Color.WHITE, 0.5))
	var dark := SurfaceTool.new() # wheels, forks, handlebar
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in [0.68, -0.68]:
		var w := CylinderMesh.new()
		w.top_radius = 0.32
		w.bottom_radius = 0.32
		w.height = 0.1
		w.radial_segments = 10
		w.rings = 1
		dark.append_from(w, 0, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0, 0.32, z)))
	var bar := BoxMesh.new()
	bar.size = Vector3(0.7, 0.04, 0.04)
	dark.append_from(bar, 0, Transform3D(Basis(), Vector3(0, 1.0, 0.55)))
	var fork := BoxMesh.new()
	fork.size = Vector3(0.06, 0.7, 0.06)
	dark.append_from(fork, 0, Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 0.66, 0.62)))
	dark.commit(mesh)
	mesh.surface_set_material(1, _mat(Color(0.06, 0.06, 0.06), 0.6))
	return mesh

# Old Bhopal neem/banyan tree: flared root collar, forked boughs & 5 layered foliage crowns.
static func _tree_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.34
	trunk.height = 3.3
	trunk.radial_segments = 7
	trunk.rings = 1
	bark.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 1.65, 0)))
	var bough := CylinderMesh.new()
	bough.top_radius = 0.08
	bough.bottom_radius = 0.15
	bough.height = 1.6
	bough.radial_segments = 5
	bark.append_from(bough, 0, Transform3D(Basis(Vector3(0, 0, 1), -0.45), Vector3(0.45, 3.0, 0.2)))
	bark.append_from(bough, 0, Transform3D(Basis(Vector3(0, 0, 1), 0.42), Vector3(-0.42, 2.9, -0.2)))
	bark.commit(mesh)
	mesh.surface_set_material(0, _mat(Color(0.30, 0.21, 0.14), 0.94))

	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crowns := [
		[2.15, Vector3(0, 4.5, 0), Color(0.95, 1.0, 0.92)],
		[1.55, Vector3(1.15, 3.85, 0.65), Color(0.84, 0.92, 0.80)],
		[1.50, Vector3(-1.05, 4.0, -0.55), Color(0.88, 0.95, 0.84)],
		[1.35, Vector3(-0.45, 3.7, 1.05), Color(0.78, 0.86, 0.74)],
		[1.30, Vector3(0.55, 4.9, -0.85), Color(1.0, 1.0, 0.96)],
	]
	for spec in crowns:
		var s := SphereMesh.new()
		s.radius = float(spec[0])
		s.height = float(spec[0]) * 1.32
		s.radial_segments = 8
		s.rings = 4
		var s_arr := s.get_mesh_arrays()
		var cols := PackedColorArray()
		cols.resize((s_arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		cols.fill(spec[2] as Color)
		s_arr[Mesh.ARRAY_COLOR] = cols
		var s_mesh := ArrayMesh.new()
		s_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s_arr)
		leaf.append_from(s_mesh, 0, Transform3D(Basis(), spec[1] as Vector3))
	leaf.commit(mesh)
	mesh.surface_set_material(1, _tinted(Color.WHITE, 0.88))
	return mesh

# Parked ambulance (Indian van style): white body, red stripe, light bar, wheels.
static func _ambulance_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var parts := [
		[Color(0.95, 0.95, 0.93), 0.5, [[Vector3(1.9, 1.9, 4.6), Vector3(0, 1.35, 0)]]],                            # body
		[Color(0.80, 0.12, 0.10), 0.6, [[Vector3(1.94, 0.3, 4.62), Vector3(0, 1.25, 0)], [Vector3(0.9, 0.3, 0.06), Vector3(0, 1.8, 2.32)]]], # stripe + front cross bar
		[Color(0.10, 0.14, 0.18), 0.3, [[Vector3(1.7, 0.7, 0.06), Vector3(0, 1.85, 2.31)]]],                         # windscreen
		[Color(0.15, 0.35, 0.95), 0.4, [[Vector3(1.2, 0.18, 0.3), Vector3(0, 2.4, 1.6)]]],                           # light bar
	]
	var si := 0
	for p in parts:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for bx in p[2]:
			var b := BoxMesh.new()
			b.size = bx[0]
			st.append_from(b, 0, Transform3D(Basis(), bx[1]))
		st.commit(mesh)
		mesh.surface_set_material(si, _mat(p[0], p[1]))
		si += 1
	var wheels := SurfaceTool.new()
	wheels.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wx in [-0.9, 0.9]:
		for wz in [-1.5, 1.5]:
			var w := CylinderMesh.new()
			w.top_radius = 0.38
			w.bottom_radius = 0.38
			w.height = 0.25
			w.radial_segments = 8
			w.rings = 1
			wheels.append_from(w, 0, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(wx, 0.38, wz)))
	wheels.commit(mesh)
	mesh.surface_set_material(si, _mat(Color(0.06, 0.06, 0.06), 0.8))
	return mesh

# Ornamental lakeside lamp post: dark iron column on a plinth, a scrolled
# cross-arm and two glowing lanterns.
static func _promenade_lamp_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := BoxMesh.new()
	base.size = Vector3(0.4, 0.5, 0.4)
	iron.append_from(base, 0, Transform3D(Basis(), Vector3(0, 0.25, 0)))
	var col := CylinderMesh.new()
	col.top_radius = 0.06
	col.bottom_radius = 0.11
	col.height = 4.2
	col.radial_segments = 6
	col.rings = 1
	iron.append_from(col, 0, Transform3D(Basis(), Vector3(0, 2.6, 0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(1.3, 0.07, 0.07)
	iron.append_from(arm, 0, Transform3D(Basis(), Vector3(0, 4.45, 0)))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.02
	cap.bottom_radius = 0.2
	cap.height = 0.22
	cap.radial_segments = 6
	cap.rings = 1
	for x in [-0.62, 0.62]:
		iron.append_from(cap, 0, Transform3D(Basis(), Vector3(x, 4.62, 0)))
	iron.commit(mesh)
	mesh.surface_set_material(0, _mat(Color(0.10, 0.11, 0.10), 0.5, 0.6))
	var glow := SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var globe := SphereMesh.new()
	globe.radius = 0.17
	globe.height = 0.36
	globe.radial_segments = 8
	globe.rings = 4
	for x in [-0.62, 0.62]:
		glow.append_from(globe, 0, Transform3D(Basis(), Vector3(x, 4.33, 0)))
	glow.commit(mesh)
	mesh.surface_set_material(1, _lamp_mat())
	return mesh

static func _cart_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var wood := SurfaceTool.new() # thela: plank bed, rails, handles
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec in [[Vector3(1.0, 0.1, 1.9), Vector3(0, 0.75, 0)], [Vector3(0.06, 0.25, 1.9), Vector3(0.5, 0.9, 0)], [Vector3(0.06, 0.25, 1.9), Vector3(-0.5, 0.9, 0)], [Vector3(0.06, 0.06, 0.8), Vector3(0.35, 0.8, 1.3)], [Vector3(0.06, 0.06, 0.8), Vector3(-0.35, 0.8, 1.3)]]:
		var bx := BoxMesh.new()
		bx.size = spec[0]
		wood.append_from(bx, 0, Transform3D(Basis(), spec[1]))
	wood.commit(mesh)
	mesh.surface_set_material(0, _mat(Color(0.48, 0.32, 0.18), 0.85))
	var load_st := SurfaceTool.new() # a heap of fruit / goods
	load_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heap := SphereMesh.new()
	heap.radius = 0.45
	heap.height = 0.5
	heap.radial_segments = 8
	heap.rings = 4
	heap.is_hemisphere = true
	load_st.append_from(heap, 0, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.8)), Vector3(0, 0.8, 0)))
	load_st.commit(mesh)
	mesh.surface_set_material(1, _mat(Color(0.85, 0.45, 0.12), 0.8))
	var wheel := SurfaceTool.new()
	wheel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [0.58, -0.58]:
		var w := CylinderMesh.new()
		w.top_radius = 0.4
		w.bottom_radius = 0.4
		w.height = 0.08
		w.radial_segments = 10
		w.rings = 1
		wheel.append_from(w, 0, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(x, 0.4, 0)))
	wheel.commit(mesh)
	mesh.surface_set_material(2, _mat(Color(0.12, 0.11, 0.1), 0.7))
	return mesh

static func _tank_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := CylinderMesh.new()
	body.top_radius = 0.6
	body.bottom_radius = 0.66
	body.height = 1.25
	body.radial_segments = 10
	body.rings = 1
	st.append_from(body, 0, Transform3D(Basis(), Vector3(0, 0.625, 0)))
	var lid := CylinderMesh.new()
	lid.top_radius = 0.22
	lid.bottom_radius = 0.3
	lid.height = 0.14
	lid.radial_segments = 8
	lid.rings = 1
	st.append_from(lid, 0, Transform3D(Basis(), Vector3(0, 1.32, 0)))
	var m := st.commit()
	m.surface_set_material(0, _mat(Color(0.07, 0.07, 0.08), 0.55))
	return m

static func _cabin_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3(2.6, 2.5, 2.8)
	st.append_from(box, 0, Transform3D(Basis(), Vector3(0, 1.25, 0)))
	var slab := BoxMesh.new()
	slab.size = Vector3(3.0, 0.15, 3.2)
	st.append_from(slab, 0, Transform3D(Basis(), Vector3(0, 2.55, 0)))
	st.commit(mesh)
	mesh.surface_set_material(0, _mat(Color(0.80, 0.76, 0.68), 0.9))
	var sd := SurfaceTool.new()
	sd.begin(Mesh.PRIMITIVE_TRIANGLES)
	var door := BoxMesh.new()
	door.size = Vector3(0.95, 2.0, 0.06)
	sd.append_from(door, 0, Transform3D(Basis(), Vector3(0.5, 1.0, 1.42)))
	sd.commit(mesh)
	mesh.surface_set_material(1, _mat(Color(0.30, 0.20, 0.12), 0.8))
	return mesh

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

	func sphere(r: float, pos: Vector3, key: String, squash: float = 1.0, segs: int = 10) -> void:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0 * squash
		s.radial_segments = segs
		s.rings = maxi(4, segs / 2)
		add(s, key, Transform3D(Basis(), pos))

	# A wall opening read from a distance: dark panel with a round arch head,
	# set 6 cm proud of a wall whose outward normal is rotated `ry` from +Z.
	func arch(center: Vector3, w: float, h: float, ry: float, key: String = "shadow") -> void:
		var rect_h := maxf(0.1, h - w * 0.5)
		var b := Basis(Vector3.UP, ry)
		var out := b * Vector3(0, 0, 0.06)
		var bm := BoxMesh.new()
		bm.size = Vector3(w, rect_h, 0.1)
		add(bm, key, Transform3D(b, center + Vector3(0, rect_h * 0.5, 0) + out))
		var c := CylinderMesh.new()
		c.top_radius = w * 0.5
		c.bottom_radius = w * 0.5
		c.height = 0.1
		c.radial_segments = 14
		c.rings = 1
		add(c, key, Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), center + Vector3(0, rect_h, 0) + out))

	# Row of `n` arches along a wall face. `face` = centre of the face at
	# ground level, `ry` = its outward direction, `length` = face width.
	func arcade(face: Vector3, ry: float, length: float, n: int, base_y: float, aw: float, ah: float, key: String = "shadow") -> void:
		var along := Basis(Vector3.UP, ry) * Vector3(1, 0, 0)
		for i in n:
			var t := (float(i) + 0.5) / float(n) - 0.5
			arch(face + along * (t * length) + Vector3(0, base_y, 0), aw, ah, ry, key)

	# Crenellated parapet round a w x d roof at height y.
	func parapet(w: float, d: float, y: float, key: String, step: float = 1.6) -> void:
		box(Vector3(w, 0.5, d), Vector3(0, y + 0.25, 0), key, false)
		for side in [-1.0, 1.0]:
			var nx := int(w / step)
			for i in nx:
				box(Vector3(step * 0.5, 0.7, 0.4), Vector3(-w * 0.5 + step * (float(i) + 0.5), y + 0.85, side * (d * 0.5 - 0.2)), key, false)
			var nz := int(d / step)
			for j in nz:
				box(Vector3(0.4, 0.7, step * 0.5), Vector3(side * (w * 0.5 - 0.2), y + 0.85, -d * 0.5 + step * (float(j) + 0.5)), key, false)

	# Rooftop pavilion: four slim columns, a chhajja ledge and a dome.
	func chhatri(base: Vector3, r: float, col: String, dome_key: String) -> void:
		for px in [-1.0, 1.0]:
			for pz in [-1.0, 1.0]:
				box(Vector3(0.28, r * 1.5, 0.28), base + Vector3(px * r * 0.65, r * 0.75, pz * r * 0.65), col, false)
		box(Vector3(r * 1.9, 0.22, r * 1.9), base + Vector3(0, r * 1.5 + 0.11, 0), col, false)
		dome(r * 0.85, base + Vector3(0, r * 1.5 + 0.22, 0), dome_key, 1.3)
		finial(base + Vector3(0, r * 1.5 + 0.22 + r * 1.05, 0), 0.9)

	# Projecting jharokha balcony on a face (outward rotation ry).
	func jharokha(at: Vector3, ry: float, w: float, body: String, roof: String) -> void:
		var b := Basis(Vector3.UP, ry)
		var o := b * Vector3(0, 0, 0.7)
		var bm := BoxMesh.new()
		bm.size = Vector3(w, 0.35, 1.4)
		add(bm, body, Transform3D(b, at + o))                               # floor slab
		var rail := BoxMesh.new()
		rail.size = Vector3(w, 0.9, 0.12)
		add(rail, body, Transform3D(b, at + b * Vector3(0, 0.6, 1.35)))    # front rail
		var win := BoxMesh.new()
		win.size = Vector3(w - 0.6, 1.6, 0.1)
		add(win, "shadow", Transform3D(b, at + b * Vector3(0, 1.3, 0.08))) # opening behind
		var cap := BoxMesh.new()
		cap.size = Vector3(w + 0.5, 0.25, 1.9)
		add(cap, roof, Transform3D(b, at + b * Vector3(0, 2.45, 0.7)))     # chhajja
		var dm := SphereMesh.new()
		dm.radius = w * 0.32
		dm.height = w * 0.32 * 2.4
		dm.radial_segments = 10
		dm.rings = 5
		dm.is_hemisphere = true
		add(dm, roof, Transform3D(b, at + b * Vector3(0, 2.57, 0.7)))

	func tree(pos: Vector3, s: float) -> void:
		cyl(0.18 * s, 0.3 * s, 3.0 * s, pos + Vector3(0, 1.5 * s, 0), "bark", 6)
		sphere(1.9 * s, pos + Vector3(0, 4.0 * s, 0), "leaf", 0.75, 8)
		sphere(1.3 * s, pos + Vector3(0.9 * s, 3.5 * s, 0.5 * s), "leaf", 0.8, 8)

	func lamp_post(pos: Vector3) -> void:
		cyl(0.07, 0.11, 4.2, pos + Vector3(0, 2.1, 0), "iron", 6)
		box(Vector3(0.9, 0.08, 0.08), pos + Vector3(0.35, 4.15, 0), "iron", false)
		sphere(0.2, pos + Vector3(0.75, 3.95, 0), "lamp", 1.0, 6)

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
			# Royal quadrangle (zone 6) palette
			"shadow": _mat(Color(0.10, 0.075, 0.06), 0.95),     # openings read as depth
			"brick": _mat(Color(0.64, 0.27, 0.19), 0.85),       # Sadar Manzil red brick
			"brick_dark": _mat(Color(0.48, 0.18, 0.13), 0.85),
			"alabaster": _mat(Color(0.95, 0.94, 0.90), 0.55),   # Shaukat Mahal
			"alab_trim": _mat(Color(0.80, 0.80, 0.78), 0.6),
			"ochre": _mat(Color(0.84, 0.66, 0.40), 0.85),       # Gauhar Mahal lime plaster
			"wood": _mat(Color(0.36, 0.22, 0.12), 0.75),        # jharokha timber
			"marble": _mat(Color(0.96, 0.95, 0.93), 0.35),      # Moti Masjid
			"maroon": _mat(Color(0.46, 0.13, 0.12), 0.8),       # Moti Masjid minarets
			"sandstone": _mat(Color(0.72, 0.42, 0.32), 0.85),
			"paving": _mat(Color(0.62, 0.58, 0.52), 0.95),
			"bark": _mat(Color(0.33, 0.24, 0.16), 0.95),
			"leaf": _mat(Color(0.20, 0.38, 0.15), 0.9),
			"iron": _mat(Color(0.12, 0.12, 0.13), 0.5, 0.6),
			"water": _water_mat(),
			"lamp": _lamp_mat(),
			# Chowk bazaar (zone 5): shop awnings and rolling shutters
			"cloth_red": _mat(Color(0.74, 0.14, 0.12), 0.9),
			"cloth_blue": _mat(Color(0.16, 0.34, 0.66), 0.9),
			"cloth_yellow": _mat(Color(0.90, 0.72, 0.18), 0.9),
			"cloth_green": _mat(Color(0.14, 0.50, 0.32), 0.9),
			"cloth_orange": _mat(Color(0.92, 0.48, 0.12), 0.9),
			"shutter": _mat(Color(0.46, 0.47, 0.49), 0.55, 0.4),
			# Bhopal Talkies (zone 2)
			"deco": _mat(Color(0.86, 0.80, 0.66), 0.8),
			"sign_board": _mat(Color(0.92, 0.88, 0.80), 0.6),
			"neon": _neon_mat(),
		}
		# Close-up surface detail (tools/make_facades.gd; 1 tile = 1 m, world
		# triplanar so it needs no UVs on the merged landmark meshes).
		var surf := {
			"brick": ["brick", "brick_dark"],
			"stone": ["red", "stone", "sandstone", "paving", "pink_dark"],
			"plaster": ["pink", "cream", "ochre", "alabaster", "alab_trim", "marble", "white", "maroon"],
		}
		for s in surf:
			var p := "res://assets/textures/surface_%s.png" % s
			if not ResourceLoader.exists(p):
				continue
			var tex: Texture2D = load(p)
			for key in surf[s]:
				var m: StandardMaterial3D = _lm_mats.get(key)
				if m:
					m.albedo_texture = tex
					m.uv1_triplanar = true
					m.uv1_world_triplanar = true
					m.uv1_scale = Vector3.ONE * (1.0 if s == "brick" else 0.5)
	return _lm_mats

static func _lamp_mat() -> StandardMaterial3D:
	var m := _mat(Color(1.0, 0.9, 0.7), 0.4)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.85, 0.6)
	m.emission_energy_multiplier = 0.6
	return m

# Palaces of the royal quadrangle face Iqbal Maidan, as in Bhopal.
const FACE_MAIDAN := ["sadar_manzil", "gauhar_mahal", "shaukat_mahal", "sheesh_mahal"]

static func _maidan_centre() -> Vector2:
	for l in MapData.LANDMARKS:
		if l["kind"] == "iqbal_maidan":
			return l["pos"]
	return Vector2(150, 500)

static func build_landmarks(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	parent.add_child(root)
	for l in MapData.LANDMARKS:
		var p: Vector2 = l["pos"]
		var basis := Basis(Vector3.UP, float(l["angle"]))
		var size: Vector2 = l["size"]
		var kind := String(l["kind"])
		if kind == "raja_bhoj":
			basis = Basis(Vector3.UP, atan2(0.4, -1.0)) # faces the shore + VIP Road (north-east)
		elif kind == "bhopal_talkies":
			basis = Basis(Vector3.UP, atan2(0.302, -0.953)) # front faces Hamidia Road; x along it
		elif kind == "hamidia_hospital":
			basis = Basis(Vector3.UP, 0.25) # faces Sultania Road / Medical Campus plaza
		elif kind in FACE_MAIDAN:
			# Local +Z (the facade) points at the maidan; x = the long side.
			var to_m := _maidan_centre() - p
			basis = Basis(Vector3.UP, atan2(to_m.x, to_m.y))
			size = Vector2(maxf(size.x, size.y), minf(size.x, size.y))
		else:
			# Orient so local -X ("back", the qibla wall for mosques) faces west.
			var west_local := basis.inverse() * Vector3(-1, 0, 0)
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
			"sadar_manzil": _sadar_manzil(kit, size)
			"gauhar_mahal": _gauhar_mahal(kit, size)
			"shaukat_mahal": _shaukat_mahal(kit, size)
			"sheesh_mahal": _sheesh_mahal(kit, size)
			"raja_bhoj": _statue(kit)
			"peer_gate": _peer_gate(kit, size)
			"bhopal_talkies": _bhopal_talkies(kit, size)
			"iqbal_maidan": _iqbal_maidan(kit, size)
			"hamidia_hospital": _hamidia_hospital(kit, size)
		kit.build(root, String(l["kind"]))
		if kind == "bhopal_talkies":
			_cinema_name(root, kit.xf, size)
		elif kind == "hamidia_hospital":
			_hospital_name(root, kit.xf, size)

# Taj-ul-Masajid (begun by Shah Jahan Begum; among Asia's largest mosques),
# beside Motia Talab: a pink-sandstone prayer hall on the west with a long
# arcaded facade, tall central pishtaq and three white egg-shaped domes;
# two ~18-storey octagonal pink minarets with four balconies and white marble
# cupolas; a vast courtyard ringed by arcaded cloisters with a large square
# pool; and an ornamental east gateway reached by semicircular steps.
static func _taj(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 90.0, 130.0)  # east-west (-x = west, the qibla wall)
	var d := clampf(s.y, 80.0, 110.0)  # north-south
	var py := 1.2                      # raised courtyard plinth
	k.box(Vector3(w, py, d), Vector3(0, py * 0.5, 0), "pink_dark")
	k.box(Vector3(w - 2.0, 0.06, d - 2.0), Vector3(0, py + 0.03, 0), "paving", false)
	# Prayer hall.
	var hd := 18.0
	var hl := d * 0.62
	var hx := -w * 0.5 + hd * 0.5
	var hh := 15.0
	k.box(Vector3(hd, hh, hl), Vector3(hx, py + hh * 0.5, 0), "pink")
	k.box(Vector3(hd + 0.8, 0.8, hl + 0.8), Vector3(hx, py + hh, 0), "pink_dark", false)
	var fx := hx + hd * 0.5
	k.arcade(Vector3(fx, py, 0), PI * 0.5, hl - 4.0, 11, 0.0, 3.4, 7.2)             # cusped arcade
	k.arcade(Vector3(fx, py, 0), PI * 0.5, hl - 4.0, 11, 9.0, 1.4, 2.6)             # upper openings
	k.box(Vector3(1.6, hh + 7.0, 13.0), Vector3(fx + 0.6, py + (hh + 7.0) * 0.5, 0), "pink")   # pishtaq
	k.box(Vector3(2.0, 0.6, 14.0), Vector3(fx + 0.6, py + hh + 7.0, 0), "pink_dark", false)
	k.arch(Vector3(fx + 1.45, py, 0), 8.0, 15.5, PI * 0.5)
	for side in [-1.0, 1.0]:
		k.chhatri(Vector3(fx + 0.6, py + hh + 7.3, side * 5.6), 1.0, "pink", "white")
	# Three white egg-shaped domes on drums, with gilded finials.
	k.cyl(7.0, 7.2, 3.6, Vector3(hx, py + hh + 1.8, 0), "pink", 20)
	k.dome(7.4, Vector3(hx, py + hh + 3.6, 0), "white", 1.35)
	k.finial(Vector3(hx, py + hh + 3.6 + 10.0, 0), 3.4)
	for side in [-1.0, 1.0]:
		var dz: float = side * hl * 0.3
		k.cyl(5.0, 5.2, 2.8, Vector3(hx, py + hh + 1.4, dz), "pink", 18)
		k.dome(5.4, Vector3(hx, py + hh + 2.8, dz), "white", 1.35)
		k.finial(Vector3(hx, py + hh + 2.8 + 7.3, dz), 2.6)
	# Two very tall octagonal minarets with four balconies each.
	for side in [-1.0, 1.0]:
		var mp := Vector3(hx, 0, side * (hl * 0.5 + 4.5))
		var mh := 56.0
		k.cyl(3.0, 3.6, mh, mp + Vector3(0, mh * 0.5, 0), "pink", 8, true)
		for f in [0.30, 0.52, 0.72, 0.90]:
			k.cyl(4.6, 4.0, 0.9, mp + Vector3(0, mh * f, 0), "pink_dark", 8)
			k.cyl(4.7, 4.7, 0.9, mp + Vector3(0, mh * f + 0.9, 0), "pink", 8)     # balcony parapet
		k.cyl(2.6, 2.6, 3.2, mp + Vector3(0, mh + 1.6, 0), "pink", 8)            # kiosk
		k.cyl(3.4, 3.4, 0.4, mp + Vector3(0, mh + 3.4, 0), "pink_dark", 8)       # chhajja
		k.dome(2.9, mp + Vector3(0, mh + 3.6, 0), "white", 1.4)
		k.finial(mp + Vector3(0, mh + 3.6 + 4.1, 0), 2.6)
	# Courtyard cloisters (north, south, east) — arcades facing inward.
	var cd := 7.0
	var ch := 7.5
	for side in [-1.0, 1.0]:
		var cz: float = side * (d * 0.5 - cd * 0.5)
		k.box(Vector3(w - hd, ch, cd), Vector3(hd * 0.5, py + ch * 0.5, cz), "pink")
		k.arcade(Vector3(hd * 0.5, py, cz - side * cd * 0.5), PI if side > 0.0 else 0.0, w - hd - 6.0, 14, 0.0, 2.6, 4.6) # inner (courtyard) face
		k.arcade(Vector3(hd * 0.5, py, cz + side * cd * 0.5), PI if side < 0.0 else 0.0, w - hd - 6.0, 14, 1.2, 1.2, 2.2)
		k.parapet(w - hd, cd, py + ch, "pink_dark")
		for q in [-0.25, 0.25]:
			k.chhatri(Vector3((w - hd) * q + hd * 0.5, py + ch + 0.9, cz), 1.2, "pink", "white")
	var ew := 7.0
	var gate := 16.0
	for side in [-1.0, 1.0]:
		var seg := (d - cd * 2.0 - gate) * 0.5
		var gz: float = side * (gate * 0.5 + seg * 0.5)
		k.box(Vector3(ew, ch, seg), Vector3(w * 0.5 - ew * 0.5, py + ch * 0.5, gz), "pink")
		k.arcade(Vector3(w * 0.5 - ew, py, gz), -PI * 0.5, seg - 3.0, 5, 0.0, 2.6, 4.6)
	# Ornamental east gateway with semicircular steps.
	var gh := 16.0
	k.box(Vector3(9.0, gh, gate + 6.0), Vector3(w * 0.5 - 2.5, py + gh * 0.5, 0), "pink")
	k.box(Vector3(9.6, 0.6, gate + 6.6), Vector3(w * 0.5 - 2.5, py + gh, 0), "pink_dark", false)
	k.arch(Vector3(w * 0.5 + 2.05, py, 0), 7.0, 12.5, PI * 0.5)
	k.arch(Vector3(w * 0.5 - 7.05, py, 0), 7.0, 12.5, -PI * 0.5)
	for side in [-1.0, 1.0]:
		k.chhatri(Vector3(w * 0.5 - 2.5, py + gh + 0.3, side * (gate * 0.5 + 1.5)), 1.4, "pink", "white")
	k.dome(2.6, Vector3(w * 0.5 - 2.5, py + gh + 0.3, 0), "white", 1.35)
	k.finial(Vector3(w * 0.5 - 2.5, py + gh + 0.3 + 3.5, 0), 2.0)
	k.box(Vector3(36.0, 0.05, 44.0), Vector3(w * 0.5 + 18.0, 0.02, 0), "paving", false) # forecourt to the road
	for i in 4: # semicircular steps down to the street
		var r := 12.0 - float(i) * 2.2
		k.cyl(r, r, py * float(4 - i) / 4.0, Vector3(w * 0.5 + 2.0, py * float(4 - i) / 8.0, 0), "pink_dark", 20, i == 0)
	# Large square pool (hauz) in the courtyard.
	var pool := minf(26.0, (d - cd * 2.0) * 0.5)
	var pcx := hd * 0.5 + (w - hd) * 0.05
	k.box(Vector3(pool + 2.4, 0.5, pool + 2.4), Vector3(pcx, py + 0.25, 0), "white")
	k.box(Vector3(pool, 0.06, pool), Vector3(pcx, py + 0.52, 0), "water", false)

# Moti Masjid ("Pearl Mosque", Sikandar Jahan Begum, 1860): modelled on
# Delhi's Jama Masjid at a smaller scale — a raised red-sandstone courtyard
# reached by steps from the east, a white marble prayer hall on the west with
# a tall central arch, three domes, and two slender dark-red minarets whose
# tops are gilded.
static func _moti(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x * 0.45, 40.0, 60.0)   # east-west (local x; -x = west)
	var d := clampf(s.y * 0.7, 30.0, 46.0)    # north-south
	var ph := 2.4                             # plinth height
	k.box(Vector3(w, ph, d), Vector3(0, ph * 0.5, 0), "sandstone")
	k.box(Vector3(w - 0.6, 0.08, d - 0.6), Vector3(0, ph + 0.04, 0), "paving", false)
	for i in 4: # broad east steps
		var sw := 14.0
		k.box(Vector3(1.0, ph * float(4 - i) / 4.0, sw), Vector3(w * 0.5 + 0.5 + float(i), ph * float(4 - i) / 8.0, 0), "sandstone")
	# Courtyard enclosure (north, south, east with a gateway).
	var wh := 2.6
	for side in [-1.0, 1.0]:
		k.box(Vector3(w, wh, 0.9), Vector3(0, ph + wh * 0.5, side * (d * 0.5 - 0.45)), "sandstone")
		k.box(Vector3(0.9, wh, d * 0.5 - 4.0), Vector3(w * 0.5 - 0.45, ph + wh * 0.5, side * (d * 0.25 + 2.0)), "sandstone")
		k.arcade(Vector3(0, ph, side * (d * 0.5 - 0.9)), 0.0 if side < 0 else PI, w - 6.0, 8, 0.3, 1.4, 1.9)
	k.box(Vector3(2.2, 6.5, 9.0), Vector3(w * 0.5 - 0.6, ph + 3.25, 0), "sandstone")       # east gateway
	k.arch(Vector3(w * 0.5 + 0.5, ph, 0), 3.2, 4.6, PI * 0.5)
	k.dome(1.6, Vector3(w * 0.5 - 0.6, ph + 6.5, -3.0), "marble", 1.2)
	k.dome(1.6, Vector3(w * 0.5 - 0.6, ph + 6.5, 3.0), "marble", 1.2)
	k.box(Vector3(7.0, 0.5, 5.0), Vector3(w * 0.1, ph + 0.25, 0), "marble", false)        # ablution tank
	k.box(Vector3(6.0, 0.06, 4.0), Vector3(w * 0.1, ph + 0.5, 0), "shadow", false)
	# Prayer hall.
	var hd := 12.0
	var hl := d * 0.7
	var hx := -w * 0.5 + hd * 0.5
	var hh := 9.0
	k.box(Vector3(hd, hh, hl), Vector3(hx, ph + hh * 0.5, 0), "marble")
	k.box(Vector3(hd + 0.6, 0.5, hl + 0.6), Vector3(hx, ph + hh, 0), "marble", false)
	var fx := hx + hd * 0.5
	k.box(Vector3(1.0, hh + 3.0, 7.0), Vector3(fx + 0.4, ph + (hh + 3.0) * 0.5, 0), "marble")   # central pishtaq
	k.arch(Vector3(fx + 0.9, ph, 0), 4.0, 7.6, PI * 0.5)
	for side in [-1.0, 1.0]:
		for j in 2:
			k.arch(Vector3(fx, ph, side * (6.0 + float(j) * 4.6)), 2.8, 5.4, PI * 0.5)
	for side in [-1.0, 1.0]: # small corner kiosks on the pishtaq
		k.chhatri(Vector3(fx + 0.4, ph + hh + 3.0, side * 2.8), 0.8, "marble", "gold")
	# Three domes on drums.
	k.cyl(3.6, 3.6, 2.0, Vector3(hx, ph + hh + 1.0, 0), "marble", 16)
	k.dome(3.9, Vector3(hx, ph + hh + 2.0, 0), "marble", 1.25)
	k.finial(Vector3(hx, ph + hh + 2.0 + 4.9, 0), 2.2)
	for side in [-1.0, 1.0]:
		var dz: float = side * hl * 0.3
		k.cyl(2.4, 2.4, 1.4, Vector3(hx, ph + hh + 0.7, dz), "marble", 14)
		k.dome(2.6, Vector3(hx, ph + hh + 1.4, dz), "marble", 1.25)
		k.finial(Vector3(hx, ph + hh + 1.4 + 3.3, dz), 1.6)
	# Dark-red minarets with gilded tops at the hall's front corners.
	for side in [-1.0, 1.0]:
		k.minaret(Vector3(fx + 1.2, ph, side * (hl * 0.5 + 1.2)), 25.0, 1.35, "maroon", "gold")

# Sadar Manzil (1898): the Nawabs' hall of public audience — red brick with
# cream trim, a long ground-floor arcade of tall arches, arched windows above,
# a tall central portal and corner pavilions.
static func _sadar_manzil(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 34.0, 48.0)
	var d := clampf(s.y, 20.0, 30.0)
	var fh := 4.8
	var h := fh * 2.0
	k.box(Vector3(w + 1.2, 0.8, d + 1.2), Vector3(0, 0.4, 0), "sandstone")
	k.box(Vector3(w, h, d), Vector3(0, 0.8 + h * 0.5, 0), "brick")
	for f in [1, 2]:
		k.box(Vector3(w + 0.5, 0.35, d + 0.5), Vector3(0, 0.8 + fh * float(f) - 0.1, 0), "cream", false)
	var front := Vector3(0, 0, d * 0.5)
	k.arcade(front + Vector3(0, 0.8, 0), 0.0, w - 6.0, 9, 0.0, 2.5, 3.9)
	k.arcade(front + Vector3(0, 0.8, 0), 0.0, w - 6.0, 9, fh + 0.7, 1.3, 2.5)
	k.arcade(Vector3(0, 0.8, -d * 0.5), PI, w - 6.0, 9, fh + 0.7, 1.3, 2.5)
	for side in [-1.0, 1.0]:
		k.arcade(Vector3(side * w * 0.5, 0.8, 0), side * PI * 0.5, d - 4.0, 5, 0.0, 2.3, 3.6)
		k.arcade(Vector3(side * w * 0.5, 0.8, 0), side * PI * 0.5, d - 4.0, 5, fh + 0.7, 1.2, 2.4)
	k.parapet(w, d, 0.8 + h, "cream")
	# Central portal, taller and projecting, with a grand arch.
	var pw := 10.0
	var ph := h + 4.6
	k.box(Vector3(pw, ph, 3.0), Vector3(0, 0.8 + ph * 0.5, d * 0.5 + 1.0), "brick_dark")
	k.box(Vector3(pw + 0.6, 0.4, 3.6), Vector3(0, 0.8 + ph, d * 0.5 + 1.0), "cream", false)
	k.arch(Vector3(0, 0.8, d * 0.5 + 2.5), 5.4, 8.6, 0.0)
	k.arch(Vector3(0, 0.8 + 10.0, d * 0.5 + 2.5), 2.0, 2.6, 0.0)
	k.chhatri(Vector3(-pw * 0.5 + 1.0, 0.8 + ph + 0.4, d * 0.5 + 1.0), 1.0, "cream", "cream")
	k.chhatri(Vector3(pw * 0.5 - 1.0, 0.8 + ph + 0.4, d * 0.5 + 1.0), 1.0, "cream", "cream")
	k.dome(1.8, Vector3(0, 0.8 + ph + 0.4, d * 0.5 + 1.0), "cream", 1.3)
	k.finial(Vector3(0, 0.8 + ph + 0.4 + 2.3, d * 0.5 + 1.0), 1.4)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			k.chhatri(Vector3(cx * (w * 0.5 - 1.6), 0.8 + h + 0.5, cz * (d * 0.5 - 1.6)), 1.2, "cream", "cream")

# Shaukat Mahal (1830s): white Indo-French palace at the Chowk entrance,
# designed by a Frenchman — Gothic-arched colonnade, balustraded storeys,
# corner cupola towers and a crown on the central bay.
static func _shaukat_mahal(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 30.0, 40.0)
	var d := clampf(s.y, 16.0, 22.0)
	var fh := 4.2
	var h := fh * 3.0
	k.box(Vector3(w + 1.0, 0.7, d + 1.0), Vector3(0, 0.35, 0), "stone")
	k.box(Vector3(w, h, d), Vector3(0, 0.7 + h * 0.5, 0), "alabaster")
	for f in [1, 2, 3]:
		k.box(Vector3(w + 0.6, 0.4, d + 0.6), Vector3(0, 0.7 + fh * float(f) - 0.1, 0), "alab_trim", false)
	var front := Vector3(0, 0.7, d * 0.5)
	k.arcade(front, 0.0, w - 4.0, 11, 0.0, 1.9, 3.5)          # pointed colonnade
	for f in [1, 2]:
		k.arcade(front, 0.0, w - 4.0, 11, fh * float(f) + 0.6, 1.0, 2.4)
		k.arcade(Vector3(0, 0.7, -d * 0.5), PI, w - 4.0, 11, fh * float(f) + 0.6, 1.0, 2.4)
	for side in [-1.0, 1.0]:
		for f in [0, 1, 2]:
			k.arcade(Vector3(side * w * 0.5, 0.7, 0), side * PI * 0.5, d - 4.0, 4, fh * float(f) + 0.6, 1.0, 2.4)
	# Balustrade.
	k.box(Vector3(w, 0.9, 0.3), Vector3(0, 0.7 + h + 0.45, d * 0.5 - 0.15), "alab_trim", false)
	k.box(Vector3(w, 0.9, 0.3), Vector3(0, 0.7 + h + 0.45, -d * 0.5 + 0.15), "alab_trim", false)
	# Central bay with the crown.
	var bw := 8.0
	var bh := h + 5.0
	k.box(Vector3(bw, bh, d + 1.6), Vector3(0, 0.7 + bh * 0.5, 0), "alabaster")
	k.arch(Vector3(0, 0.7, d * 0.5 + 0.8), 3.4, 6.2, 0.0)
	k.arch(Vector3(0, 0.7 + 8.0, d * 0.5 + 0.8), 2.4, 4.0, 0.0)
	k.arch(Vector3(0, 0.7 + 13.2, d * 0.5 + 0.8), 1.6, 2.6, 0.0)
	var cy := 0.7 + bh
	k.cyl(3.1, 3.3, 1.2, Vector3(0, cy + 0.6, 0), "alab_trim", 16)
	for i in 10: # crown points
		var a := TAU * float(i) / 10.0
		k.finial(Vector3(cos(a) * 3.0, cy + 1.2, sin(a) * 3.0), 2.0)
	k.dome(2.1, Vector3(0, cy + 1.2, 0), "alabaster", 1.1)
	k.finial(Vector3(0, cy + 1.2 + 2.3, 0), 1.8)
	# Corner towers with European cupolas.
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var tp := Vector3(cx * (w * 0.5), 0.7, cz * (d * 0.5))
			k.cyl(1.7, 1.9, h + 3.0, tp + Vector3(0, (h + 3.0) * 0.5, 0), "alabaster", 12, true)
			k.cyl(2.1, 2.1, 0.4, tp + Vector3(0, h + 3.2, 0), "alab_trim", 12)
			k.dome(1.75, tp + Vector3(0, h + 3.4, 0), "alab_trim", 1.1)
			k.finial(tp + Vector3(0, h + 3.4 + 1.9, 0), 1.0)

# Gauhar Mahal (Qudsia Begum, 1820): a lake-side courtyard palace in mixed
# Mughal-Rajput style — ochre lime plaster, timber jharokhas, low parapets
# and roofs sloping in towards a courtyard with a fountain.
static func _gauhar_mahal(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 32.0, 42.0)
	var d := clampf(s.y, 28.0, 36.0)
	var t := 8.0       # wing depth
	var fh := 4.5
	var h := fh * 2.0
	k.box(Vector3(w + 1.0, 0.6, d + 1.0), Vector3(0, 0.3, 0), "stone")
	# Four wings round the courtyard.
	k.box(Vector3(w, h, t), Vector3(0, 0.6 + h * 0.5, d * 0.5 - t * 0.5), "ochre")
	k.box(Vector3(w, h, t), Vector3(0, 0.6 + h * 0.5, -d * 0.5 + t * 0.5), "ochre")
	for side in [-1.0, 1.0]:
		k.box(Vector3(t, h, d - t * 2.0), Vector3(side * (w * 0.5 - t * 0.5), 0.6 + h * 0.5, 0), "ochre")
	k.box(Vector3(w + 0.4, 0.3, d + 0.4), Vector3(0, 0.6 + fh, 0), "cream", false)  # floor band (hidden inside courtyard)
	# Roofs sloping inward, behind a low parapet.
	var slope := 0.18
	for side in [-1.0, 1.0]:
		var rm := BoxMesh.new()
		rm.size = Vector3(w, 0.3, t + 0.6)
		k.add(rm, "brick_dark", Transform3D(Basis(Vector3.RIGHT, side * slope), Vector3(0, 0.6 + h + 0.25, side * (d * 0.5 - t * 0.5))))
		var rs := BoxMesh.new()
		rs.size = Vector3(t + 0.6, 0.3, d - t * 2.0)
		k.add(rs, "brick_dark", Transform3D(Basis(Vector3.FORWARD, side * slope), Vector3(side * (w * 0.5 - t * 0.5), 0.6 + h + 0.25, 0)))
	k.box(Vector3(w, 0.8, 0.3), Vector3(0, 0.6 + h + 0.4, d * 0.5 - 0.15), "cream", false)
	k.box(Vector3(w, 0.8, 0.3), Vector3(0, 0.6 + h + 0.4, -d * 0.5 + 0.15), "cream", false)
	for side in [-1.0, 1.0]:
		k.box(Vector3(0.3, 0.8, d), Vector3(side * (w * 0.5 - 0.15), 0.6 + h + 0.4, 0), "cream", false)
	# Street front: grand entrance, windows below, timber jharokhas above.
	var front := Vector3(0, 0.6, d * 0.5)
	k.box(Vector3(6.0, h + 2.2, 1.2), Vector3(0, 0.6 + (h + 2.2) * 0.5, d * 0.5 + 0.5), "ochre")
	k.arch(Vector3(0, 0.6, d * 0.5 + 1.1), 3.2, 5.0, 0.0)
	k.box(Vector3(6.6, 0.3, 1.8), Vector3(0, 0.6 + h + 2.2, d * 0.5 + 0.5), "cream", false)
	k.arcade(front, 0.0, w - 10.0, 8, 0.6, 1.0, 1.8)
	for i in 4:
		var jx := (-1.5 + float(i)) * (w - 10.0) / 4.0
		jx += signf(jx) * 3.0
		k.jharokha(Vector3(jx, 0.6 + fh + 0.5, d * 0.5), 0.0, 2.6, "wood", "ochre")
	for side in [-1.0, 1.0]:
		k.arcade(Vector3(side * w * 0.5, 0.6, 0), side * PI * 0.5, d - 4.0, 6, fh + 0.9, 1.0, 1.8)
	# Courtyard: paving, inner arcades and the fountain.
	k.box(Vector3(w - t * 2.0, 0.06, d - t * 2.0), Vector3(0, 0.63, 0), "paving", false)
	k.arcade(Vector3(0, 0.6, d * 0.5 - t), PI, w - t * 2.0 - 2.0, 6, 0.0, 2.0, 3.0)
	k.arcade(Vector3(0, 0.6, -d * 0.5 + t), 0.0, w - t * 2.0 - 2.0, 6, 0.0, 2.0, 3.0)
	k.cyl(2.4, 2.6, 0.6, Vector3(0, 0.9, 0), "sandstone", 16)
	k.cyl(2.1, 2.1, 0.1, Vector3(0, 1.21, 0), "shadow", 16)
	k.cyl(0.25, 0.35, 1.4, Vector3(0, 1.6, 0), "sandstone", 8)
	k.chhatri(Vector3(-w * 0.5 + 2.0, 0.6 + h + 0.3, d * 0.5 - 2.0), 1.1, "cream", "ochre")
	k.chhatri(Vector3(w * 0.5 - 2.0, 0.6 + h + 0.3, d * 0.5 - 2.0), 1.1, "cream", "ochre")

# Sheesh Mahal ("palace of mirrors") by the maidan: a cream two-storey
# palace with an arcaded front, parapet and a small central dome.
static func _sheesh_mahal(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 30.0, 48.0)
	var d := clampf(s.y, 20.0, 34.0)
	var fh := 4.6
	var h := fh * 2.0
	k.box(Vector3(w + 1.0, 0.7, d + 1.0), Vector3(0, 0.35, 0), "stone")
	k.box(Vector3(w, h, d), Vector3(0, 0.7 + h * 0.5, 0), "cream")
	k.box(Vector3(w + 0.5, 0.35, d + 0.5), Vector3(0, 0.7 + fh, 0), "sandstone", false)
	var front := Vector3(0, 0.7, d * 0.5)
	k.box(Vector3(w - 4.0, fh, 3.0), Vector3(0, 0.7 + fh * 0.5, d * 0.5 + 1.5), "cream")  # verandah
	k.arcade(front + Vector3(0, 0, 3.0), 0.0, w - 5.0, 10, 0.0, 2.3, 3.6)
	k.arcade(front, 0.0, w - 4.0, 10, fh + 0.7, 1.3, 2.4)
	k.arcade(Vector3(0, 0.7, -d * 0.5), PI, w - 4.0, 10, fh + 0.7, 1.3, 2.4)
	for side in [-1.0, 1.0]:
		k.arcade(Vector3(side * w * 0.5, 0.7, 0), side * PI * 0.5, d - 4.0, 6, fh + 0.7, 1.3, 2.4)
		k.arcade(Vector3(side * w * 0.5, 0.7, 0), side * PI * 0.5, d - 4.0, 6, 0.6, 1.6, 2.8)
	k.parapet(w, d, 0.7 + h, "sandstone")
	k.cyl(3.2, 3.2, 1.6, Vector3(0, 0.7 + h + 0.8, 0), "cream", 16)
	k.dome(3.4, Vector3(0, 0.7 + h + 1.6, 0), "cream", 1.1)
	k.finial(Vector3(0, 0.7 + h + 1.6 + 3.7, 0), 1.8)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			k.chhatri(Vector3(cx * (w * 0.5 - 1.5), 0.7 + h + 0.5, cz * (d * 0.5 - 1.5)), 1.0, "sandstone", "cream")

# Iqbal Maidan (old Khirniwala Maidan): the open ground at the heart of the
# royal quadrangle — lawn, paved promenade, shade trees, lamp posts and a
# small stage at the east end.
static func _iqbal_maidan(k: Kit, s: Vector2) -> void:
	var L := s.x
	var W := s.y
	k.box(Vector3(L, 0.04, W), Vector3(0, -0.015, 0), "grass", false)
	var pw := 2.6
	for side in [-1.0, 1.0]:
		k.box(Vector3(L, 0.05, pw), Vector3(0, 0.0, side * (W * 0.5 - pw * 0.5)), "paving", false)
		k.box(Vector3(pw, 0.05, W - pw * 2.0), Vector3(side * (L * 0.5 - pw * 0.5), 0.0, 0), "paving", false)
	k.box(Vector3(L - pw * 2.0, 0.045, 2.0), Vector3(0, 0.0, 0), "paving", false)      # centre walk
	var n := int(L / 16.0)
	for i in n:
		var x := -L * 0.5 + 8.0 + float(i) * (L - 16.0) / maxf(1.0, float(n - 1))
		for side in [-1.0, 1.0]:
			k.tree(Vector3(x, 0, side * (W * 0.5 - 5.5)), 1.05 + 0.15 * float((i + int(side)) % 3))
			k.lamp_post(Vector3(x + 8.0 if x + 8.0 < L * 0.5 - 4.0 else x - 8.0, 0, side * (W * 0.5 - 1.3)))
	# Stage (chabutra) at the east end.
	k.box(Vector3(6.0, 1.0, 10.0), Vector3(L * 0.5 - 8.0, 0.5, 0), "sandstone")
	k.box(Vector3(1.0, 0.5, 4.0), Vector3(L * 0.5 - 11.5, 0.25, 0), "sandstone")

# Jama Masjid (Qudsia Begum, 1830s) in the Chowk: the mosque stands on a high
# plinth whose outer walls are bazaar shops, with streets running round it. A
# broad stair on the east climbs through a gateway to the courtyard and its
# ablution tank; the red-sandstone prayer hall on the west has a cusped
# arcade, a tall central arch and three white domes, flanked by two squat
# minarets crowned with gold spikes. Proportions are approximate.
static func _jama(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x - 4.0, 46.0, 66.0)   # east-west (local x; -x = west)
	var d := clampf(s.y - 4.0, 36.0, 48.0)   # north-south
	var ph := 3.6                            # plinth = one storey of shops
	k.box(Vector3(w, ph, d), Vector3(0, ph * 0.5, 0), "sandstone")
	k.box(Vector3(w + 0.7, 0.4, d + 0.7), Vector3(0, ph - 0.1, 0), "cream", false)   # cornice
	k.box(Vector3(w - 0.4, 0.06, d - 0.4), Vector3(0, ph + 0.03, 0), "paving", false)
	var sw := 12.0                           # east stair width
	k.box(Vector3(w + 12.0 + 7.2, 0.05, d + 12.0), Vector3(3.6, 0.025, 0), "paving", false) # paved apron round the plinth
	# Shops in all four plinth walls (gaps where the stairs come down).
	_shop_bays(k, Vector3(w * 0.5, 0, 0), PI * 0.5, d, sw * 0.5 + 0.6, ph)
	_shop_bays(k, Vector3(-w * 0.5, 0, 0), -PI * 0.5, d, 0.0, ph)
	_shop_bays(k, Vector3(0, 0, d * 0.5), 0.0, w, 3.4, ph)
	_shop_bays(k, Vector3(0, 0, -d * 0.5), PI, w, 3.4, ph)
	_stair(k, Vector3(w * 0.5, 0, 0), PI * 0.5, sw, ph, "sandstone")
	_stair(k, Vector3(w * 0.25, 0, d * 0.5), 0.0, 5.0, ph, "sandstone")
	_stair(k, Vector3(w * 0.25, 0, -d * 0.5), PI, 5.0, ph, "sandstone")
	# Courtyard enclosure: arcaded screen walls, with doorways over the side
	# stairs and the gateway over the east stair.
	var top := ph + 0.06
	var wh := 3.2
	var gx := w * 0.5 - 2.5   # east gateway centre (x)
	var gw := 6.0             # its opening
	var dx := w * 0.25        # side doorways (x)
	for side in [-1.0, 1.0]:
		var z: float = side * (d * 0.5 - 0.5)
		for span in [Vector2(-w * 0.5 + 1.0, dx - 2.2), Vector2(dx + 2.2, w * 0.5 - 1.0)]:
			var L: float = span.y - span.x
			var cx: float = (span.x + span.y) * 0.5
			k.box(Vector3(L, wh, 0.9), Vector3(cx, top + wh * 0.5, z), "red")
			k.box(Vector3(L + 0.3, 0.3, 1.3), Vector3(cx, top + wh + 0.15, z), "cream", false)
			k.arcade(Vector3(cx, top, z - side * 0.45), PI if side > 0.0 else 0.0, L - 2.0, maxi(1, int(L / 3.6)), 0.0, 1.6, 2.4)
		for px in [-1.0, 1.0]: # doorway piers + hood
			k.box(Vector3(0.8, wh + 1.2, 1.4), Vector3(dx + px * 2.2, top + (wh + 1.2) * 0.5, z), "red")
		k.box(Vector3(5.2, 0.9, 1.4), Vector3(dx, top + wh + 0.75, z), "red", false)
		k.box(Vector3(5.6, 0.25, 2.0), Vector3(dx, top + wh + 1.3, z), "cream", false)
		var e0 := gw * 0.5 + 3.0
		var seg := d * 0.5 - 1.0 - e0
		k.box(Vector3(0.9, wh, seg), Vector3(w * 0.5 - 0.5, top + wh * 0.5, side * (e0 + seg * 0.5)), "red")
		k.box(Vector3(1.3, 0.3, seg + 0.3), Vector3(w * 0.5 - 0.5, top + wh + 0.15, side * (e0 + seg * 0.5)), "cream", false)
	# East gateway over the stair: two piers, a lintel, chhatris and a dome.
	var gh := 7.0
	for side in [-1.0, 1.0]:
		k.box(Vector3(5.0, gh + 2.6, 3.0), Vector3(gx, top + (gh + 2.6) * 0.5, side * (gw * 0.5 + 1.5)), "red")
		k.arch(Vector3(gx + 2.5, top + 1.0, side * (gw * 0.5 + 1.5)), 1.4, 4.0, PI * 0.5)       # niches
		k.chhatri(Vector3(gx, top + gh + 2.9, side * (gw * 0.5 + 1.5)), 1.1, "cream", "white")
		k.cyl(0.35, 0.45, gh + 3.6, Vector3(gx + 2.6, top + (gh + 3.6) * 0.5, side * (gw * 0.5 + 2.9)), "cream", 8) # corner turrets
		k.finial(Vector3(gx + 2.6, top + gh + 3.6, side * (gw * 0.5 + 2.9)), 1.2)
	k.box(Vector3(5.0, 2.6, gw + 0.2), Vector3(gx, top + gh + 1.3, 0), "red")
	k.box(Vector3(5.2, 0.25, gw + 0.4), Vector3(gx, top + gh - 0.12, 0), "cream", false)
	k.box(Vector3(5.6, 0.35, gw + 6.8), Vector3(gx, top + gh + 2.6, 0), "cream", false)
	k.dome(2.2, Vector3(gx, top + gh + 2.8, 0), "white", 1.3)
	k.finial(Vector3(gx, top + gh + 2.8 + 2.9, 0), 1.6)
	# Prayer hall on the west.
	var hd := 14.0
	var hl := minf(d * 0.78, d - 4.0)
	var hx := -w * 0.5 + hd * 0.5 + 0.6
	var hh := 10.0
	k.box(Vector3(hd, hh, hl), Vector3(hx, top + hh * 0.5, 0), "red")
	k.box(Vector3(hd + 0.8, 0.45, hl + 0.8), Vector3(hx, top + hh, 0), "cream", false)
	k.box(Vector3(hd + 0.3, 0.3, hl + 0.3), Vector3(hx, top + 5.0, 0), "cream", false)
	var fx := hx + hd * 0.5
	k.arcade(Vector3(fx, top, 0), PI * 0.5, hl - 4.0, 7, 0.0, 3.0, 6.4)
	for i in int(hl / 1.6): # kangura battlements along the front
		k.box(Vector3(0.4, 0.7, 0.8), Vector3(fx - 0.1, top + hh + 0.8, -hl * 0.5 + 0.8 + float(i) * 1.6), "cream", false)
	k.box(Vector3(1.4, hh + 4.0, 10.0), Vector3(fx + 0.5, top + (hh + 4.0) * 0.5, 0), "red")   # pishtaq
	k.box(Vector3(1.8, 0.5, 10.6), Vector3(fx + 0.5, top + hh + 4.0, 0), "cream", false)
	k.box(Vector3(0.12, hh + 2.6, 7.6), Vector3(fx + 1.2, top + (hh + 2.6) * 0.5, 0), "cream", false) # frame
	k.arch(Vector3(fx + 1.27, top, 0), 6.0, 11.0, PI * 0.5)
	for side in [-1.0, 1.0]:
		k.chhatri(Vector3(fx + 0.5, top + hh + 4.25, side * 4.2), 0.8, "cream", "gold")
	k.cyl(5.0, 5.2, 2.6, Vector3(hx, top + hh + 1.3, 0), "red", 20)
	k.cyl(5.5, 5.5, 0.35, Vector3(hx, top + hh + 2.6, 0), "cream", 20)
	k.dome(5.4, Vector3(hx, top + hh + 2.6, 0), "white", 1.3)
	k.finial(Vector3(hx, top + hh + 2.6 + 7.0, 0), 3.0)
	for side in [-1.0, 1.0]:
		var dz: float = side * hl * 0.31
		k.cyl(3.4, 3.6, 1.8, Vector3(hx, top + hh + 0.9, dz), "red", 16)
		k.dome(3.7, Vector3(hx, top + hh + 1.8, dz), "white", 1.3)
		k.finial(Vector3(hx, top + hh + 1.8 + 4.8, dz), 2.2)
	# Two squat octagonal minarets with gold spikes at the hall's front corners.
	for side in [-1.0, 1.0]:
		var mp := Vector3(fx + 1.4, top, side * (hl * 0.5 + 1.6))
		var mh := 20.0
		k.cyl(1.6, 2.1, mh, mp + Vector3(0, mh * 0.5, 0), "red", 8, true)
		for f in [0.45, 0.78]:
			k.cyl(2.7, 2.3, 0.6, mp + Vector3(0, mh * f, 0), "cream", 8)
			k.cyl(2.75, 2.75, 0.7, mp + Vector3(0, mh * f + 0.65, 0), "red", 8)
		for i in 8: # open kiosk
			var a := TAU * float(i) / 8.0
			k.box(Vector3(0.25, 2.4, 0.25), mp + Vector3(cos(a) * 1.4, mh + 1.2, sin(a) * 1.4), "cream", false)
		k.cyl(2.2, 2.2, 0.35, mp + Vector3(0, mh + 2.55, 0), "cream", 8)
		k.cyl(0.0, 1.5, 5.5, mp + Vector3(0, mh + 2.7 + 2.75, 0), "gold", 8)  # the gold spike
		k.sphere(0.35, mp + Vector3(0, mh + 2.7 + 5.7, 0), "gold", 1.0, 8)
	# Ablution tank in the courtyard.
	var tx := (fx + gx) * 0.5
	k.box(Vector3(9.0, 0.55, 6.5), Vector3(tx, top + 0.27, 0), "marble")
	k.box(Vector3(8.0, 0.06, 5.5), Vector3(tx, top + 0.57, 0), "water", false)

# Row of shop bays along a plinth wall (outward rotation ry, centre `face` at
# ground level): dark openings, some with rolling shutters down, coloured cloth
# awnings and stone pilasters. Leaves a 2*gap metre opening in the middle.
static func _shop_bays(k: Kit, face: Vector3, ry: float, length: float, gap: float, ph: float) -> void:
	var b := Basis(Vector3.UP, ry)
	var along := b * Vector3(1, 0, 0)
	var bay := 3.4
	var n := int((length - 1.0) / bay)
	var cloth := ["cloth_red", "cloth_blue", "cloth_yellow", "cloth_green", "cloth_orange"]
	for i in n:
		var t := (float(i) + 0.5) * bay - float(n) * bay * 0.5
		if absf(t) < gap + bay * 0.5 - 0.2:
			continue
		var c := face + along * t
		var hv := absi(int(face.x * 7.0 + face.z * 13.0) + i * 31)
		var op := BoxMesh.new()
		op.size = Vector3(bay - 0.7, 2.6, 0.1)
		k.add(op, "shadow", Transform3D(b, c + Vector3(0, 1.3, 0) + b * Vector3(0, 0, 0.06)))
		if hv % 3 == 0: # shutter down
			var sh := BoxMesh.new()
			sh.size = Vector3(bay - 0.8, 2.5, 0.08)
			k.add(sh, "shutter", Transform3D(b, c + Vector3(0, 1.25, 0) + b * Vector3(0, 0, 0.13)))
		var aw := BoxMesh.new()
		aw.size = Vector3(bay - 0.3, 0.06, 1.3)
		k.add(aw, cloth[hv % cloth.size()], Transform3D(b * Basis(Vector3.RIGHT, 0.32), c + Vector3(0, 2.75, 0) + b * Vector3(0, 0, 0.62)))
		var pil := BoxMesh.new()
		pil.size = Vector3(0.45, ph - 0.3, 0.3)
		k.add(pil, "stone", Transform3D(b, c + along * (bay * 0.5) + Vector3(0, (ph - 0.3) * 0.5, 0) + b * Vector3(0, 0, 0.1)))

# Straight stair down from a raised edge (outward rotation ry; `edge` = top
# edge centre at ground level), with a hidden ramp collider so characters
# walk up it smoothly.
static func _stair(k: Kit, edge: Vector3, ry: float, width: float, rise: float, key: String) -> void:
	var n := int(ceil(rise / 0.3))
	var sr := rise / float(n)
	var tread := 0.6
	var b := Basis(Vector3.UP, ry)
	for i in n:
		var h := rise - float(i) * sr
		var bm := BoxMesh.new()
		bm.size = Vector3(width, h, tread)
		k.add(bm, key, Transform3D(b, edge + b * Vector3(0, h * 0.5, tread * (float(i) + 0.5))))
	var run := tread * float(n)
	var rb := b * Basis(Vector3.RIGHT, atan2(rise, run))
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.3, sqrt(run * run + rise * rise))
	k.shapes.append([bs, Transform3D(rb, edge + b * Vector3(0, rise * 0.5, run * 0.5) - rb * Vector3(0, 0.15, 0))])

# Peer Gate: an old-city darwaza straddling the road (passage along local x):
# weathered lime-plastered stone, a pointed arch tall enough for trucks,
# niches on the piers, a jharokha over the arch on each face, battlements,
# and octagonal bastions with chhatris either side. Generic design (the real
# gate's appearance is undocumented in our sources).
static func _peer_gate(k: Kit, _s: Vector2) -> void:
	var dp := 7.0             # depth along the road
	var ow := 7.0             # opening width
	var oh := 5.6             # straight part of the opening
	var gh := 11.0            # gate height
	var pw := 4.5             # pier width
	var pz := ow * 0.5 + pw * 0.5
	for side in [-1.0, 1.0]:
		k.box(Vector3(dp, gh, pw), Vector3(0, gh * 0.5, side * pz), "stone")
		for fx in [-1.0, 1.0]: # niches on both faces
			k.arch(Vector3(fx * dp * 0.5, 1.2, side * pz), 1.6, 3.4, fx * PI * 0.5)
			k.arch(Vector3(fx * dp * 0.5, 6.4, side * pz), 1.2, 2.2, fx * PI * 0.5)
		# Corbelled pointed arch head.
		for i in 4:
			var cw := 0.55 * float(i + 1)
			k.box(Vector3(dp, 0.55, cw), Vector3(0, oh + 0.275 + 0.55 * float(i), side * (ow * 0.5 - cw * 0.5)), "stone", false)
	var ly := oh + 2.2
	k.box(Vector3(dp, gh - ly, ow), Vector3(0, ly + (gh - ly) * 0.5, 0), "stone")
	for fx in [-1.0, 1.0]:
		var f: float = fx * (dp * 0.5 + 0.05)
		k.box(Vector3(0.12, oh + 2.6, 0.5), Vector3(f, (oh + 2.6) * 0.5, ow * 0.5 + 0.25), "cream", false)   # arch frame
		k.box(Vector3(0.12, oh + 2.6, 0.5), Vector3(f, (oh + 2.6) * 0.5, -ow * 0.5 - 0.25), "cream", false)
		k.box(Vector3(0.12, 0.5, ow + 1.0), Vector3(f, oh + 2.45, 0), "cream", false)
		k.jharokha(Vector3(fx * dp * 0.5, ly + 0.6, 0), fx * PI * 0.5, 3.0, "sandstone", "cream")
	k.box(Vector3(dp + 0.6, 0.4, ow + pw * 2.0 + 0.6), Vector3(0, gh, 0), "cream", false)  # cornice
	var span := ow + pw * 2.0
	for i in int(span / 1.5): # merlons along both faces
		var z: float = -span * 0.5 + 0.75 + float(i) * 1.5
		for fx in [-1.0, 1.0]:
			k.box(Vector3(0.45, 0.9, 0.75), Vector3(fx * (dp * 0.5 - 0.2), gh + 0.65, z), "stone", false)
	k.chhatri(Vector3(0, gh + 0.2, 0), 1.3, "cream", "cream")
	# Octagonal bastions.
	var tz := span * 0.5 + 2.2
	var th := gh + 2.0
	for side in [-1.0, 1.0]:
		var tp := Vector3(0, 0, side * tz)
		k.cyl(2.4, 2.9, th, tp + Vector3(0, th * 0.5, 0), "stone", 8, true)
		k.cyl(2.9, 2.9, 0.4, tp + Vector3(0, th, 0), "cream", 8)
		for i in 8:
			var a := TAU * (float(i) + 0.5) / 8.0
			k.box(Vector3(0.5, 0.8, 0.9), tp + Vector3(cos(a) * 2.6, th + 0.6, sin(a) * 2.6), "stone", false, -a)
			if i % 2 == 0:
				k.box(Vector3(0.12, 1.0, 0.3), tp + Vector3(cos(a) * 2.75, 4.5, sin(a) * 2.75), "shadow", false, -a + PI * 0.5)
		k.chhatri(tp + Vector3(0, th + 0.2, 0), 1.1, "cream", "cream")

# Bhopal Talkies: a mid-century single-screen picture house fronting Hamidia
# Road (local +z = the road): cream auditorium, a taller foyer front with a
# vertical fin, a lit name sign, a marquee canopy over the doors, film-poster
# hoardings and ticket windows, and a paved forecourt. Generic design.
static func _bhopal_talkies(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x - 4.0, 26.0, 32.0)
	var d := clampf(s.y - 8.0, 18.0, 24.0)
	var ah := 11.0
	k.box(Vector3(w, ah, d), Vector3(0, ah * 0.5, -2.0), "cream")                     # auditorium
	k.box(Vector3(w + 0.4, 0.5, d + 0.4), Vector3(0, ah + 0.25, -2.0), "alab_trim", false)
	for side in [-1.0, 1.0]: # side exits + vents
		k.arcade(Vector3(side * w * 0.5, 0, -2.0), side * PI * 0.5, d - 6.0, 3, 0.0, 1.6, 2.4)
		k.arcade(Vector3(side * w * 0.5, 0, -2.0), side * PI * 0.5, d - 6.0, 5, 8.0, 0.8, 1.0)
	# Foyer front block.
	var fd := 6.0
	var fh := 13.0
	var fz := d * 0.5 - 2.0 + fd * 0.5
	k.box(Vector3(w + 2.0, fh, fd), Vector3(0, fh * 0.5, fz), "deco")
	var front := fz + fd * 0.5
	for y in [4.6, 9.0]: # horizontal deco bands
		k.box(Vector3(w + 2.3, 0.35, 0.3), Vector3(0, y, front + 0.1), "alab_trim", false)
	k.box(Vector3(w + 2.6, 0.6, fd + 0.6), Vector3(0, fh + 0.3, fz), "alab_trim", false)
	# Vertical fin with the name running down it.
	k.box(Vector3(2.4, fh + 6.0, 1.2), Vector3(0, (fh + 6.0) * 0.5, front + 0.6), "alab_trim")
	k.box(Vector3(1.7, fh + 3.5, 0.12), Vector3(0, (fh + 3.5) * 0.5 + 2.2, front + 1.25), "neon", false)
	# Name sign across the front, above the canopy.
	k.box(Vector3(w * 0.38, 1.8, 0.2), Vector3(-w * 0.27, 7.4, front + 0.15), "sign_board", false)
	k.box(Vector3(w * 0.38, 1.8, 0.2), Vector3(w * 0.27, 7.4, front + 0.15), "sign_board", false)
	# Marquee canopy with lights underneath.
	k.box(Vector3(w - 2.0, 0.4, 4.0), Vector3(0, 4.0, front + 2.0), "alab_trim", false)
	k.box(Vector3(w - 2.0, 0.6, 0.15), Vector3(0, 4.3, front + 4.0), "cloth_red", false)
	for i in 9:
		k.box(Vector3(0.35, 0.08, 0.35), Vector3(-(w - 4.0) * 0.5 + float(i) * (w - 4.0) / 8.0, 3.78, front + 3.2), "lamp", false)
	# Doors and ticket windows.
	for i in 4:
		var dx := (-1.5 + float(i)) * 3.0
		k.box(Vector3(2.2, 2.9, 0.1), Vector3(dx, 1.45, front + 0.06), "shadow", false)
	for side in [-1.0, 1.0]:
		for j in 2:
			var tx: float = side * (w * 0.5 - 1.2 - float(j) * 1.6)
			k.box(Vector3(0.9, 0.7, 0.1), Vector3(tx, 1.6, front + 0.06), "shadow", false)
			k.box(Vector3(1.2, 0.12, 0.4), Vector3(tx, 1.2, front + 0.2), "alab_trim", false)
	# Film-poster hoardings either side of the fin.
	var posters := ["cloth_red", "cloth_blue", "cloth_yellow", "cloth_green"]
	for i in 4:
		var px := (-1.5 + float(i)) * (w * 0.22)
		px += signf(px) * 1.2
		k.box(Vector3(w * 0.17 + 0.3, 3.6, 0.15), Vector3(px, 11.0, front + 0.12), "iron", false)
		k.box(Vector3(w * 0.17, 3.3, 0.1), Vector3(px, 11.0, front + 0.22), posters[i], false)
	k.box(Vector3(w + 6.0, 0.05, 14.0), Vector3(0, 0.025, front + 7.0), "paving", false) # forecourt

# Raja Bhoj statue (2011): a 32 ft (~10 m) figure of the king standing with a
# sword, raised on a pillar over a round bastion (burj) of the old fort wall
# at the VIP Road corner of the Upper Lake, floodlit at night. The figure is
# built from simple solids, so its pose and dress are approximate.
static func _statue(k: Kit) -> void:
	# Burj rising from the lake: battered round wall, arrow slits, crenellations.
	var bt := 4.6                                   # top of the bastion
	k.cyl(7.2, 8.2, bt + 1.5, Vector3(0, (bt - 1.5) * 0.5, 0), "sandstone", 20, true)
	k.cyl(7.6, 7.6, 0.35, Vector3(0, bt - 0.1, 0), "stone", 20)
	for i in 16:
		var a := TAU * float(i) / 16.0
		var o := Vector3(cos(a), 0, sin(a))
		k.box(Vector3(1.2, 0.9, 0.5), o * 7.3 + Vector3(0, bt + 0.45, 0), "sandstone", false, -a + PI * 0.5)
		if i % 2 == 0:
			k.box(Vector3(0.35, 1.2, 0.12), o * 7.75 + Vector3(0, 2.2, 0), "shadow", false, -a + PI * 0.5)
	k.cyl(7.0, 7.0, 0.06, Vector3(0, bt + 0.03, 0), "paving", 20)
	# Stepped pedestal.
	k.box(Vector3(6.0, 0.6, 6.0), Vector3(0, bt + 0.3, 0), "stone")
	k.box(Vector3(5.0, 0.6, 5.0), Vector3(0, bt + 0.9, 0), "stone")
	var sh := 4.4
	k.box(Vector3(3.6, sh, 3.6), Vector3(0, bt + 1.2 + sh * 0.5, 0), "red")
	for f in 4: # inscription panels
		var ry := float(f) * PI * 0.5
		k.box(Vector3(2.2, 1.6, 0.06), Vector3(0, bt + 1.2 + sh * 0.55, 0) + Basis(Vector3.UP, ry) * Vector3(0, 0, 1.83), "bronze", false, ry)
	var top := bt + 1.2 + sh
	k.box(Vector3(4.2, 0.45, 4.2), Vector3(0, top + 0.22, 0), "cream", false)
	top += 0.45
	# Floodlights at the pedestal corners.
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			k.box(Vector3(0.5, 0.35, 0.5), Vector3(cx * 2.7, bt + 1.38, cz * 2.7), "lamp", false)
	# The king (~10 m), facing the city (+z local is turned by the caller).
	var b := top
	for sx in [-1.0, 1.0]: # legs in fitted trousers + feet
		k.cyl(0.42, 0.52, 3.6, Vector3(sx * 0.55, b + 1.8, 0), "bronze", 10)
		k.box(Vector3(0.6, 0.35, 1.1), Vector3(sx * 0.55, b + 0.17, 0.2), "bronze", false)
	k.cyl(1.05, 1.55, 2.4, Vector3(0, b + 3.6, 0), "bronze", 14)        # flared angarkha skirt
	k.cyl(1.0, 1.1, 0.35, Vector3(0, b + 4.85, 0), "gold", 14)          # waist sash
	k.cyl(1.25, 0.95, 2.6, Vector3(0, b + 6.2, 0), "bronze", 14)        # chest
	k.box(Vector3(2.9, 0.7, 1.2), Vector3(0, b + 7.25, 0), "bronze", false)   # shoulders
	k.cyl(0.32, 0.38, 0.6, Vector3(0, b + 7.8, 0), "bronze", 8)         # neck
	k.sphere(0.62, Vector3(0, b + 8.45, 0.05), "bronze", 1.15, 12)      # head
	k.cyl(0.55, 0.66, 0.75, Vector3(0, b + 9.15, 0), "gold", 12)        # crown (mukut)
	k.cyl(0.0, 0.3, 0.7, Vector3(0, b + 9.85, 0), "gold", 8)
	var cape := BoxMesh.new()                                         # cape down the back
	cape.size = Vector3(2.4, 5.4, 0.15)
	k.add(cape, "bronze", Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, b + 4.9, -0.95)))
	# Left arm resting on the hip; right arm raised holding the sword aloft.
	var la := CylinderMesh.new()
	la.top_radius = 0.28
	la.bottom_radius = 0.24
	la.height = 2.6
	la.radial_segments = 8
	k.add(la, "bronze", Transform3D(Basis(Vector3(0, 0, 1), 0.35), Vector3(1.75, b + 6.0, 0)))
	var ra := CylinderMesh.new()
	ra.top_radius = 0.24
	ra.bottom_radius = 0.28
	ra.height = 2.8
	ra.radial_segments = 8
	k.add(ra, "bronze", Transform3D(Basis(Vector3(0, 0, 1), 0.45) * Basis(Vector3.RIGHT, 0.25), Vector3(-1.95, b + 8.1, 0.3)))
	var hand := Vector3(-2.55, b + 9.3, 0.62) # facing +z, the right hand is on -x
	k.sphere(0.3, hand, "bronze", 1.0, 8)
	k.box(Vector3(0.9, 0.14, 0.2), hand + Vector3(0, 0.22, 0), "gold", false)   # cross-guard
	k.box(Vector3(0.16, 3.4, 0.06), hand + Vector3(0, 1.98, 0), "iron", false)  # blade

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

static func _water_mat() -> StandardMaterial3D:
	var m := _mat(Color(0.16, 0.36, 0.42), 0.08, 0.2)
	m.metallic_specular = 0.8
	return m

static func _neon_mat() -> StandardMaterial3D:
	var m := _mat(Color(0.95, 0.25, 0.30), 0.4)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.25, 0.32)
	m.emission_energy_multiplier = 0.8
	return m

# "BHOPAL" / "TALKIES" lettering on the cinema's two sign boards (positions
# match _bhopal_talkies).
static func _cinema_name(parent: Node3D, xf: Transform3D, s: Vector2) -> void:
	var w := clampf(s.x - 4.0, 26.0, 32.0)
	var d := clampf(s.y - 8.0, 18.0, 24.0)
	var front := d * 0.5 + 4.0
	for pair in [["BHOPAL", -w * 0.27], ["TALKIES", w * 0.27]]:
		var lb := Label3D.new()
		lb.name = "CinemaSign_" + String(pair[0])
		lb.text = String(pair[0])
		lb.font_size = 96
		lb.pixel_size = 0.013
		lb.outline_size = 0
		lb.modulate = Color(0.62, 0.08, 0.08)
		lb.double_sided = false
		lb.shaded = true
		parent.add_child(lb)
		lb.transform = xf * Transform3D(Basis(), Vector3(float(pair[1]), 7.4, front + 0.27))

# Hamidia Hospital & Gandhi Medical College main block: cream clinical wing,
# ground colonnade, framed glass ward windows, ambulance portico & signage.
static func _hamidia_hospital(k: Kit, s: Vector2) -> void:
	var w := clampf(s.x, 42.0, 56.0)
	var d := clampf(s.y, 24.0, 34.0)
	var h := 12.6 # 3 clinical storeys
	var fz := d * 0.5
	k.box(Vector3(w + 5.0, 0.35, d + 7.5), Vector3(0, 0.175, 1.2), "paving")
	k.box(Vector3(w, h, d), Vector3(0, 0.35 + h * 0.5, 0), "alabaster")
	# Ground plinth band, storey stringcourses, and stepped rooftop parapet
	k.box(Vector3(w + 0.5, 0.9, d + 0.5), Vector3(0, 0.8, 0), "stone", false)
	k.box(Vector3(w + 0.45, 0.32, d + 0.45), Vector3(0, 4.1, 0), "alab_trim", false)
	k.box(Vector3(w + 0.45, 0.32, d + 0.45), Vector3(0, 8.2, 0), "alab_trim", false)
	k.box(Vector3(w + 0.7, 0.7, d + 0.7), Vector3(0, 0.35 + h + 0.1, 0), "stone", false)
	# Framed recessed ward windows with horizontal stone sills & vertical mullions
	for sy in [5.85, 9.85]:
		for wx in [-w * 0.36, -w * 0.21, w * 0.21, w * 0.36]:
			k.box(Vector3(4.8, 2.05, 0.16), Vector3(wx, sy, fz + 0.04), "alab_trim", false)
			k.box(Vector3(4.4, 1.65, 0.20), Vector3(wx, sy, fz + 0.07), "shadow", false)
			k.box(Vector3(4.4, 0.48, 0.22), Vector3(wx, sy + 0.56, fz + 0.08), "cloth_blue", false)
			k.box(Vector3(0.14, 1.68, 0.24), Vector3(wx, sy, fz + 0.09), "cream", false)
			k.box(Vector3(5.0, 0.16, 0.34), Vector3(wx, sy - 1.05, fz + 0.12), "stone", false)
	# Ground-floor clinical arcade columns
	for gx in [-w * 0.36, -w * 0.22, w * 0.22, w * 0.36]:
		k.box(Vector3(0.55, 3.6, 0.55), Vector3(gx, 2.15, fz + 0.35), "alab_trim")
		k.box(Vector3(3.4, 1.85, 0.16), Vector3(gx, 2.4, fz + 0.05), "shadow", false)
	# Emergency Ambulance Portico at front center with elevated fascia board
	var pw := 16.0
	var pd := 5.6
	k.box(Vector3(pw, 0.65, pd), Vector3(0, 4.35, fz + pd * 0.5), "alab_trim")
	k.box(Vector3(pw + 0.4, 0.26, pd + 0.4), Vector3(0, 4.75, fz + pd * 0.5), "stone", false)
	for px in [-pw * 0.44, pw * 0.44]:
		k.box(Vector3(0.75, 4.1, 0.75), Vector3(px, 2.35, fz + pd - 0.55), "stone")
	# Sign fascia + bold Medical Red Cross pediment
	k.box(Vector3(pw - 0.4, 1.9, 0.26), Vector3(0, 5.7, fz + pd - 0.12), "sign_board", false)
	k.box(Vector3(3.0, 3.0, 0.18), Vector3(0, 9.8, fz + 0.12), "sign_board", false)
	k.box(Vector3(2.1, 0.68, 0.26), Vector3(0, 9.8, fz + 0.16), "cloth_red", false)
	k.box(Vector3(0.68, 2.1, 0.26), Vector3(0, 9.8, fz + 0.16), "cloth_red", false)
	# Double glass hospital lobby doors
	k.box(Vector3(5.0, 3.4, 0.20), Vector3(0, 2.05, fz + 0.05), "shadow")
	k.box(Vector3(0.20, 3.4, 0.24), Vector3(0, 2.05, fz + 0.07), "iron", false)
	# Roof stair tower & water tanks
	k.box(Vector3(8.5, 3.2, 6.2), Vector3(-w * 0.25, 0.35 + h + 1.6, -d * 0.2), "cream")
	k.box(Vector3(2.8, 1.6, 2.8), Vector3(w * 0.25, 0.35 + h + 0.8, 0), "stone")

static func _hospital_name(parent: Node3D, xf: Transform3D, s: Vector2) -> void:
	var d := clampf(s.y, 24.0, 34.0)
	var lb := Label3D.new()
	lb.name = "HamidiaHospitalSign"
	lb.text = "HAMIDIA HOSPITAL\nEMERGENCY  24x7"
	lb.font_size = 50
	lb.pixel_size = 0.012
	lb.line_spacing = 4.0
	lb.outline_size = 3
	lb.outline_modulate = Color.WHITE
	lb.modulate = Color(0.82, 0.08, 0.10)
	lb.double_sided = false
	lb.shaded = false
	parent.add_child(lb)
	lb.transform = xf * Transform3D(Basis(), Vector3(0.0, 5.72, d * 0.5 + 5.65))
