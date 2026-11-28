extends RefCounted
class_name EnterableBuildings

# Turns the solid OSM building blocks from bhopal_real_map.glb into hollow,
# enterable buildings (PUBG-style): four walls with a doorway, an interior
# room with a ceiling, a roof, and a loot spawn point inside.
#
# Only roughly rectangular, low/mid-rise footprints are converted; tall or
# irregular ones stay solid. Each converted building is ONE MeshInstance3D
# (exterior facade surface + interior plaster surface), so draw calls stay
# the same as the original block, and collision is a few BoxShape3Ds.
#
# Must run BEFORE trimesh collisions are generated and BEFORE the navmesh is
# baked (so bots can path through doorways).

const WALL_T := 0.3
const DOOR_W := 2.2   # navmesh agent_radius is 1.0 → needs > 2.0 m
const DOOR_H := 2.6
const CEIL_Y := 3.2
const MIN_RECT := 0.85
# Tall blocks work too: the enterable room is the ground floor (ceiling at
# CEIL_Y) and the storeys above stay closed. A 12 m cap left the dense city's
# taller blocks solid, which players read as "can't enter buildings".
const MAX_HEIGHT := 80.0
const MIN_SIDE := 4.0
const GROUND_Y := -0.05 # top of GameManager's BaseGround box
const WIN_W := 1.4
const WIN_SILL := 1.0
const WIN_TOP := 2.2

# Converts eligible buildings under map_root. Returns world-space interior
# floor points (one per converted building) for loot placement.
static func convert(map_root: Node, max_count: int = 400) -> Array:
	var pal: Dictionary = BhopalMap.create_architecture_palette()
	var facade_mats: Array = pal["facade"]
	var interior_mat := StandardMaterial3D.new()
	interior_mat.albedo_color = Color(0.80, 0.76, 0.68)
	interior_mat.roughness = 0.9
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.42, 0.36, 0.30)
	floor_mat.roughness = 0.85

	var candidates: Array = []
	var stack: Array = [map_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.mesh and _is_building(n):
			candidates.append(n)

	# World bounds of every building, to keep doorways from facing a neighbour.
	var blockers: Array = []
	for b in candidates:
		blockers.append((b.global_transform * b.get_aabb()).grow(0.4))

	var points: Array = []
	var converted := 0
	for bi in candidates.size():
		var b: MeshInstance3D = candidates[bi]
		if converted >= max_count:
			break
		var fp: Dictionary = _footprint(b)
		if fp.is_empty():
			continue
		if not _orient_door(fp, blockers, bi, abs(hash(b.name))):
			continue # every side is walled in by neighbours: leave it solid
		var shell := _build_shell(fp, facade_mats[abs(hash(b.name)) % facade_mats.size()], interior_mat, floor_mat, abs(hash(b.name)))
		b.get_parent().add_child(shell)
		shell.global_transform = Transform3D(Basis(Vector3.UP, fp["angle"]), fp["center"])
		points.append(fp["center"] + Vector3(0, 0.25, 0))
		# Remove the solid block now (not queue_free) so no trimesh collision
		# gets generated for it later this frame.
		b.get_parent().remove_child(b)
		b.free()
		converted += 1
	if OS.is_debug_build():
		print("BUILDINGS: converted %d of %d to enterable" % [converted, candidates.size()])
	return points

static func _is_building(mi: MeshInstance3D) -> bool:
	for s in mi.mesh.get_surface_count():
		var m: Material = mi.mesh.surface_get_material(s)
		if m and m.resource_name == "wall":
			return true
	return false

# Minimum-area rectangle of the roof outline, in world space.
static func _footprint(mi: MeshInstance3D) -> Dictionary:
	var ab: AABB = mi.get_aabb()
	var h: float = ab.size.y
	if h > MAX_HEIGHT or h < 2.8:
		return {}
	var faces: PackedVector3Array = mi.mesh.get_faces()
	var xf: Transform3D = mi.global_transform
	var pts := PackedVector2Array()
	var base_y := INF
	for v in faces:
		var w: Vector3 = xf * v
		base_y = minf(base_y, w.y)
		if absf(v.y - ab.end.y) < 0.05:
			pts.append(Vector2(w.x, w.z))
	if pts.size() < 3:
		return {}
	var hull := Geometry2D.convex_hull(pts)
	var area := 0.0
	for i in hull.size():
		var j := (i + 1) % hull.size()
		area += hull[i].x * hull[j].y - hull[j].x * hull[i].y
	area = absf(area) * 0.5
	var best := INF
	var best_info: Array = []
	for i in hull.size() - 1:
		var e: Vector2 = (hull[i + 1] - hull[i]).normalized()
		if e.length_squared() < 0.5:
			continue
		var nrm := Vector2(-e.y, e.x)
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for q in hull:
			mn = Vector2(minf(mn.x, q.dot(e)), minf(mn.y, q.dot(nrm)))
			mx = Vector2(maxf(mx.x, q.dot(e)), maxf(mx.y, q.dot(nrm)))
		var a: float = (mx.x - mn.x) * (mx.y - mn.y)
		if a < best:
			best = a
			best_info = [e, nrm, mn, mx]
	if best_info.is_empty() or best <= 0.0 or area / best < MIN_RECT:
		return {}
	var e2: Vector2 = best_info[0]
	var n2: Vector2 = best_info[1]
	var mn2: Vector2 = best_info[2]
	var mx2: Vector2 = best_info[3]
	var len_e: float = mx2.x - mn2.x
	var len_n: float = mx2.y - mn2.y
	if minf(len_e, len_n) < MIN_SIDE:
		return {}
	var c2: Vector2 = e2 * (mn2.x + mx2.x) * 0.5 + n2 * (mn2.y + mx2.y) * 0.5
	# Some OSM blocks start below the base ground (top at y = -0.05); a floor
	# down there would be buried, so start the shell at ground level instead.
	var top_y: float = base_y + h
	# Always start the shell exactly at ground level (walls extend down if the
	# OSM block floats a little), so the doorway has no step to climb.
	base_y = GROUND_Y
	h = top_y - base_y
	if h < 2.8:
		return {}
	# Local frame: +X along e, +Z along n. Godot's Basis(UP, angle) maps
	# local X to (cos, 0, -sin), so angle = atan2(-e.y, e.x).
	return {
		"center": Vector3(c2.x, base_y, c2.y),
		"angle": atan2(-e2.y, e2.x),
		"half": Vector2(len_e * 0.5, len_n * 0.5),
		"height": h,
	}

# The doorway is always built on the local +Z face. Rotate the footprint frame
# in 90° steps (swapping half-extents) until the area 2.5 m outside that face
# is clear of every other building. Starts from a hash-based side so door
# directions vary. Returns false if no side is clear.
static func _orient_door(fp: Dictionary, blockers: Array, self_idx: int, seed_v: int) -> bool:
	var base_angle: float = fp["angle"]
	var base_half: Vector2 = fp["half"]
	for i in 4:
		var k: int = (seed_v + i) % 4
		var ang: float = base_angle + k * PI * 0.5
		var half: Vector2 = base_half if k % 2 == 0 else Vector2(base_half.y, base_half.x)
		var basis := Basis(Vector3.UP, ang)
		var clear := true
		for probe_x in [-0.9, 0.0, 0.9]:
			var p: Vector3 = fp["center"] + basis * Vector3(probe_x, 1.0, half.y + 2.5)
			for j in blockers.size():
				if j != self_idx and (blockers[j] as AABB).has_point(p):
					clear = false
					break
			if not clear:
				break
		if clear:
			fp["angle"] = ang
			fp["half"] = half
			return true
	return false

# ---------------- geometry ----------------

static func _build_shell(fp: Dictionary, facade: Material, interior: Material, floor_mat: Material, seed_v: int) -> Node3D:
	var ha: float = fp["half"].x
	var hb: float = fp["half"].y
	var H: float = fp["height"]
	var door_sign: float = 1.0 # _orient_door() rotated the frame so +Z is clear
	var t := WALL_T
	var boxes: Array = [] # [center, size, is_floor]

	var dz: float = door_sign * (hb - t * 0.5)
	var bz: float = -dz
	var door_w: float = minf(DOOR_W, ha * 2.0 - 1.2)
	var door_h: float = minf(DOOR_H, H - 0.4)
	var win_h: float = WIN_TOP - WIN_SILL
	var windows: Array = [] # [local centre, outward normal]

	# Front (door) wall, plus side windows on long fronts.
	var front_open: Array = [[0.0, door_w, 0.0, door_h]]
	if ha * 2.0 >= 8.0:
		for sx in [-1.0, 1.0]:
			front_open.append([sx * ha * 0.55, WIN_W, WIN_SILL, WIN_TOP])
			windows.append([Vector3(sx * ha * 0.55, WIN_SILL + win_h * 0.5, dz), Vector3(0, 0, 1)])
	_wall(boxes, true, dz, -ha, ha, H, front_open)
	# Back wall: one or two windows.
	var back_open: Array = []
	var back_xs: Array = [-ha * 0.5, ha * 0.5] if ha * 2.0 >= 9.0 else ([0.0] if ha * 2.0 >= 3.6 else [])
	for wx in back_xs:
		back_open.append([wx, WIN_W, WIN_SILL, WIN_TOP])
		windows.append([Vector3(wx, WIN_SILL + win_h * 0.5, bz), Vector3(0, 0, -1)])
	_wall(boxes, true, bz, -ha, ha, H, back_open)
	# Side walls: one centred window each when long enough.
	var side_len: float = hb * 2.0 - t * 2.0
	for sx in [-1.0, 1.0]:
		var xc: float = sx * (ha - t * 0.5)
		var side_open: Array = []
		if side_len >= 3.6:
			side_open.append([0.0, WIN_W, WIN_SILL, WIN_TOP])
			windows.append([Vector3(xc, WIN_SILL + win_h * 0.5, 0.0), Vector3(sx, 0, 0)])
		_wall(boxes, false, xc, -hb + t, hb - t, H, side_open)
	var in_x: float = ha * 2.0 - t * 2.0
	var in_z: float = hb * 2.0 - t * 2.0
	# Floor top only 1 cm above the outside ground: enough to avoid z-fighting
	# with the base ground plane, too small to block the character capsule
	# (a 16 cm slab edge stopped players at the doorway on device).
	boxes.append([Vector3(0, -0.03, 0), Vector3(in_x, 0.08, in_z), true])                       # floor
	if H > CEIL_Y + 0.8:
		boxes.append([Vector3(0, CEIL_Y + 0.1, 0), Vector3(in_x, 0.2, in_z), false])          # ceiling
	boxes.append([Vector3(0, H - 0.1, 0), Vector3(in_x, 0.2, in_z), false])                     # roof slab

	var st_ext := SurfaceTool.new()
	var st_int := SurfaceTool.new()
	var st_floor := SurfaceTool.new()
	for st in [st_ext, st_int, st_floor]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bx in boxes:
		_add_box(bx[0], bx[1], ha, hb, H, st_ext, st_floor if bx[2] else st_int)
	var mesh := ArrayMesh.new()
	st_ext.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, facade)
	st_int.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, interior)
	st_floor.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, floor_mat)

	var mi := MeshInstance3D.new()
	mi.name = "EnterableBuilding"
	mi.mesh = mesh
	mi.add_to_group("enterable_building")
	mi.set_meta("door_local", Vector3(0, 1.0, door_sign * hb)) # doorway centre on the outer face
	mi.set_meta("half", Vector2(ha, hb))
	# Fixtures are spawned after the navmesh bake (add_fixtures) so doors and
	# glass don't cut doorways out of the bots' navigation.
	mi.set_meta("door", {"hinge": Vector3(-door_w * 0.5, 0.0, dz), "width": door_w, "height": door_h})
	mi.set_meta("windows", windows)
	# StaticBody as a CHILD of the mesh so the trimesh-collision pass skips it.
	var body := StaticBody3D.new()
	mi.add_child(body)
	for bx in boxes:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = bx[1]
		cs.shape = shape
		cs.position = bx[0]
		body.add_child(cs)
	return mi

# Appends wall boxes for a straight wall with rectangular openings.
# along_x: wall runs along local X at z = fixed (else along Z at x = fixed).
# openings: [centre_along, width, bottom, top] (bottom 0 = doorway).
static func _wall(boxes: Array, along_x: bool, fixed: float, from: float, to: float, H: float, openings: Array) -> void:
	openings.sort_custom(func(a, b): return a[0] < b[0])
	var cur := from
	for o in openings:
		var o0: float = o[0] - o[1] * 0.5
		var o1: float = o[0] + o[1] * 0.5
		if o0 > cur + 0.01:
			_seg(boxes, along_x, fixed, cur, o0, 0.0, H)
		if o[2] > 0.01:
			_seg(boxes, along_x, fixed, o0, o1, 0.0, o[2])
		if o[3] < H - 0.01:
			_seg(boxes, along_x, fixed, o0, o1, o[3], H)
		cur = o1
	if to > cur + 0.01:
		_seg(boxes, along_x, fixed, cur, to, 0.0, H)

static func _seg(boxes: Array, along_x: bool, fixed: float, a: float, b: float, y0: float, y1: float) -> void:
	var mid := (a + b) * 0.5
	if along_x:
		boxes.append([Vector3(mid, (y0 + y1) * 0.5, fixed), Vector3(b - a, y1 - y0, WALL_T), false])
	else:
		boxes.append([Vector3(fixed, (y0 + y1) * 0.5, mid), Vector3(WALL_T, y1 - y0, b - a), false])

# Spawns doors and breakable glass for every converted building, plus the
# interaction overlay. Call AFTER the navmesh has been baked.
static func add_fixtures(scene_root: Node) -> void:
	var blds: Array = scene_root.get_tree().get_nodes_in_group("enterable_building")
	if blds.is_empty():
		return
	var hud := BuildingInteractHUD.new()
	hud.name = "BuildingInteractHUD"
	# Deferred: this runs from GameManager._ready while the scene root is
	# still adding its children, where a direct add_child() fails.
	scene_root.add_child.call_deferred(hud)
	for b in blds:
		var xf: Transform3D = b.global_transform
		var d: Dictionary = b.get_meta("door")
		var door := BuildingDoor.new()
		door.setup(d["width"], d["height"])
		b.add_child(door)
		door.position = d["hinge"]
		hud.register_door(door)
		for w in b.get_meta("windows"):
			var glass := BreakableWindow.new()
			glass.setup(Vector2(WIN_W, WIN_TOP - WIN_SILL), w[1])
			b.add_child(glass)
			glass.position = w[0]
			hud.register_window(glass)
	if OS.is_debug_build():
		print("FIXTURES: %d doors, %d windows" % [hud.door_count(), hud.window_count()])

# Adds one box; each face goes to the exterior surface if it lies on the
# building's outer boundary (outer wall faces, roof top), otherwise to the
# interior surface (inner walls, door jambs, ceiling, floor).
static func _add_box(c: Vector3, s: Vector3, ha: float, hb: float, H: float, st_ext: SurfaceTool, st_in: SurfaceTool) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), h.x, h.z, h.y],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), h.x, h.z, h.y],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), h.y, h.x, h.z],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), h.y, h.x, h.z],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), h.z, h.x, h.y],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0), h.z, h.x, h.y],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1] * f[4]
		var v: Vector3 = f[2] * f[5]
		var fc: Vector3 = c + n * f[3]
		var eps := 0.02
		var outer := (absf(n.x) > 0.5 and absf(fc.x) >= ha - eps) \
			or (absf(n.z) > 0.5 and absf(fc.z) >= hb - eps) \
			or (n.y > 0.5 and fc.y >= H - eps)
		var st: SurfaceTool = st_ext if outer else st_in
		var p0 := fc - u - v
		var p1 := fc + u - v
		var p2 := fc + u + v
		var p3 := fc - u + v
		# Godot front faces are clockwise when viewed from the front.
		for p in [p0, p2, p1, p0, p3, p2]:
			st.set_normal(n)
			st.set_uv(Vector2(p.dot(f[1]), p.dot(f[2])) * 0.25)
			st.add_vertex(p)
