extends CanvasLayer
class_name VehicleCombatHUD

# PUBG-style touch driving controls, shown while the player is in any vehicle
# (car, bike, auto-rickshaw, boat). TouchHUD hides its joystick and its old
# driving buttons in that state.
#   left  : big ◀ ▶ steering arrows (where the joystick was)
#   right : GAS pedal, BRAKE pedal (brakes, then reverses when stopped),
#           FIRE (when armed), EXIT, HORN, LIGHTS
# Every control tracks its own finger (InputEventScreenTouch.index): Godot's
# Button only reacts to the first finger (emulated mouse), and driving needs
# steer + gas (+ fire) held at the same time.
# Steering/pedals feed Player.set_touch_move(Vector2(steer, pedal)), which is
# what BhopalVehicle already reads (x = steer right, y < 0 = throttle).
# Desktop keeps WASD; left mouse fires while driving.

const MOVE_DRIVING := 4
const GAS_Y := -0.9    # full throttle without triggering the touch auto-boost (< -0.92)
const BRAKE_Y := 1.0

static var _instance: VehicleCombatHUD = null
static var force_touch_ui: bool = false # tests: show controls without a touchscreen

var _player: Node = null
var _root: Control = null
var _controls: Dictionary = {}   # name -> Control
var _held: Dictionary = {}       # name -> touch index (or -1)
var _was_driving := false
var _last_move := Vector2(99, 99)
var _fire_drag_last := Vector2.ZERO

static func ensure(tree: SceneTree) -> void:
	if _instance and is_instance_valid(_instance):
		return
	_instance = VehicleCombatHUD.new()
	_instance.name = "VehicleCombatHUD"
	var parent: Node = tree.current_scene if tree.current_scene else tree.root
	parent.add_child.call_deferred(_instance)

func _ready() -> void:
	layer = 6
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	# name, anchor corner (0 = bottom-left, 1 = bottom-right), offset from that
	# corner (x right / y up are negative from the right/bottom), size
	_add("left", 0, Vector2(34, -204), Vector2(112, 112))  # clear of the BAG button below
	_add("right", 0, Vector2(160, -204), Vector2(112, 112))
	_add("gas", 1, Vector2(-112, -214), Vector2(88, 182))
	_add("brake", 1, Vector2(-214, -164), Vector2(90, 132))
	_add("fire", 1, Vector2(-334, -150), Vector2(104, 104))
	_add("exit", 1, Vector2(-214, -232), Vector2(90, 54))
	_add("horn", 1, Vector2(-112, -278), Vector2(88, 52))
	_add("lights", 1, Vector2(-334, -214), Vector2(104, 50))

func _add(cname: String, corner: int, off: Vector2, sz: Vector2) -> void:
	var c := Control.new()
	c.name = cname
	c.anchor_left = float(corner)
	c.anchor_right = float(corner)
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + sz.x
	c.offset_bottom = off.y + sz.y
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.draw.connect(func(): _draw_control(c, cname))
	c.gui_input.connect(func(ev: InputEvent): _on_input(cname, ev))
	_root.add_child(c)
	_controls[cname] = c
	_held[cname] = -1

# ---------------- input ----------------

func _on_input(cname: String, ev: InputEvent) -> void:
	if _player == null:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _held[cname] == -1:
				_held[cname] = ev.index
				_on_press(cname)
				if cname == "fire":
					_fire_drag_last = ev.position
		elif ev.index == _held[cname]:
			_held[cname] = -1
			_on_release(cname)
		_controls[cname].queue_redraw()
	elif ev is InputEventScreenDrag and cname == "fire" and ev.index == _held["fire"]:
		# Drag on the fire pad also aims, like the on-foot right fire pad.
		if _player.has_method("apply_look_delta"):
			_player.apply_look_delta((ev.position - _fire_drag_last) * 1.4)
		_fire_drag_last = ev.position

func _on_press(cname: String) -> void:
	var veh: Node = _player.get("current_vehicle")
	match cname:
		"fire":
			_player.set_fire_held(true)
		"exit":
			if _player.has_method("request_interact"):
				_player.request_interact()
		"horn":
			if veh and veh.has_method("honk"):
				veh.honk()
		"lights":
			if veh and veh.has_method("toggle_headlights"):
				veh.toggle_headlights()
			_controls["lights"].queue_redraw()

func _on_release(cname: String) -> void:
	if cname == "fire":
		_player.set_fire_held(false)

func _drive_vector() -> Vector2:
	var steer := 0.0
	if _held["left"] != -1:
		steer -= 1.0
	if _held["right"] != -1:
		steer += 1.0
	var pedal := 0.0
	if _held["gas"] != -1:
		pedal = GAS_Y
	elif _held["brake"] != -1:
		pedal = BRAKE_Y
	return Vector2(steer, pedal)

func _release_all() -> void:
	for k in _held.keys():
		if _held[k] != -1:
			_held[k] = -1
			if _controls.has(k):
				_controls[k].queue_redraw()
	if _player and _player.get("_fire_held") == true:
		_player.set_fire_held(false)

# ---------------- per frame ----------------

func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var touch_ui: bool = force_touch_ui or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	var driving: bool = _player.get("move_state") == MOVE_DRIVING
	var show: bool = touch_ui and driving
	if _root.visible != show:
		_root.visible = show
	if driving != _was_driving:
		_was_driving = driving
		_release_all()
		_last_move = Vector2(99, 99)
		if not driving and touch_ui:
			_player.set_touch_move(Vector2.ZERO)
	if not show:
		return
	var armed: bool = str(_player.get("current_weapon")) != "unarmed"
	if _controls["fire"].visible != armed:
		_controls["fire"].visible = armed
		if not armed and _held["fire"] != -1:
			_held["fire"] = -1
			_player.set_fire_held(false)
	var mv := _drive_vector()
	if mv != _last_move:
		_last_move = mv
		_player.set_touch_move(mv)

# ---------------- drawing ----------------

func _draw_control(c: Control, cname: String) -> void:
	var sz := c.size
	var held: bool = _held.get(cname, -1) != -1
	var base := Color(0.05, 0.07, 0.10, 0.55)
	var rim := UITheme.COL_NEUTRAL
	match cname:
		"left", "right":
			var cc := sz * 0.5
			var r: float = minf(sz.x, sz.y) * 0.48
			c.draw_circle(cc, r, Color(0.25, 0.55, 0.85, 0.55) if held else base)
			c.draw_arc(cc, r, 0, TAU, 40, UITheme.COL_UTILITY.lightened(0.2), 2.5)
			var d: float = -1.0 if cname == "left" else 1.0
			var tri := PackedVector2Array([
				cc + Vector2(d * r * 0.5, 0),
				cc + Vector2(-d * r * 0.32, -r * 0.42),
				cc + Vector2(-d * r * 0.32, r * 0.42)])
			c.draw_colored_polygon(tri, Color(1, 1, 1, 0.95 if held else 0.85))
		"gas", "brake":
			var is_gas := cname == "gas"
			var col: Color = UITheme.COL_HEAL if is_gas else UITheme.COL_DANGER
			var rect := Rect2(Vector2(4, 4), sz - Vector2(8, 8))
			c.draw_rect(rect, Color(col.r, col.g, col.b, 0.55) if held else base)
			c.draw_rect(rect, col.lightened(0.15), false, 2.5)
			# pedal grip grooves
			var n: int = 6 if is_gas else 4
			for i in n:
				var y: float = rect.position.y + rect.size.y * (0.18 + 0.64 * float(i) / float(maxi(n - 1, 1)))
				c.draw_line(Vector2(rect.position.x + 12, y), Vector2(rect.end.x - 12, y), Color(1, 1, 1, 0.35), 3.0)
			_label(c, "GAS" if is_gas else "BRAKE", Vector2(sz.x * 0.5, rect.end.y - 10), 13)
		"fire":
			var cc2 := sz * 0.5
			var r2: float = minf(sz.x, sz.y) * 0.46
			var fc := UITheme.COL_FIRE
			c.draw_circle(cc2, r2, Color(fc.r, fc.g, fc.b, 0.78 if held else 0.48))
			c.draw_arc(cc2, r2, 0, TAU, 40, fc.lightened(0.3), 2.5)
			var gap := r2 * 0.22
			var arm := r2 * 0.34
			for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				c.draw_line(cc2 + dv * gap, cc2 + dv * (gap + arm), Color(1, 1, 1, 0.9), 2.5)
		_:
			var on := false
			if cname == "lights" and _player:
				var veh: Node = _player.get("current_vehicle")
				on = veh != null and is_instance_valid(veh) and veh.get("headlights_on") == true
			var rect2 := Rect2(Vector2(2, 2), sz - Vector2(4, 4))
			c.draw_rect(rect2, Color(0.96, 0.78, 0.22, 0.5) if (held or on) else base)
			c.draw_rect(rect2, UITheme.COL_GOLD if cname == "exit" else rim, false, 2.0)
			_label(c, {"exit": "EXIT", "horn": "HORN", "lights": "LIGHTS"}[cname], Vector2(sz.x * 0.5, sz.y * 0.5 + 5), 14)

func _label(c: Control, text: String, centre: Vector2, size: int) -> void:
	var font: Font = ThemeDB.fallback_font
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(centre.x - w * 0.5, centre.y)
	c.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(0, 0, 0, 0.7))
	c.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, 0.95))

# Desktop: left click fires while driving with the mouse captured.
func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _player.get("move_state") != MOVE_DRIVING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_player.set_fire_held(event.pressed)
		get_viewport().set_input_as_handled()
