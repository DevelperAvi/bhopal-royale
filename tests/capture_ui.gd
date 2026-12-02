extends SceneTree
# Dev tool (windowed, not headless): renders every pre-match screen and saves
# PNGs of the game viewport to the directory passed after "--".
var out_dir := ""

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(out_dir + "/" + name + ".png")
	print("SHOT " + name)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://ui"
	var prof: Node = root.get_node_or_null("PlayerProfile")
	if prof:
		prof.set("permissions_granted", false)
		prof.set("player_name", "")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	var flow: AppFlow = null
	while flow == null:
		await process_frame
		for n in root.find_children("*", "CanvasLayer", true, false):
			if n is AppFlow:
				flow = n
	for i in 30:
		await process_frame
	await _shot("01_splash")
	for i in 600: # permission screen only shows on a first run
		if flow.get("_permission").visible or flow.get("_login").visible:
			break
		await process_frame
	flow.call("_show_only", flow.get("_permission"))
	for i in 10:
		await process_frame
	await _shot("02_permission")
	flow.call("_show_only", flow.get("_login"))
	for i in 10:
		await process_frame
	await _shot("03_login")
	if prof:
		prof.set("permissions_granted", true)
		prof.set("player_name", "Bhopali")
	flow.set("player_name", "Bhopali")
	flow.call("_enter_lobby")
	for i in 40:
		await process_frame
	await _shot("04_lobby")
	for i in 120:
		await process_frame
	await _shot("04b_lobby_2s")
	flow.call("_show_friends", true)
	for i in 15:
		await process_frame
	await _shot("04c_friends")
	flow.call("_show_friends", false)
	for v in ["motorcycle", "auto_rickshaw", "boat", "bhopal_jeep"]:
		flow.set("selected_vehicle_id", v)
		flow.call("_rebuild_preview_vehicle")
		for i in 20:
			await process_frame
		await _shot("04d_vehicle_" + v)
	for tab in ["clothes", "guns", "garage", "map", "career"]:
		flow.call("_toggle_drawer", tab)
		for i in 20:
			await process_frame
		await _shot("05_drawer_" + tab)
	flow.call("_toggle_drawer", "career")
	for i in 10:
		await process_frame
	flow.call("_open_rename_dialog")
	for i in 10:
		await process_frame
	await _shot("06_rename")
	var modal: Control = flow.get("_rename_modal")
	if modal:
		modal.visible = false
	flow.call("_open_settings_ui")
	for i in 15:
		await process_frame
	await _shot("07_settings")
	for n in root.find_children("*", "", true, false):
		if n is SettingsUI:
			n.call("_confirm_quit")
	for i in 10:
		await process_frame
	await _shot("07b_quit_confirm")
	for n in root.find_children("*", "", true, false):
		if n is SettingsUI:
			n.queue_free()
	for i in 5:
		await process_frame
	flow.call("_on_start_match")
	for i in 20:
		await process_frame
	await _shot("08_loading")
	quit()
