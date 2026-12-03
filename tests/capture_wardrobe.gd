extends SceneTree
# Windowed: opens the lobby wardrobe and screenshots each tab with a look.
#   godot --path . --resolution 1280x720 --script res://tests/capture_wardrobe.gd -- <out_dir>
func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(out: String, name: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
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
	var orig: String = flow.get("selected_character_id")
	flow.call("_toggle_drawer", "clothes")
	await _frames(10)
	var steps := [
		["body", "look:g=m,sk=3", "w1_base_male"],
		["body", "look:g=f,sk=2,hs=1", "w2_base_female"],
		["tops", "look:g=m,sk=4,hs=2,bd=1,tp=shirt,tpc=5,in=vest,bt=jeans,btc=3,sh=sneakers,shc=0", "w3_tops"],
		["bottoms", "look:g=f,sk=1,hs=0,tp=jacket,tpc=1,in=vest,inc=0,bt=jeans,btc=4,sh=boots,shc=1", "w4_bottoms"],
		["extras", "look:g=f,sk=3,hs=4,hc=3,tp=kurta,tpc=8,bt=chinos,btc=0,sh=sandals,shc=10,ey=aviators,ht=none", "w5_extras"],
		["shoes", "look:g=m,sk=6,hs=3,bd=3,tp=hoodie,tpc=7,bt=joggers,btc=1,sh=sneakers,shc=9,ey=shades,ht=cap,htc=1", "w6_shoes"],
	]
	for s in steps:
		flow.set("_wr_tab", s[0])
		var t0 := Time.get_ticks_msec()
		flow.call("_wr_apply", s[1])
		var ui_ms := Time.get_ticks_msec() - t0
		while flow.get("preview_ready_id") != s[1]:
			await process_frame
		print("APPLY ", s[2], " ui ", ui_ms, " ms, preview ready ", Time.get_ticks_msec() - t0, " ms")
		await _shot(out, s[2])
	# A tap on a real wardrobe button should change the look.
	flow.set("_wr_tab", "body")
	flow.call("_populate_drawer", "clothes")
	await _frames(5)
	var before: String = flow.get("selected_character_id")
	var hit := false
	for b in (flow.get("_drawer_content") as Node).find_children("*", "Button", true, false):
		if (b as Button).text == "FEMALE" or (b as Button).text == "MALE":
			if (b as Button).text == ("MALE" if before.contains("g=f") else "FEMALE"):
				(b as Button).pressed.emit()
				hit = true
				break
	await _frames(5)
	var after: String = flow.get("selected_character_id")
	print("GENDER TOGGLE ", hit, " ", before.substr(0, 12), " -> ", after.substr(0, 12))
	flow.call("_wr_apply", orig)
	print("RESULT: ", "ALL PASS" if hit and before != after else "FAILURES")
	quit()
