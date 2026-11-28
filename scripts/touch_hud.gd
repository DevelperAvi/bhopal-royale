extends CanvasLayer
class_name TouchHUD

const LAYOUT_SAVE_PATH := "user://hud_layout.save"

# Default screen positions for every draggable element, keyed by name.
# Editing the layout just overrides these per-key in `_layout`.
# PUBG-Mobile-style default arrangement.
#  - left-anchored keys (stick, fire_left, lean_*, bag, walk) are relative to the
#    screen's bottom-left corner;
#  - right-cluster keys are relative to the 377x237 "buttons" box whose
#    bottom-right sits 18px from the screen's bottom-right corner.
# Big fire button with jump/crouch/prone hugging its lower-right, ADS above it,
# reload to its left; consumables in one row above the cluster.
const LAYOUT_VERSION := 2
const DEFAULT_LAYOUT := {
	"stick": Vector2(36, -196),
	"fire_left": Vector2(60, -292),
	"lean_l": Vector2(36, -356),
	"lean_r": Vector2(102, -356),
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
	"slots": Vector2(-150, -66)
}

var player: Node = null
var _layout: Dictionary = {}
var _draggables: Dictionary = {} # key -> Control
var _original_filters: Dictionary = {} # key -> Control.MouseFilter

var _edit_mode: bool = false
var _drag_key: String = ""
var _drag_touch_index: int = -1
var _drag_start_touch: Vector2 = Vector2.ZERO
var _drag_start_pos: Vector2 = Vector2.ZERO

var _edit_banner: Control = null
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
var _lean_l_btn: Button
var _lean_r_btn: Button
var _slot_btns: Array = []
var _slot_cards: Array = []  # Array of weapon card Control nodes (slots 0 and 1)
var _slots_row: Control
var _left_box: Control
var _med_btn: Button
var _sprint_lock_armed: bool = false
var _sprint_lock_lbl: Label
var _loot_list: VBoxContainer
var _loot_list_key: String = ""

func bind_player(p: Node) -> void:
	player = p
	_load_layout()
	_build()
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
	if typeof(data) == TYPE_DICTIONARY and int(data.get("_v", 0)) == LAYOUT_VERSION:
		_layout = data

func _save_layout() -> void:
	var f := FileAccess.open(LAYOUT_SAVE_PATH, FileAccess.WRITE)
	if not f:
		return
	_layout["_v"] = LAYOUT_VERSION
	f.store_var(_layout)
	f.close()

func _register(key: String, control: Control) -> void:
	_draggables[key] = control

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

	_sprint_lock_lbl = Label.new()
	_sprint_lock_lbl.position = _pos("stick") + Vector2(10, -22)
	_sprint_lock_lbl.size = Vector2(120, 18)
	_sprint_lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sprint_lock_lbl.add_theme_font_size_override("font_size", 12)
	_sprint_lock_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_sprint_lock_lbl.add_theme_constant_override("outline_size", 3)
	_sprint_lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprint_lock_lbl.visible = false
	_left_box.add_child(_sprint_lock_lbl)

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

	_right_fire_btn = _make_fire_pad("fire_right", Vector2(98, 98), false, buttons)
	buttons.add_child(_right_fire_btn)
	_register("fire_right", _right_fire_btn)

	_scope_btn = _add_tap_button(buttons, "scope", "ADS", Vector2(62, 62), UITheme.COL_UTILITY, func(): player.request_scope_toggle())

	_jump_btn = Button.new()
	_jump_btn.text = "JUMP"
	_jump_btn.position = _pos("jump")
	_jump_btn.size = Vector2(62, 62)
	_jump_btn.set_meta("corner", 31)
	UITheme.apply_action_button(_jump_btn, UITheme.COL_NEUTRAL, 31)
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

	_crouch_btn = _add_tap_button(buttons, "crouch", "CROUCH", Vector2(62, 58), UITheme.COL_NEUTRAL, func(): player.request_crouch_toggle())
	_prone_btn = _add_tap_button(buttons, "prone", "PRONE", Vector2(62, 58), UITheme.COL_NEUTRAL, func(): player.request_prone_toggle())
	_sit_btn = _add_tap_button(buttons, "sit", "SIT", Vector2(56, 44), UITheme.COL_NEUTRAL, func():
		if player.move_state == 4:
			if player.current_vehicle and is_instance_valid(player.current_vehicle) and player.current_vehicle.has_method("toggle_headlights"):
				player.current_vehicle.toggle_headlights()
		else:
			player.request_sit_toggle()
	)
	_walk_btn = _add_tap_button(_left_box, "walk", "WALK", Vector2(64, 42), UITheme.COL_NEUTRAL, func(): player.request_walk_toggle())
	_lean_l_btn = _add_tap_button(_left_box, "lean_l", "◀ PEEK", Vector2(60, 46), UITheme.COL_UTILITY, func(): player.request_lean_toggle(-1.0))
	_lean_r_btn = _add_tap_button(_left_box, "lean_r", "PEEK ▶", Vector2(60, 46), UITheme.COL_UTILITY, func(): player.request_lean_toggle(1.0))

	_reload_btn = Button.new()
	_reload_btn.text = "RLD"
	_reload_btn.position = _pos("reload")
	_reload_btn.size = Vector2(62, 54)
	_reload_btn.set_meta("corner", 27)
	UITheme.apply_action_button(_reload_btn, UITheme.COL_UTILITY, 27)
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

	_use_btn = _add_tap_button(buttons, "loot", "LOOT", Vector2(100, 50), UITheme.COL_GOLD, func(): player.request_interact())
	_med_btn = _add_tap_button(buttons, "med", "MED", Vector2(58, 46), UITheme.COL_HEAL, func(): player.request_medkit())
	_mode_btn = _add_tap_button(buttons, "mode", "AUTO", Vector2(62, 40), UITheme.COL_NEUTRAL, func(): player.request_fire_mode_toggle())
	_bandage_btn = _add_tap_button(buttons, "bandage", "BND", Vector2(58, 46), UITheme.COL_HEAL, func(): player.request_bandage())
	_grenade_btn = Button.new()
	_grenade_btn.text = "NADE"
	_grenade_btn.position = _pos("grenade")
	_grenade_btn.size = Vector2(58, 46)
	UITheme.apply_action_button(_grenade_btn, UITheme.COL_THROW, 23, 12)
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
	_add_tap_button(_left_box, "bag", "BAG", Vector2(64, 42), UITheme.COL_NEUTRAL, func(): player.request_inventory_toggle())
	_boost_btn = _add_tap_button(buttons, "boost", "BOOST", Vector2(58, 46), UITheme.COL_HEAL, func():
		if player.has_method("request_use_boost"):
			player.request_use_boost()
	)

	_map_btn = Button.new()
	_map_btn.text = "MAP"
	_map_btn.anchor_left = 1.0
	_map_btn.anchor_right = 1.0
	_map_btn.position = Vector2(-224, 18)
	_map_btn.size = Vector2(54, 40)
	UITheme.apply_action_button(_map_btn, UITheme.COL_UTILITY, 14, 13)
	_map_btn.pressed.connect(func():
		if not _edit_mode and player and player.has_method("toggle_map"):
			player.toggle_map()
	)
	add_child(_map_btn)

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
	_slots_row.size = Vector2(312, 56)
	_slots_row.add_theme_constant_override("separation", 6)
	add_child(_slots_row)
	_register("slots", _slots_row)

	# Primary weapon slots 0 and 1 → custom drawn weapon cards
	for i in range(2):
		var idx := i
		var card := _make_weapon_card(idx)
		_slots_row.add_child(card)
		_slot_cards.append(card)
		_slot_btns.append(card)

	# Fists / melee slot (slot index 2) → compact button
	var fists_btn := Button.new()
	fists_btn.text = "✊"
	fists_btn.custom_minimum_size = Vector2(52, 52)
	UITheme.apply_action_button(fists_btn, UITheme.COL_NEUTRAL, 20, 20)
	fists_btn.pressed.connect(func():
		if not _edit_mode:
			player.select_slot(2)
	)
	_slots_row.add_child(fists_btn)
	_slot_btns.append(fists_btn)

	_build_menu_button()
	_build_edit_banner()

func _build_menu_button() -> void:
	var settings_btn := Button.new()
	settings_btn.text = "⚙"
	settings_btn.anchor_left = 1.0
	settings_btn.anchor_right = 1.0
	settings_btn.position = Vector2(-100, 14)
	settings_btn.size = Vector2(40, 40)
	UITheme.apply_action_button(settings_btn, UITheme.COL_UTILITY, 20, 16)
	settings_btn.pressed.connect(func():
		if player and player.has_method("open_settings_menu"):
			player.open_settings_menu()
	)
	add_child(settings_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "☰"
	_menu_btn.anchor_left = 1.0
	_menu_btn.anchor_right = 1.0
	_menu_btn.position = Vector2(-54, 14)
	_menu_btn.size = Vector2(40, 40)
	UITheme.apply_action_button(_menu_btn, UITheme.COL_NEUTRAL, 20, 16)
	_menu_btn.pressed.connect(func():
		if player and player.has_method("_toggle_pause_menu"):
			player._toggle_pause_menu()
	)
	add_child(_menu_btn)

func _build_edit_banner() -> void:
	_edit_banner = Control.new()
	_edit_banner.anchor_left = 0.5
	_edit_banner.anchor_right = 0.5
	_edit_banner.position = Vector2(-190, 14)
	_edit_banner.size = Vector2(380, 56)
	_edit_banner.visible = false
	add_child(_edit_banner)

	var bg := PanelContainer.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	UITheme.apply_panel(bg, UITheme.COL_GOLD, 14)
	_edit_banner.add_child(bg)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bg.add_child(row)

	var lbl := Label.new()
	lbl.text = "Drag any button to reposition"
	lbl.add_theme_font_size_override("font_size", 13)
	UITheme.apply_gold_text(lbl)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var reset_btn := Button.new()
	reset_btn.text = "RESET"
	reset_btn.custom_minimum_size = Vector2(70, 34)
	UITheme.apply_action_button(reset_btn, UITheme.COL_DANGER, 10, 12)
	reset_btn.pressed.connect(_reset_layout)
	row.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.custom_minimum_size = Vector2(70, 34)
	UITheme.apply_action_button(done_btn, UITheme.COL_HEAL, 10, 12)
	done_btn.pressed.connect(exit_edit_mode)
	row.add_child(done_btn)

func enter_edit_mode() -> void:
	_edit_mode = true
	_edit_banner.visible = true
	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if not is_instance_valid(ctrl):
			continue
		_original_filters[key] = ctrl.mouse_filter
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.visible = true
	_left_fire_btn.visible = true
	_right_fire_btn.visible = true
	_scope_btn.visible = true
	_reload_btn.visible = true
	_mode_btn.visible = true
	_bandage_btn.visible = true
	_grenade_btn.visible = true

func exit_edit_mode() -> void:
	_edit_mode = false
	_edit_banner.visible = false
	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if not is_instance_valid(ctrl):
			continue
		ctrl.mouse_filter = _original_filters.get(key, Control.MOUSE_FILTER_STOP)
		ctrl.modulate = Color(1, 1, 1, 1)
	_drag_key = ""
	_drag_touch_index = -1

func _reset_layout() -> void:
	_layout.clear()
	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if is_instance_valid(ctrl):
			ctrl.position = DEFAULT_LAYOUT[key]
	_save_layout()

func _find_draggable_at(screen_pos: Vector2) -> String:
	for key in _draggables:
		var ctrl: Control = _draggables[key]
		if not is_instance_valid(ctrl) or not ctrl.visible:
			continue
		if Rect2(ctrl.global_position, ctrl.size).has_point(screen_pos):
			return key
	return ""

func _unhandled_input(event: InputEvent) -> void:
	if not _edit_mode or not visible:
		return

	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var pressed: bool = event.pressed
		var pos: Vector2 = event.position
		if pressed and _drag_key == "":
			var hit := _find_draggable_at(pos)
			if hit != "":
				_drag_key = hit
				_drag_touch_index = event.index if event is InputEventScreenTouch else 0
				_drag_start_touch = pos
				_drag_start_pos = _draggables[hit].position
				_draggables[hit].modulate = Color(1.0, 0.95, 0.4, 1.0)
				get_viewport().set_input_as_handled()
		elif not pressed and _drag_key != "":
			_draggables[_drag_key].modulate = Color(1, 1, 1, 1)
			_layout[_drag_key] = _draggables[_drag_key].position
			_save_layout()
			_drag_key = ""
			_drag_touch_index = -1
			get_viewport().set_input_as_handled()
	elif _drag_key != "" and (event is InputEventScreenDrag or event is InputEventMouseMotion):
		var pos2: Vector2 = event.position
		_draggables[_drag_key].position = _drag_start_pos + (pos2 - _drag_start_touch)
		get_viewport().set_input_as_handled()

func _make_fire_pad(key: String, sz: Vector2, is_left: bool, parent_hint: Control = null) -> Control:
	var pad := Control.new()
	pad.position = _pos(key)
	pad.size = sz
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.draw.connect(func():
		var c := sz * 0.5
		var rad: float = min(sz.x, sz.y) * 0.46
		pad.draw_circle(c, rad, UITheme.COL_FIRE.darkened(0.3))
		pad.draw_circle(c, rad, Color(UITheme.COL_FIRE.r, UITheme.COL_FIRE.g, UITheme.COL_FIRE.b, 0.4))
		pad.draw_arc(c, rad, 0, TAU, 40, UITheme.COL_FIRE.lightened(0.25), 2.5)
		pad.draw_arc(c, rad - 8.0, 0, TAU, 32, Color(1, 1, 1, 0.25), 1.0)
		# Simple crosshair glyph instead of text, closer to PUBG's icon buttons
		var gap := rad * 0.22
		var arm := rad * 0.34
		pad.draw_line(c + Vector2(-gap - arm, 0), c + Vector2(-gap, 0), Color(1, 1, 1, 0.9), 2.5)
		pad.draw_line(c + Vector2(gap, 0), c + Vector2(gap + arm, 0), Color(1, 1, 1, 0.9), 2.5)
		pad.draw_line(c + Vector2(0, -gap - arm), c + Vector2(0, -gap), Color(1, 1, 1, 0.9), 2.5)
		pad.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + arm), Color(1, 1, 1, 0.9), 2.5)
	)
	pad.gui_input.connect(func(event: InputEvent): _on_fire_pad_input(event, is_left))
	return pad

func _on_fire_pad_input(event: InputEvent, is_left: bool) -> void:
	if not visible or not player or _edit_mode:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			player.set_fire_held(true)
			if not is_left and _fire_drag_index == -1:
				_fire_drag_index = event.index
				_fire_drag_last = event.position
		else:
			player.set_fire_held(false)
			if not is_left and event.index == _fire_drag_index:
				_fire_drag_index = -1
	elif event is InputEventScreenDrag and not is_left and event.index == _fire_drag_index:
		player.apply_look_delta((event.position - _fire_drag_last) * 1.4)
		_fire_drag_last = event.position
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		player.set_fire_held(event.pressed)
		if not is_left:
			_fire_drag_index = 0 if event.pressed else -1
			_fire_drag_last = event.position
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and not is_left and _fire_drag_index == 0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		player.apply_look_delta((event.position - _fire_drag_last) * 1.4)
		_fire_drag_last = event.position

func _add_tap_button(parent: Control, key: String, label: String, size: Vector2, accent: Color, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = _pos(key)
	btn.size = size
	btn.set_meta("corner", int(minf(size.x, size.y) * 0.5))
	UITheme.apply_action_button(btn, accent, _corner(btn), 12)
	btn.button_down.connect(func():
		if not _edit_mode:
			on_press.call()
	)
	parent.add_child(btn)
	_register(key, btn)
	return btn

const WEAPON_CARD_SIZE := Vector2(124, 52)

# Custom-drawn weapon card for primary slots: slot number, weapon label,
# a simple silhouette glyph, mag/reserve ammo and fire-mode tag.
# State is pushed in by sync_hud() via the "slot_state" meta.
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

	# Slot number badge (top-left)
	card.draw_circle(Vector2(13, 13), 8.5, Color(accent.r, accent.g, accent.b, 0.85 if active else 0.4))
	card.draw_string(font, Vector2(9, 18), str(idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, 0.9))

	if empty:
		card.draw_string(font, Vector2(0, sz.y * 0.5 + 6), "EMPTY", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 13, dim)
		return

	# Weapon label (top, next to badge)
	var label: String = state.get("label", "?")
	card.draw_string_outline(font, Vector2(26, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.7))
	card.draw_string(font, Vector2(26, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent if active else white)

	# Fire-mode tag (top-right) for weapons that support auto
	var supports_auto := false
	if player and wname in player.WEAPON_TABLE:
		supports_auto = bool(player.WEAPON_TABLE[wname].get("auto", false))
	if supports_auto:
		var tag := "AUTO" if state.get("auto", false) else "SGL"
		card.draw_string(font, Vector2(0, 17), tag, HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 8, 10, Color(UITheme.COL_THROW.r, UITheme.COL_THROW.g, UITheme.COL_THROW.b, 0.95))

	# Weapon silhouette glyph (left half, bottom)
	_draw_weapon_glyph(card, wname, Rect2(Vector2(8, 26), Vector2(sz.x * 0.45, 20)), white if active else Color(1, 1, 1, 0.7))

	# Ammo: mag big, reserve small (bottom-right)
	var mag: int = int(state.get("ammo", 0))
	var res: int = int(state.get("reserve", 0))
	var mag_col := white
	if mag == 0:
		mag_col = UITheme.COL_DANGER
	var right_edge := sz.x - 8
	var res_str := "/%d" % res
	var res_w := font.get_string_size(res_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	card.draw_string(font, Vector2(right_edge - res_w, sz.y - 9), res_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, dim)
	var mag_str := str(mag)
	var mag_w := font.get_string_size(mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var mag_pos := Vector2(right_edge - res_w - mag_w - 1, sz.y - 9)
	card.draw_string_outline(font, mag_pos, mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 3, Color(0, 0, 0, 0.7))
	card.draw_string(font, mag_pos, mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, mag_col)

# Very simple line-art silhouettes so cards are recognisable at a glance.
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
	# stock
	if stock:
		card.draw_colored_polygon(PackedVector2Array([
			Vector2(x, y + 1), Vector2(body_start, y - 1), Vector2(body_start, y + 5), Vector2(x, y + 7)
		]), col)
	# receiver
	card.draw_rect(Rect2(Vector2(body_start, y - 2), Vector2(body_end - body_start, 6)), col)
	# barrel
	if barrel_len > 0.0:
		card.draw_line(Vector2(body_end, y), Vector2(x + w, y), col, 2.0)
	# magazine
	if mag_h > 0.0:
		var mx := body_start + (body_end - body_start) * 0.45
		card.draw_rect(Rect2(Vector2(mx, y + 4), Vector2(4, mag_h)), col)
	# grip
	var gx := body_start + (body_end - body_start) * (0.15 if stock else 0.1)
	card.draw_colored_polygon(PackedVector2Array([
		Vector2(gx, y + 4), Vector2(gx + 4, y + 4), Vector2(gx + 2, y + 10), Vector2(gx - 2, y + 10)
	]), col)
	# scope
	if scope:
		var sx := body_start + (body_end - body_start) * 0.3
		card.draw_rect(Rect2(Vector2(sx, y - 6), Vector2((body_end - body_start) * 0.5, 3)), col)

func sync_hud(p: Node) -> void:
	if not visible or not p or _edit_mode:
		return
	var ms: int = p.move_state
	var armed: bool = (p.current_weapon != "unarmed")
	_left_fire_btn.visible = (ms == 3 and armed) # GROUND & armed
	_right_fire_btn.visible = (ms == 3)
	_scope_btn.visible = (ms == 3 and armed)
	_reload_btn.visible = (ms == 3 and armed) or ms == 4
	_reload_btn.text = "HORN" if ms == 4 else "RLD"
	_mode_btn.visible = (ms == 3 and p.current_weapon == "assault_rifle")
	if _mode_btn.visible:
		_mode_btn.text = "AUTO" if p.fire_mode_auto.get("assault_rifle", true) else "SINGLE"
	_bandage_btn.visible = (ms == 3)
	if _sprint_lock_lbl:
		var locked_now: bool = p.get("auto_run") == true
		if _sprint_lock_lbl.get_meta("locked", false) != locked_now:
			_sprint_lock_lbl.set_meta("locked", locked_now)
			_refresh_sprint_lock_label()
	if _med_btn:
		_med_btn.visible = (ms == 3 or ms == 5)
		_med_btn.text = "MED:%d" % p.medkits
	_bandage_btn.text = "BND:%d" % p.bandages
	_grenade_btn.visible = (ms == 3)
	_grenade_btn.text = "%s:%d" % [p.active_throwable.substr(0, 4).to_upper(), p.throwables.get(p.active_throwable, 0)]
	if _boost_btn:
		_boost_btn.visible = (ms == 3)
		var en_c: int = int(p.get("energy_drinks")) if p.get("energy_drinks") != null else 0
		var pk_c: int = int(p.get("painkillers")) if p.get("painkillers") != null else 0
		_boost_btn.text = "BST:%d" % (en_c + pk_c)
	if _map_btn:
		_map_btn.visible = true

	if _crouch_btn:
		_crouch_btn.visible = (ms == 3)
		UITheme.apply_action_button(_crouch_btn, UITheme.COL_GOLD if p.get("is_crouching") == true else UITheme.COL_NEUTRAL, _corner(_crouch_btn), 12)
	if _prone_btn:
		_prone_btn.visible = (ms == 3)
		UITheme.apply_action_button(_prone_btn, UITheme.COL_GOLD if p.get("is_proning") == true else UITheme.COL_NEUTRAL, _corner(_prone_btn), 12)
	if _sit_btn:
		_sit_btn.visible = (ms == 3 or ms == 4)
		if ms == 4:
			_sit_btn.text = "LITE"
			var l_on: bool = p.current_vehicle != null and is_instance_valid(p.current_vehicle) and p.current_vehicle.get("headlights_on") == true
			UITheme.apply_action_button(_sit_btn, UITheme.COL_GOLD if l_on else UITheme.COL_NEUTRAL, _corner(_sit_btn), 12)
		else:
			_sit_btn.text = "SIT"
			UITheme.apply_action_button(_sit_btn, UITheme.COL_GOLD if p.get("is_sitting") == true else UITheme.COL_NEUTRAL, _corner(_sit_btn), 12)
	if _walk_btn:
		_walk_btn.visible = (ms == 3)
		UITheme.apply_action_button(_walk_btn, UITheme.COL_GOLD if p.get("is_walking_slow") == true else UITheme.COL_NEUTRAL, _corner(_walk_btn), 12)
	if _lean_l_btn:
		_lean_l_btn.visible = (ms == 3 and not (p.get("is_proning") == true))
		var tl: float = float(p.get("_touch_lean")) if p.get("_touch_lean") != null else 0.0
		UITheme.apply_action_button(_lean_l_btn, UITheme.COL_GOLD if tl < -0.5 else UITheme.COL_UTILITY, _corner(_lean_l_btn), 12)
	if _lean_r_btn:
		_lean_r_btn.visible = (ms == 3 and not (p.get("is_proning") == true))
		var tl2: float = float(p.get("_touch_lean")) if p.get("_touch_lean") != null else 0.0
		UITheme.apply_action_button(_lean_r_btn, UITheme.COL_GOLD if tl2 > 0.5 else UITheme.COL_UTILITY, _corner(_lean_r_btn), 12)

	var use_vis := false
	match ms:
		0: # PLANE
			_jump_btn.text = "JUMP"
			pass
		1: # FREEFALL
			_jump_btn.text = "PULL"
			pass
		2: # PARACHUTE
			_jump_btn.text = "--"
			_jump_btn.visible = false
		4: # DRIVING
			_jump_btn.text = "BRAKE"
			_use_btn.text = "EXIT"
			use_vis = true
		5: # SWIMMING
			_jump_btn.text = "UP"
			_use_btn.text = "USE"
			use_vis = true
			if _crouch_btn:
				_crouch_btn.visible = true
				_crouch_btn.text = "DIVE"
		_: # GROUND
			if _crouch_btn:
				_crouch_btn.text = "CROUCH"
			_jump_btn.text = "STAND" if (p.is_proning or p.is_crouching or p.get("is_sitting") == true) else "JUMP"
			if p._nearby_interactable and is_instance_valid(p._nearby_interactable):
				if p._nearby_interactable.is_in_group("vehicle"):
					_use_btn.text = "DRIVE"
					use_vis = true
			else:
				pass

	_use_btn.visible = use_vis
	_sync_loot_list(p, ms)
	if ms != 2:
		_jump_btn.visible = true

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

	# Update fists button (slot 2, index 2 in _slot_btns)
	if _slot_btns.size() >= 3:
		var fists_b = _slot_btns[2]
		if is_instance_valid(fists_b):
			UITheme.apply_action_button(fists_b,
				UITheme.COL_GOLD if p.active_slot == 2 else UITheme.COL_NEUTRAL, 20, 20)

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
	# PUBG sprint lock: slide the thumb above the stick ring, release to lock.
	_set_sprint_armed(raw.y < -STICK_RADIUS * 1.35 and absf(raw.x) < STICK_RADIUS * 0.9)
	if _sprint_lock_lbl:
		_sprint_lock_lbl.visible = raw.y < -STICK_RADIUS * 0.6 or _sprint_lock_armed or (player != null and player.get("auto_run") == true)
	var delta := raw.limit_length(STICK_RADIUS)
	_stick_knob.position = STICK_CENTER + delta - Vector2(20, 20)
	if player:
		player.set_touch_move(Vector2(delta.x / STICK_RADIUS, delta.y / STICK_RADIUS))

func _on_look_input(event: InputEvent) -> void:
	if not visible or _edit_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _look_touch_index == -1:
			_look_touch_index = event.index
			_look_last_pos = event.position
		elif not event.pressed and event.index == _look_touch_index:
			_look_touch_index = -1
	elif event is InputEventScreenDrag and event.index == _look_touch_index:
		if player:
			player.apply_look_delta((event.position - _look_last_pos) * 1.4)
		_look_last_pos = event.position

func _corner(btn: Control) -> int:
	return int(btn.get_meta("corner", 20))

func _set_sprint_armed(on: bool) -> void:
	if on == _sprint_lock_armed:
		return
	_sprint_lock_armed = on
	_refresh_sprint_lock_label()

func _release_sprint_lock() -> void:
	if _sprint_lock_armed and player:
		player.set("auto_run", true)
	_sprint_lock_armed = false
	_refresh_sprint_lock_label()

func _refresh_sprint_lock_label() -> void:
	if not _sprint_lock_lbl:
		return
	var locked: bool = player != null and player.get("auto_run") == true
	var hot := _sprint_lock_armed or locked
	_sprint_lock_lbl.visible = hot
	_sprint_lock_lbl.text = "SPRINT LOCKED" if locked and not _sprint_lock_armed else "▲ SPRINT LOCK"
	_sprint_lock_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD if hot else Color(1, 1, 1, 0.55))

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
	UITheme.apply_action_button(btn, accent, 6, 12)
	btn.pressed.connect(func():
		if _edit_mode or not is_instance_valid(crate):
			return
		if p.pickup_crate(crate):
			_loot_list_key = "" # force a refresh on next sync
	)
	return btn
