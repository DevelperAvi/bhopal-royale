extends SceneTree
# Counts enterable shells whose walls intersect another building (by sampling
# each shell's footprint corners/edges against other shells' local rects).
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
	var blds: Array = main.get_tree().get_nodes_in_group("enterable_building")
	var overl := 0
	for i in blds.size():
		var a: Node3D = blds[i]
		var ha: Vector2 = a.get_meta("half")
		var hit := false
		for j in blds.size():
			if i == j:
				continue
			var b: Node3D = blds[j]
			if a.global_position.distance_to(b.global_position) > 40.0:
				continue
			var hb: Vector2 = b.get_meta("half")
			var inv_b: Transform3D = b.global_transform.affine_inverse()
			for sx in [-0.9, -0.45, 0.0, 0.45, 0.9]:
				for sz in [-0.9, -0.45, 0.0, 0.45, 0.9]:
					var p: Vector3 = inv_b * (a.global_transform * Vector3(sx * ha.x, 1.0, sz * ha.y))
					if absf(p.x) < hb.x - 0.3 and absf(p.z) < hb.y - 0.3:
						hit = true
		if hit:
			overl += 1
	print("OVERLAP shells_overlapping_another=%d of %d" % [overl, blds.size()])
	quit()
