extends CanvasLayer
class_name VehicleCombatHUD

# Fire button while seated in a vehicle (the on-foot fire pads are hidden
# while driving). Holding it sets the driver's trigger; BhopalVehicle then
# fires the driver's weapon each physics tick (see BhopalVehicle._seat_fire).
# Dragging on the pad also steers the camera, like the on-foot right pad.
# Desktop: left mouse button while driving (mouse captured).

const MOVE_DRIVING := 4

static var _instance: VehicleCombatHUD = null

var _pad: Control = null
var _player: Node = null
var _drag_index: int = -1
var _drag_last: Vector2 = Vector2.ZERO
var _check_t: float = 0.0

static func ensure(tree: SceneTree) -> void:
	if _instance and is_instance_valid(_instance):
		return
	_instance = VehicleCombatHUD.new()
	_instance.name = "VehicleCombatHUD"
	var parent: Node = tree.current_scene if tree.current_scene else tree.root
	parent.add_child.call_deferred(_instance)

func _ready() -> void:
	layer = 6
	_pad = Control.new()
	# Same spot as the on-foot right fire pad (bottom-right cluster).
	_pad.anchor_left = 1.0
	_pad.anchor_right = 1.0
	_pad.anchor_top = 1.0
	_pad.anchor_bottom = 1.0
	_pad.offset_left = -199.0
	_pad.offset_right = -101.0
	_pad.offset_top = -191.0
	_pad.offset_bottom = -93.0
	_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_pad.draw.connect(_draw_pad)
	_pad.gui_input.connect(_on_pad_input)
	_pad.visible = false
	add_child(_pad)

func _draw_pad() -> void:
	var sz := _pad.size
	var c := sz * 0.5
	var rad: float = minf(sz.x, sz.y) * 0.46
	var held: bool = _player != null and _player.get("_fire_held") == true
	var col := UITheme.COL_FIRE
	_pad.draw_circle(c, rad, Color(col.r, col.g, col.b, 0.75 if held else 0.45))
	_pad.draw_arc(c, rad, 0, TAU, 40, col.lightened(0.3), 2.5)
	var gap := rad * 0.22
	var arm := rad * 0.34
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		_pad.draw_line(c + d * gap, c + d * (gap + arm), Color(1, 1, 1, 0.9), 2.5)

func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.1
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	var show := false
	if _player:
		var touch_ui: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
		show = touch_ui and _player.get("move_state") == MOVE_DRIVING and str(_player.get("current_weapon")) != "unarmed"
	if _pad.visible != show:
		_pad.visible = show
		if not show and _player and _player.get("_fire_held") == true:
			_player.set_fire_held(false)
			_drag_index = -1

func _on_pad_input(event: InputEvent) -> void:
	if _player == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_player.set_fire_held(true)
			if _drag_index == -1:
				_drag_index = event.index
				_drag_last = event.position
		elif event.index == _drag_index:
			_player.set_fire_held(false)
			_drag_index = -1
		_pad.queue_redraw()
	elif event is InputEventScreenDrag and event.index == _drag_index:
		if _player.has_method("apply_look_delta"):
			_player.apply_look_delta((event.position - _drag_last) * 1.4)
		_drag_last = event.position

func _unhandled_input(event: InputEvent) -> void:
	# Desktop: left click fires while driving with the mouse captured.
	if _player == null or _player.get("move_state") != MOVE_DRIVING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_player.set_fire_held(event.pressed)
		get_viewport().set_input_as_handled()
