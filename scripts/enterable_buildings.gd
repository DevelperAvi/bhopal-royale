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
const MIN_RECT := 0.70 # L-ish shapes become their bounding rectangle (overlap-checked)
# Tall blocks work too: the enterable room is the ground floor (ceiling at
# CEIL_Y) and the storeys above stay closed. A 12 m cap left the dense city's
# taller blocks solid, which players read as "can't enter buildings".
const MAX_HEIGHT := 80.0
const MIN_SIDE := 4.0
const GROUND_Y := -0.05 # top of GameManager's BaseGround box
# Second storey + straight stair (smooth ramp collision, ~36 degrees).
const FLOOR2_Y := 3.4        # floor-2 walking surface (top of the floor-1 ceiling)
const FLOOR2_MIN_H := 6.3
const STAIR_W := 2.0          # navmesh erodes 0.5 m per side; 1.2 left no lane for bots
const STAIR_RUN := 4.6
const STAIR_APPROACH := 1.5  # free floor before the stair foot (navmesh erodes 0.5 m from walls)
const STAIR_LANDING := 1.6   # free floor after the stair head
# Box kinds in _build_shell
const KIND_SOLID := 0            # drawn (interior/exterior) + collision
const KIND_FLOOR := 1            # drawn with floor material + collision
const KIND_VISUAL_FLOOR := 2     # drawn with floor material, no collision (stair steps)
const KIND_COLLISION_ONLY := 3   # collision only, may be rotated (stair ramp)
const WIN_W := 1.4
const WIN_SILL := 1.0
const WIN_TOP := 2.2
const SHELL_LOD_RANGE := 60.0 # m: full hollow shell inside, closed block beyond

# Converts eligible buildings under map_root. Returns world-space interior
# floor points (one per converted building) for loot placement.
static func convert(map_root: Node, max_count: int = 400, lake_rect: Rect2 = Rect2()) -> Array:
	var pal: Dictionary = BhopalMap.create_architecture_palette()
	var facade_mats: Array = pal["facade"]
	var interior_mat: Material = null
	if ResourceLoader.exists("res://assets/shaders/interior.gdshader"):
		var ish: Shader = load("res://assets/shaders/interior.gdshader")
		if ish:
			var im := ShaderMaterial.new()
			im.shader = ish
			interior_mat = im
	if interior_mat == null:
		var im_fb := StandardMaterial3D.new()
		im_fb.albedo_color = Color(0.84, 0.80, 0.72)
		im_fb.roughness = 0.9
		interior_mat = im_fb

	var floor_mat: Material = null
	if ResourceLoader.exists("res://assets/shaders/interior_floor.gdshader"):
		var fsh: Shader = load("res://assets/shaders/interior_floor.gdshader")
		if fsh:
			var fm := ShaderMaterial.new()
			fm.shader = fsh
			floor_mat = fm
	if floor_mat == null:
		var fm_fb := StandardMaterial3D.new()
		fm_fb.albedo_color = Color(0.46, 0.40, 0.34)
		fm_fb.roughness = 0.85
		floor_mat = fm_fb

	var decor_mat := StandardMaterial3D.new()
	decor_mat.vertex_color_use_as_albedo = true
	decor_mat.roughness = 0.72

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
	var skipped_lake := 0
	var placed: Array = [] # footprints already converted
	var converted := 0
	for bi in candidates.size():
		var b: MeshInstance3D = candidates[bi]
		if converted >= max_count:
			break
		var fp: Dictionary = _footprint(b)
		if fp.is_empty():
			continue
		# Some OSM blocks stand inside the (rectangular) Upper Lake area, where
		# the player counts as swimming at ground level. Leave those solid.
		var fc: Vector3 = fp["center"]
		if lake_rect.has_area() and lake_rect.grow(maxf(fp["half"].x, fp["half"].y)).has_point(Vector2(fc.x, fc.z)):
			skipped_lake += 1
			continue
		if not _orient_door(fp, blockers, bi, abs(hash(b.name))):
			continue # every side is walled in by neighbours: leave it solid
		# L-shaped blocks become their bounding rectangle; skip any that would
		# then intrude into a building already converted.
		if _overlaps_any(fp, placed):
			continue
		placed.append(fp)
		var shell := _build_shell(fp, facade_mats[abs(hash(b.name)) % facade_mats.size()], interior_mat, floor_mat, decor_mat, abs(hash(b.name)))
		b.get_parent().add_child(shell)
		shell.global_transform = Transform3D(Basis(Vector3.UP, fp["angle"]), fp["center"])
		for lp in shell.get_meta("loot_local"):
			points.append(shell.global_transform * lp)
		# Remove the solid block now (not queue_free) so no trimesh collision
		# gets generated for it later this frame.
		b.get_parent().remove_child(b)
		b.free()
		converted += 1
	if OS.is_debug_build():
		print("BUILDINGS: converted %d of %d to enterable (%d left solid in the lake)" % [converted, candidates.size(), skipped_lake])
	_merge_leftovers(candidates)
	return points

# Candidates that stayed solid are still one node (2 draws) each; merge them
# per MERGE_CELL cell and material so far views submit a handful of draws.
# Runs before the trimesh-collision pass, which then collides the merged mesh.
const MERGE_CELL := 120.0
static func _merge_leftovers(candidates: Array) -> void:
	var groups: Dictionary = {} # [parent id, cell] -> {"parent", "sts": {material: SurfaceTool}}
	var merged := 0
	for b in candidates:
		if not is_instance_valid(b) or not (b as Node).is_inside_tree():
			continue
		var mi: MeshInstance3D = b
		var parent: Node3D = mi.get_parent() as Node3D
		if parent == null or mi.get_child_count() > 0:
			continue
		var wc := mi.global_position
		var key := "%d|%d|%d" % [parent.get_instance_id(), floori(wc.x / MERGE_CELL), floori(wc.z / MERGE_CELL)]
		if not groups.has(key):
			groups[key] = {"parent": parent, "sts": {}}
		var sts: Dictionary = groups[key]["sts"]
		var local_xf: Transform3D = parent.global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if not sts.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				sts[mat] = st
			(sts[mat] as SurfaceTool).append_from(mi.mesh, s, local_xf)
		parent.remove_child(mi)
		mi.free()
		merged += 1
	var gi := 0
	for key in groups:
		var g: Dictionary = groups[key]
		var mesh := ArrayMesh.new()
		for mat in g["sts"]:
			(g["sts"][mat] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		var out := MeshInstance3D.new()
		out.name = "MergedSolid_%d" % gi
		out.mesh = mesh
		(g["parent"] as Node3D).add_child(out)
		gi += 1
	if OS.is_debug_build():
		print("BUILDINGS: merged %d solid blocks into %d meshes" % [merged, gi])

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

static func _build_shell(fp: Dictionary, facade: Material, interior: Material, floor_mat: Material, decor_mat: Material, seed_v: int) -> Node3D:
	var ha: float = fp["half"].x
	var hb: float = fp["half"].y
	var H: float = fp["height"]
	var door_sign: float = 1.0 # _orient_door() rotated the frame so +Z is clear
	var t := WALL_T
	var boxes: Array = [] # [center, size, KIND_*, optional Basis]

	var dz: float = door_sign * (hb - t * 0.5)
	var bz: float = -dz
	var door_w: float = minf(DOOR_W, ha * 2.0 - 1.2)
	var door_h: float = minf(DOOR_H, H - 0.4)
	var win_h: float = WIN_TOP - WIN_SILL
	var windows: Array = [] # [local centre, outward normal]
	var in_x: float = ha * 2.0 - t * 2.0
	var in_z: float = hb * 2.0 - t * 2.0

	# ---- second storey? needs height plus room for a straight stair run ----
	var x0: float = -ha + t + STAIR_APPROACH        # stair foot (bottom)
	var x1: float = x0 + STAIR_RUN                   # stair head (top)
	var two_storey: bool = H >= FLOOR2_MIN_H and (x1 + STAIR_LANDING) <= (ha - t) and in_z >= STAIR_W + 2.3
	var f2: float = FLOOR2_Y                         # floor-2 walking surface
	var ceil2: float = f2 + 3.1                      # floor-2 ceiling (if not the roof)
	var has_ceil2: bool = two_storey and H > ceil2 + 0.6
	var top_room: float = ceil2 if has_ceil2 else H - 0.2

	# Window bands per storey (each wall column can stack several openings).
	var bands: Array = [[WIN_SILL, WIN_TOP]]
	if two_storey and f2 + WIN_TOP + 0.2 < top_room:
		bands.append([f2 + WIN_SILL, f2 + WIN_TOP])

	# Front (door) wall: doorway (+ a window above it upstairs), side windows on long fronts.
	var door_col: Array = [[0.0, door_h]]
	if bands.size() > 1:
		door_col.append(bands[1])
	var front_open: Array = [[0.0, door_w, door_col]]
	if ha * 2.0 >= 8.0:
		for sx in [-1.0, 1.0]:
			front_open.append([sx * ha * 0.55, WIN_W, bands])
			for bnd in bands:
				windows.append([Vector3(sx * ha * 0.55, bnd[0] + win_h * 0.5, dz), Vector3(0, 0, 1)])
	_wall(boxes, true, dz, -ha, ha, H, front_open)
	# Back wall: one or two window columns.
	var back_open: Array = []
	var back_xs: Array = [-ha * 0.5, ha * 0.5] if ha * 2.0 >= 9.0 else ([0.0] if ha * 2.0 >= 3.6 else [])
	for wx in back_xs:
		back_open.append([wx, WIN_W, bands])
		for bnd in bands:
			windows.append([Vector3(wx, bnd[0] + win_h * 0.5, bz), Vector3(0, 0, -1)])
	_wall(boxes, true, bz, -ha, ha, H, back_open)
	# Side walls: one centred window column each when long enough.
	var side_len: float = hb * 2.0 - t * 2.0
	for sx in [-1.0, 1.0]:
		var xc: float = sx * (ha - t * 0.5)
		var side_open: Array = []
		if side_len >= 3.6:
			side_open.append([0.0, WIN_W, bands])
			for bnd in bands:
				windows.append([Vector3(xc, bnd[0] + win_h * 0.5, 0.0), Vector3(sx, 0, 0)])
		_wall(boxes, false, xc, -hb + t, hb - t, H, side_open)

	# Floor top only 1 cm above the outside ground: enough to avoid z-fighting
	# with the base ground plane, too small to block the character capsule
	# (a 16 cm slab edge stopped players at the doorway on device).
	boxes.append([Vector3(0, -0.03, 0), Vector3(in_x, 0.08, in_z), KIND_FLOOR])
	var loot_local: Array = [Vector3(0, 0.25, 0)]

	if two_storey:
		# Stair strip runs along the inside of the back wall (local -Z side).
		var zs0: float = -hb + t
		var zs1: float = zs0 + STAIR_W
		var zsc: float = (zs0 + zs1) * 0.5
		var rise: float = f2
		# Floor 2 slab (top at f2) with a stairwell hole over the stair run.
		var front_z0: float = zs1
		var front_z1: float = hb - t
		boxes.append([Vector3(0, f2 - 0.1, (front_z0 + front_z1) * 0.5), Vector3(in_x, 0.2, front_z1 - front_z0), KIND_FLOOR])
		var left_x0: float = -ha + t
		if x0 - left_x0 > 0.05:
			boxes.append([Vector3((left_x0 + x0) * 0.5, f2 - 0.1, zsc), Vector3(x0 - left_x0, 0.2, STAIR_W), KIND_FLOOR])
		var right_x1: float = ha - t
		boxes.append([Vector3((x1 + right_x1) * 0.5, f2 - 0.1, zsc), Vector3(right_x1 - x1, 0.2, STAIR_W), KIND_FLOOR]) # top landing
		# Visual steps (solid blocks) — drawn, but collision is the smooth ramp
		# below because a capsule stalls on step edges.
		var steps := 17
		for i in steps:
			var sx0: float = x0 + STAIR_RUN * float(i) / steps
			var sx1: float = x0 + STAIR_RUN * float(i + 1) / steps
			var sh: float = rise * float(i + 1) / steps
			boxes.append([Vector3((sx0 + sx1) * 0.5, sh * 0.5, zsc), Vector3(sx1 - sx0, sh, STAIR_W), KIND_VISUAL_FLOOR])
		var ang: float = atan2(rise, STAIR_RUN)
		var ramp_len: float = sqrt(STAIR_RUN * STAIR_RUN + rise * rise)
		var nrm := Vector3(-sin(ang), cos(ang), 0.0)
		var mid := Vector3((x0 + x1) * 0.5, rise * 0.5, zsc) - nrm * 0.1
		boxes.append([mid, Vector3(ramp_len + 0.3, 0.2, STAIR_W), KIND_COLLISION_ONLY, Basis(Vector3(0, 0, 1), ang)])
		# Railings upstairs around the stairwell (collision rail + open wooden balusters visually).
		boxes.append([Vector3((x0 + x1) * 0.5, f2 + 0.5, zs1 + 0.04), Vector3(STAIR_RUN, 1.0, 0.08), KIND_COLLISION_ONLY])
		boxes.append([Vector3(x0 - 0.04, f2 + 0.5, zsc), Vector3(0.08, 1.0, STAIR_W), KIND_COLLISION_ONLY])
		if has_ceil2:
			boxes.append([Vector3(0, ceil2 + 0.1, 0), Vector3(in_x, 0.2, in_z), KIND_SOLID])
		loot_local.append(Vector3(ha * 0.3, f2 + 0.25, (front_z0 + front_z1) * 0.5))
	elif H > CEIL_Y + 0.8:
		boxes.append([Vector3(0, CEIL_Y + 0.1, 0), Vector3(in_x, 0.2, in_z), KIND_SOLID])          # ceiling
	boxes.append([Vector3(0, H - 0.1, 0), Vector3(in_x, 0.2, in_z), KIND_SOLID])                     # roof slab

	var st_ext := SurfaceTool.new()
	var st_int := SurfaceTool.new()
	var st_floor := SurfaceTool.new()
	var st_decor := SurfaceTool.new()
	for st in [st_ext, st_int, st_floor, st_decor]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bx in boxes:
		var kind: int = bx[2]
		if kind == KIND_COLLISION_ONLY:
			continue
		var is_floor: bool = kind == KIND_FLOOR or kind == KIND_VISUAL_FLOOR
		_add_box(bx[0], bx[1], ha, hb, H, st_ext, st_floor if is_floor else st_int)
	_add_interior_decor(st_decor, boxes, ha, hb, H, dz, door_w, door_h, windows, two_storey, x0, x1, -hb + t, f2, ceil2 if has_ceil2 else H - 0.2, seed_v)
	var mesh := ArrayMesh.new()
	st_ext.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, facade)
	st_int.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, interior)
	st_floor.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, floor_mat)
	var decor_arrs := st_decor.commit_to_arrays()
	if not decor_arrs.is_empty() and decor_arrs[Mesh.ARRAY_VERTEX] != null and not (decor_arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, decor_arrs)
		mesh.surface_set_material(mesh.get_surface_count() - 1, decor_mat)

	var mi := MeshInstance3D.new()
	mi.name = "EnterableBuilding"
	mi.mesh = mesh
	mi.add_to_group("enterable_building")
	mi.set_meta("door_local", Vector3(0, 1.0, door_sign * hb)) # doorway centre on the outer face
	mi.set_meta("half", Vector2(ha, hb))
	mi.set_meta("two_storey", two_storey)
	mi.set_meta("stair", {"x0": x0, "x1": x1, "z": -hb + t + STAIR_W * 0.5, "top_y": f2} if two_storey else {})
	mi.set_meta("loot_local", loot_local)
	# Fixtures are spawned after the navmesh bake (add_fixtures) so doors and
	# glass don't cut doorways out of the bots' navigation.
	mi.set_meta("door", {"hinge": Vector3(-door_w * 0.5, 0.0, dz), "width": door_w, "height": door_h})
	mi.set_meta("windows", windows)
	# Far LOD: past SHELL_LOD_RANGE the hollow shell (3 surfaces: facade,
	# interior, floor) swaps for a closed block with the same facade (1 draw).
	# Window glass is already gone by then, so nothing visible is lost.
	mi.visibility_range_end = SHELL_LOD_RANGE
	var far := MeshInstance3D.new()
	far.name = "FarLOD"
	var fb := BoxMesh.new()
	fb.size = Vector3(ha * 2.0, H, hb * 2.0)
	far.mesh = fb
	far.material_override = facade
	far.position = Vector3(0, H * 0.5, 0)
	far.visibility_range_begin = SHELL_LOD_RANGE
	far.set_meta("no_col", true) # visual only: no collider, so no navmesh effect
	mi.add_child(far)
	# StaticBody as a CHILD of the mesh so the trimesh-collision pass skips it.
	var body := StaticBody3D.new()
	mi.add_child(body)
	for bx in boxes:
		var kind2: int = bx[2]
		if kind2 == KIND_VISUAL_FLOOR:
			continue
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = bx[1]
		cs.shape = shape
		cs.position = bx[0]
		if bx.size() > 3:
			cs.basis = bx[3]
		body.add_child(cs)
	return mi

# Appends wall boxes for a straight wall with rectangular openings.
# along_x: wall runs along local X at z = fixed (else along Z at x = fixed).
# openings: [centre_along, width, [[bottom, top], ...]] — one column can hold
# several stacked openings (bottom 0 = doorway).
static func _wall(boxes: Array, along_x: bool, fixed: float, from: float, to: float, H: float, openings: Array) -> void:
	openings.sort_custom(func(a, b): return a[0] < b[0])
	var cur := from
	for o in openings:
		var o0: float = o[0] - o[1] * 0.5
		var o1: float = o[0] + o[1] * 0.5
		if o0 > cur + 0.01:
			_seg(boxes, along_x, fixed, cur, o0, 0.0, H)
		var gaps: Array = (o[2] as Array).duplicate()
		gaps.sort_custom(func(a, b): return a[0] < b[0])
		var y := 0.0
		for g in gaps:
			if g[0] > y + 0.01:
				_seg(boxes, along_x, fixed, o0, o1, y, g[0])
			y = maxf(y, g[1])
		if y < H - 0.01:
			_seg(boxes, along_x, fixed, o0, o1, y, H)
		cur = o1
	if to > cur + 0.01:
		_seg(boxes, along_x, fixed, cur, to, 0.0, H)

static func _seg(boxes: Array, along_x: bool, fixed: float, a: float, b: float, y0: float, y1: float) -> void:
	var mid := (a + b) * 0.5
	if along_x:
		boxes.append([Vector3(mid, (y0 + y1) * 0.5, fixed), Vector3(b - a, y1 - y0, WALL_T), KIND_SOLID])
	else:
		boxes.append([Vector3(fixed, (y0 + y1) * 0.5, mid), Vector3(WALL_T, y1 - y0, b - a), KIND_SOLID])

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
		# Position BEFORE entering the tree: the door body is created in
		# _ready and its physics transform must start in the doorway (it was
		# left at the room centre as an invisible block).
		door.position = d["hinge"]
		b.add_child(door)
		hud.register_door(door)
		# Explicit navmesh link up each staircase: voxelisation of a narrow ramp
		# in a tight room often leaves foot/top disconnected for bots.
		var st: Dictionary = b.get_meta("stair", {})
		if not st.is_empty():
			var link := NavigationLink3D.new()
			link.bidirectional = true
			link.start_position = Vector3(st["x0"] - 0.8, 0.05, st["z"])
			link.end_position = Vector3(st["x1"] + 0.8, st["top_y"] + 0.05, st["z"])
			b.add_child(link)
		for w in b.get_meta("windows"):
			var glass := BreakableWindow.new()
			glass.setup(Vector2(WIN_W, WIN_TOP - WIN_SILL), w[1])
			b.add_child(glass)
			glass.position = w[0]
			hud.register_window(glass)
	if OS.is_debug_build():
		print("FIXTURES: %d doors, %d windows" % [hud.door_count(), hud.window_count()])

# Realistic Old Bhopal interior architecture & furniture batched into one surface
# (`decor_mat`), keeping doorways & stair corridors clear for player & BotAI nav.
static func _add_interior_decor(st: SurfaceTool, boxes: Array, ha: float, hb: float, H: float, dz: float, door_w: float, door_h: float, windows: Array, two_storey: bool, x0: float, x1: float, z_back: float, f2: float, top_room: float, seed_v: int) -> void:
	var wood := Color(0.32, 0.20, 0.12)
	var wood_dark := Color(0.22, 0.14, 0.08)
	var brass := Color(0.76, 0.62, 0.24)
	var lamp_col := Color(0.98, 0.95, 0.84)
	var in_x: float = ha * 2.0 - WALL_T * 2.0
	var in_z: float = hb * 2.0 - WALL_T * 2.0

	# 1. Doorway timber frame & threshold
	var frame_t := 0.09
	var frame_d := WALL_T + 0.05
	_decor_box(st, Vector3(-door_w * 0.5 + frame_t * 0.5, door_h * 0.5, dz), Vector3(frame_t, door_h, frame_d), wood_dark)
	_decor_box(st, Vector3(door_w * 0.5 - frame_t * 0.5, door_h * 0.5, dz), Vector3(frame_t, door_h, frame_d), wood_dark)
	_decor_box(st, Vector3(0.0, door_h - frame_t * 0.5, dz), Vector3(door_w, frame_t, frame_d), wood_dark)

	# 2. Timber window frames + stone sills around every window opening
	var win_h: float = WIN_TOP - WIN_SILL
	for w in windows:
		var wp: Vector3 = w[0]
		var wn: Vector3 = w[1]
		var along_z := absf(wn.x) > 0.5
		if along_z:
			_decor_box(st, wp - Vector3(0, win_h * 0.5 + 0.03, 0), Vector3(WALL_T + 0.10, 0.07, WIN_W + 0.14), Color(0.56, 0.52, 0.45))
			_decor_box(st, wp + Vector3(0, win_h * 0.5, 0), Vector3(WALL_T + 0.04, 0.07, WIN_W), wood)
			_decor_box(st, wp + Vector3(0, 0, -WIN_W * 0.5 + 0.035), Vector3(WALL_T + 0.04, win_h, 0.07), wood)
			_decor_box(st, wp + Vector3(0, 0, WIN_W * 0.5 - 0.035), Vector3(WALL_T + 0.04, win_h, 0.07), wood)
		else:
			_decor_box(st, wp - Vector3(0, win_h * 0.5 + 0.03, 0), Vector3(WIN_W + 0.14, 0.07, WALL_T + 0.10), Color(0.56, 0.52, 0.45))
			_decor_box(st, wp + Vector3(0, win_h * 0.5, 0), Vector3(WIN_W, 0.07, WALL_T + 0.04), wood)
			_decor_box(st, wp + Vector3(-WIN_W * 0.5 + 0.035, 0, 0), Vector3(0.07, win_h, WALL_T + 0.04), wood)
			_decor_box(st, wp + Vector3(WIN_W * 0.5 - 0.035, 0, 0), Vector3(0.07, win_h, WALL_T + 0.04), wood)

	# 3. Woven floor rug/dhurrie (thin visual layer in center of ground room)
	if in_x >= 3.4 and in_z >= 3.4:
		var rug_w: float = minf(in_x * 0.44, 2.8)
		var rug_d: float = minf(in_z * 0.36, 2.1)
		var rug_c := Vector3(0.0, 0.014, 0.35 if two_storey else 0.0)
		var rug_pal: Array = [Color(0.56, 0.17, 0.16), Color(0.16, 0.38, 0.42), Color(0.62, 0.44, 0.18), Color(0.24, 0.36, 0.22)]
		var rc: Color = rug_pal[seed_v % rug_pal.size()]
		_decor_box(st, rug_c, Vector3(rug_w, 0.012, rug_d), Color(0.86, 0.80, 0.66))
		_decor_box(st, rug_c + Vector3(0, 0.004, 0), Vector3(rug_w - 0.28, 0.010, rug_d - 0.28), rc)

	# 4. Ceiling fan + lamp fixture (downstairs, and upstairs on 2-storey rooms)
	var fan_ceil: float = (CEIL_Y if (two_storey or H > CEIL_Y + 0.8) else H - 0.2)
	var fan_z: float = 0.55 if two_storey else 0.0
	if in_x >= 3.2 and fan_ceil >= 2.7:
		_decor_box(st, Vector3(0, fan_ceil - 0.14, fan_z), Vector3(0.06, 0.28, 0.06), brass)
		_decor_box(st, Vector3(0, fan_ceil - 0.28, fan_z), Vector3(0.24, 0.09, 0.24), lamp_col)
		_decor_box(st, Vector3(0, fan_ceil - 0.26, fan_z), Vector3(1.15, 0.025, 0.11), wood)
		_decor_box(st, Vector3(0, fan_ceil - 0.26, fan_z), Vector3(0.11, 0.025, 1.15), wood)

	# 5. Open stairwell timber balustrade on 2-storey buildings
	if two_storey:
		var zs1: float = z_back + STAIR_W
		var zsc: float = z_back + STAIR_W * 0.5
		_decor_box(st, Vector3((x0 + x1) * 0.5, f2 + 0.92, zs1 + 0.04), Vector3(STAIR_RUN + 0.08, 0.08, 0.09), wood_dark)
		_decor_box(st, Vector3(x0 - 0.04, f2 + 0.92, zsc), Vector3(0.09, 0.08, STAIR_W + 0.08), wood_dark)
		for pi in range(5):
			var px: float = x0 + STAIR_RUN * float(pi) / 4.0
			_decor_box(st, Vector3(px, f2 + 0.46, zs1 + 0.04), Vector3(0.06, 0.92, 0.06), wood)
		for pz_i in range(3):
			var pz: float = z_back + STAIR_W * float(pz_i) / 2.0
			_decor_box(st, Vector3(x0 - 0.04, f2 + 0.46, pz), Vector3(0.06, 0.92, 0.06), wood)
		if top_room - f2 >= 2.6:
			_decor_box(st, Vector3(0, top_room - 0.14, 0.4), Vector3(0.06, 0.28, 0.06), brass)
			_decor_box(st, Vector3(0, top_room - 0.28, 0.4), Vector3(0.22, 0.08, 0.22), lamp_col)

	# 6. Perimeter room furnishings (clear of doorway [|x|<=1.4] and stair strip [z <= z_back+STAIR_W+0.5])
	var side_free: float = (ha - WALL_T) - (door_w * 0.5 + 0.45)
	if in_x >= 4.6 and in_z >= 4.4 and side_free >= 1.0:
		var style: int = seed_v % 3
		var sx_side: float = 1.0 if ((seed_v / 3) % 2 == 0) else -1.0
		var corner_x: float = sx_side * (ha - WALL_T - 0.65)
		var corner_z: float = hb - WALL_T - 1.15
		if style == 0:
			# Wooden Charpai / Bed + colorful mattress & bolster pillow
			var bx := corner_x - sx_side * 0.25
			_decor_box(st, Vector3(bx, 0.34, corner_z), Vector3(1.15, 0.10, 1.90), wood)
			for lx in [-0.48, 0.48]:
				for lz in [-0.82, 0.82]:
					_decor_box(st, Vector3(bx + lx, 0.15, corner_z + lz), Vector3(0.08, 0.30, 0.08), wood_dark)
			_decor_box(st, Vector3(bx, 0.44, corner_z), Vector3(1.06, 0.12, 1.80), Color(0.22, 0.42, 0.56))
			_decor_box(st, Vector3(bx, 0.54, corner_z - 0.68), Vector3(0.84, 0.12, 0.28), Color(0.92, 0.88, 0.78))
			boxes.append([Vector3(bx, 0.28, corner_z), Vector3(1.15, 0.56, 1.90), KIND_COLLISION_ONLY])
		elif style == 1:
			# Wooden study/tea table + bench/stool + corner cupboard
			var tx := corner_x - sx_side * 0.18
			_decor_box(st, Vector3(tx, 0.74, corner_z), Vector3(1.10, 0.07, 0.75), wood)
			for lx in [-0.46, 0.46]:
				for lz in [-0.30, 0.30]:
					_decor_box(st, Vector3(tx + lx, 0.35, corner_z + lz), Vector3(0.07, 0.70, 0.07), wood_dark)
			_decor_box(st, Vector3(tx, 0.42, corner_z - 0.65), Vector3(0.75, 0.06, 0.36), wood)
			_decor_box(st, Vector3(tx + 0.15, 0.84, corner_z), Vector3(0.24, 0.14, 0.18), brass)
			boxes.append([Vector3(tx, 0.40, corner_z), Vector3(1.10, 0.80, 0.75), KIND_COLLISION_ONLY])
		else:
			# Bazaar shop counter + display shelf against side wall
			var cx := sx_side * (ha - WALL_T - 0.48)
			var cz := 0.5 if two_storey else -0.2
			_decor_box(st, Vector3(cx, 0.48, cz), Vector3(0.72, 0.94, 2.0), wood)
			_decor_box(st, Vector3(cx, 0.98, cz), Vector3(0.80, 0.06, 2.08), wood_dark)
			for gy in [1.14]:
				_decor_box(st, Vector3(cx, gy, cz - 0.45), Vector3(0.32, 0.26, 0.32), Color(0.76, 0.34, 0.18))
				_decor_box(st, Vector3(cx, gy, cz + 0.35), Vector3(0.36, 0.24, 0.40), Color(0.18, 0.48, 0.34))
			boxes.append([Vector3(cx, 0.50, cz), Vector3(0.78, 1.00, 2.05), KIND_COLLISION_ONLY])

		# Opposite side wall timber almirah/cupboard (when wide enough)
		var ox := -sx_side * (ha - WALL_T - 0.32)
		var oz := corner_z
		_decor_box(st, Vector3(ox, 0.98, oz), Vector3(0.52, 1.94, 1.10), wood_dark)
		_decor_box(st, Vector3(ox + sx_side * 0.26, 0.98, oz), Vector3(0.03, 1.78, 0.96), wood)
		boxes.append([Vector3(ox, 0.98, oz), Vector3(0.54, 1.94, 1.10), KIND_COLLISION_ONLY])

static func _decor_box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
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
		var p0 := fc - u - v
		var p1 := fc + u - v
		var p2 := fc + u + v
		var p3 := fc - u + v
		for p in [p0, p2, p1, p0, p3, p2]:
			st.set_normal(n)
			st.set_color(col)
			st.add_vertex(p)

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

# True if footprint `fp` (center/angle/half) intrudes into any placed one.
# Samples a 5x5 grid of fp's rectangle in each other footprint's frame.
static func _overlaps_any(fp: Dictionary, placed: Array) -> bool:
	for o in placed:
		if _intrudes(fp, o) or _intrudes(o, fp):
			return true
	return false

# True if rectangle fp has sample points inside rectangle other.
static func _intrudes(fp: Dictionary, other: Dictionary) -> bool:
	var placed: Array = [other]
	var xa := Transform3D(Basis(Vector3.UP, fp["angle"]), fp["center"])
	var ha: Vector2 = fp["half"]
	for o in placed:
		if (o["center"] as Vector3).distance_to(fp["center"]) > (ha.length() + (o["half"] as Vector2).length()):
			continue
		var inv_o := Transform3D(Basis(Vector3.UP, o["angle"]), o["center"]).affine_inverse()
		var hb: Vector2 = o["half"]
		for sx in [-0.95, -0.5, 0.0, 0.5, 0.95]:
			for sz in [-0.95, -0.5, 0.0, 0.5, 0.95]:
				var p: Vector3 = inv_o * (xa * Vector3(sx * ha.x, 0.0, sz * ha.y))
				if absf(p.x) < hb.x - 0.2 and absf(p.z) < hb.y - 0.2:
					return true
	return false
