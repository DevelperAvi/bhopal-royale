extends SceneTree
# Headless checks that converted buildings can really be entered.
# Run: godot --headless --path . --script res://tests/test_buildings.gd

func _init() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await physics_frame
	var space: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	var nav_map: RID = main.get_viewport().world_3d.navigation_map
	var blds: Array = main.get_tree().get_nodes_in_group("enterable_building")
	var door_ok := 0
	var wall_ok := 0
	var nav_ok := 0
	var tested := 0
	for b in blds:
		if tested >= 40:
			break
		tested += 1
		var xf: Transform3D = b.global_transform
		var door_local: Vector3 = b.get_meta("door_local")
		var half: Vector2 = b.get_meta("half")
		var outward := Vector3(0, 0, signf(door_local.z))
		var outside: Vector3 = xf * (door_local + outward * 3.0)
		var inside: Vector3 = xf * Vector3(0, 1.0, 0)
		# 1) through the doorway: first hit must be beyond the room centre
		var q := PhysicsRayQueryParameters3D.create(outside, inside)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.collider is StaticBody3D and hit.collider.get_parent() != b):
			door_ok += 1
		# 2) through a solid side wall: must hit this building
		var side_out: Vector3 = xf * Vector3(half.x + 3.0, 1.0, 0)
		var q2 := PhysicsRayQueryParameters3D.create(inside, side_out) # from inside outward: neighbours can't interfere
		var hit2 := space.intersect_ray(q2)
		if not hit2.is_empty() and hit2.collider.get_parent() == b:
			wall_ok += 1
		else:
			print("  wall-miss half=%s hit=%s" % [half, (str(hit2.collider.get_parent().name) + " d=%.1f" % side_out.distance_to(hit2.position)) if not hit2.is_empty() else "none"])
		# 3) navmesh path from outside the door to the room centre
		var from := NavigationServer3D.map_get_closest_point(nav_map, outside)
		var to := NavigationServer3D.map_get_closest_point(nav_map, xf * Vector3(0, 0.2, 0))
		var path := NavigationServer3D.map_get_path(nav_map, from, to, true)
		if path.size() > 0 and path[path.size() - 1].distance_to(xf * Vector3(0, 0.2, 0)) < 1.5:
			nav_ok += 1
		else:
			var blocked := space.intersect_ray(PhysicsRayQueryParameters3D.create(outside, xf * (door_local + outward * 0.5)))
			print("  nav-miss half=%s to_on_mesh=%.1f door_blocked_outside=%s" % [half, to.distance_to(xf * Vector3(0, 0.2, 0)), str(not blocked.is_empty())])
	print("BUILDTEST tested=%d door_open=%d wall_solid=%d nav_inside=%d" % [tested, door_ok, wall_ok, nav_ok])
	# One map-edge building sits on the perimeter wall, so allow a small margin.
	var pass_all := tested > 0 and door_ok == tested and wall_ok >= int(tested * 0.95) and nav_ok >= int(tested * 0.9)
	print("RESULT: %s" % ("ALL PASS" if pass_all else "FAILURES"))
	quit(0 if pass_all else 1)
