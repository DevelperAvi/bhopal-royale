extends SceneTree
# Dev tool: how box-like are the OSM building meshes?
# rectangularity = footprint area / min-area bounding rectangle area (1.0 = rectangle)

func _init() -> void:
	var packed: PackedScene = load("res://assets/bhopal_real_map.glb")
	var map: Node = packed.instantiate()
	root.add_child(map)
	await process_frame
	var stats := {"total": 0, "rect": 0, "low": 0, "convertible": 0}
	var samples := 0
	var stack: Array = [map]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D and n.mesh):
			continue
		var is_wall := false
		for s in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(s)
			if m and m.resource_name == "wall":
				is_wall = true
		if not is_wall:
			continue
		stats["total"] += 1
		var verts: PackedVector3Array = n.mesh.get_faces()
		var ab: AABB = n.get_aabb()
		# top-face vertices = footprint
		var pts: Array = []
		for v in verts:
			if absf(v.y - ab.end.y) < 0.05:
				var p := Vector2(v.x, v.z)
				if not pts.has(p):
					pts.append(p)
		var hull := Geometry2D.convex_hull(PackedVector2Array(pts))
		var area := _poly_area(hull)
		var best := INF
		for i in hull.size() - 1:
			var e: Vector2 = (hull[i + 1] - hull[i]).normalized()
			var nrm := Vector2(-e.y, e.x)
			var mn := Vector2(INF, INF)
			var mx := Vector2(-INF, -INF)
			for q in hull:
				var u: float = q.dot(e)
				var w: float = q.dot(nrm)
				mn = Vector2(minf(mn.x, u), minf(mn.y, w))
				mx = Vector2(maxf(mx.x, u), maxf(mx.y, w))
			best = minf(best, (mx.x - mn.x) * (mx.y - mn.y))
		var rect_ratio: float = area / best if best > 0.0 else 0.0
		var h: float = ab.size.y
		if rect_ratio > 0.85:
			stats["rect"] += 1
		if h <= 12.0:
			stats["low"] += 1
		if rect_ratio > 0.85 and h <= 12.0 and best > 36.0:
			stats["convertible"] += 1
		if samples < 6:
			print("SHAPE verts=%d footprint_pts=%d rect=%.2f h=%.1f area=%.0f rotated=%s" % [verts.size(), pts.size(), rect_ratio, h, area, str(n.global_transform.basis != Basis())])
			samples += 1
	print("SHAPES %s" % [stats])
	quit()

func _poly_area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var j := (i + 1) % p.size()
		a += p[i].x * p[j].y - p[j].x * p[i].y
	return absf(a) * 0.5
