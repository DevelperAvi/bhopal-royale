extends SceneTree
# Touch driving controls: two fingers (GAS + RIGHT arrow) at once must drive
# and steer; BRAKE must slow down; the joystick must be hidden while driving.
func _touch(hud: Node, cname: String, idx: int, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = down
	ev.position = Vector2(10, 10)
	hud._on_input(cname, ev)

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
	VehicleCombatHUD.force_touch_ui = true
	var player: Node3D = main.get_node("Player")
	player.force_eject_from_plane()
	for i in 20:
		await physics_frame
	var ok := true
	for v in main.get_tree().get_nodes_in_group("vehicle"):
		var variant: String = str(v.get("vehicle_variant"))
		if variant != "bhopal_jeep":
			continue
		# Open ground outside the play walls (as test_vehicles.gd): in the city a
		# fast SUV reached a building ~27 m ahead before the turn finished.
		v.global_position = Vector3(-820, 1.5, 700)
		v.global_rotation = Vector3.ZERO
		v.linear_velocity = Vector3.ZERO
		for i in 60:
			await physics_frame
		v.enter(player)
		for i in 10:
			await physics_frame
		var hud: Node = main.get_tree().root.find_child("VehicleCombatHUD", true, false)
		var th: Node = player.get("_touch_hud")
		var stick_hidden: bool = th == null or not (th.get("_stick_bg") as Control).visible
		print("CTRL hud_visible=%s joystick_hidden=%s" % [hud != null and (hud.get("_root") as Control).visible, stick_hidden])
		# GAS (finger 1) + RIGHT (finger 2) together
		_touch(hud, "gas", 1, true)
		for i in 90:
			await physics_frame
		var fwd_spd: float = v.linear_velocity.dot(v.global_transform.basis.z)
		# keep GAS held (finger 1) and add RIGHT (finger 2) for a short turn
		var yaw0: float = v.global_rotation.y
		_touch(hud, "right", 2, true)
		for i in 40:
			await physics_frame
		var spd: float = v.linear_velocity.length()
		var dyaw: float = rad_to_deg(wrapf(v.global_rotation.y - yaw0, -PI, PI))
		print("CTRL gas only: forward speed after 1.5 s = %.1f m/s (positive = forward)" % fwd_spd)
		_touch(hud, "right", 2, false)
		_touch(hud, "gas", 1, false)
		print("CTRL gas+right: speed=%.1f m/s yaw_change=%.0f deg (right turn = negative)" % [spd, dyaw])
		_touch(hud, "brake", 3, true)
		for i in 40:
			await physics_frame
		var spd2: float = v.linear_velocity.length()
		_touch(hud, "brake", 3, false)
		print("CTRL brake: %.1f -> %.1f m/s" % [spd, spd2])
		ok = (hud != null) and stick_hidden and fwd_spd > 8.0 and dyaw < -15.0 and spd2 < spd * 0.75
		v.request_exit()
		for i in 10:
			await physics_frame
		var stick_back: bool = th == null or (th.get("_stick_bg") as Control).visible
		print("CTRL after exit: joystick_visible=%s controls_hidden=%s" % [stick_back, not (hud.get("_root") as Control).visible])
		ok = ok and stick_back
		break
	print("RESULT: %s" % ("ALL PASS" if ok else "FAILURES"))
	quit(0 if ok else 1)
