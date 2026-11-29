extends Node3D
class_name RemotePlayer

# Another human player in a LAN match: their own fighter rig + weapon +
# name tag, driven by network snapshots with ~100 ms interpolation so
# 20 Hz updates look smooth at any frame rate.

const INTERP_DELAY := 0.10
const MS_FREEFALL := 1
const MS_PARACHUTE := 2

var _model: Node3D
var _parts: Dictionary = {}
var _weapons: Dictionary = {}
var _cur_weapon := ""
var _label: Label3D
var _chute: Node3D = null
var _snaps: Array = []     # [time, pos, yaw, pitch, speed, mstate, flags]
var _phase := 0.0
var _char_id := ""

func setup(display_name: String, char_id: String) -> void:
	_char_id = char_id
	_model = Node3D.new()
	add_child(_model)
	_parts = Characters.build_character_rig(char_id, _model)
	_weapons = Characters.build_weapon_set(_parts["weapon_mount"])
	_label = Label3D.new()
	_label.text = display_name
	_label.position = Vector3(0, 2.25, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 42
	_label.outline_size = 10
	_label.modulate = Color(0.55, 0.85, 1.0)
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	add_child(_label)
	visible = false

func push_state(pos: Vector3, yaw: float, pitch: float, speed: float, mstate: int, flags: int, weapon: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_snaps.append([now, pos, yaw, pitch, speed, mstate, flags])
	while _snaps.size() > 12:
		_snaps.pop_front()
	if weapon != _cur_weapon:
		_cur_weapon = weapon
		for k in _weapons:
			(_weapons[k] as Node3D).visible = (k == weapon)
	if not visible:
		visible = true
		global_position = pos

func _process(delta: float) -> void:
	if _snaps.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0 - INTERP_DELAY
	# Find the two snapshots around render time t.
	var a: Array = _snaps[0]
	var b: Array = _snaps[_snaps.size() - 1]
	for i in _snaps.size() - 1:
		if _snaps[i][0] <= t and _snaps[i + 1][0] >= t:
			a = _snaps[i]
			b = _snaps[i + 1]
			break
	var span: float = maxf(float(b[0]) - float(a[0]), 0.001)
	var k: float = clampf((t - float(a[0])) / span, 0.0, 1.0)
	global_position = (a[1] as Vector3).lerp(b[1], k)
	_model.global_rotation = Vector3(0.0, lerp_angle(float(a[2]), float(b[2]), k), 0.0)
	var pitch: float = lerpf(float(a[3]), float(b[3]), k)
	var speed: float = lerpf(float(a[4]), float(b[4]), k)
	var mstate: int = int(b[5])
	var flags: int = int(b[6])
	_model.visible = mstate != 0 # still inside the drop plane
	_label.visible = mstate != 0
	var moving := speed > 0.3
	if moving:
		_phase += delta * clampf(speed * 1.6, 5.0, 11.5)
	var skydiving := mstate == MS_FREEFALL
	var chuting := mstate == MS_PARACHUTE
	_set_chute(chuting)
	Characters.animate(
		_parts, _phase, speed / 4.2, moving, skydiving, _cur_weapon != "unarmed" and _cur_weapon != "",
		(flags & 1) != 0, (flags & 2) != 0, (flags & 4) != 0, 0.0, false, false, 0.0,
		0.0, -pitch, 0.0, 0.0, 0.0, Time.get_ticks_msec() * 0.001,
		false, false, NAN, NAN, 0.0, 0.0, 0.0, false, 0.0, chuting)

func _set_chute(on: bool) -> void:
	if on and _chute == null:
		_chute = Characters.build_parachute_rig(_char_id)
		_model.add_child(_chute)
	elif not on and _chute != null:
		_chute.queue_free()
		_chute = null
