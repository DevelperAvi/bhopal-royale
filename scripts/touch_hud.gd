extends CanvasLayer
class_name TouchHUD

var player: Node = null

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
var _slot_btns: Array = []

func bind_player(p: Node) -> void:
	player = p
	_build()
	visible = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()

func _build() -> void:
	layer = 5

	_stick_bg = Control.new()
	_stick_bg.anchor_left = 0.0
	_stick_bg.anchor_top = 1.0
	_stick_bg.anchor_right = 0.0
	_stick_bg.anchor_bottom = 1.0
	_stick_bg.offset_left = 36.0
	_stick_bg.offset_top = -190.0
	_stick_bg.offset_right = 176.0
	_stick_bg.offset_bottom = -50.0
	_stick_bg.mouse_filter = Control.MOUSE_FILTER_PASS
	_stick_bg.draw.connect(func():
		_stick_bg.draw_circle(STICK_CENTER, STICK_RADIUS, Color(1, 1, 1, 0.16))
		_stick_bg.draw_arc(STICK_CENTER, STICK_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.35), 1.5)
	)
	_stick_bg.gui_input.connect(_on_stick_input)
	add_child(_stick_bg)

	_stick_knob = Control.new()
	_stick_knob.offset_left = 50.0
	_stick_knob.offset_top = 50.0
	_stick_knob.offset_right = 90.0
	_stick_knob.offset_bottom = 90.0
	_stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_knob.draw.connect(func(): _stick_knob.draw_circle(Vector2(20, 20), 20.0, Color(1, 1, 1, 0.55)))
	_stick_bg.add_child(_stick_knob)

	# PUBG Mobile Left Fire button (shoot with left thumb while aiming with right thumb)
	_left_fire_btn = _make_fire_pad(Vector2(55, -285), Vector2(76, 76), true)
	add_child(_left_fire_btn)

	_look_zone = Control.new()
	_look_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_look_zone.offset_left = 240.0
	_look_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	_look_zone.gui_input.connect(_on_look_input)
	add_child(_look_zone)

	var buttons := Control.new()
	buttons.anchor_left = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_right = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = -335.0
	buttons.offset_top = -255.0
	buttons.offset_right = -18.0
	buttons.offset_bottom = -18.0
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)

	# PUBG Mobile Right Fire button: supports holding AND dragging thumb to aim while firing
	_right_fire_btn = _make_fire_pad(Vector2(200, 108), Vector2(98, 98), false)
	buttons.add_child(_right_fire_btn)

	_scope_btn = _add_tap_button(buttons, "ADS", Vector2(215, 32), Vector2(76, 56), func(): player.request_scope_toggle())

	_jump_btn = Button.new()
	_jump_btn.text = "JUMP"
	_jump_btn.position = Vector2(115, 102)
	_jump_btn.size = Vector2(74, 54)
	_jump_btn.button_down.connect(func():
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

	_add_tap_button(buttons, "CROUCH", Vector2(115, 166), Vector2(74, 46), func(): player.request_crouch_toggle())
	_add_tap_button(buttons, "PRONE", Vector2(30, 166), Vector2(74, 46), func(): player.request_prone_toggle())

	_reload_btn = Button.new()
	_reload_btn.text = "RLD"
	_reload_btn.position = Vector2(125, 32)
	_reload_btn.size = Vector2(74, 54)
	_reload_btn.button_down.connect(func():
		if player.move_state == 4: # DRIVING
			if player.current_vehicle and is_instance_valid(player.current_vehicle) and player.current_vehicle.has_method("honk"):
				player.current_vehicle.honk()
		else:
			player.request_reload()
	)
	buttons.add_child(_reload_btn)

	_use_btn = _add_tap_button(buttons, "LOOT", Vector2(30, 32), Vector2(82, 54), func(): player.request_interact())
	_add_tap_button(buttons, "MED", Vector2(30, 102), Vector2(74, 54), func(): player.request_medkit())
	_mode_btn = _add_tap_button(buttons, "AUTO", Vector2(215, -24), Vector2(76, 42), func(): player.request_fire_mode_toggle())
	_bandage_btn = _add_tap_button(buttons, "BND", Vector2(30, -24), Vector2(74, 42), func(): player.request_bandage())
	_grenade_btn = _add_tap_button(buttons, "NADE", Vector2(125, -24), Vector2(76, 42), func(): player.request_throw_grenade())
	_add_tap_button(buttons, "BAG", Vector2(125, -80), Vector2(76, 42), func(): player.request_inventory_toggle())

	var slots := HBoxContainer.new()
	slots.anchor_left = 0.5
	slots.anchor_top = 1.0
	slots.anchor_right = 0.5
	slots.anchor_bottom = 1.0
	slots.offset_left = -145.0
	slots.offset_top = -66.0
	slots.offset_right = 145.0
	slots.offset_bottom = -16.0
	slots.add_theme_constant_override("separation", 8)
	add_child(slots)

	for i in range(3):
		var idx := i
		var btn := Button.new()
		btn.text = "FISTS" if i == 2 else ("%d: --" % (i + 1))
		btn.custom_minimum_size = Vector2(102 if i < 2 else 66, 46)
		btn.pressed.connect(func(): player.select_slot(idx))
		slots.add_child(btn)
		_slot_btns.append(btn)

func _make_fire_pad(pos_offset: Vector2, sz: Vector2, is_left: bool) -> Control:
	var pad := Control.new()
	if is_left:
		pad.anchor_left = 0.0
		pad.anchor_top = 1.0
		pad.anchor_right = 0.0
		pad.anchor_bottom = 1.0
		pad.offset_left = pos_offset.x
		pad.offset_top = pos_offset.y
		pad.offset_right = pos_offset.x + sz.x
		pad.offset_bottom = pos_offset.y + sz.y
	else:
		pad.position = pos_offset
		pad.size = sz
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.draw.connect(func():
		var c := sz * 0.5
		var rad: float = min(sz.x, sz.y) * 0.46
		pad.draw_circle(c, rad, Color(0.95, 0.35, 0.15, 0.55))
		pad.draw_arc(c, rad, 0, TAU, 32, Color(1.0, 0.85, 0.4, 0.9), 2.0)
		pad.draw_string(ThemeDB.fallback_font, c + Vector2(-18, 5), "FIRE", HORIZONTAL_ALIGNMENT_CENTER, 36, 14, Color.WHITE)
	)
	pad.gui_input.connect(func(event: InputEvent): _on_fire_pad_input(event, is_left))
	return pad

func _on_fire_pad_input(event: InputEvent, is_left: bool) -> void:
	if not visible or not player:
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
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		player.set_fire_held(event.pressed)
		if not is_left:
			_fire_drag_index = 0 if event.pressed else -1
			_fire_drag_last = event.position
	elif event is InputEventMouseMotion and not is_left and _fire_drag_index == 0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		player.apply_look_delta((event.position - _fire_drag_last) * 1.4)
		_fire_drag_last = event.position

func _add_tap_button(parent: Control, label: String, pos: Vector2, size: Vector2, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = pos
	btn.size = size
	btn.button_down.connect(on_press)
	parent.add_child(btn)
	return btn

func sync_hud(p: Node) -> void:
	if not visible or not p:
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
	_bandage_btn.text = "BND:%d" % p.bandages
	_grenade_btn.visible = (ms == 3)
	_grenade_btn.text = "%s:%d" % [p.active_throwable.substr(0, 4).to_upper(), p.throwables.get(p.active_throwable, 0)]

	match ms:
		0: # PLANE
			_jump_btn.text = "JUMP"
			_use_btn.text = "JUMP"
		1: # FREEFALL
			_jump_btn.text = "PULL"
			_use_btn.text = "PULL"
		2: # PARACHUTE
			_jump_btn.text = "--"
			_use_btn.text = "--"
		4: # DRIVING
			_jump_btn.text = "BRAKE"
			_use_btn.text = "EXIT"
		_: # GROUND
			_jump_btn.text = "STAND" if (p.is_proning or p.is_crouching) else "JUMP"
			if p._nearby_interactable and is_instance_valid(p._nearby_interactable):
				_use_btn.text = "DRIVE" if p._nearby_interactable.is_in_group("vehicle") else "LOOT"
			else:
				_use_btn.text = "USE"

	for i in range(min(3, _slot_btns.size())):
		var b: Button = _slot_btns[i]
		var wname: String = p.weapon_slots[i]
		if i == 2:
			b.text = "FISTS"
		elif wname == "unarmed":
			b.text = "%d: --" % (i + 1)
		else:
			var lbl: String = p.WEAPON_TABLE[wname]["label"]
			b.text = "%d:%s %d" % [i + 1, lbl, p.ammo.get(wname, 0)]
		b.modulate = Color(1.0, 0.9, 0.4) if i == p.active_slot else Color(0.85, 0.85, 0.85)

func _on_stick_input(event: InputEvent) -> void:
	if not visible:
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
	elif event is InputEventScreenDrag and event.index == _stick_touch_index:
		_update_stick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event.pressed:
			_stick_touch_index = 0
			_update_stick(event.position)
		else:
			_stick_touch_index = -1
			_stick_knob.position = STICK_CENTER - Vector2(20, 20)
			if player:
				player.set_touch_move(Vector2.ZERO)
	elif event is InputEventMouseMotion and _stick_touch_index == 0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_update_stick(event.position)

func _update_stick(pos: Vector2) -> void:
	var delta := pos - STICK_CENTER
	delta = delta.limit_length(STICK_RADIUS)
	_stick_knob.position = STICK_CENTER + delta - Vector2(20, 20)
	if player:
		player.set_touch_move(Vector2(delta.x / STICK_RADIUS, delta.y / STICK_RADIUS))

func _on_look_input(event: InputEvent) -> void:
	if not visible or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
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
