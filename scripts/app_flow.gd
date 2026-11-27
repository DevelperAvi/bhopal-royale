extends CanvasLayer
class_name AppFlow

var game_manager: Node = null
var player_name: String = "Guest%d" % (randi() % 90000 + 10000)
var selected_character_id: String = "nawab_e_bhopal"
var selected_map_id: String = "bhopal_royale"
var selected_weapon_id: String = ""

const MAPS := [
	{"id": "bhopal_royale", "name": "Bhopal Royale", "desc": "Upper Lake to Old Bhopal — the full 1km warzone", "locked": false},
	{"id": "van_vihar", "name": "Van Vihar Wilds", "desc": "Same warzone under a dense foggy jungle atmosphere", "locked": false},
	{"id": "mp_nagar", "name": "MP Nagar Metro", "desc": "Urban high-rise map", "locked": true}
]

var _root: Control
var _splash: Control
var _permission: Control
var _login: Control
var _lobby: Control
var _panel_map: Control
var _panel_clothes: Control
var _panel_loadout: Control
var _panel_settings: Control

var _splash_bar: ProgressBar
var _splash_label: Label
var _splash_elapsed: float = 0.0
const SPLASH_DURATION := 1.8

var _name_edit: LineEdit
var _lobby_char_label: Label
var _lobby_map_label: Label
var _lobby_weapon_label: Label
var _clothes_buttons: Array = []
var _weapon_buttons: Array = []

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_build_splash()
	_build_permission()
	_build_login()
	_build_lobby()
	_build_map_panel()
	_build_clothes_panel()
	_build_loadout_panel()
	_build_settings_panel()

	_show_only(_splash)

func _process(delta: float) -> void:
	if _splash.visible:
		_splash_elapsed += delta
		var frac: float = clamp(_splash_elapsed / SPLASH_DURATION, 0.0, 1.0)
		_splash_bar.value = frac * 100.0
		_splash_label.text = "Loading Bhopal terrain & assets... %d%%" % int(frac * 100.0)
		if frac >= 1.0:
			_show_only(_permission)

func _show_only(target: Control) -> void:
	for c in [_splash, _permission, _login, _lobby, _panel_map, _panel_clothes, _panel_loadout, _panel_settings]:
		c.visible = (c == target)

func _panel_base(title_text: String) -> Dictionary:
	var panel := Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(panel)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.09, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(620, 460)
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	box.add_child(vbox)

	if title_text != "":
		var title := Label.new()
		title.text = title_text
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 26)
		title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
		vbox.add_child(title)

	return {"panel": panel, "vbox": vbox}

# ---------- splash ----------

func _build_splash() -> void:
	_splash = Control.new()
	_splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_splash)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.07, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	var logo := Label.new()
	logo.text = "BHOPAL ROYALE"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 52)
	logo.add_theme_color_override("font_color", Color(1.0, 0.82, 0.2))
	vbox.add_child(logo)

	var tagline := Label.new()
	tagline.text = "Drop. Loot. Survive the Lake City."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 16)
	tagline.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	vbox.add_child(tagline)

	_splash_bar = ProgressBar.new()
	_splash_bar.custom_minimum_size = Vector2(420, 18)
	_splash_bar.max_value = 100.0
	vbox.add_child(_splash_bar)

	_splash_label = Label.new()
	_splash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_splash_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_splash_label)

# ---------- permissions ----------

func _build_permission() -> void:
	var built := _panel_base("PERMISSIONS REQUIRED")
	_permission = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	var rows := [
		"Storage — save match stats & settings",
		"Microphone — squad voice chat (future update)",
		"Location — regional matchmaking"
	]
	for r in rows:
		var row := Label.new()
		row.text = "✓  " + r
		row.add_theme_font_size_override("font_size", 15)
		vbox.add_child(row)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer)

	var btn := Button.new()
	btn.text = "ALLOW ALL & CONTINUE"
	btn.custom_minimum_size = Vector2(0, 46)
	btn.pressed.connect(func():
		if OS.get_name() == "Android":
			OS.request_permissions()
		_show_only(_login)
	)
	vbox.add_child(btn)

# ---------- login ----------

func _build_login() -> void:
	var built := _panel_base("WELCOME, SOLDIER")
	_login = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	var sub := Label.new()
	sub.text = "Sign in to drop into Bhopal"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	vbox.add_child(sub)

	_name_edit = LineEdit.new()
	_name_edit.text = player_name
	_name_edit.placeholder_text = "Player name"
	_name_edit.custom_minimum_size = Vector2(0, 42)
	vbox.add_child(_name_edit)

	var login_btn := Button.new()
	login_btn.text = "LOGIN AS GUEST"
	login_btn.custom_minimum_size = Vector2(0, 46)
	login_btn.pressed.connect(func():
		if _name_edit.text.strip_edges() != "":
			player_name = _name_edit.text.strip_edges()
		_show_only(_lobby)
	)
	vbox.add_child(login_btn)

	for provider in ["Login with Google (Coming Soon)", "Login with Facebook (Coming Soon)"]:
		var disabled_btn := Button.new()
		disabled_btn.text = provider
		disabled_btn.disabled = true
		disabled_btn.custom_minimum_size = Vector2(0, 38)
		vbox.add_child(disabled_btn)

# ---------- lobby ----------

func _build_lobby() -> void:
	_lobby = Control.new()
	_lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_lobby)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.06, 0.1, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_bottom", 24)
	_lobby.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 16)
	margin.add_child(outer)

	var top_row := HBoxContainer.new()
	outer.add_child(top_row)

	var welcome := Label.new()
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	var lvl: int = int(profile.get("level")) if profile != null else 1
	var xp_val: int = int(profile.get("xp")) if profile != null else 0
	welcome.text = "Welcome, %s  (Level %d, %d XP)" % [player_name, lvl, xp_val]
	welcome.add_theme_font_size_override("font_size", 22)
	welcome.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	welcome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(welcome)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT GAME"
	quit_btn.custom_minimum_size = Vector2(140, 36)
	quit_btn.pressed.connect(func(): get_tree().quit())
	top_row.add_child(quit_btn)

	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 24)
	outer.add_child(info_row)

	_lobby_map_label = Label.new()
	info_row.add_child(_lobby_map_label)
	_lobby_char_label = Label.new()
	info_row.add_child(_lobby_char_label)
	_lobby_weapon_label = Label.new()
	info_row.add_child(_lobby_weapon_label)
	_refresh_lobby_labels()

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 14)
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(nav_row)

	_add_nav_button(nav_row, "MAP", func(): _show_only(_panel_map))
	_add_nav_button(nav_row, "CLOTHES", func(): _show_only(_panel_clothes))
	_add_nav_button(nav_row, "LOADOUT", func(): _show_only(_panel_loadout))
	_add_nav_button(nav_row, "SETTINGS", func(): _show_only(_panel_settings))

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(filler)

	var start_btn := Button.new()
	start_btn.text = "START MATCH — DROP IN"
	start_btn.custom_minimum_size = Vector2(0, 64)
	start_btn.add_theme_font_size_override("font_size", 22)
	start_btn.pressed.connect(_on_start_match)
	outer.add_child(start_btn)

func _add_nav_button(parent: Control, label: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(150, 46)
	btn.pressed.connect(cb)
	parent.add_child(btn)

func _refresh_lobby_labels() -> void:
	var map_name := "Bhopal Royale"
	for m in MAPS:
		if m["id"] == selected_map_id:
			map_name = m["name"]
	_lobby_map_label.text = "Map: %s" % map_name
	_lobby_char_label.text = "Fighter: %s" % Characters.get_data(selected_character_id)["display_name"]
	_lobby_weapon_label.text = "Drop Weapon: %s" % (Player.WEAPON_TABLE[selected_weapon_id]["label"] if selected_weapon_id != "" else "None (loot on ground)")

func _on_start_match() -> void:
	_root.visible = false
	if game_manager and game_manager.has_method("begin_match"):
		game_manager.begin_match(selected_character_id, selected_weapon_id, selected_map_id)
	queue_free()

# ---------- map panel ----------

func _build_map_panel() -> void:
	var built := _panel_base("SELECT MAP")
	_panel_map = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	for m in MAPS:
		var btn := Button.new()
		btn.text = "%s  —  %s%s" % [m["name"], m["desc"], "  [LOCKED]" if m["locked"] else ""]
		btn.custom_minimum_size = Vector2(0, 50)
		btn.disabled = m["locked"]
		var mid: String = m["id"]
		btn.pressed.connect(func():
			selected_map_id = mid
			_refresh_lobby_labels()
			_show_only(_lobby)
		)
		vbox.add_child(btn)

	_add_back_button(vbox, _lobby)

# ---------- clothes (character) panel ----------

func _build_clothes_panel() -> void:
	var built := _panel_base("SELECT YOUR FIGHTER")
	_panel_clothes = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	for id in Characters.get_ids():
		var data := Characters.get_data(id)
		var btn := Button.new()
		btn.text = "%s  —  %s  [%s]" % [data["display_name"], data["description"], data["perk_label"]]
		btn.custom_minimum_size = Vector2(0, 50)
		btn.toggle_mode = true
		btn.button_pressed = (id == selected_character_id)
		var cid: String = id
		btn.pressed.connect(func():
			selected_character_id = cid
			for b in _clothes_buttons:
				b.button_pressed = (b == btn)
			_refresh_lobby_labels()
		)
		_clothes_buttons.append(btn)
		vbox.add_child(btn)

	_add_back_button(vbox, _lobby)

# ---------- loadout (gun) panel ----------

func _build_loadout_panel() -> void:
	var built := _panel_base("SELECT STARTING LOADOUT")
	_panel_loadout = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	var sub := Label.new()
	sub.text = "Optional — drop armed, or find weapons on the ground"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	vbox.add_child(sub)

	var options := [
		{"id": "", "label": "No Preference — Find Weapons On Ground"},
		{"id": "assault_rifle", "label": "Assault Rifle — balanced full-auto"},
		{"id": "sniper", "label": "Sniper Rifle — high damage, precision"},
		{"id": "shotgun", "label": "Shotgun — devastating up close"}
	]
	for opt in options:
		var btn := Button.new()
		btn.text = opt["label"]
		btn.custom_minimum_size = Vector2(0, 50)
		btn.toggle_mode = true
		btn.button_pressed = (opt["id"] == selected_weapon_id)
		var wid: String = opt["id"]
		btn.pressed.connect(func():
			selected_weapon_id = wid
			for b in _weapon_buttons:
				b.button_pressed = (b == btn)
			_refresh_lobby_labels()
		)
		_weapon_buttons.append(btn)
		vbox.add_child(btn)

	_add_back_button(vbox, _lobby)

# ---------- settings panel ----------

func _build_settings_panel() -> void:
	var built := _panel_base("SETTINGS")
	_panel_settings = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	vbox.add_child(_labeled_slider("Mouse / Look Sensitivity", 0.001, 0.008, 0.003, func(v):
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.mouse_sensitivity = v
	))

	vbox.add_child(_labeled_slider("Master Volume", 0.0, 1.0, 0.8, func(v):
		var idx := AudioServer.get_bus_index("Master")
		AudioServer.set_bus_volume_db(idx, linear_to_db(max(v, 0.001)))
	))

	var touch_btn := CheckButton.new()
	touch_btn.text = "Force Touch Controls On"
	touch_btn.pressed.connect(func():
		var player := get_tree().get_first_node_in_group("player")
		if player and player._touch_hud:
			player._touch_hud.visible = touch_btn.button_pressed
	)
	vbox.add_child(touch_btn)

	var gyro_btn := CheckButton.new()
	gyro_btn.text = "Gyroscope Aim"
	gyro_btn.pressed.connect(func():
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("set_gyro_enabled"):
			player.set_gyro_enabled(gyro_btn.button_pressed)
	)
	vbox.add_child(gyro_btn)

	vbox.add_child(_labeled_slider("Gyroscope Sensitivity", 0.5, 5.0, 2.0, func(v):
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.gyro_sensitivity = v
	))

	_add_back_button(vbox, _lobby)

func _labeled_slider(label_text: String, min_v: float, max_v: float, default_v: float, on_change: Callable) -> VBoxContainer:
	var box := VBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	box.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = (max_v - min_v) / 100.0
	slider.value = default_v
	slider.custom_minimum_size = Vector2(0, 24)
	slider.value_changed.connect(on_change)
	box.add_child(slider)
	return box

func _add_back_button(vbox: VBoxContainer, target: Control) -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)
	var back := Button.new()
	back.text = "BACK TO LOBBY"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(func(): _show_only(target))
	vbox.add_child(back)
