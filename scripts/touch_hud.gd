extends CanvasLayer
class_name TouchHUD

var player: Node = null

var _stick_bg: Control
var _stick_knob: Control
var _stick_touch_index: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
const STICK_RADIUS := 70.0

var _look_zone: Control
var _look_touch_index: int = -1
var _look_last_pos: Vector2 = Vector2.ZERO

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
	_stick_bg.offset_left = 40.0
	_stick_bg.offset_top = -190.0
	_stick_bg.offset_right = 180.0
	_stick_bg.offset_bottom = -50.0
	_stick_bg.mouse_filter = Control.MOUSE_FILTER_PASS
	_stick_bg.draw.connect(func(): _stick_bg.draw_circle(Vector2(70, 70), STICK_RADIUS, Color(1, 1, 1, 0.18)))
	_stick_bg.gui_input.connect(_on_stick_input)
	add_child(_stick_bg)

	_stick_knob = Control.new()
	_stick_knob.offset_left = 50.0
	_stick_knob.offset_top = 50.0
	_stick_knob.offset_right = 90.0
	_stick_knob.offset_bottom = 90.0
	_stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_knob.draw.connect(func(): _stick_knob.draw_circle(Vector2(20, 20), 20.0, Color(1, 1, 1, 0.45)))
	_stick_bg.add_child(_stick_knob)

	_look_zone = Control.new()
	_look_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_look_zone.offset_left = 260.0
	_look_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	_look_zone.gui_input.connect(_on_look_input)
	add_child(_look_zone)

	var buttons := Control.new()
	buttons.anchor_left = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_right = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = -310.0
	buttons.offset_top = -240.0
	buttons.offset_right = -20.0
	buttons.offset_bottom = -20.0
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(buttons)

	_add_hold_button(buttons, "FIRE", Vector2(185, 115), Vector2(95, 95), func(): player.set_fire_held(true), func(): player.set_fire_held(false))
	_add_tap_button(buttons, "SCOPE", Vector2(195, 35), Vector2(75, 55), func(): player.request_scope_toggle())
	_add_tap_button(buttons, "JUMP", Vector2(95, 105), Vector2(75, 55), func(): player.request_jump())
	_add_tap_button(buttons, "CROUCH", Vector2(95, 165), Vector2(75, 45), func(): player.request_crouch_toggle())
	_add_tap_button(buttons, "RELOAD", Vector2(105, 35), Vector2(75, 55), func(): player.request_reload())
	_add_tap_button(buttons, "USE / E", Vector2(15, 35), Vector2(78, 55), func(): player.request_interact())
	_add_tap_button(buttons, "MEDKIT", Vector2(15, 105), Vector2(70, 55), func(): player.request_medkit())

	var slots := HBoxContainer.new()
	slots.anchor_left = 0.5
	slots.anchor_top = 1.0
	slots.anchor_right = 0.5
	slots.anchor_bottom = 1.0
	slots.offset_left = -85.0
	slots.offset_top = -64.0
	slots.offset_right = 85.0
	slots.offset_bottom = -14.0
	slots.add_theme_constant_override("separation", 8)
	add_child(slots)
	for i in range(3):
		var idx := i
		var btn := Button.new()
		btn.text = str(i + 1)
		btn.custom_minimum_size = Vector2(50, 44)
		btn.pressed.connect(func(): player.select_slot(idx))
		slots.add_child(btn)

func _add_hold_button(parent: Control, label: String, pos: Vector2, size: Vector2, on_down: Callable, on_up: Callable) -> void:
	var btn := Button.new()
	btn.text = label
	btn.position = pos
	btn.size = size
	btn.button_down.connect(on_down)
	btn.button_up.connect(on_up)
	parent.add_child(btn)

func _add_tap_button(parent: Control, label: String, pos: Vector2, size: Vector2, on_press: Callable) -> void:
	var btn := Button.new()
	btn.text = label
	btn.position = pos
	btn.size = size
	btn.button_down.connect(on_press)
	parent.add_child(btn)

func _on_stick_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _stick_touch_index == -1:
			_stick_touch_index = event.index
			_stick_origin = event.position
		elif not event.pressed and event.index == _stick_touch_index:
			_stick_touch_index = -1
			_stick_knob.position = Vector2(50, 50)
			if player:
				player.set_touch_move(Vector2.ZERO)
	elif event is InputEventScreenDrag and event.index == _stick_touch_index:
		_update_stick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event.pressed:
			_stick_touch_index = 0
			_stick_origin = event.position
		else:
			_stick_touch_index = -1
			_stick_knob.position = Vector2(50, 50)
			if player:
				player.set_touch_move(Vector2.ZERO)
	elif event is InputEventMouseMotion and _stick_touch_index == 0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_update_stick(event.position)

func _update_stick(pos: Vector2) -> void:
	var delta := pos - _stick_origin
	delta = delta.limit_length(STICK_RADIUS)
	_stick_knob.position = Vector2(70, 70) + delta - Vector2(20, 20)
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
