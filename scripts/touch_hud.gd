extends CanvasLayer
class_name TouchHUD

const LAYOUT_SAVE_PATH := "user://hud_layout.save"
const LAYOUT_VERSION := 4

# Default screen positions for every draggable element, keyed by name.
# PUBG-Mobile-style default arrangement.
#  - left-anchored keys (stick, fire_left, lean_*, bag, walk) are relative to the
#    screen's bottom-left corner;
#  - right-cluster keys are relative to the 377x237 "buttons" box whose
#    bottom-right sits 18px from the screen's bottom-right corner;
#  - "slots" is relative to bottom-center; "map" is relative to top-right.
const DEFAULT_LAYOUT := {
	"stick": Vector2(36, -196),
	"fire_left": Vector2(60, -318), # clear of the enlarged joystick ring (r~97 drawn)
	"lean_l": Vector2(36, -380),
	"lean_r": Vector2(102, -380),
	"bag": Vector2(196, -64),
	"walk": Vector2(196, -116),
	"fire_right": Vector2(196, 64),
	"scope": Vector2(310, 28),
	"jump": Vector2(310, 100),
	"crouch": Vector2(238, 174),
	"prone": Vector2(310, 172),
	"reload": Vector2(124, 120),
	"mode": Vector2(124, 70),
	"sit": Vector2(166, 182),
	"loot": Vector2(196, 0),
	"grenade": Vector2(112, -54),
	"med": Vector2(178, -54),
	"bandage": Vector2(244, -54),
	"boost": Vector2(310, -54),
	"slots": Vector2(-222, -66),
	"map": Vector2(-202, 14),
	"chat": Vector2(-252, 14),
	"eye": Vector2(-196, 132)
}

const DISPLAY_NAMES := {
	"stick": "Move Joystick",
	"fire_left": "Fire (Left)",
	"fire_right": "Fire (Right)",
	"lean_l": "Peek Left",
	"lean_r": "Peek Right",
	"bag": "Backpack",
	"walk": "Slow Walk",
	"scope": "Scope / ADS",
	"jump": "Jump / Parachute",
	"crouch": "Crouch / Dive",
	"prone": "Prone",
	"reload": "Reload / Horn",
	"mode": "Fire Mode",
	"sit": "Sit / Lights",
	"loot": "Enter / Exit / Use",
	"grenade": "Throwable",
	"med": "Medkit",
	"bandage": "Bandage",
	"boost": "Boost",
	"slots": "Weapon Slots",
	"map": "Map",
	"chat": "Quick Chat",
	"eye": "Free Look (Eye)"
}

var player: Node = null
var _layout: Dictionary = {}
var _scales: Dictionary = {}
var _alphas: Dictionary = {}
var _draggables: Dictionary = {} # key -> Control
var _draggable_order: Array[String] = []
var _saved_mouse_filters: Array = [] # [{node: Control, filter: int}]

var _edit_mode: bool = false
var _selected_key: String = ""
var _drag_key: String = ""
var _drag_touch_index: int = -1
var _drag_start_touch: Vector2 = Vector2.ZERO
var _drag_start_pos: Vector2 = Vector2.ZERO
var _snap_enabled: bool = true
var _snap_guide_x: float = -1.0
var _snap_guide_y: float = -1.0

var _edit_overlay: Control = null
var _edit_banner: Control = null
var _edit_sel_label: Label = null
var _edit_size_slider: HSlider = null
var _edit_size_val: Label = null
var _edit_alpha_slider: HSlider = null
var _edit_alpha_val: Label = null
var _edit_snap_btn: Button = null
var _edit_reset_one_btn: Button = null
var _syncing_edit_sliders: bool = false

var _layout_btn: Button = null
var _menu_btn: Button = null

var _stick_bg: Control
var _stick_knob: Control
var _stick_touch_index: int = -1
const STICK_RADIUS := 70.0
const STICK_CENTER := Vector2(70.0, 70.0)

var _look_zone: Control
var _look_touch_index: int = -1
var _look_last_pos: Vector2 = Vector2.ZERO

var _left_fire_btn: Control
var _right_fire_btn: Control
var _left_fire_index: int = -1
var _fire_drag_index: int = -1
var _fire_drag_last: Vector2 = Vector2.ZERO

var _jump_btn: Button
var _use_btn: Button
var _scope_btn: Button
var _reload_btn: Button
var _mode_btn: Button
var _grenade_btn: Button
var _bandage_btn: Button
var _crouch_btn: Button
var _prone_btn: Button
var _sit_btn: Button
var _walk_btn: Button
var _boost_btn: Button
var _map_btn: Button
var _chat_btn: Button
var _eye_btn: Button
var _eye_index: int = -1
var _eye_last: Vector2 = Vector2.ZERO
var _throw_card: Button
var _throw_menu: PanelContainer
var _heal_card: Button
var _menu_kind: String = ""
var _lean_l_btn: Button
var _lean_r_btn: Button
var _bag_btn: Button
var _slot_btns: Array = []
var _slot_cards: Array = []  # Array of weapon card Control nodes (slots 0 and 1)
var _slots_row: Control
var _left_box: Control
var _med_btn: Button
var _sprint_lock_armed: bool = false
var _sprint_lock_badge: Control
var _loot_list: VBoxContainer
var _loot_list_key: String = ""

func bind_player(p: Node) -> void:
	player = p
	_load_layout()
	_build()
	apply_global_hud_style(SettingsManager.touch_hud_scale, SettingsManager.touch_hud_opacity)
	visible = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()

func _pos(key: String) -> Vector2:
	return _layout.get(key, DEFAULT_LAYOUT[key])

func _load_layout() -> void:
	if not FileAccess.file_exists(LAYOUT_SAVE_PATH):
		return
	var f := FileAccess.open(LAYOUT_SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var data = f.get_var()
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var ver: int = int(data.get("_v", 0))
	if ver == LAYOUT_VERSION:
		var pos_dict = data.get("pos", {})
		if pos_dict is Dictionary:
			_layout = pos_dict
		var sc_dict = data.get("scales", {})
		if sc_dict is Dictionary:
			_scales = sc_dict
		var al_dict = data.get("alphas", {})
		if al_dict is Dictionary:
			_alphas = al_dict
	elif ver == 2:
		for key in DEFAULT_LAYOUT:
			if data.has(key) and data[key] is Vector2:
				_layout[key] = data[key]

func _save_layout() -> void:
	var f := FileAccess.open(LAYOUT_SAVE_PATH, FileAccess.WRITE)
	if not f:
		return
	f.store_var({
		"_v": LAYOUT_VERSION,
		"pos": _layout,
		"scales": _scales,
		"alphas": _alphas
	})
	f.close()

func _register(key: String, control: Control) -> void:
	_draggables[key] = control
	if not _draggable_order.has(key):
		_draggable_order.append(key)

func apply_global_hud_style(hud_scale: float, hud_opacity: float) -> void:
	for key in _draggables:
		_apply_control_transform(key, hud_scale, hud_opacity)

func _apply_control_transform(key: String, global_scale: float = -1.0, global_alpha: float = -1.0) -> void:
	if not _draggables.has(key):
		return
	var ctrl: Control = _draggables[key]
	if not is_instance_valid(ctrl):
		return
	var gs: float = SettingsManager.touch_hud_scale if global_scale < 0.0 else global_scale
	var ga: float = SettingsManager.touch_hud_opacity if global_alpha < 0.0 else global_alpha
	var local_s: float = float(_scales.get(key, 1.0))
	var local_a: float = float(_alphas.get(key, 1.0))
	var s: float = clampf(local_s * gs, 0.55, 1.85)
	var a: float = clampf(local_a * ga, 0.20, 1.0)
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(s, s)
	ctrl.modulate = Color(1.0, 1.0, 1.0, a)
	if key == "stick":
		_sync_sprint_badge_pos()

func _sync_sprint_badge_pos() -> void:
	if _sprint_lock_badge and _stick_bg:
		_sprint_lock_badge.position = _stick_bg.position + Vector2(STICK_CENTER.x - 15.0, -34.0)

func _build() -> void:
	layer = 5

	# Look zone first so every button added afterwards sits above it and
	# receives touches before the camera-drag area does.
	_look_zone = Control.new()
	_look_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_look_zone.offset_left = 240.0
	_look_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	_look_zone.gui_input.connect(_on_look_input)
	add_child(_look_zone)

	# Zero-size box pinned to the bottom-left corner; children use plain local
	# positions (negative y = up), so edit-mode drags save/restore correctly.
	_left_box = Control.new()
	_left_box.anchor_left = 0.0
	_left_box.anchor_top = 1.0
	_left_box.anchor_right = 0.0
	_left_box.anchor_bottom = 1.0
	_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left_box)

	_stick_bg = Control.new()
	_stick_bg.position = _pos("stick")
	_stick_bg.size = Vector2(140, 140)
	_stick_bg.mouse_filter = Control.MOUSE_FILTER_PASS
	_stick_bg.draw.connect(func():
		_stick_bg.draw_circle(STICK_CENTER, STICK_RADIUS, Color(0.05, 0.08, 0.1, 0.35))
		_stick_bg.draw_arc(STICK_CENTER, STICK_RADIUS, 0, TAU, 40, UITheme.COL_UTILITY.lightened(0.2), 2.0)
		_stick_bg.draw_arc(STICK_CENTER, STICK_RADIUS - 10.0, 0, TAU, 40, Color(1, 1, 1, 0.15), 1.0)
	)
	_stick_bg.gui_input.connect(_on_stick_input)
	_left_box.add_child(_stick_bg)
	_register("stick", _stick_bg)

	# Icon-only sprint lock indicator above joystick (replaces text label)
	_sprint_lock_badge = Control.new()
	_sprint_lock_badge.size = Vector2(30, 30)
	_sync_sprint_badge_pos()
	_sprint_lock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprint_lock_badge.visible = false
	_sprint_lock_badge.draw.connect(func():
		var c := Vector2(15, 15)
		var locked: bool = player != null and player.get("auto_run") == true
		var hot: bool = _sprint_lock_armed or locked
		var col: Color = UITheme.COL_GOLD if hot else Color(0.85, 0.90, 0.96, 0.78)
		_sprint_lock_badge.draw_circle(c, 13.0, Color(0.06, 0.09, 0.14, 0.80))
		_sprint_lock_badge.draw_arc(c, 13.0, 0, TAU, 24, col, 2.0)
		if locked:
			# Padlock silhouette
			_sprint_lock_badge.draw_arc(c + Vector2(0, -2.5), 4.2, PI, TAU, 14, col, 2.0)
			_sprint_lock_badge.draw_rect(Rect2(c + Vector2(-5.5, -1.0), Vector2(11.0, 8.5)), col)
		else:
			# Double upward chevron sprint arrow
			_sprint_lock_badge.draw_polyline(PackedVector2Array([c + Vector2(-5, 1), c + Vector2(0, -5), c + Vector2(5, 1)]), col, 2.2)
			_sprint_lock_badge.draw_polyline(PackedVector2Array([c + Vector2(-5, 6), c + Vector2(0, 0), c + Vector2(5, 6)]), col, 2.2)
	)
	_left_box.add_child(_sprint_lock_badge)

	_stick_knob = Control.new()
	_stick_knob.position = Vector2(50, 50)
	_stick_knob.size = Vector2(40, 40)
	_stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_knob.draw.connect(func():
		_stick_knob.draw_circle(Vector2(20, 20), 20.0, Color(0.9, 0.92, 0.95, 0.55))
		_stick_knob.draw_circle(Vector2(16, 16), 7.0, Color(1, 1, 1, 0.35))
		_stick_knob.draw_arc(Vector2(20, 20), 20.0, 0, TAU, 32, UITheme.COL_UTILITY, 1.5)
	)
	_stick_bg.add_child(_stick_knob)

	_left_fire_btn = _make_fire_pad("fire_left", Vector2(76, 76), true)
	_left_box.add_child(_left_fire_btn)
	_register("fire_left", _left_fire_btn)

	var buttons := Control.new()
	buttons.anchor_left = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_right = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = -395.0
	buttons.offset_top = -255.0
	buttons.offset_right = -18.0
	buttons.offset_bottom = -18.0
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)

	_right_fire_btn = _make_fire_pad("fire_right", Vector2(98, 98), false)
	buttons.add_child(_right_fire_btn)
	_register("fire_right", _right_fire_btn)

	_scope_btn = _add_tap_button(buttons, "scope", "scope", Vector2(62, 62), UITheme.COL_UTILITY, func(): player.request_scope_toggle())

	_jump_btn = Button.new()
	_jump_btn.text = ""
	_jump_btn.position = _pos("jump")
	_jump_btn.size = Vector2(62, 62)
	_jump_btn.set_meta("corner", 31)
	UITheme.apply_hud_button(_jump_btn, UITheme.COL_NEUTRAL, 31)
	_attach_icon_overlay(_jump_btn, "jump")
	_jump_btn.button_down.connect(func():
		if _edit_mode:
			return
		if player.move_state == 4: # DRIVING
			player.set_brake_held(true)
		else:
			player.request_jump()
	)
	_jump_btn.button_up.connect(func():
		if player.move_state == 4:
			player.set_brake_held(false)
	)
	buttons.add_child(_jump_btn)
	_register("jump", _jump_btn)

	_crouch_btn = _add_tap_button(buttons, "crouch", "crouch", Vector2(62, 58), UITheme.COL_NEUTRAL, func(): player.request_crouch_toggle())
	_prone_btn = _add_tap_button(buttons, "prone", "prone", Vector2(62, 58), UITheme.COL_NEUTRAL, func(): player.request_prone_toggle())
	_sit_btn = _add_tap_button(buttons, "sit", "sit", Vector2(56, 46), UITheme.COL_NEUTRAL, func():
		if player.move_state == 4:
			if player.current_vehicle and is_instance_valid(player.current_vehicle) and player.current_vehicle.has_method("toggle_headlights"):
				player.current_vehicle.toggle_headlights()
		else:
			player.request_sit_toggle()
	)
	_walk_btn = _add_tap_button(_left_box, "walk", "walk", Vector2(54, 46), UITheme.COL_NEUTRAL, func(): player.request_walk_toggle())
	_lean_l_btn = _add_tap_button(_left_box, "lean_l", "lean_l", Vector2(56, 46), UITheme.COL_UTILITY, func(): player.request_lean_toggle(-1.0))
	_lean_r_btn = _add_tap_button(_left_box, "lean_r", "lean_r", Vector2(56, 46), UITheme.COL_UTILITY, func(): player.request_lean_toggle(1.0))

	_reload_btn = Button.new()
	_reload_btn.text = ""
	_reload_btn.position = _pos("reload")
	_reload_btn.size = Vector2(60, 54)
	_reload_btn.set_meta("corner", 27)
	UITheme.apply_hud_button(_reload_btn, UITheme.COL_UTILITY, 27)
	_attach_icon_overlay(_reload_btn, "reload")
	_reload_btn.button_down.connect(func():
		if _edit_mode:
			return
		if player.move_state == 4: # DRIVING
			if player.current_vehicle and is_instance_valid(player.current_vehicle) and player.current_vehicle.has_method("honk"):
				player.current_vehicle.honk()
		else:
			player.request_reload()
	)
	buttons.add_child(_reload_btn)
	_register("reload", _reload_btn)

	_use_btn = _add_tap_button(buttons, "loot", "loot_use", Vector2(78, 52), UITheme.COL_GOLD, func(): player.request_interact())
	_med_btn = _add_tap_button(buttons, "med", "med", Vector2(56, 48), UITheme.COL_HEAL, func(): player.request_medkit())
	_mode_btn = _add_tap_button(buttons, "mode", "mode_auto", Vector2(56, 44), UITheme.COL_NEUTRAL, func(): player.request_fire_mode_toggle())
	_bandage_btn = _add_tap_button(buttons, "bandage", "bandage", Vector2(56, 48), UITheme.COL_HEAL, func(): player.request_bandage())

	_grenade_btn = Button.new()
	_grenade_btn.text = ""
	_grenade_btn.position = _pos("grenade")
	_grenade_btn.size = Vector2(56, 48)
	_grenade_btn.set_meta("corner", 24)
	UITheme.apply_hud_button(_grenade_btn, UITheme.COL_THROW, 24, 12)
	_attach_icon_overlay(_grenade_btn, "frag")
	_grenade_btn.button_down.connect(func():
		if _edit_mode:
			return
		if player.has_method("start_cook_grenade"):
			player.start_cook_grenade()
		else:
			player.request_throw_grenade()
	)
	_grenade_btn.button_up.connect(func():
		if _edit_mode:
			return
		if player.has_method("release_cook_grenade"):
			player.release_cook_grenade()
	)
	buttons.add_child(_grenade_btn)
	_register("grenade", _grenade_btn)

	_bag_btn = _add_tap_button(_left_box, "bag", "bag", Vector2(54, 46), UITheme.COL_NEUTRAL, func(): player.request_inventory_toggle())
	_boost_btn = _add_tap_button(buttons, "boost", "boost", Vector2(56, 48), UITheme.COL_HEAL, func():
		if player.has_method("request_use_boost"):
			player.request_use_boost()
	)

	_map_btn = Button.new()
	_map_btn.text = ""
	_map_btn.anchor_left = 1.0
	_map_btn.anchor_right = 1.0
	_map_btn.position = _pos("map")
	_map_btn.size = Vector2(46, 40)
	_map_btn.set_meta("corner", 14)
	UITheme.apply_hud_button(_map_btn, UITheme.COL_UTILITY, 14, 13)
	_attach_icon_overlay(_map_btn, "map")
	_map_btn.pressed.connect(func():
		if not _edit_mode and player and player.has_method("toggle_map"):
			player.toggle_map()
	)
	add_child(_map_btn)
	_register("map", _map_btn)

	_chat_btn = Button.new()
	_chat_btn.text = ""
	_chat_btn.anchor_left = 1.0
	_chat_btn.anchor_right = 1.0
	_chat_btn.position = _pos("chat")
	_chat_btn.size = Vector2(44, 40)
	_chat_btn.set_meta("corner", 14)
	UITheme.apply_hud_button(_chat_btn, UITheme.COL_GOLD, 14, 13)
	_attach_icon_overlay(_chat_btn, "chat")
	_chat_btn.pressed.connect(func():
		if not _edit_mode and player and player.has_method("toggle_quick_chat"):
			player.toggle_quick_chat()
	)
	add_child(_chat_btn)
	_register("chat", _chat_btn)

	# Free-look eye (bottom-left of the minimap): hold it and drag to look
	# around while you keep running the same way; let go and the camera
	# swings back behind you.
	_eye_btn = Button.new()
	_eye_btn.text = ""
	_eye_btn.anchor_left = 1.0
	_eye_btn.anchor_right = 1.0
	_eye_btn.position = _pos("eye")
	_eye_btn.size = Vector2(46, 40)
	_eye_btn.set_meta("corner", 14)
	UITheme.apply_hud_button(_eye_btn, UITheme.COL_UTILITY, 14, 13)
	_attach_icon_overlay(_eye_btn, "eye")
	_eye_btn.gui_input.connect(_on_eye_input)
	add_child(_eye_btn)
	_register("eye", _eye_btn)

	# PUBG-style nearby loot list (right-centre). Rows are rebuilt only when
	# the set of crates in reach changes.
	_loot_list = VBoxContainer.new()
	_loot_list.anchor_left = 1.0
	_loot_list.anchor_right = 1.0
	_loot_list.anchor_top = 0.5
	_loot_list.anchor_bottom = 0.5
	_loot_list.offset_left = -370.0
	_loot_list.offset_right = -170.0
	_loot_list.offset_top = -205.0
	_loot_list.offset_bottom = -40.0
	_loot_list.alignment = BoxContainer.ALIGNMENT_END
	_loot_list.add_theme_constant_override("separation", 4)
	_loot_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loot_list)

	_slots_row = HBoxContainer.new()
	_slots_row.anchor_left = 0.5
	_slots_row.anchor_top = 1.0
	_slots_row.anchor_right = 0.5
	_slots_row.anchor_bottom = 1.0
	_slots_row.position = _pos("slots")
	_slots_row.size = Vector2(444, 56)
	_slots_row.add_theme_constant_override("separation", 6)
	add_child(_slots_row)
	_register("slots", _slots_row)

	# Heal slot (before the first gun): tap uses the selected item; the
	# small arrow opens a list to switch medkit / bandage / energy drink.
	_heal_card = Button.new()
	_heal_card.text = ""
	_heal_card.custom_minimum_size = Vector2(60, 52)
	UITheme.apply_hud_button(_heal_card, UITheme.COL_HEAL, 20, 12)
	_attach_icon_overlay(_heal_card, "med")
	_heal_card.pressed.connect(func():
		if not _edit_mode and player.has_method("use_active_heal"):
			player.use_active_heal()
	)
	_slots_row.add_child(_heal_card)
	_add_list_chevron(_heal_card, func(): _toggle_item_menu("heal"))

	# Primary weapon slots 0 and 1 -> custom drawn weapon cards
	for i in range(2):
		var idx := i
		var card := _make_weapon_card(idx)
		_slots_row.add_child(card)
		_slot_cards.append(card)
		_slot_btns.append(card)

	# Fists / melee slot (slot index 2) -> icon-drawn compact button
	var fists_btn := Button.new()
	fists_btn.text = ""
	fists_btn.custom_minimum_size = Vector2(52, 52)
	UITheme.apply_hud_button(fists_btn, UITheme.COL_NEUTRAL, 20, 14)
	_attach_icon_overlay(fists_btn, "fists")
	fists_btn.pressed.connect(func():
		if not _edit_mode:
			player.select_slot(2)
	)
	_slots_row.add_child(fists_btn)
	_slot_btns.append(fists_btn)

	# Throwables slot (after the guns): shows the selected throwable + count;
	# tap it for a list to switch between frag / smoke / flash.
	_throw_card = Button.new()
	_throw_card.text = ""
	_throw_card.custom_minimum_size = Vector2(60, 52)
	UITheme.apply_hud_button(_throw_card, UITheme.COL_THROW, 20, 12)
	_attach_icon_overlay(_throw_card, "frag")
	_throw_card.button_down.connect(func():
		if not _edit_mode and player.has_method("start_cook_grenade"):
			player.start_cook_grenade()
	)
	_throw_card.button_up.connect(func():
		if not _edit_mode and player.has_method("release_cook_grenade"):
			player.release_cook_grenade()
	)
	_slots_row.add_child(_throw_card)
	_add_list_chevron(_throw_card, func(): _toggle_item_menu("throw"))

	# Grenade / med / bandage / boost now live in the slot row: drop the old
	# standalone buttons from the layout editor.
	for old_key in ["grenade", "med", "bandage", "boost"]:
		_draggables.erase(old_key)
		_draggable_order.erase(old_key)

	_build_menu_button()
	_build_edit_overlay()
	_build_edit_banner()

func _build_menu_button() -> void:
	_layout_btn = Button.new()
	_layout_btn.text = ""
	_layout_btn.anchor_left = 1.0
	_layout_btn.anchor_right = 1.0
	_layout_btn.position = Vector2(-146, 14)
	_layout_btn.size = Vector2(40, 40)
	_layout_btn.tooltip_text = "Customize HUD Controls"
	UITheme.apply_hud_button(_layout_btn, UITheme.COL_GOLD, 16, 14)
	_attach_icon_overlay(_layout_btn, "layout")
	_layout_btn.pressed.connect(func():
		if _edit_mode:
			exit_edit_mode()
		else:
			enter_edit_mode()
	)
	add_child(_layout_btn)

	var settings_btn := Button.new()
	settings_btn.text = ""
	settings_btn.anchor_left = 1.0
	settings_btn.anchor_right = 1.0
	settings_btn.position = Vector2(-100, 14)
	settings_btn.size = Vector2(40, 40)
	UITheme.apply_hud_button(settings_btn, UITheme.COL_UTILITY, 20, 16)
	_attach_icon_overlay(settings_btn, "settings")
	settings_btn.pressed.connect(func():
		if not _edit_mode and player and player.has_method("open_settings_menu"):
			player.open_settings_menu()
	)
	add_child(settings_btn)

	_menu_btn = Button.new()
	_menu_btn.text = ""
	_menu_btn.anchor_left = 1.0
	_menu_btn.anchor_right = 1.0
	_menu_btn.position = Vector2(-54, 14)
	_menu_btn.size = Vector2(40, 40)
	UITheme.apply_hud_button(_menu_btn, UITheme.COL_NEUTRAL, 20, 16)
	_attach_icon_overlay(_menu_btn, "menu")
	_menu_btn.pressed.connect(func():
		if not _edit_mode and player and player.has_method("_toggle_pause_menu"):
			player._toggle_pause_menu()
	)
	add_child(_menu_btn)

# ================= edit mode overlay & toolbar =================

func _build_edit_overlay() -> void:
	_edit_overlay = Control.new()
	_edit_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edit_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_edit_overlay.visible = false
	_edit_overlay.draw.connect(_draw_edit_overlay)
	_edit_overlay.gui_input.connect(_on_edit_overlay_input)
	add_child(_edit_overlay)

func _build_edit_banner() -> void:
	_edit_banner = Control.new()
	_edit_banner.anchor_left = 0.5
	_edit_banner.anchor_right = 0.5
	_edit_banner.position = Vector2(-245, 10)
	_edit_banner.size = Vector2(490, 96)
	_edit_banner.visible = false
	add_child(_edit_banner)

	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	UITheme.apply_panel(bg, UITheme.COL_GOLD, 14)
	_edit_banner.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	bg.add_child(vbox)

	# Row 1: selected control label + Snap + Reset One + Reset All + Done
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	vbox.add_child(row1)

	_edit_sel_label = Label.new()
	_edit_sel_label.text = "Tap & drag any control"
	_edit_sel_label.add_theme_font_size_override("font_size", 13)
	UITheme.apply_gold_text(_edit_sel_label)
	_edit_sel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_edit_sel_label)

	_edit_snap_btn = Button.new()
	_edit_snap_btn.text = "SNAP: ON"
	_edit_snap_btn.custom_minimum_size = Vector2(68, 28)
	UITheme.apply_hud_button(_edit_snap_btn, UITheme.COL_UTILITY, 8, 11)
	_edit_snap_btn.pressed.connect(func():
		_snap_enabled = not _snap_enabled
		_edit_snap_btn.text = "SNAP: ON" if _snap_enabled else "SNAP: OFF"
		UITheme.apply_hud_button(_edit_snap_btn, UITheme.COL_UTILITY if _snap_enabled else UITheme.COL_NEUTRAL, 8, 11)
	)
	row1.add_child(_edit_snap_btn)

	_edit_reset_one_btn = Button.new()
	_edit_reset_one_btn.text = "RESET BTN"
	_edit_reset_one_btn.custom_minimum_size = Vector2(74, 28)
	_edit_reset_one_btn.disabled = true
	UITheme.apply_hud_button(_edit_reset_one_btn, UITheme.COL_THROW, 8, 11)
	_edit_reset_one_btn.pressed.connect(_reset_selected_control)
	row1.add_child(_edit_reset_one_btn)

	var reset_btn := Button.new()
	reset_btn.text = "RESET ALL"
	reset_btn.custom_minimum_size = Vector2(76, 28)
	UITheme.apply_hud_button(reset_btn, UITheme.COL_DANGER, 8, 11)
	reset_btn.pressed.connect(_reset_layout)
	row1.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.custom_minimum_size = Vector2(62, 28)
	UITheme.apply_hud_button(done_btn, UITheme.COL_HEAL, 8, 11)
	done_btn.pressed.connect(exit_edit_mode)
	row1.add_child(done_btn)

	# Row 2: Size + Opacity sliders (apply to selected control, or All if none selected)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	vbox.add_child(row2)

	var sz_lbl := Label.new()
	sz_lbl.text = "SIZE"
	sz_lbl.add_theme_font_size_override("font_size", 11)
	sz_lbl.add_theme_color_override("font_color", UITheme.COL_NEUTRAL)
	row2.add_child(sz_lbl)

	_edit_size_slider = HSlider.new()
	_edit_size_slider.min_value = 0.60
	_edit_size_slider.max_value = 1.60
	_edit_size_slider.step = 0.05
	_edit_size_slider.value = 1.0
	_edit_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_size_slider.value_changed.connect(_on_edit_size_changed)
	row2.add_child(_edit_size_slider)

	_edit_size_val = Label.new()
	_edit_size_val.text = "100%"
	_edit_size_val.custom_minimum_size = Vector2(36, 0)
	_edit_size_val.add_theme_font_size_override("font_size", 11)
	row2.add_child(_edit_size_val)

	var op_lbl := Label.new()
	op_lbl.text = "OPACITY"
	op_lbl.add_theme_font_size_override("font_size", 11)
	op_lbl.add_theme_color_override("font_color", UITheme.COL_NEUTRAL)
	row2.add_child(op_lbl)

	_edit_alpha_slider = HSlider.new()
	_edit_alpha_slider.min_value = 0.25
	_edit_alpha_slider.max_value = 1.00
	_edit_alpha_slider.step = 0.05
	_edit_alpha_slider.value = 1.0
	_edit_alpha_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit_alpha_slider.value_changed.connect(_on_edit_alpha_changed)
	row2.add_child(_edit_alpha_slider)

	_edit_alpha_val = Label.new()
	_edit_alpha_val.text = "100%"
	_edit_alpha_val.custom_minimum_size = Vector2(36, 0)
	_edit_alpha_val.add_theme_font_size_override("font_size", 11)
	row2.add_child(_edit_alpha_val)

func _on_edit_size_changed(val: float) -> void:
	if _syncing_edit_sliders:
		return
	_edit_size_val.text = "%d%%" % int(round(val * 100.0))
	if _selected_key != "":
		_scales[_selected_key] = val
		_apply_control_transform(_selected_key)
		_save_layout()
	else:
		SettingsManager.touch_hud_scale = val
		SettingsManager.save_settings()
		apply_global_hud_style(SettingsManager.touch_hud_scale, SettingsManager.touch_hud_opacity)
	if _edit_overlay:
		_edit_overlay.queue_redraw()

func _on_edit_alpha_changed(val: float) -> void:
	if _syncing_edit_sliders:
		return
	_edit_alpha_val.text = "%d%%" % int(round(val * 100.0))
	if _selected_key != "":
		_alphas[_selected_key] = val
		_apply_control_transform(_selected_key)
		_save_layout()
	else:
		SettingsManager.touch_hud_opacity = val
		SettingsManager.save_settings()
		apply_global_hud_style(SettingsManager.touch_hud_scale, SettingsManager.touch_hud_opacity)

func _select_edit_control(key: String) -> void:
	_selected_key = key
	_syncing_edit_sliders = true
	if key == "":
		_edit_sel_label.text = "Tap & drag any control (All)"
		_edit_reset_one_btn.disabled = true
		_edit_size_slider.value = SettingsManager.touch_hud_scale
		_edit_size_val.text = "%d%%" % int(round(SettingsManager.touch_hud_scale * 100.0))
		_edit_alpha_slider.value = SettingsManager.touch_hud_opacity
		_edit_alpha_val.text = "%d%%" % int(round(SettingsManager.touch_hud_opacity * 100.0))
	else:
		_edit_sel_label.text = DISPLAY_NAMES.get(key, key.capitalize())
		_edit_reset_one_btn.disabled = false
		var s: float = float(_scales.get(key, 1.0))
		var a: float = float(_alphas.get(key, 1.0))
		_edit_size_slider.value = s
		_edit_size_val.text = "%d%%" % int(round(s * 100.0))
		_edit_alpha_slider.value = a
		_edit_alpha_val.text = "%d%%" % int(round(a * 100.0))
	_syncing_edit_sliders = false
	if _edit_overlay:
		_edit_overlay.queue_redraw()

func _set_subtree_mouse_ignore(node: Node) -> void:
	if node is Control:
		var c: Control = node
		_saved_mouse_filters.append({"node": c, "filter": c.mouse_filter})
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in node.get_children():
		_set_subtree_mouse_ignore(ch)

func enter_edit_mode() -> void:
	_edit_mode = true
	_saved_mouse_filters.clear()
	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if not is_instance_valid(ctrl):
			continue
		_set_subtree_mouse_ignore(ctrl)
		ctrl.visible = true
	_left_fire_btn.visible = true
	_right_fire_btn.visible = true
	_scope_btn.visible = true
	_reload_btn.visible = true
	_mode_btn.visible = true
	_bandage_btn.visible = false
	_grenade_btn.visible = false
	_use_btn.visible = true
	_med_btn.visible = false
	_boost_btn.visible = false
	_crouch_btn.visible = true
	_prone_btn.visible = true
	_sit_btn.visible = true
	_walk_btn.visible = true
	_lean_l_btn.visible = true
	_lean_r_btn.visible = true
	_map_btn.visible = true
	_eye_btn.visible = true

	if _edit_overlay:
		_edit_overlay.visible = true
		_edit_overlay.queue_redraw()
	if _edit_banner:
		_edit_banner.visible = true
	_select_edit_control("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func exit_edit_mode() -> void:
	_edit_mode = false
	_drag_key = ""
	_drag_touch_index = -1
	_snap_guide_x = -1.0
	_snap_guide_y = -1.0
	if _edit_overlay:
		_edit_overlay.visible = false
	if _edit_banner:
		_edit_banner.visible = false
	for entry in _saved_mouse_filters:
		var c: Control = entry.get("node")
		if c and is_instance_valid(c):
			c.mouse_filter = int(entry.get("filter", Control.MOUSE_FILTER_STOP))
	_saved_mouse_filters.clear()
	_save_layout()
	if player:
		sync_hud(player)
		if player.has_method("refresh_input_mode"):
			player.refresh_input_mode()

func _reset_selected_control() -> void:
	if _selected_key == "" or not _draggables.has(_selected_key):
		return
	var ctrl: Control = _draggables[_selected_key]
	if is_instance_valid(ctrl):
		_layout.erase(_selected_key)
		_scales.erase(_selected_key)
		_alphas.erase(_selected_key)
		ctrl.position = DEFAULT_LAYOUT[_selected_key]
		_apply_control_transform(_selected_key)
	_select_edit_control(_selected_key)
	_save_layout()
	if _edit_overlay:
		_edit_overlay.queue_redraw()

func _reset_layout() -> void:
	_layout.clear()
	_scales.clear()
	_alphas.clear()
	SettingsManager.touch_hud_scale = 1.0
	SettingsManager.touch_hud_opacity = 1.0
	SettingsManager.save_settings()
	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if is_instance_valid(ctrl):
			ctrl.position = DEFAULT_LAYOUT[key]
			_apply_control_transform(key, 1.0, 1.0)
	_select_edit_control("")
	_save_layout()
	if _edit_overlay:
		_edit_overlay.queue_redraw()

func _find_draggable_at(screen_pos: Vector2) -> String:
	for i in range(_draggable_order.size() - 1, -1, -1):
		var key: String = _draggable_order[i]
		var ctrl: Control = _draggables.get(key)
		if not is_instance_valid(ctrl) or not ctrl.visible:
			continue
		if ctrl.get_global_rect().grow(6.0).has_point(screen_pos):
			return key
	return ""

func _draw_edit_overlay() -> void:
	if not _edit_mode or not _edit_overlay:
		return
	var vp_sz := _edit_overlay.get_viewport_rect().size
	_edit_overlay.draw_rect(Rect2(Vector2.ZERO, vp_sz), Color(0.01, 0.02, 0.05, 0.36))

	# Alignment guidelines while dragging
	if _drag_key != "":
		if _snap_guide_x >= 0.0:
			_edit_overlay.draw_line(Vector2(_snap_guide_x, 0), Vector2(_snap_guide_x, vp_sz.y), Color(0.25, 0.88, 1.0, 0.7), 1.5)
		if _snap_guide_y >= 0.0:
			_edit_overlay.draw_line(Vector2(0, _snap_guide_y), Vector2(vp_sz.x, _snap_guide_y), Color(0.25, 0.88, 1.0, 0.7), 1.5)

	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if not is_instance_valid(ctrl) or not ctrl.visible:
			continue
		var r: Rect2 = ctrl.get_global_rect().grow(2.0)
		var is_sel: bool = (key == _selected_key)
		var border_col: Color = UITheme.COL_GOLD if is_sel else Color(1.0, 1.0, 1.0, 0.28)
		var width: float = 2.5 if is_sel else 1.0
		_edit_overlay.draw_rect(r, border_col, false, width)
		if is_sel:
			# Corner brackets for crisp selection feedback
			var arm := 7.0
			var tl := r.position
			var tr := Vector2(r.end.x, r.position.y)
			var bl := Vector2(r.position.x, r.end.y)
			var br := r.end
			for pts in [
				[tl + Vector2(0, arm), tl, tl + Vector2(arm, 0)],
				[tr - Vector2(arm, 0), tr, tr + Vector2(0, arm)],
				[bl - Vector2(0, arm), bl, bl + Vector2(arm, 0)],
				[br - Vector2(arm, 0), br, br - Vector2(0, arm)]
			]:
				_edit_overlay.draw_polyline(PackedVector2Array(pts), UITheme.COL_GOLD.lightened(0.2), 2.5)

func _on_edit_overlay_input(event: InputEvent) -> void:
	if not _edit_mode or not visible:
		return

	var is_touch: bool = event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION
	var is_mouse_btn: bool = event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if is_touch or is_mouse_btn:
		var pressed: bool = event.pressed
		var pos: Vector2 = event.position
		var idx: int = (event as InputEventScreenTouch).index if is_touch else -99
		if pressed and _drag_key == "":
			var hit := _find_draggable_at(pos)
			if hit != "":
				_drag_key = hit
				_drag_touch_index = idx
				_drag_start_touch = pos
				_drag_start_pos = _draggables[hit].position
				_select_edit_control(hit)
			else:
				_select_edit_control("")
			_edit_overlay.accept_event()
		elif not pressed and _drag_key != "" and idx == _drag_touch_index:
			_layout[_drag_key] = _draggables[_drag_key].position
			_save_layout()
			_drag_key = ""
			_drag_touch_index = -1
			_snap_guide_x = -1.0
			_snap_guide_y = -1.0
			_edit_overlay.queue_redraw()
			_edit_overlay.accept_event()
		return

	var is_touch_drag: bool = event is InputEventScreenDrag and event.device != InputEvent.DEVICE_ID_EMULATION and (event as InputEventScreenDrag).index == _drag_touch_index
	var is_mouse_drag: bool = event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _drag_touch_index == -99
	if _drag_key != "" and (is_touch_drag or is_mouse_drag):
		_move_dragged_control(event.position)
		_edit_overlay.accept_event()

func _move_dragged_control(screen_pos: Vector2) -> void:
	var ctrl: Control = _draggables.get(_drag_key)
	if not is_instance_valid(ctrl):
		return
	ctrl.position = _drag_start_pos + (screen_pos - _drag_start_touch)
	_snap_guide_x = -1.0
	_snap_guide_y = -1.0

	if _snap_enabled:
		var my_rect := ctrl.get_global_rect()
		var my_center := my_rect.get_center()
		var best_dx := 7.0
		var best_dy := 7.0
		var snap_dx := 0.0
		var snap_dy := 0.0
		for key in _draggables:
			if key == _drag_key:
				continue
			var other: Control = _draggables[key]
			if not is_instance_valid(other) or not other.visible:
				continue
			var oc := other.get_global_rect().get_center()
			var dx := oc.x - my_center.x
			if absf(dx) < best_dx:
				best_dx = absf(dx)
				snap_dx = dx
				_snap_guide_x = oc.x
			var dy := oc.y - my_center.y
			if absf(dy) < best_dy:
				best_dy = absf(dy)
				snap_dy = dy
				_snap_guide_y = oc.y
		ctrl.position += Vector2(snap_dx, snap_dy)

	# Clamp inside viewport so buttons never get lost off-screen
	var vp_size := _edit_overlay.get_viewport_rect().size
	var gr := ctrl.get_global_rect()
	var margin := 6.0
	var fix := Vector2.ZERO
	if gr.position.x < margin:
		fix.x = margin - gr.position.x
	elif gr.end.x > vp_size.x - margin:
		fix.x = (vp_size.x - margin) - gr.end.x
	if gr.position.y < margin:
		fix.y = margin - gr.position.y
	elif gr.end.y > vp_size.y - margin:
		fix.y = (vp_size.y - margin) - gr.end.y
	ctrl.position += fix
	if _drag_key == "stick":
		_sync_sprint_badge_pos()
	_edit_overlay.queue_redraw()

# ================= fire pads & buttons =================

func _make_fire_pad(key: String, sz: Vector2, is_left: bool) -> Control:
	var pad := Control.new()
	pad.position = _pos(key)
	pad.size = sz
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.draw.connect(func():
		var c := sz * 0.5
		var rad: float = min(sz.x, sz.y) * 0.46
		pad.draw_circle(c, rad, UITheme.COL_FIRE.darkened(0.3))
		pad.draw_circle(c, rad, Color(UITheme.COL_FIRE.r, UITheme.COL_FIRE.g, UITheme.COL_FIRE.b, 0.42))
		pad.draw_arc(c, rad, 0, TAU, 40, UITheme.COL_FIRE.lightened(0.25), 2.5)
		pad.draw_arc(c, rad - 8.0, 0, TAU, 32, Color(1, 1, 1, 0.25), 1.0)
		# Precision crosshair reticle + bullet silhouette inside
		var gap := rad * 0.24
		var arm := rad * 0.34
		pad.draw_line(c + Vector2(-gap - arm, 0), c + Vector2(-gap, 0), Color(1, 1, 1, 0.92), 2.5)
		pad.draw_line(c + Vector2(gap, 0), c + Vector2(gap + arm, 0), Color(1, 1, 1, 0.92), 2.5)
		pad.draw_line(c + Vector2(0, -gap - arm), c + Vector2(0, -gap), Color(1, 1, 1, 0.92), 2.5)
		pad.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + arm), Color(1, 1, 1, 0.92), 2.5)
		pad.draw_circle(c, rad * 0.09, Color(1, 0.92, 0.4, 0.95))
	)
	pad.gui_input.connect(func(event: InputEvent): _on_fire_pad_input(event, is_left))
	return pad

func _on_fire_pad_input(event: InputEvent, is_left: bool) -> void:
	if not visible or not player or _edit_mode:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if is_left:
				if _left_fire_index == -1:
					_left_fire_index = event.index
			elif _fire_drag_index == -1:
				_fire_drag_index = event.index
				_fire_drag_last = event.position
			player.set_fire_held(true)
		else:
			if is_left and event.index == _left_fire_index:
				_left_fire_index = -1
			elif not is_left and event.index == _fire_drag_index:
				_fire_drag_index = -1
			if _left_fire_index == -1 and _fire_drag_index == -1:
				player.set_fire_held(false)
	elif event is InputEventScreenDrag and not is_left and event.index == _fire_drag_index:
		player.apply_look_delta((event.position - _fire_drag_last) * 1.4)
		_fire_drag_last = event.position
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if is_left:
			_left_fire_index = 0 if event.pressed else -1
		else:
			_fire_drag_index = 0 if event.pressed else -1
			_fire_drag_last = event.position
		player.set_fire_held(_left_fire_index != -1 or _fire_drag_index != -1)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and not is_left and _fire_drag_index == 0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		player.apply_look_delta((event.position - _fire_drag_last) * 1.4)
		_fire_drag_last = event.position

func _add_tap_button(parent: Control, key: String, icon_id: String, size: Vector2, accent: Color, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = ""
	btn.position = _pos(key)
	btn.size = size
	btn.set_meta("corner", int(minf(size.x, size.y) * 0.5))
	UITheme.apply_hud_button(btn, accent, _corner(btn), 12)
	_attach_icon_overlay(btn, icon_id)
	btn.button_down.connect(func():
		if not _edit_mode:
			on_press.call()
	)
	parent.add_child(btn)
	_register(key, btn)
	return btn

func _attach_icon_overlay(btn: Button, icon_id: String) -> Control:
	var overlay := Control.new()
	overlay.name = "IconOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.set_meta("icon_id", icon_id)
	btn.set_meta("icon_count", -1)
	btn.set_meta("icon_active", false)
	btn.set_meta("icon_prog", 0.0)
	btn.set_meta("icon_prog_txt", "")
	btn.set_meta("icon_overlay", overlay)
	overlay.draw.connect(func(): _draw_button_icon(overlay, btn))
	btn.add_child(overlay)
	return overlay

func _set_button_icon(btn: Button, icon_id: String, count: int = -1, active: bool = false, prog: float = 0.0, prog_txt: String = "") -> void:
	if not btn or not is_instance_valid(btn):
		return
	var changed := false
	if btn.get_meta("icon_id", "") != icon_id:
		btn.set_meta("icon_id", icon_id)
		changed = true
	if int(btn.get_meta("icon_count", -1)) != count:
		btn.set_meta("icon_count", count)
		changed = true
	if bool(btn.get_meta("icon_active", false)) != active:
		btn.set_meta("icon_active", active)
		changed = true
	if absf(float(btn.get_meta("icon_prog", 0.0)) - prog) > 0.01:
		btn.set_meta("icon_prog", prog)
		changed = true
	if btn.get_meta("icon_prog_txt", "") != prog_txt:
		btn.set_meta("icon_prog_txt", prog_txt)
		changed = true
	if changed:
		var ov: Control = btn.get_meta("icon_overlay", null)
		if ov and is_instance_valid(ov):
			ov.queue_redraw()

# ================= vector icon renderer =================

func _draw_button_icon(cnode: Control, btn: Button) -> void:
	var sz: Vector2 = cnode.size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	var icon_id: String = str(btn.get_meta("icon_id", ""))
	var count: int = int(btn.get_meta("icon_count", -1))
	var active: bool = bool(btn.get_meta("icon_active", false))
	var prog: float = float(btn.get_meta("icon_prog", 0.0))
	var prog_txt: String = str(btn.get_meta("icon_prog_txt", ""))

	var c: Vector2 = sz * 0.5
	var r: float = minf(sz.x, sz.y) * 0.29
	var col: Color = Color(1.0, 0.92, 0.45, 0.98) if active else Color(0.96, 0.97, 1.0, 0.94)
	if count == 0:
		col = Color(0.85, 0.88, 0.92, 0.42)
	var dim := Color(col.r, col.g, col.b, col.a * 0.55)
	var stroke := clampf(r * 0.16, 1.8, 2.8)

	match icon_id:
		"scope":
			cnode.draw_arc(c, r * 0.78, 0, TAU, 28, col, stroke)
			cnode.draw_circle(c, r * 0.15, UITheme.COL_GOLD if active else UITheme.COL_FIRE)
			cnode.draw_line(c + Vector2(-r * 1.08, 0), c + Vector2(-r * 0.42, 0), col, stroke)
			cnode.draw_line(c + Vector2(r * 0.42, 0), c + Vector2(r * 1.08, 0), col, stroke)
			cnode.draw_line(c + Vector2(0, -r * 1.08), c + Vector2(0, -r * 0.42), col, stroke)
			cnode.draw_line(c + Vector2(0, r * 0.42), c + Vector2(0, r * 1.08), col, stroke)
		"jump":
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.68, -r * 0.05), c + Vector2(0, -r * 0.82), c + Vector2(r * 0.68, -r * 0.05)]), col, stroke + 0.4)
			cnode.draw_line(c + Vector2(0, -r * 0.75), c + Vector2(0, r * 0.48), col, stroke + 0.2)
			cnode.draw_line(c + Vector2(-r * 0.58, r * 0.78), c + Vector2(r * 0.58, r * 0.78), dim, stroke)
		"stand":
			cnode.draw_circle(c + Vector2(0, -r * 0.62), r * 0.24, col)
			cnode.draw_line(c + Vector2(0, -r * 0.34), c + Vector2(0, r * 0.26), col, stroke + 0.5)
			cnode.draw_line(c + Vector2(0, r * 0.26), c + Vector2(-r * 0.34, r * 0.86), col, stroke)
			cnode.draw_line(c + Vector2(0, r * 0.26), c + Vector2(r * 0.34, r * 0.86), col, stroke)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.78, -r * 0.25), c + Vector2(-r * 0.55, -r * 0.62), c + Vector2(-r * 0.32, -r * 0.25)]), UITheme.COL_GOLD, 1.8)
		"plane_jump":
			cnode.draw_line(c + Vector2(-r * 0.8, -r * 0.55), c + Vector2(r * 0.8, -r * 0.55), dim, stroke + 0.5)
			cnode.draw_line(c + Vector2(0, -r * 0.45), c + Vector2(0, r * 0.72), col, stroke)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.52, r * 0.25), c + Vector2(0, r * 0.82), c + Vector2(r * 0.52, r * 0.25)]), col, stroke)
		"parachute":
			cnode.draw_arc(c + Vector2(0, r * 0.05), r * 0.92, PI, TAU, 20, col, stroke + 0.4)
			cnode.draw_line(c + Vector2(-r * 0.92, r * 0.05), c + Vector2(r * 0.92, r * 0.05), dim, 1.5)
			var harness := c + Vector2(0, r * 0.78)
			cnode.draw_line(c + Vector2(-r * 0.85, r * 0.05), harness, dim, 1.5)
			cnode.draw_line(c + Vector2(0, r * 0.05), harness, dim, 1.5)
			cnode.draw_line(c + Vector2(r * 0.85, r * 0.05), harness, dim, 1.5)
			cnode.draw_circle(harness, r * 0.2, col)
		"brake":
			cnode.draw_arc(c, r * 0.62, 0, TAU, 24, col, stroke)
			cnode.draw_arc(c, r * 0.92, -0.7, 0.7, 10, col, stroke)
			cnode.draw_arc(c, r * 0.92, PI - 0.7, PI + 0.7, 10, col, stroke)
			cnode.draw_line(c + Vector2(0, -r * 0.34), c + Vector2(0, r * 0.08), UITheme.COL_FIRE, stroke + 0.5)
			cnode.draw_circle(c + Vector2(0, r * 0.34), r * 0.11, UITheme.COL_FIRE)
		"swim_up":
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.05), c + Vector2(0, -r * 0.68), c + Vector2(r * 0.6, -r * 0.05)]), col, stroke)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, r * 0.42), c + Vector2(0, -r * 0.20), c + Vector2(r * 0.6, r * 0.42)]), col, stroke)
			cnode.draw_line(c + Vector2(-r * 0.85, r * 0.78), c + Vector2(r * 0.85, r * 0.78), UITheme.COL_UTILITY, 2.0)
		"dive":
			cnode.draw_line(c + Vector2(-r * 0.85, -r * 0.78), c + Vector2(r * 0.85, -r * 0.78), UITheme.COL_UTILITY, 2.0)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.42), c + Vector2(0, r * 0.20), c + Vector2(r * 0.6, -r * 0.42)]), col, stroke)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, r * 0.05), c + Vector2(0, r * 0.68), c + Vector2(r * 0.6, r * 0.05)]), col, stroke)
		"crouch":
			cnode.draw_circle(c + Vector2(r * 0.14, -r * 0.62), r * 0.23, col)
			cnode.draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.06, -r * 0.34),
				c + Vector2(-r * 0.26, r * 0.18),
				c + Vector2(r * 0.26, r * 0.30),
				c + Vector2(r * 0.22, r * 0.80)
			]), col, stroke + 0.5)
			cnode.draw_line(c + Vector2(-r * 0.26, r * 0.18), c + Vector2(-r * 0.52, r * 0.76), col, stroke)
			cnode.draw_line(c + Vector2(r * 0.04, -r * 0.14), c + Vector2(r * 0.72, -r * 0.14), dim, stroke)
		"prone":
			cnode.draw_circle(c + Vector2(r * 0.46, -r * 0.12), r * 0.21, col)
			cnode.draw_line(c + Vector2(-r * 0.88, r * 0.28), c + Vector2(r * 0.26, r * 0.24), col, stroke + 0.8)
			cnode.draw_line(c + Vector2(r * 0.22, r * 0.14), c + Vector2(r * 0.88, r * 0.02), dim, 2.0)
			cnode.draw_line(c + Vector2(r * 0.58, r * 0.10), c + Vector2(r * 0.58, r * 0.38), dim, 1.8)
		"sit":
			cnode.draw_circle(c + Vector2(-r * 0.12, -r * 0.65), r * 0.22, col)
			cnode.draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.15, -r * 0.38),
				c + Vector2(-r * 0.18, r * 0.24),
				c + Vector2(r * 0.40, r * 0.24),
				c + Vector2(r * 0.40, r * 0.82)
			]), col, stroke + 0.4)
			cnode.draw_line(c + Vector2(-r * 0.48, r * 0.46), c + Vector2(r * 0.20, r * 0.46), dim, 1.8)
		"headlight":
			cnode.draw_arc(c + Vector2(-r * 0.2, 0), r * 0.56, PI * 0.5, PI * 1.5, 14, col, stroke)
			cnode.draw_line(c + Vector2(-r * 0.2, -r * 0.56), c + Vector2(-r * 0.2, r * 0.56), col, stroke)
			for dy in [-0.42, 0.0, 0.42]:
				cnode.draw_line(c + Vector2(r * 0.05, r * dy), c + Vector2(r * 0.92, r * (dy * 1.25)), UITheme.COL_GOLD if active else col, 2.0)
		"walk":
			# Staggered footprint soles
			cnode.draw_circle(c + Vector2(-r * 0.34, r * 0.14), r * 0.22, col)
			cnode.draw_circle(c + Vector2(-r * 0.34, r * 0.56), r * 0.16, col)
			cnode.draw_circle(c + Vector2(r * 0.34, -r * 0.48), r * 0.22, col)
			cnode.draw_circle(c + Vector2(r * 0.34, -r * 0.06), r * 0.16, col)
		"lean_l", "lean_r":
			var dir := -1.0 if icon_id == "lean_l" else 1.0
			cnode.draw_circle(c + Vector2(dir * r * 0.32, -r * 0.48), r * 0.24, col)
			cnode.draw_line(c + Vector2(0, r * 0.72), c + Vector2(dir * r * 0.28, -r * 0.18), col, stroke + 0.8)
			cnode.draw_polyline(PackedVector2Array([
				c + Vector2(dir * r * 0.45, -r * 0.78),
				c + Vector2(dir * r * 0.88, -r * 0.44),
				c + Vector2(dir * r * 0.45, -r * 0.10)
			]), UITheme.COL_GOLD if active else UITheme.COL_UTILITY.lightened(0.3), 2.0)
		"reload":
			cnode.draw_arc(c, r * 0.72, -PI * 0.65, PI * 0.95, 22, col, stroke)
			var tip := c + Vector2(cos(-PI * 0.65), sin(-PI * 0.65)) * (r * 0.72)
			cnode.draw_colored_polygon(PackedVector2Array([
				tip + Vector2(-3, -5), tip + Vector2(6, -1), tip + Vector2(0, 6)
			]), col)
			if prog > 0.0:
				var rad_p: float = minf(sz.x, sz.y) * 0.44
				cnode.draw_arc(c, rad_p, -PI * 0.5, -PI * 0.5 + TAU * clampf(prog, 0.0, 1.0), 32, UITheme.COL_GOLD, 3.0)
				if prog_txt != "":
					var f: Font = ThemeDB.fallback_font
					cnode.draw_string(f, c + Vector2(-12, 5), prog_txt, HORIZONTAL_ALIGNMENT_CENTER, 24, 11, UITheme.COL_GOLD)
			else:
				cnode.draw_rect(Rect2(c + Vector2(-r * 0.12, -r * 0.24), Vector2(r * 0.24, r * 0.48)), dim)
		"horn":
			cnode.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.72, -r * 0.22),
				c + Vector2(-r * 0.30, -r * 0.22),
				c + Vector2(r * 0.22, -r * 0.66),
				c + Vector2(r * 0.22, r * 0.66),
				c + Vector2(-r * 0.30, r * 0.22),
				c + Vector2(-r * 0.72, r * 0.22)
			]), col)
			cnode.draw_arc(c + Vector2(r * 0.22, 0), r * 0.42, -0.75, 0.75, 10, col, 2.0)
			cnode.draw_arc(c + Vector2(r * 0.22, 0), r * 0.72, -0.75, 0.75, 10, dim, 1.8)
		"mode_auto":
			for ox in [-r * 0.48, 0.0, r * 0.48]:
				cnode.draw_rect(Rect2(c + Vector2(ox - r * 0.14, -r * 0.22), Vector2(r * 0.28, r * 0.84)), col)
				cnode.draw_colored_polygon(PackedVector2Array([
					c + Vector2(ox - r * 0.14, -r * 0.22),
					c + Vector2(ox, -r * 0.72),
					c + Vector2(ox + r * 0.14, -r * 0.22)
				]), UITheme.COL_GOLD)
		"mode_single":
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.18, -r * 0.22), Vector2(r * 0.36, r * 0.88)), col)
			cnode.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.18, -r * 0.22),
				c + Vector2(0, -r * 0.78),
				c + Vector2(r * 0.18, -r * 0.22)
			]), UITheme.COL_GOLD)
		"loot_drive":
			cnode.draw_arc(c, r * 0.80, 0, TAU, 24, col, stroke + 0.4)
			cnode.draw_circle(c, r * 0.20, col)
			cnode.draw_line(c + Vector2(-r * 0.76, -r * 0.10), c + Vector2(r * 0.76, -r * 0.10), col, stroke)
			cnode.draw_line(c, c + Vector2(0, r * 0.78), col, stroke)
		"loot_exit":
			cnode.draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.1, -r * 0.76),
				c + Vector2(-r * 0.70, -r * 0.76),
				c + Vector2(-r * 0.70, r * 0.76),
				c + Vector2(r * 0.1, r * 0.76)
			]), col, stroke)
			cnode.draw_line(c + Vector2(-r * 0.15, 0), c + Vector2(r * 0.78, 0), UITheme.COL_GOLD, stroke)
			cnode.draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.42, -r * 0.38),
				c + Vector2(r * 0.82, 0),
				c + Vector2(r * 0.42, r * 0.38)
			]), UITheme.COL_GOLD, stroke)
		"loot_use":
			cnode.draw_rect(Rect2(c - Vector2(r * 0.68, r * 0.50), Vector2(r * 1.36, r * 1.12)), col, false, stroke)
			cnode.draw_line(c + Vector2(-r * 0.68, -r * 0.08), c + Vector2(r * 0.68, -r * 0.08), dim, 1.8)
			cnode.draw_line(c + Vector2(0, -r * 0.50), c + Vector2(0, -r * 0.90), UITheme.COL_GOLD, stroke)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.32, -r * 0.66), c + Vector2(0, -r * 0.94), c + Vector2(r * 0.32, -r * 0.66)]), UITheme.COL_GOLD, stroke)
		"med":
			cnode.draw_rect(Rect2(c - Vector2(r * 0.76, r * 0.52), Vector2(r * 1.52, r * 1.12)), col, false, stroke)
			cnode.draw_arc(c + Vector2(0, -r * 0.52), r * 0.34, PI, TAU, 10, col, 2.0)
			cnode.draw_line(c + Vector2(-r * 0.38, r * 0.04), c + Vector2(r * 0.38, r * 0.04), UITheme.COL_HEAL if count != 0 else col, stroke + 0.8)
			cnode.draw_line(c + Vector2(0, -r * 0.32), c + Vector2(0, r * 0.40), UITheme.COL_HEAL if count != 0 else col, stroke + 0.8)
		"bandage":
			cnode.draw_rect(Rect2(c - Vector2(r * 0.72, r * 0.34), Vector2(r * 1.44, r * 0.68)), col, false, stroke)
			cnode.draw_rect(Rect2(c - Vector2(r * 0.24, r * 0.24), Vector2(r * 0.48, r * 0.48)), dim)
			cnode.draw_line(c + Vector2(-r * 0.16, 0), c + Vector2(r * 0.16, 0), UITheme.COL_HEAL if count != 0 else col, 2.0)
			cnode.draw_line(c + Vector2(0, -r * 0.16), c + Vector2(0, r * 0.16), UITheme.COL_HEAL if count != 0 else col, 2.0)
		"boost":
			cnode.draw_rect(Rect2(c - Vector2(r * 0.44, r * 0.68), Vector2(r * 0.88, r * 1.38)), col, false, stroke)
			cnode.draw_line(c + Vector2(-r * 0.26, -r * 0.84), c + Vector2(r * 0.26, -r * 0.84), col, stroke)
			cnode.draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.10, -r * 0.46),
				c + Vector2(-r * 0.22, r * 0.04),
				c + Vector2(r * 0.18, r * 0.04),
				c + Vector2(-r * 0.12, r * 0.50)
			]), UITheme.COL_GOLD if count != 0 else col, 2.2)
		"frag":
			cnode.draw_circle(c + Vector2(0, r * 0.14), r * 0.54, col)
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.22, -r * 0.68), Vector2(r * 0.44, r * 0.34)), col)
			cnode.draw_arc(c + Vector2(r * 0.34, -r * 0.52), r * 0.22, 0, TAU, 12, UITheme.COL_THROW, 1.8)
		"smoke":
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.36, -r * 0.22), Vector2(r * 0.72, r * 0.96)), col, false, stroke)
			cnode.draw_arc(c + Vector2(-r * 0.12, -r * 0.58), r * 0.24, PI * 0.4, PI * 1.8, 12, dim, 2.0)
			cnode.draw_arc(c + Vector2(r * 0.18, -r * 0.78), r * 0.22, PI * 0.1, PI * 1.5, 12, col, 2.0)
		"flash":
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.30, -r * 0.40), Vector2(r * 0.60, r * 1.10)), col, false, stroke)
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.14, -r * 0.62), Vector2(r * 0.28, r * 0.22)), col)
			for k in 6:
				var a: float = -PI * 0.5 + (k - 2.5) * 0.42
				cnode.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.80 + Vector2(0, -r * 0.30), c + Vector2(cos(a), sin(a)) * r * 1.05 + Vector2(0, -r * 0.30), UITheme.COL_GOLD, 1.6)
		"eye":
			var lid_top := PackedVector2Array()
			var lid_bot := PackedVector2Array()
			for k in 13:
				var t: float = float(k) / 12.0
				var x: float = lerpf(-r * 0.95, r * 0.95, t)
				var hgt: float = sin(t * PI) * r * 0.58
				lid_top.append(c + Vector2(x, -hgt))
				lid_bot.append(c + Vector2(x, hgt))
			cnode.draw_polyline(lid_top, col, stroke)
			cnode.draw_polyline(lid_bot, col, stroke)
			cnode.draw_arc(c, r * 0.34, 0, TAU, 20, col, stroke)
			cnode.draw_circle(c, r * 0.15, col)
		"molotov":
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.36, -r * 0.05), Vector2(r * 0.72, r * 0.82)), col, false, stroke)
			cnode.draw_rect(Rect2(c + Vector2(-r * 0.16, -r * 0.48), Vector2(r * 0.32, r * 0.44)), col)
			cnode.draw_circle(c + Vector2(0, -r * 0.74), r * 0.22, UITheme.COL_FIRE)
		"bag":
			cnode.draw_rect(Rect2(c - Vector2(r * 0.64, r * 0.48), Vector2(r * 1.28, r * 1.16)), col, false, stroke)
			cnode.draw_arc(c + Vector2(0, -r * 0.48), r * 0.30, PI, TAU, 10, col, stroke)
			cnode.draw_line(c + Vector2(-r * 0.64, -r * 0.05), c + Vector2(r * 0.64, -r * 0.05), dim, 1.8)
			cnode.draw_rect(Rect2(c - Vector2(r * 0.34, -r * 0.12), Vector2(r * 0.68, r * 0.40)), dim, false, 1.5)
		"map":
			var p1 := PackedVector2Array([c + Vector2(-r * 0.82, -r * 0.48), c + Vector2(-r * 0.26, -r * 0.66), c + Vector2(-r * 0.26, r * 0.52), c + Vector2(-r * 0.82, r * 0.68)])
			var p2 := PackedVector2Array([c + Vector2(-r * 0.26, -r * 0.66), c + Vector2(r * 0.28, -r * 0.46), c + Vector2(r * 0.28, r * 0.70), c + Vector2(-r * 0.26, r * 0.52)])
			var p3 := PackedVector2Array([c + Vector2(r * 0.28, -r * 0.46), c + Vector2(r * 0.82, -r * 0.66), c + Vector2(r * 0.82, r * 0.52), c + Vector2(r * 0.28, r * 0.70)])
			cnode.draw_polyline(p1, col, 1.8)
			cnode.draw_polyline(p2, col, 1.8)
			cnode.draw_polyline(p3, col, 1.8)
			cnode.draw_circle(c + Vector2(0, -r * 0.10), r * 0.22, UITheme.COL_GOLD)
		"chat":
			# PUBG-style radio speech bubble with sound dots
			var bub := PackedVector2Array([
				c + Vector2(-r * 0.82, -r * 0.62),
				c + Vector2(r * 0.82, -r * 0.62),
				c + Vector2(r * 0.82, r * 0.36),
				c + Vector2(-r * 0.10, r * 0.36),
				c + Vector2(-r * 0.52, r * 0.78),
				c + Vector2(-r * 0.52, r * 0.36),
				c + Vector2(-r * 0.82, r * 0.36),
				c + Vector2(-r * 0.82, -r * 0.62),
			])
			cnode.draw_polyline(bub, col, stroke)
			for dx in [-r * 0.34, 0.0, r * 0.34]:
				cnode.draw_circle(c + Vector2(dx, -r * 0.13), r * 0.11, UITheme.COL_GOLD)
		"fists":
			# Closed fist silhouette
			cnode.draw_rect(Rect2(c - Vector2(r * 0.58, r * 0.42), Vector2(r * 1.16, r * 0.84)), col, false, stroke)
			for kx in [-r * 0.28, 0.0, r * 0.28]:
				cnode.draw_line(c + Vector2(kx, -r * 0.42), c + Vector2(kx, -r * 0.05), col, 1.8)
			cnode.draw_line(c + Vector2(-r * 0.44, r * 0.06), c + Vector2(r * 0.34, r * 0.06), dim, 2.0)
			cnode.draw_rect(Rect2(c - Vector2(r * 0.34, -r * 0.42), Vector2(r * 0.68, r * 0.30)), col)
		"settings":
			cnode.draw_arc(c, r * 0.58, 0, TAU, 20, col, stroke + 0.5)
			cnode.draw_circle(c, r * 0.24, col)
			for i in range(8):
				var ang := i * TAU / 8.0
				cnode.draw_line(c + Vector2(cos(ang), sin(ang)) * (r * 0.62), c + Vector2(cos(ang), sin(ang)) * (r * 0.94), col, stroke + 0.4)
		"menu":
			for dy in [-r * 0.50, 0.0, r * 0.50]:
				cnode.draw_line(c + Vector2(-r * 0.72, dy), c + Vector2(r * 0.72, dy), col, stroke + 0.4)
		"layout":
			# 4-way move arrows inside corner box (HUD customize icon)
			cnode.draw_line(c + Vector2(-r * 0.72, 0), c + Vector2(r * 0.72, 0), col, 2.0)
			cnode.draw_line(c + Vector2(0, -r * 0.72), c + Vector2(0, r * 0.72), col, 2.0)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.48), c + Vector2(0, -r * 0.78), c + Vector2(r * 0.25, -r * 0.48)]), col, 1.8)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.25, r * 0.48), c + Vector2(0, r * 0.78), c + Vector2(r * 0.25, r * 0.48)]), col, 1.8)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.25), c + Vector2(-r * 0.78, 0), c + Vector2(-r * 0.48, r * 0.25)]), col, 1.8)
			cnode.draw_polyline(PackedVector2Array([c + Vector2(r * 0.48, -r * 0.25), c + Vector2(r * 0.78, 0), c + Vector2(r * 0.48, r * 0.25)]), col, 1.8)

	# Compact corner count badge (numbers only, no text labels)
	if count >= 0:
		var badge_pos := Vector2(sz.x - 12.0, sz.y - 11.0)
		var bg_col := Color(0.05, 0.07, 0.12, 0.88)
		var fg_col := Color.WHITE if count > 0 else Color(1, 1, 1, 0.45)
		cnode.draw_circle(badge_pos, 8.5, bg_col)
		cnode.draw_arc(badge_pos, 8.5, 0, TAU, 16, col if count > 0 else dim, 1.2)
		var f: Font = ThemeDB.fallback_font
		var txt := str(count)
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		cnode.draw_string(f, badge_pos + Vector2(-tw * 0.5, 3.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, fg_col)

# ================= weapon cards =================

const WEAPON_CARD_SIZE := Vector2(124, 52)

func _make_weapon_card(idx: int) -> Control:
	var card := Control.new()
	card.custom_minimum_size = WEAPON_CARD_SIZE
	card.size = WEAPON_CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("slot_state", {"weapon": "unarmed", "ammo": 0, "reserve": 0, "active": false, "auto": false, "label": ""})
	card.draw.connect(func(): _draw_weapon_card(card, idx))
	card.gui_input.connect(func(event: InputEvent):
		if _edit_mode or not player:
			return
		var tapped := false
		if event is InputEventScreenTouch and event.pressed:
			tapped = true
		elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tapped = true
		if tapped:
			player.select_slot(idx)
			card.accept_event()
	)
	return card

func _draw_weapon_card(card: Control, idx: int) -> void:
	var state: Dictionary = card.get_meta("slot_state", {})
	var wname: String = state.get("weapon", "unarmed")
	var active: bool = state.get("active", false)
	var empty := wname == "unarmed" or wname == ""
	var sz: Vector2 = card.size
	var accent: Color = UITheme.COL_GOLD if active else UITheme.COL_NEUTRAL

	var sb := UITheme.button_style(accent, active, empty, 12)
	sb.draw(card.get_canvas_item(), Rect2(Vector2.ZERO, sz))

	var font: Font = ThemeDB.fallback_font
	var white := Color(1, 1, 1, 0.95)
	var dim := Color(1, 1, 1, 0.45)

	card.draw_circle(Vector2(13, 13), 8.5, Color(accent.r, accent.g, accent.b, 0.85 if active else 0.4))
	card.draw_string(font, Vector2(9, 18), str(idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.9))

	if empty:
		card.draw_string(font, Vector2(0, sz.y * 0.5 + 6), "---", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 13, dim)
		return

	var label: String = state.get("label", "?")
	card.draw_string_outline(font, Vector2(26, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.7))
	card.draw_string(font, Vector2(26, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent if active else white)

	var supports_auto := false
	if player and wname in player.WEAPON_TABLE:
		supports_auto = bool(player.WEAPON_TABLE[wname].get("auto", false))
	if supports_auto:
		var tag := "AUTO" if state.get("auto", false) else "SGL"
		card.draw_string(font, Vector2(0, 17), tag, HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 8, 10, Color(UITheme.COL_THROW.r, UITheme.COL_THROW.g, UITheme.COL_THROW.b, 0.95))

	_draw_weapon_glyph(card, wname, Rect2(Vector2(8, 26), Vector2(sz.x * 0.45, 20)), white if active else Color(1, 1, 1, 0.7))

	var mag: int = int(state.get("ammo", 0))
	var res: int = int(state.get("reserve", 0))
	var mag_col := UITheme.COL_DANGER if mag == 0 else white
	var right_edge := sz.x - 8
	var res_str := "/%d" % res
	var res_w := font.get_string_size(res_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	card.draw_string(font, Vector2(right_edge - res_w, sz.y - 9), res_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, dim)
	var mag_str := str(mag)
	var mag_w := font.get_string_size(mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var mag_pos := Vector2(right_edge - res_w - mag_w - 1, sz.y - 9)
	card.draw_string_outline(font, mag_pos, mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 3, Color(0, 0, 0, 0.7))
	card.draw_string(font, mag_pos, mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, mag_col)

func _draw_weapon_glyph(card: Control, wname: String, r: Rect2, col: Color) -> void:
	var x := r.position.x
	var y := r.position.y + r.size.y * 0.35
	var w := r.size.x
	var barrel_len := 0.55
	var stock := true
	var mag_h := 7.0
	var scope := false
	match wname:
		"sniper", "dmr":
			barrel_len = 0.7
			scope = true
			mag_h = 4.0 if wname == "sniper" else 6.0
		"shotgun":
			barrel_len = 0.65
			mag_h = 0.0
		"smg":
			barrel_len = 0.4
			w *= 0.8
		"pistol":
			barrel_len = 0.0
			stock = false
			w *= 0.45
			mag_h = 8.0
		"lmg":
			barrel_len = 0.6
			mag_h = 9.0
	var body_start := x + (w * 0.22 if stock else 0.0)
	var body_end := x + w * (1.0 - barrel_len * 0.5) if barrel_len > 0.0 else x + w
	if stock:
		card.draw_colored_polygon(PackedVector2Array([
			Vector2(x, y + 1), Vector2(body_start, y - 1), Vector2(body_start, y + 5), Vector2(x, y + 7)
		]), col)
	card.draw_rect(Rect2(Vector2(body_start, y - 2), Vector2(body_end - body_start, 6)), col)
	if barrel_len > 0.0:
		card.draw_line(Vector2(body_end, y), Vector2(x + w, y), col, 2.0)
	if mag_h > 0.0:
		var mx := body_start + (body_end - body_start) * 0.45
		card.draw_rect(Rect2(Vector2(mx, y + 4), Vector2(4, mag_h)), col)
	var gx := body_start + (body_end - body_start) * (0.15 if stock else 0.1)
	card.draw_colored_polygon(PackedVector2Array([
		Vector2(gx, y + 4), Vector2(gx + 4, y + 4), Vector2(gx + 2, y + 10), Vector2(gx - 2, y + 10)
	]), col)
	if scope:
		var sx := body_start + (body_end - body_start) * 0.3
		card.draw_rect(Rect2(Vector2(sx, y - 6), Vector2((body_end - body_start) * 0.5, 3)), col)

# ================= per-frame HUD sync =================

func sync_hud(p: Node) -> void:
	if not visible or not p or _edit_mode:
		return
	var ms: int = p.move_state
	var armed: bool = (p.current_weapon != "unarmed")
	_left_fire_btn.visible = (ms == 3 and armed)
	_right_fire_btn.visible = (ms == 3)

	_scope_btn.visible = (ms == 3 and armed)
	if _scope_btn.visible:
		var scoped_on: bool = p.get("is_scoped") == true
		UITheme.apply_hud_button(_scope_btn, UITheme.COL_GOLD if scoped_on else UITheme.COL_UTILITY, _corner(_scope_btn), 12)
		_set_button_icon(_scope_btn, "scope", -1, scoped_on)

	# Driving controls (horn, lights, exit, pedals, arrows) live in VehicleCombatHUD.
	_reload_btn.visible = (ms == 3 and armed)
	_stick_bg.visible = (ms != 4)
	if ms == 4:
		_set_button_icon(_reload_btn, "horn")
	else:
		var rtimer: float = float(p.get("_reload_timer")) if p.get("_reload_timer") != null else 0.0
		var rmax: float = maxf(0.1, float(p.WEAPON_TABLE.get(p.current_weapon, {}).get("reload_time", 2.0)))
		var rprog: float = clampf(1.0 - (rtimer / rmax), 0.02, 1.0) if rtimer > 0.0 else 0.0
		var rtxt: String = "%.1f" % rtimer if rtimer > 0.0 else ""
		_set_button_icon(_reload_btn, "reload", -1, rtimer > 0.0, rprog, rtxt)

	var supports_auto: bool = bool(p.WEAPON_TABLE.get(p.current_weapon, {}).get("auto", false))
	_mode_btn.visible = (ms == 3 and supports_auto)
	if _mode_btn.visible:
		var is_auto: bool = p.fire_mode_auto.get(p.current_weapon, true)
		_set_button_icon(_mode_btn, "mode_auto" if is_auto else "mode_single", -1, is_auto)

	_bandage_btn.visible = false # moved into the heal slot
	_set_button_icon(_bandage_btn, "bandage", int(p.bandages))

	if _sprint_lock_badge:
		var locked_now: bool = p.get("auto_run") == true
		if _sprint_lock_badge.get_meta("locked", false) != locked_now:
			_sprint_lock_badge.set_meta("locked", locked_now)
			_refresh_sprint_lock_badge()

	if _med_btn:
		_med_btn.visible = false
		_set_button_icon(_med_btn, "med", int(p.medkits))

	_grenade_btn.visible = false # moved into the throwables slot
	var active_throw: String = str(p.active_throwable)
	var throw_icon := "frag"
	if active_throw.begins_with("smok"):
		throw_icon = "smoke"
	elif active_throw.begins_with("mol"):
		throw_icon = "molotov"
	throw_icon = _throw_icon(active_throw)
	_set_button_icon(_grenade_btn, throw_icon, int(p.throwables.get(active_throw, 0)))
	_sync_throw_card(p)
	_sync_heal_card(p)
	if _eye_btn:
		_eye_btn.visible = (ms == 3)

	if _boost_btn:
		_boost_btn.visible = false
		var en_c: int = int(p.get("energy_drinks")) if p.get("energy_drinks") != null else 0
		var pk_c: int = int(p.get("painkillers")) if p.get("painkillers") != null else 0
		_set_button_icon(_boost_btn, "boost", en_c + pk_c)

	if _map_btn:
		_map_btn.visible = true

	if _crouch_btn:
		_crouch_btn.visible = (ms == 3 or ms == 5)
		if ms == 5:
			_set_button_icon(_crouch_btn, "dive")
			UITheme.apply_hud_button(_crouch_btn, UITheme.COL_UTILITY, _corner(_crouch_btn), 12)
		else:
			var cr_on: bool = p.get("is_crouching") == true
			_set_button_icon(_crouch_btn, "crouch", -1, cr_on)
			UITheme.apply_hud_button(_crouch_btn, UITheme.COL_GOLD if cr_on else UITheme.COL_NEUTRAL, _corner(_crouch_btn), 12)

	if _prone_btn:
		_prone_btn.visible = (ms == 3)
		var pr_on: bool = p.get("is_proning") == true
		_set_button_icon(_prone_btn, "prone", -1, pr_on)
		UITheme.apply_hud_button(_prone_btn, UITheme.COL_GOLD if pr_on else UITheme.COL_NEUTRAL, _corner(_prone_btn), 12)

	if _sit_btn:
		_sit_btn.visible = (ms == 3)
		if ms == 4:
			var l_on: bool = p.current_vehicle != null and is_instance_valid(p.current_vehicle) and p.current_vehicle.get("headlights_on") == true
			_set_button_icon(_sit_btn, "headlight", -1, l_on)
			UITheme.apply_hud_button(_sit_btn, UITheme.COL_GOLD if l_on else UITheme.COL_NEUTRAL, _corner(_sit_btn), 12)
		else:
			var sit_on: bool = p.get("is_sitting") == true
			_set_button_icon(_sit_btn, "sit", -1, sit_on)
			UITheme.apply_hud_button(_sit_btn, UITheme.COL_GOLD if sit_on else UITheme.COL_NEUTRAL, _corner(_sit_btn), 12)

	if _walk_btn:
		_walk_btn.visible = (ms == 3)
		var wk_on: bool = p.get("is_walking_slow") == true
		_set_button_icon(_walk_btn, "walk", -1, wk_on)
		UITheme.apply_hud_button(_walk_btn, UITheme.COL_GOLD if wk_on else UITheme.COL_NEUTRAL, _corner(_walk_btn), 12)

	if _lean_l_btn:
		_lean_l_btn.visible = (ms == 3 and not (p.get("is_proning") == true))
		var tl: float = float(p.get("_touch_lean")) if p.get("_touch_lean") != null else 0.0
		_set_button_icon(_lean_l_btn, "lean_l", -1, tl < -0.5)
		UITheme.apply_hud_button(_lean_l_btn, UITheme.COL_GOLD if tl < -0.5 else UITheme.COL_UTILITY, _corner(_lean_l_btn), 12)

	if _lean_r_btn:
		_lean_r_btn.visible = (ms == 3 and not (p.get("is_proning") == true))
		var tl2: float = float(p.get("_touch_lean")) if p.get("_touch_lean") != null else 0.0
		_set_button_icon(_lean_r_btn, "lean_r", -1, tl2 > 0.5)
		UITheme.apply_hud_button(_lean_r_btn, UITheme.COL_GOLD if tl2 > 0.5 else UITheme.COL_UTILITY, _corner(_lean_r_btn), 12)

	var use_vis := false
	match ms:
		0: # PLANE
			_set_button_icon(_jump_btn, "plane_jump")
		1: # FREEFALL
			_set_button_icon(_jump_btn, "parachute")
		2: # PARACHUTE
			_jump_btn.visible = false
		4: # DRIVING (arrows + pedals + exit are in VehicleCombatHUD)
			pass
		5: # SWIMMING
			_set_button_icon(_jump_btn, "swim_up")
			_set_button_icon(_use_btn, "loot_use")
			use_vis = true
		_: # GROUND
			var crouched_or_low: bool = p.is_proning or p.is_crouching or p.get("is_sitting") == true
			_set_button_icon(_jump_btn, "stand" if crouched_or_low else "jump")
			if p._nearby_interactable and is_instance_valid(p._nearby_interactable):
				if p._nearby_interactable.is_in_group("vehicle"):
					_set_button_icon(_use_btn, "loot_drive")
					use_vis = true

	_use_btn.visible = use_vis
	_sync_loot_list(p, ms)
	if ms != 2:
		_jump_btn.visible = (ms != 4)

	# Update primary weapon cards (slots 0 and 1)
	for i in range(min(2, _slot_cards.size())):
		var card: Control = _slot_cards[i]
		if not is_instance_valid(card):
			continue
		var prev: Dictionary = card.get_meta("slot_state", {})
		var state: Dictionary = prev.duplicate()
		var wname: String = p.weapon_slots[i]
		state["weapon"] = wname
		state["ammo"] = p.ammo.get(wname, 0)
		state["reserve"] = p.reserve_ammo.get(wname, 0)
		state["active"] = (i == p.active_slot)
		state["auto"] = p.fire_mode_auto.get(wname, false)
		state["label"] = p.WEAPON_TABLE[wname].get("label", "?") if wname != "unarmed" else ""
		if state != prev:
			card.set_meta("slot_state", state)
			card.queue_redraw()

	if _slot_btns.size() >= 3:
		var fists_b: Button = _slot_btns[2]
		if is_instance_valid(fists_b):
			var fists_active: bool = (p.active_slot == 2)
			UITheme.apply_hud_button(fists_b,
				UITheme.COL_GOLD if fists_active else UITheme.COL_NEUTRAL, 20, 14)
			_set_button_icon(fists_b, "fists", -1, fists_active)

# ================= thumbstick & camera look =================

func _on_stick_input(event: InputEvent) -> void:
	if not visible or _edit_mode:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _stick_touch_index == -1:
			_stick_touch_index = event.index
			_update_stick(event.position)
		elif not event.pressed and event.index == _stick_touch_index:
			_stick_touch_index = -1
			_stick_knob.position = STICK_CENTER - Vector2(20, 20)
			if player:
				player.set_touch_move(Vector2.ZERO)
				_release_sprint_lock()
	elif event is InputEventScreenDrag and event.index == _stick_touch_index:
		_update_stick(event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event.pressed:
			_stick_touch_index = 0
			_update_stick(event.position)
		else:
			_stick_touch_index = -1
			_stick_knob.position = STICK_CENTER - Vector2(20, 20)
			if player:
				player.set_touch_move(Vector2.ZERO)
				_release_sprint_lock()
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _stick_touch_index == 0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_update_stick(event.position)

func _update_stick(pos: Vector2) -> void:
	var raw := pos - STICK_CENTER
	_set_sprint_armed(raw.y < -STICK_RADIUS * 1.35 and absf(raw.x) < STICK_RADIUS * 0.9)
	if _sprint_lock_badge:
		_sprint_lock_badge.visible = raw.y < -STICK_RADIUS * 0.6 or _sprint_lock_armed or (player != null and player.get("auto_run") == true)
	var delta := raw.limit_length(STICK_RADIUS)
	_stick_knob.position = STICK_CENTER + delta - Vector2(20, 20)
	if player:
		player.set_touch_move(Vector2(delta.x / STICK_RADIUS, delta.y / STICK_RADIUS))

func _on_look_input(event: InputEvent) -> void:
	if not visible or _edit_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and _look_touch_index == -1:
			_look_touch_index = event.index
			_look_last_pos = event.position
		elif not event.pressed and event.index == _look_touch_index:
			_look_touch_index = -1
	elif event is InputEventScreenDrag and event.device != InputEvent.DEVICE_ID_EMULATION and event.index == _look_touch_index:
		if player:
			player.apply_look_delta((event.position - _look_last_pos) * 1.4)
		_look_last_pos = event.position
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_look_touch_index = -99
			_look_last_pos = event.position
		elif _look_touch_index == -99:
			_look_touch_index = -1
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _look_touch_index == -99:
		if player:
			player.apply_look_delta((event.position - _look_last_pos) * 1.4)
		_look_last_pos = event.position

func _corner(btn: Control) -> int:
	return int(btn.get_meta("corner", 20))

func _set_sprint_armed(on: bool) -> void:
	if on == _sprint_lock_armed:
		return
	_sprint_lock_armed = on
	_refresh_sprint_lock_badge()

func _release_sprint_lock() -> void:
	if _sprint_lock_armed and player:
		player.set("auto_run", true)
	_sprint_lock_armed = false
	_refresh_sprint_lock_badge()

func _refresh_sprint_lock_badge() -> void:
	if not _sprint_lock_badge:
		return
	var locked: bool = player != null and player.get("auto_run") == true
	var hot := _sprint_lock_armed or locked
	_sprint_lock_badge.visible = hot
	_sprint_lock_badge.queue_redraw()

# ================= nearby loot list =================

func _sync_loot_list(p: Node, ms: int) -> void:
	if not _loot_list:
		return
	var crates: Array = []
	if (ms == 3 or ms == 5) and p.has_method("get_nearby_loot_crates"):
		crates = p.get_nearby_loot_crates(5)
	var key := ""
	for c in crates:
		key += str(c.get_instance_id()) + ","
	if key == _loot_list_key:
		return
	_loot_list_key = key
	for child in _loot_list.get_children():
		_loot_list.remove_child(child)
		child.queue_free()
	for c in crates:
		_loot_list.add_child(_make_loot_row(p, c))

func _make_loot_row(p: Node, crate: Node) -> Button:
	var main_type: String = str(crate.get("loot_type"))
	var items: Array = []
	var extras = crate.get("extra_loot")
	if extras is Array and extras.size() > 0:
		items = extras
	else:
		items = [main_type]
	var label := ""
	var accent: Color = UITheme.COL_NEUTRAL
	if main_type == "airdrop":
		label = "Open Care Package"
		accent = UITheme.COL_DANGER
	elif main_type == "death_crate":
		label = "Loot Enemy Crate (%d)" % items.size()
		accent = UITheme.COL_THROW
	else:
		var names: Array = []
		for it in items.slice(0, 2):
			names.append(p._loot_display_name(str(it)))
		label = ", ".join(names)
		if items.size() > 2:
			label += " +%d" % (items.size() - 2)
		if str(items[0]) in p.WEAPON_TABLE:
			accent = UITheme.COL_GOLD
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(200, 30)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UITheme.apply_hud_button(btn, accent, 6, 12)
	btn.pressed.connect(func():
		if _edit_mode or not is_instance_valid(crate):
			return
		if p.pickup_crate(crate):
			_loot_list_key = ""
	)
	return btn

# ---- free-look eye: hold + drag on the eye to orbit the camera ----
func _on_eye_input(event: InputEvent) -> void:
	if _edit_mode or not player:
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var press := false
	var release := false
	var drag := Vector2.ZERO
	var idx := -1
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch:
		idx = event.index
		pos = event.position
		press = event.pressed
		release = not event.pressed
	elif event is InputEventScreenDrag:
		idx = event.index
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		idx = -99
		pos = event.position
		press = event.pressed
		release = not event.pressed
	elif event is InputEventMouseMotion:
		idx = -99
		pos = event.position
	else:
		return
	if press and _eye_index == -1:
		_eye_index = idx
		_eye_last = pos
		if player.has_method("set_freelook"):
			player.set_freelook(true)
		_set_button_icon(_eye_btn, "eye", -1, true)
	elif release and idx == _eye_index:
		_eye_index = -1
		if player.has_method("set_freelook"):
			player.set_freelook(false)
		_set_button_icon(_eye_btn, "eye", -1, false)
	elif idx == _eye_index and _eye_index != -1:
		drag = pos - _eye_last
		_eye_last = pos
		player.apply_look_delta(drag * 1.6)
	_eye_btn.accept_event()

# ---- throwables list (opens above the throwable slot) ----
const THROW_KINDS := [["frag", "Frag Grenade", "frag"], ["smoke", "Smoke Grenade", "smoke"], ["flashbang", "Stun / Flash", "flash"]]

static func _throw_icon(kind: String) -> String:
	for t in THROW_KINDS:
		if t[0] == kind:
			return t[2]
	return "frag"

const HEAL_KINDS := [["medkit", "Med Kit", "med"], ["bandage", "Bandages", "bandage"], ["energy", "Energy Drink", "boost"]]

static func _heal_icon(kind: String) -> String:
	for t in HEAL_KINDS:
		if t[0] == kind:
			return t[2]
	return "med"

# Small arrow tab on top of a slot card; tapping it opens that card's list.
func _add_list_chevron(card: Button, on_tap: Callable) -> void:
	var ch := Button.new()
	ch.name = "ListChevron"
	ch.text = "▴"
	ch.focus_mode = Control.FOCUS_NONE
	ch.add_theme_font_size_override("font_size", 13)
	ch.anchor_left = 0.5
	ch.anchor_right = 0.5
	ch.offset_left = -14
	ch.offset_right = 14
	ch.offset_top = -16
	ch.offset_bottom = 0
	UITheme.apply_hud_button(ch, UITheme.COL_NEUTRAL, 7, 11)
	ch.pressed.connect(func():
		if not _edit_mode:
			on_tap.call()
	)
	card.add_child(ch)

func _toggle_throw_menu() -> void:
	_toggle_item_menu("throw")

# List popup above the heal or throwables slot.
func _toggle_item_menu(which: String) -> void:
	var was := _menu_kind
	if _throw_menu and is_instance_valid(_throw_menu):
		_throw_menu.queue_free()
	_throw_menu = null
	_menu_kind = ""
	if was == which or not player:
		return
	var heal := which == "heal"
	var accent: Color = UITheme.COL_HEAL if heal else UITheme.COL_THROW
	_throw_menu = PanelContainer.new()
	_menu_kind = which
	UITheme.apply_panel(_throw_menu, accent, 12)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_throw_menu.add_child(vb)
	var counts: Dictionary = {} if heal else player.get("throwables")
	var cur_kind: String = str(player.get("active_heal")) if heal else str(player.get("active_throwable"))
	for t in (HEAL_KINDS if heal else THROW_KINDS):
		var kind: String = t[0]
		var n: int = int(player.heal_count(kind)) if heal else int(counts.get(kind, 0))
		var row := Button.new()
		row.text = "%s   x%d" % [t[1], n]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(196, 42)
		UITheme.apply_hud_button(row, UITheme.COL_GOLD if cur_kind == kind else accent, 12, 13)
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sbx := row.get_theme_stylebox(st).duplicate() as StyleBox
			sbx.content_margin_left = 48
			row.add_theme_stylebox_override(st, sbx)
		row.disabled = n <= 0
		var ic := _attach_icon_overlay(row, t[2])
		ic.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		ic.custom_minimum_size = Vector2(40, 0)
		ic.size.x = 40
		row.pressed.connect(func():
			if heal:
				player.select_heal(kind)
			elif player.has_method("select_throwable"):
				player.select_throwable(kind)
			_toggle_item_menu(which)
		)
		vb.add_child(row)
	add_child(_throw_menu)
	var card: Button = _heal_card if heal else _throw_card
	var r := card.get_global_rect()
	var p := Vector2(r.position.x + r.size.x * 0.5, r.position.y)
	_throw_menu.reset_size()
	var sz: Vector2 = _throw_menu.get_combined_minimum_size()
	_throw_menu.position = Vector2(p.x - sz.x * 0.5, p.y - sz.y - 22.0)

func _sync_heal_card(p: Node) -> void:
	if not _heal_card or not p.has_method("heal_count"):
		return
	var kind: String = str(p.active_heal)
	var total: int = p.heal_count("medkit") + p.heal_count("bandage") + p.heal_count("energy")
	_set_button_icon(_heal_card, _heal_icon(kind), p.heal_count(kind), _menu_kind == "heal")
	_heal_card.modulate.a = 1.0 if total > 0 else 0.55

func _sync_throw_card(p: Node) -> void:
	if not _throw_card:
		return
	var kind: String = str(p.active_throwable)
	var total := 0
	for k in p.throwables:
		total += int(p.throwables[k])
	_set_button_icon(_throw_card, _throw_icon(kind), int(p.throwables.get(kind, 0)), _menu_kind == "throw")
	_throw_card.modulate.a = 1.0 if total > 0 else 0.55
