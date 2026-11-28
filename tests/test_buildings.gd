extends SceneTree
# Headless checks that converted buildings can really be entered.
# Run: godot --headless --path . --script res://tests/test_buildings.gd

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
		# 0.5 m: solid wall below the window sill (1.0 m) of the centred side window.
		var side_out: Vector3 = xf * Vector3(half.x + 3.0, 0.5, 0)
		var inside_low: Vector3 = xf * Vector3(0, 0.5, 0)
		var q2 := PhysicsRayQueryParameters3D.create(inside_low, side_out) # from inside outward: neighbours can't interfere
		var hit2 := space.intersect_ray(q2)
		if not hit2.is_empty() and hit2.collider.get_parent() == b:
			wall_ok += 1
		else:
			print("  wall-miss half=%s hit=%s cls=%s local=%s" % [half, (str(hit2.collider.get_parent().name) + " d=%.1f" % side_out.distance_to(hit2.position)) if not hit2.is_empty() else "none", (hit2.collider.get_parent().get_class() + "/" + str(hit2.collider.get_parent().get_script().get_global_name() if hit2.collider.get_parent().get_script() else "")) if not hit2.is_empty() else "", str((xf.affine_inverse() * hit2.position).snapped(Vector3(0.01,0.01,0.01))) if not hit2.is_empty() else ""])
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

	# ---- doors & windows ----
	root.get_tree().paused = false # the lobby menu pauses the game; a match runs unpaused
	var b0: Node3D = blds[0]
	var door: BuildingDoor = null
	var glass: Array = []
	for c in b0.get_children():
		if c is BuildingDoor:
			door = c
		elif c is BreakableWindow:
			glass.append(c)
	var fx_ok := door != null and glass.size() >= 1
	print("FIXTEST building has door=%s windows=%d" % [door != null, glass.size()])
	if fx_ok:
		var xf0: Transform3D = b0.global_transform
		var dl: Vector3 = b0.get_meta("door_local")
		var out_p: Vector3 = xf0 * (dl + Vector3(0, 0, 3.0))
		# just inside the doorway (not the room centre) so we test the doorway itself
		var in_p: Vector3 = xf0 * (dl + Vector3(0, 0, -0.8))
		door.set_open(false) # bots may have opened it
		for i in 40:
			await physics_frame
		var h1 := space.intersect_ray(PhysicsRayQueryParameters3D.create(out_p, in_p))
		var closed_blocks: bool = not h1.is_empty() and h1.collider is AnimatableBody3D
		door.set_open(true)
		for i in 40:
			await physics_frame
		var h2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(out_p, in_p))
		var open_clear: bool = h2.is_empty() or not (h2.collider is AnimatableBody3D)
		var own_body: Node = door.get_child(0)
		print("  dbg same_door=%s door_hinge=%s hit_at=%s out=%s in=%s" % [h2.get("collider") == own_body, door.global_position, h2.get("position"), out_p, in_p])
		print("FIXTEST door closed_blocks=%s open_clear=%s" % [closed_blocks, open_clear])

		var w: BreakableWindow = glass[0]
		var n: Vector3 = w.outward_world()
		var wp: Vector3 = w.global_position
		var h3 := space.intersect_ray(PhysicsRayQueryParameters3D.create(wp + n * 2.0, wp - n * 2.0))
		var glass_blocks: bool = not h3.is_empty() and h3.collider == w
		w.take_damage(10.0)
		for i in 3:
			await physics_frame
		var h4 := space.intersect_ray(PhysicsRayQueryParameters3D.create(wp + n * 2.0, wp - n * 2.0))
		var shot_clears: bool = w.broken and (h4.is_empty() or h4.collider != w)
		print("FIXTEST glass blocks=%s shot_breaks=%s" % [glass_blocks, shot_clears])

		var player: Node3D = main.get_node("Player")
		# The match starts in the plane with player collisions OFF; skydiving
		# turns them on. Without this the test player walked through walls.
		if player.has_method("force_eject_from_plane"):
			player.force_eject_from_plane()
		player.set("move_state", 3)
		player.global_position = Vector3(wp.x, wp.y - 1.6, wp.z) + n * 1.2
		var before := signf((player.global_position - wp).dot(n))
		var w2: BreakableWindow = glass[glass.size() - 1]
		if w2 != w:
			n = w2.outward_world()
			wp = w2.global_position
			player.global_position = Vector3(wp.x, wp.y - 1.6, wp.z) + n * 1.2
			before = signf((player.global_position - wp).dot(n))
		w2.vault(player)
		for i in 50:
			await physics_frame
		var after := signf((player.global_position - wp).dot(n))
		var vaulted: bool = before > 0.0 and after < 0.0 and w2.broken and player.is_physics_processing()
		print("FIXTEST vault inside=%s glass_broken=%s controls_back=%s" % [after < 0.0, w2.broken, player.is_physics_processing()])
		# Walk through an open door with the joystick (the real player path).
		var walked := 0
		var walk_tries := 0
		for bw in blds.slice(1, 9):
			var dd: BuildingDoor = null
			for c in bw.get_children():
				if c is BuildingDoor:
					dd = c
			if dd == null:
				continue
			walk_tries += 1
			dd.set_open(true)
			for i in 30:
				await physics_frame
			var bxf: Transform3D = bw.global_transform
			var out_dir: Vector3 = (bxf.basis * Vector3(0, 0, 1)).normalized()
			var dc: Vector3 = dd.centre_world()
			player.set_physics_process(true)
			# Alternate straight and angled approaches (the phone repro was angled).
			var side_dir: Vector3 = out_dir.cross(Vector3.UP).normalized()
			var angled: bool = walk_tries % 2 == 0
			var start_p: Vector3 = Vector3(dc.x, bxf.origin.y + 0.05, dc.z) + out_dir * 2.5 + (side_dir * 0.6 if angled else Vector3.ZERO)
			player.global_position = start_p
			player.velocity = Vector3.ZERO
			var aim: Vector3 = Vector3(dc.x, start_p.y, dc.z) - out_dir * 3.0
			player.look_at(aim, Vector3.UP)
			player.set_touch_move(Vector2(0, -1))
			for i in 150:
				await physics_frame
			player.set_touch_move(Vector2.ZERO)
			var depth: float = -(player.global_position - dc).dot(out_dir)
			if depth > 1.0:
				walked += 1
			else:
				print("  walk-fail depth=%.2f y=%.2f base_y=%.2f" % [depth, player.global_position.y, bxf.origin.y])
		print("FIXTEST walk_in_through_door %d/%d" % [walked, walk_tries])

		# Climb the stairs of two-storey buildings with the joystick.
		var climbed := 0
		var climb_tries := 0
		var nav_up := 0
		for bs in blds:
			if climb_tries >= 6:
				break
			if not bs.get_meta("two_storey", false):
				continue
			climb_tries += 1
			var stair: Dictionary = bs.get_meta("stair")
			var sxf: Transform3D = bs.global_transform
			var foot: Vector3 = sxf * Vector3(stair["x0"] - 0.6, 0.05, stair["z"])
			var head: Vector3 = sxf * Vector3(stair["x1"] + 0.6, stair["top_y"], stair["z"])
			player.global_position = foot
			player.velocity = Vector3.ZERO
			player.look_at(Vector3(head.x, foot.y, head.z), Vector3.UP)
			for i in 200:
				# Steer like a real thumb: aim the stick at the stair head relative to
				# the body's current facing (the motion code re-orients the body).
				var want: Vector3 = head - player.global_position
				want.y = 0.0
				var loc: Vector3 = player.global_transform.basis.inverse() * want.normalized()
				player.set_touch_move(Vector2(loc.x, loc.z).normalized())
				await physics_frame
			var up: float = player.global_position.y - sxf.origin.y
			player.set_touch_move(Vector2.ZERO)
			if up > float(stair["top_y"]) - 0.4:
				climbed += 1
			else:
				print("  climb-fail reached_y=%.2f pos_along=%.2f" % [up, (sxf.affine_inverse() * player.global_position).x])
				var cb: CharacterBody3D = player
				for k in cb.get_slide_collision_count():
					var sc := cb.get_slide_collision(k)
					print("    touching %s n=%s on_floor=%s vel=%s" % [(sc.get_collider() as Node).name, str(sxf.basis.inverse() * sc.get_normal()), cb.is_on_floor(), str(cb.velocity)])
			var p_from := NavigationServer3D.map_get_closest_point(nav_map, sxf * Vector3(0, 0.1, 0))
			var p_to := NavigationServer3D.map_get_closest_point(nav_map, head)
			var npath := NavigationServer3D.map_get_path(nav_map, p_from, p_to, true)
			# Path must END on the upper floor (navmesh sits ~0.4 m above surfaces
			# because of cell_height voxelisation, so compare against the snapped goal).
			if npath.size() > 0 and npath[npath.size() - 1].distance_to(p_to) < 0.6 and (npath[npath.size() - 1].y - sxf.origin.y) > float(stair["top_y"]) - 0.5:
				nav_up += 1
		print("FIXTEST stairs climbed %d/%d nav_upstairs %d/%d" % [climbed, climb_tries, nav_up, climb_tries])
		walked = walked if (climb_tries > 0 and climbed == climb_tries) else -1
		fx_ok = closed_blocks and open_clear and glass_blocks and shot_clears and vaulted and walked == walk_tries
	# Bots open a closed door they stand next to (grid lookup).
	var hud: Node = main.find_child("BuildingInteractHUD", true, false)
	var bot_door_ok := false
	if hud:
		var bdoor: BuildingDoor = null
		for bb in blds:
			for c in bb.get_children():
				if c is BuildingDoor and not c.is_open:
					bdoor = c
					break
			if bdoor:
				break
		var abot: Node3D = main.get_tree().get_first_node_in_group("bot")
		if bdoor and abot:
			abot.set_physics_process(false)
			abot.global_position = bdoor.centre_world() + Vector3(0, -1.0, 0) + (bdoor.get_parent().global_transform.basis * Vector3(0, 0, 1.2))
			hud._open_doors_for_bots()
			bot_door_ok = bdoor.is_open
	print("FIXTEST bot_opens_door=%s" % bot_door_ok)
	pass_all = pass_all and bot_door_ok
	pass_all = pass_all and fx_ok
	print("RESULT: %s" % ("ALL PASS" if pass_all else "FAILURES"))
	quit(0 if pass_all else 1)
