extends SceneTree
# Dev tool: finds the map location with the most building meshes within 80m
# (used as the fixed benchmark spot).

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
	var centers: Array = []
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_in_group("bot") or n.is_in_group("player"):
			continue
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.mesh:
			var ab: AABB = n.global_transform * n.get_aabb()
			if ab.size.length() > 3.0 and ab.size.length() < 200.0:
				centers.append(ab.get_center())
	var best := Vector3.ZERO
	var best_n := 0
	for c in centers:
		var cnt := 0
		for o in centers:
			if Vector2(c.x - o.x, c.z - o.z).length() < 80.0:
				cnt += 1
		if cnt > best_n:
			best_n = cnt
			best = c
	print("DENSE spot=(%.1f, %.1f) meshes_within_80m=%d total=%d" % [best.x, best.z, best_n, centers.size()])
	quit()
