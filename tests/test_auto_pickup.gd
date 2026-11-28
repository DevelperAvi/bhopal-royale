extends SceneTree
# Headless check for PUBG-style auto pick-up.
# Run: godot --headless --path . --script res://tests/test_auto_pickup.gd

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
	var player: Node = main.get_node("Player")
	var gm: Node = main.get_node("GameManager")
	var ok := true

	# Helper: spawn a crate with a given item right under the player.
	var spawn := func(item: String) -> Node:
		var c := LootCrate.new()
		c.loot_type = item
		main.add_child(c)
		c.global_position = player.global_position
		c.add_to_group("loot_crate")
		gm.loot_crates.append(c)
		gm._refresh_caches()
		return c

	player.move_state = 3 # GROUND
	player.auto_pickup = true

	# 1) Consumable is always picked up.
	var meds_before: int = player.medkits
	spawn.call("medkit")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	if player.medkits != meds_before + 1:
		push_error("FAIL medkit not auto-picked (%d -> %d)" % [meds_before, player.medkits]); ok = false
	else:
		print("PASS medkit auto-picked")

	# 2) Gun goes into an empty slot.
	spawn.call("smg")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	if not player.weapon_slots.has("smg"):
		push_error("FAIL smg not auto-picked into empty slot: %s" % [player.weapon_slots]); ok = false
	else:
		print("PASS smg auto-picked: %s" % [player.weapon_slots])

	# 3) Fill second slot, then a third gun must NOT be auto-swapped.
	spawn.call("shotgun")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	var third: Node = spawn.call("sniper")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	if player.weapon_slots.has("sniper") or not is_instance_valid(third):
		push_error("FAIL sniper was auto-swapped: %s" % [player.weapon_slots]); ok = false
	else:
		print("PASS full slots -> sniper left on ground: %s" % [player.weapon_slots])
	third.queue_free()
	await process_frame

	# 4) Worse armour is skipped once better armour is worn.
	spawn.call("armor2")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	var worse: Node = spawn.call("armor1")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	if player.armor_capacity != 60.0 or not is_instance_valid(worse) or worse.is_queued_for_deletion():
		push_error("FAIL armour logic: cap=%s worse_taken=%s" % [player.armor_capacity, not is_instance_valid(worse)]); ok = false
	else:
		print("PASS armor2 taken, armor1 skipped")

	# 5) Turning the setting off disables it.
	player.auto_pickup = false
	worse.queue_free()
	await process_frame
	var b: int = player.bandages
	spawn.call("bandage")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	if player.bandages != b:
		push_error("FAIL picked up with auto_pickup off"); ok = false
	else:
		print("PASS auto_pickup=false respected")

	# 6) Nearby-loot list sees a crate auto pick-up skipped, and tapping it
	#    (pickup_crate) performs the manual gun swap.
	player.auto_pickup = true
	var swap: Node = spawn.call("sniper")
	player._auto_pickup_timer = 0.0
	player._auto_pickup_tick(0.3)
	var listed: Array = player.get_nearby_loot_crates(5)
	if not listed.has(swap):
		push_error("FAIL sniper crate missing from nearby list"); ok = false
	elif not player.pickup_crate(swap) or not player.weapon_slots.has("sniper"):
		push_error("FAIL manual pickup_crate swap: %s" % [player.weapon_slots]); ok = false
	else:
		print("PASS nearby list + manual swap: %s" % [player.weapon_slots])

	# 7) Regression: on phones the first finger becomes a fake mouse click
	#    (DEVICE_ID_EMULATION). It must never pull the trigger.
	player.set_fire_held(false)
	var fake := InputEventMouseButton.new()
	fake.device = InputEvent.DEVICE_ID_EMULATION
	fake.button_index = MOUSE_BUTTON_LEFT
	fake.pressed = true
	player._unhandled_input(fake)
	if player._fire_held:
		push_error("FAIL emulated touch-click set the trigger"); ok = false
	else:
		print("PASS emulated touch-click does not fire")

	print("RESULT: %s" % ("ALL PASS" if ok else "FAILURES"))
	quit(0 if ok else 1)
