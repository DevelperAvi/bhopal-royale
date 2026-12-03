extends SceneTree
# Windowed: the lobby garage list must scroll by finger drag (even when the
# drag starts on a card), not select the card it started on, scroll by its
# scrollbar, and still select on a plain tap.
#   godot --path . --resolution 1280x720 --script res://tests/test_touch_scroll.gd
func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = idx
	t.position = root.get_final_transform() * pos # UI coords -> window pixels
	t.pressed = pressed
	Input.parse_input_event(t)

func _drag(idx: int, from: Vector2, to: Vector2, steps := 12) -> void:
	var prev := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		var d := InputEventScreenDrag.new()
		d.index = idx
		d.position = root.get_final_transform() * p
		d.relative = root.get_final_transform().basis_xform(p - prev)
		prev = p
		Input.parse_input_event(d)
		await process_frame

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _init() -> void:
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", true)
		prof.set("player_name", "Tester")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var flow: AppFlow = null
	while flow == null:
		await process_frame
		for n in root.find_children("*", "CanvasLayer", true, false):
			if n is AppFlow:
				flow = n
	await _frames(30)
	flow.call("_enter_lobby")
	await _frames(30)
	flow.call("_toggle_drawer", "garage")
	await _frames(20)
	var sc: ScrollContainer = flow.get("_drawer_scroll")
	var r := sc.get_global_rect()
	var bar := sc.get_v_scroll_bar()
	print("SCROLL rect=", r, " bar_w=", bar.size.x, " bar_visible=", bar.visible, " max=", bar.max_value - bar.page)
	var ok := true
	var sel0: String = flow.get("selected_vehicle_id")
	# 1) Drag up starting on a card (the 2nd card)
	var start := Vector2(r.position.x + r.size.x * 0.4, r.position.y + r.size.y * 0.7)
	_touch(0, start, true)
	await _frames(3)
	await _drag(0, start, start + Vector2(0, -260))
	_touch(0, start + Vector2(0, -260), false)
	await _frames(20)
	var s1 := sc.scroll_vertical
	var sel1: String = flow.get("selected_vehicle_id")
	print("DRAG scroll=", s1, " selected ", sel0, " -> ", sel1)
	ok = ok and s1 > 150 and sel1 == sel0
	# 2) Grab the scrollbar and pull it back to the top
	var bar_r := bar.get_global_rect()
	var gy := bar_r.position.y + bar_r.size.y * ((float(s1) + bar.page * 0.5) / maxf(bar.max_value, 1.0))
	var gp := Vector2(bar_r.get_center().x, gy)
	_touch(0, gp, true)
	await _frames(3)
	await _drag(0, gp, Vector2(gp.x, bar_r.position.y - 40))
	_touch(0, Vector2(gp.x, bar_r.position.y - 40), false)
	await _frames(10)
	var s2 := sc.scroll_vertical
	print("BAR scroll ", s1, " -> ", s2)
	ok = ok and s2 < s1 - 100
	# 3) A plain tap on a SELECT button still selects
	var target: Button = null
	var found := false
	for b in sc.find_children("*", "Button", true, false):
		if (b as Button).text == "SELECT" and r.encloses((b as Button).get_global_rect()):
			target = b
			found = true
			break
	if found:
		var tp := target.get_global_rect().get_center()
		_touch(0, tp, true)
		await _frames(3)
		_touch(0, tp, false)
		await _frames(10)
	var sel3: String = flow.get("selected_vehicle_id")
	print("TAP selected ", sel1, " -> ", sel3)
	ok = ok and found and sel3 != sel1 # (the tapped button is rebuilt, so don't touch it now)
	flow.set("selected_vehicle_id", sel0)
	flow.call("_save_to_profile")
	print("RESULT: ", "ALL PASS" if ok else "FAILURES")
	quit(0 if ok else 1)
