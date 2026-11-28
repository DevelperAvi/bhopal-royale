extends SceneTree
# Dev tool: counts mesh instances / lights by owner so we can see what the
# renderer has to deal with. Run headless:
#   godot --headless --path . --script res://tests/scene_census.gd

func _init() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	# Wait for the staged world load (map, navmesh, fixtures, bots, loot).
	var __gm: Node = main.get_node("GameManager")
	var __waited := 0
	while not __gm.get("world_ready") and __waited < 7200:
		await process_frame
		__waited += 1
	for i in 10:
		await physics_frame
	var by_bucket: Dictionary = {}
	var vis_range := 0
	var lights := 0
	var total := 0
	var tris_by_bucket: Dictionary = {}
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is Light3D:
			lights += 1
		if n is MeshInstance3D and n.mesh:
			total += 1
			if n.visibility_range_end > 0.0:
				vis_range += 1
			# bucket by nearest ancestor that has a meaningful name
			var b := _bucket(n)
			by_bucket[b] = int(by_bucket.get(b, 0)) + 1
			var tris := 0
			for s in n.mesh.get_surface_count():
				var arr = n.mesh.surface_get_arrays(s)
				if arr[Mesh.ARRAY_INDEX] != null:
					tris += arr[Mesh.ARRAY_INDEX].size() / 3
				elif arr[Mesh.ARRAY_VERTEX] != null:
					tris += arr[Mesh.ARRAY_VERTEX].size() / 3
			tris_by_bucket[b] = int(tris_by_bucket.get(b, 0)) + tris
	print("CENSUS meshes=%d with_visibility_range=%d lights=%d" % [total, vis_range, lights])
	var keys := by_bucket.keys()
	keys.sort_custom(func(a, b): return by_bucket[a] > by_bucket[b])
	for k in keys.slice(0, 25):
		print("CENSUS  %-40s meshes=%5d tris=%7d" % [k, by_bucket[k], tris_by_bucket[k]])
	quit()

func _bucket(n: Node) -> String:
	var p: Node = n.get_parent()
	var path := []
	var depth := 0
	while p and depth < 3:
		path.push_front(String(p.name).left(18))
		p = p.get_parent()
		depth += 1
	return "/".join(path)
