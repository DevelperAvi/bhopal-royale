extends SceneTree
# Jump check at several map spots: standing and sprinting jumps must take
# off every time, reach a sensible height and land cleanly.
#   godot --headless --path . --script res://tests/test_jump.gd
const SPOTS := [Vector2(-820, 700), Vector2(104, 478), Vector2(330, 60), Vector2(257, -258), Vector2(93, 290), Vector2(-455, 237), Vector2(0, 0), Vector2(150, 150)]

func _init() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var gm: Node = main.get_node("GameManager")
	var waited := 0
	while not gm.get("world_ready") and waited < 7200:
		await process_frame
		waited += 1
	for i in 10:
		await physics_frame
	root.get_tree().paused = false
	var player: CharacterBody3D = main.get_node("Player")
	player.force_eject_from_plane()
	for i in 20:
		await physics_frame
	var fails := 0
	for s in SPOTS:
		player.global_position = gm.get_safe_spawn_position(s.x, s.y, false)
		player.velocity = Vector3.ZERO
		for i in 60:
			await physics_frame
		for run in [false, true]:
			if run:
				Input.action_press("move_forward")
				Input.action_press("sprint")
				for i in 45:
					await physics_frame
			var floor_frames := 0
			for i in 20:
				await physics_frame
				if player.is_on_floor():
					floor_frames += 1
			if not player.is_on_floor():
				print("JUMP spot=%s run=%s skipped (ran off a ledge, airborne)" % [s, run])
				Input.action_release("move_forward")
				Input.action_release("sprint")
				continue
			var y0: float = player.global_position.y
			var p0: Vector3 = player.global_position
			player.request_jump()
			await physics_frame
			await physics_frame
			var took_off: bool = player.velocity.y > 1.0
			var peak := y0
			var t := 0
			var landed := false
			for i in 180:
				await physics_frame
				t += 1
				peak = maxf(peak, player.global_position.y)
				if i > 3 and player.is_on_floor():
					landed = true
					break
			var dist := Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length()
			var ok := took_off and landed and (peak - y0) > 0.8
			if not ok:
				fails += 1
			print("JUMP spot=%s run=%s floor=%d/20 took_off=%s height=%.2f air=%.2fs dist=%.1f landed=%s %s" % [s, run, floor_frames, took_off, peak - y0, t / 60.0, dist, landed, "" if ok else "<-- FAIL"])
			Input.action_release("move_forward")
			Input.action_release("sprint")
			for i in 20:
				await physics_frame
	print("RESULT: %s" % ("ALL PASS" if fails == 0 else "FAILURES %d" % fails))
	quit(0 if fails == 0 else 1)
