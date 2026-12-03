extends SceneTree
# Windowed: in-match touch HUD (eye button + throwables slot/list).
#   godot --path . --resolution 1806x810 --script res://tests/capture_touch_hud.gd -- <out_dir>
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var gm: Node = main.get_node("GameManager")
	var waited := 0
	while not gm.get("world_ready") and waited < 7200:
		await process_frame
		waited += 1
	root.get_tree().paused = false
	var app: Node = gm.get("_app_flow")
	if app:
		if app is CanvasLayer:
			(app as CanvasLayer).visible = false
		elif app is CanvasItem:
			(app as CanvasItem).visible = false
	var player: Node = main.get_node("Player")
	player.force_eject_from_plane()
	player.global_position = gm.get_safe_spawn_position(104, 478, false)
	for i in 120:
		await physics_frame
	var th: TouchHUD = player.get("_touch_hud")
	th.visible = true
	player.throwables = {"frag": 3, "smoke": 2, "flashbang": 1}
	player.active_throwable = "smoke"
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("hud_1.png"))
	th.call("_toggle_throw_menu")
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("hud_2_menu.png"))
	# pick flash from the list
	var menu: Control = th.get("_throw_menu")
	var rows := menu.get_child(0).get_children()
	(rows[2] as Button).pressed.emit()
	for i in 10:
		await process_frame
	print("SELECTED ", player.active_throwable, " menu_closed=", th.get("_throw_menu") == null)
	# heal list: open, pick bandage, use it
	player.medkits = 1
	player.bandages = 3
	player.energy_drinks = 2
	player.hp = 40.0
	th.call("_toggle_item_menu", "heal")
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("hud_2b_heal.png"))
	var hrows := (th.get("_throw_menu") as Control).get_child(0).get_children()
	(hrows[1] as Button).pressed.emit()
	for i in 5:
		await process_frame
	(th.get("_heal_card") as Button).pressed.emit()
	print("HEAL active=", player.active_heal, " bandages=", player.bandages, " hp=", player.hp, " old_buttons_hidden=", not (th.get("_grenade_btn") as Button).visible and not (th.get("_med_btn") as Button).visible)
	# eye: hold + drag
	var eye: Button = th.get("_eye_btn")
	var c := eye.get_global_rect().get_center()
	var ev := InputEventScreenTouch.new()
	ev.index = 3
	ev.pressed = true
	ev.position = c
	th.call("_on_eye_input", ev)
	var yaw0: float = (player.get("spring_arm") as Node3D).rotation.y
	for k in 10:
		var d := InputEventScreenDrag.new()
		d.index = 3
		d.position = c + Vector2(12 * (k + 1), 0)
		th.call("_on_eye_input", d)
		await process_frame
	var yaw1: float = (player.get("spring_arm") as Node3D).rotation.y
	print("EYE freelook=", player.freelook_active, " cam_yaw_change=", yaw1 - yaw0)
	root.get_texture().get_image().save_png(out.path_join("hud_3_eye.png"))
	ev.pressed = false
	th.call("_on_eye_input", ev)
	for i in 40:
		await process_frame
	print("EYE released freelook=", player.freelook_active, " cam_yaw=", (player.get("spring_arm") as Node3D).rotation.y)
	quit()
