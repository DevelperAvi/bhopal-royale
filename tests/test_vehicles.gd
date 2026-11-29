extends SceneTree
# Headless driving checks: accelerate, turn, brake per vehicle type.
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
	root.get_tree().paused = false
	var player: Node3D = main.get_node("Player")
	player.force_eject_from_plane()
	for i in 30:
		await physics_frame
	# The real Old Bhopal map has no 150 m of open road for the accelerate /
	# turn / brake runs, so test in the empty ground band outside the play
	# walls (ground box reaches +-900 m, walls are at +-650 m), driving east.
	var spots: Array = [Vector3(-820.0, 1.5, 700.0), Vector3(-820.0, 1.5, 775.0), Vector3(-820.0, 1.5, 850.0)]
	var seen := {}
	for v in main.get_tree().get_nodes_in_group("vehicle"):
		var variant: String = str(v.get("vehicle_variant"))
		if variant == "boat" or seen.has(variant):
			continue
		seen[variant] = true
		# Put the vehicle on open ground far from buildings.
		v.global_position = spots[(seen.size() - 1) % spots.size()]
		v.global_rotation = Vector3(0.0, PI * 0.5, 0.0) # local +Z = world +X
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		for i in 60:
			await physics_frame
		v.enter(player)
		for i in 5:
			await physics_frame
		var pel: Node3D = (player.get("rig_parts") as Dictionary).get("pelvis")
		var seat: Node3D = v.get("driver_seat")
		if pel and seat:
			var hip_local: Vector3 = v.global_transform.affine_inverse() * pel.global_position
			var cushion_top: float = seat.position.y + 0.42
			print("SEAT %-14s hips_y=%.2f cushion_top=%.2f gap=%+.2f" % [variant, hip_local.y, cushion_top, hip_local.y - cushion_top])
		var t_start: float = Time.get_ticks_msec()
		player.set_touch_move(Vector2(0, -0.6)) # throttle, no boost
		var t_to_10 := -1.0
		var max_spd := 0.0
		var str_yaw := 0.0
		var str_roll := 0.0
		for i in 360:
			await physics_frame
			var s: float = v.linear_velocity.length()
			max_spd = maxf(max_spd, s)
			if i > 60:
				str_yaw = maxf(str_yaw, absf(v.angular_velocity.y))
				str_roll = maxf(str_roll, absf(asin(clampf(v.global_transform.basis.x.y, -1.0, 1.0))))
			if t_to_10 < 0.0 and s >= 10.0:
				t_to_10 = i / 60.0
		print("STRAIGHT %-14s yaw_wobble_max=%.1f deg/s roll_max=%.1f deg (no steering input)" % [variant, rad_to_deg(str_yaw), rad_to_deg(str_roll)])
		var roll_max := 0.0
		var spd_in: float = v.linear_velocity.length()
		player.set_touch_move(Vector2(0.5, -0.6)) # half right steer at speed
		var yaw0: float = v.global_rotation.y
		var turned := 0.0
		var turn_t := 0.0
		for i in 300:
			await physics_frame
			roll_max = maxf(roll_max, acos(clampf(v.global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)))
			turned = rad_to_deg(absf(wrapf(v.global_rotation.y - yaw0, -PI, PI)))
			turn_t = i / 60.0
			if turned >= 90.0:
				break
		var spd_out: float = v.linear_velocity.length()
		player.set_touch_move(Vector2.ZERO)
		player.set("brake_held", true)
		var spd_before: float = v.linear_velocity.length()
		var stop_t := -1.0
		for i in 360:
			await physics_frame
			if v.linear_velocity.length() < 0.5:
				stop_t = i / 60.0
				break
		player.set("brake_held", false)
		v.global_position = spots[(seen.size() - 1) % spots.size()]
		v.global_rotation = Vector3(0.0, PI * 0.5, 0.0)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		for i in 30:
			await physics_frame
		# --- spin check: full throttle, then FULL steering lock under throttle ---
		player.set_touch_move(Vector2(0, -1.0))
		for i in 180:
			await physics_frame
		var spin_spd0: float = v.linear_velocity.length()
		player.set_touch_move(Vector2(1.0, -1.0))
		var max_yaw := 0.0
		var max_slip := 0.0
		var spin_total := 0.0
		var prev_yaw: float = v.global_rotation.y
		for i in 180:
			await physics_frame
			max_yaw = maxf(max_yaw, absf(v.angular_velocity.y))
			var hv := Vector3(v.linear_velocity.x, 0, v.linear_velocity.z)
			if hv.length() > 3.0:
				var hd: Vector3 = v.global_transform.basis.z
				hd.y = 0.0
				max_slip = maxf(max_slip, rad_to_deg(hd.normalized().angle_to(hv.normalized())))
			spin_total += absf(wrapf(v.global_rotation.y - prev_yaw, -PI, PI))
			prev_yaw = v.global_rotation.y
		player.set_touch_move(Vector2.ZERO)
		print("SPIN %-14s from %.1f m/s full lock 3s: max_yaw=%.0f deg/s slip_max=%.0f deg rotated=%.0f deg upright=%s" % [variant, spin_spd0, rad_to_deg(max_yaw), max_slip, rad_to_deg(spin_total), v.global_transform.basis.y.dot(Vector3.UP) > 0.7])
		player.set("brake_held", true)
		for i in 240:
			await physics_frame
		player.set("brake_held", false)
		# Back to the start of this vehicle's lane for the next checks.
		v.global_position = spots[(seen.size() - 1) % spots.size()]
		v.global_rotation = Vector3(0.0, PI * 0.5, 0.0)
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		for i in 60:
			await physics_frame
		var upright: bool = v.global_transform.basis.y.dot(Vector3.UP) > 0.7
		print("DRIVE %-14s 0-10=%.1fs top=%.1f turn90: %.0fdeg in %.1fs speed %.1f->%.1f tilt=%.0fdeg brake_from_%.0f=%.1fs upright=%s" % [variant, t_to_10, max_spd, turned, turn_t, spd_in, spd_out, rad_to_deg(roll_max), spd_before, stop_t, upright])
		# --- run-over: bot standing 15 m ahead in our path ---
		var bots: Array = main.get_tree().get_nodes_in_group("bot")
		var victim: Node3D = null
		for bb in bots:
			if is_instance_valid(bb) and float(bb.get("hp")) > 0.0:
				victim = bb
				break
		if victim:
			v.linear_velocity = Vector3.ZERO
			v.angular_velocity = Vector3.ZERO
			for i in 30:
				await physics_frame
			var fwd: Vector3 = v.global_transform.basis.z
			fwd.y = 0.0
			victim.set_physics_process(false) # stand still
			victim.global_position = v.global_position + fwd.normalized() * 15.0
			var hp0: float = float(victim.get("hp"))
			player.set_touch_move(Vector2(0, -1.0))
			var hit_spd := 0.0
			var min_z := 99.0
			var spd_at_min := 0.0
			var lx_at_min := 0.0
			for i in 180:
				await physics_frame
				if is_instance_valid(victim):
					# Steer at the target like a driver would (touch x>0 = steer right).
					var aim_l: Vector3 = v.global_transform.affine_inverse() * victim.global_position
					player.set_touch_move(Vector2(clampf(-aim_l.x * 0.8, -1.0, 1.0), -1.0))
				if is_instance_valid(victim):
					var lpd: Vector3 = v.global_transform.affine_inverse() * (victim.global_position + Vector3(0, 0.9, 0))
					if absf(lpd.z) < min_z:
						min_z = absf(lpd.z)
						spd_at_min = v.linear_velocity.length()
						lx_at_min = lpd.x
				if not is_instance_valid(victim) or float(victim.get("hp")) < hp0:
					hit_spd = v.linear_velocity.length()
					break
			player.set_touch_move(Vector2.ZERO)
			var hp1: float = float(victim.get("hp")) if is_instance_valid(victim) else 0.0
			print("RAM %-14s bot hp %.0f -> %.0f (%s) at %.1f m/s  closest_local_z=%.2f x=%.2f speed_there=%.1f" % [variant, hp0, hp1, "KILLED" if hp1 <= 0.0 else ("hit" if hp1 < hp0 else "MISSED"), hit_spd, min_z, lx_at_min, spd_at_min])
			if is_instance_valid(victim):
				victim.set_physics_process(true)
		# --- seat fire: stopped vehicle, bot 10 m straight ahead ---
		v.linear_velocity = Vector3.ZERO
		# The ram test can knock a bike over; stand it back up first.
		v.global_rotation = Vector3(0.0, v.global_rotation.y, 0.0)
		v.global_position += Vector3(0, 0.3, 0)
		v.angular_velocity = Vector3.ZERO
		player.set("brake_held", true)
		for i in 40:
			await physics_frame
		player.set("brake_held", false)
		if str(player.get("current_weapon")) != "assault_rifle":
			player.set_starting_loadout("assault_rifle")
		var tgt: Node3D = null
		for bb in main.get_tree().get_nodes_in_group("bot"):
			if is_instance_valid(bb) and float(bb.get("hp")) > 0.0:
				tgt = bb
				break
		if tgt:
			var fw: Vector3 = v.global_transform.basis.z
			fw.y = 0.0
			tgt.set_physics_process(false)
			# Bots only enable collision when they land from the plane drop.
			tgt.set_collision_layer_value(1, true)
			tgt.set_collision_mask_value(1, true)
			tgt.global_position = v.global_position + fw.normalized() * 10.0
			# Aim the orbit camera at the target's chest, as a player drags to aim.
			for i in 90:
				await physics_frame
			var cam3: Camera3D = main.get_viewport().get_camera_3d()
			var aim_pt: Vector3 = tgt.global_position + Vector3(0, 1.1, 0)
			var dcam: Vector3 = aim_pt - cam3.global_position
			player.set("_cam_orbit_yaw", 0.0)
			player.set("_cam_orbit_pitch", atan2(dcam.y, Vector2(dcam.x, dcam.z).length()))
			player.set("_drive_look_idle", 0.0)
			for i in 3:
				await physics_frame
			var cfw: Vector3 = -cam3.global_transform.basis.z
			print("  camdbg fwd_dot_target=%.2f cam_y=%.2f tgt_y=%.2f pitch_var=%.2f arm_rot=%s" % [cfw.dot((aim_pt - cam3.global_position).normalized()), cam3.global_position.y, aim_pt.y, float(player.get("_cam_orbit_pitch")), str((player.get("spring_arm") as Node3D).rotation)])
			var sp3: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
			var cam_from: Vector3 = cam3.global_position
			var cam_to: Vector3 = cam_from + (-cam3.global_transform.basis.z) * 60.0
			for layer_off in [false, true]:
				var saved: int = v.collision_layer
				if layer_off:
					v.collision_layer = 0
				var rq := PhysicsRayQueryParameters3D.create(cam_from, cam_to)
				rq.exclude = [player.get_rid()]
				var rr := sp3.intersect_ray(rq)
				v.collision_layer = saved
				print("  aimray vehicle_off=%s hit=%s dist=%.1f" % [layer_off, (rr.collider as Node).name if not rr.is_empty() else "none", cam_from.distance_to(rr.position) if not rr.is_empty() else -1.0])
			var thp0: float = float(tgt.get("hp")) + float(tgt.get("armor"))
			var ammo0: int = int((player.get("ammo") as Dictionary).get("assault_rifle", 0))
			player.set_fire_held(true)
			for i in 60:
				await physics_frame
			player.set_fire_held(false)
			var thp1: float = (float(tgt.get("hp")) + float(tgt.get("armor"))) if is_instance_valid(tgt) else 0.0
			var ammo1: int = int((player.get("ammo") as Dictionary).get("assault_rifle", 0))
			print("SEATFIRE %-14s shots=%d target_hp %.0f -> %.0f (%s)" % [variant, ammo0 - ammo1, thp0, thp1, "HIT" if thp1 < thp0 else "no hit"])
			if is_instance_valid(tgt):
				tgt.set_physics_process(true)
		v.request_exit()
		for i in 20:
			await physics_frame
	quit()
