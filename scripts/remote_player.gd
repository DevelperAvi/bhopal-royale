extends Node3D
class_name RemotePlayer

# Another human player in a LAN match: their own fighter rig + weapon +
# name tag, driven by network snapshots with ~100 ms interpolation so
# 20 Hz updates look smooth at any frame rate.

const INTERP_DELAY := 0.10
const MS_FREEFALL := 1
const MS_PARACHUTE := 2
const MS_DRIVING := 4
const MS_SWIMMING := 5

var _model: Node3D
var _parts: Dictionary = {}
var _weapons: Dictionary = {}
var _cur_weapon := ""
var _label: Label3D
var _chute: Node3D = null
var _snaps: Array = []     # [time, pos, yaw, pitch, speed, mstate, flags]
var _phase := 0.0
var _char_id := ""
var peer_id := 0
var display_name := "Player"
var hitbox: Hitbox
var _hit_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _stance := -1

# Bullets / grenades on THIS machine hit the box; the damage is forwarded to
# the peer who owns the fighter (shooter-authoritative, fine on a LAN).
class Hitbox extends StaticBody3D:
	var rp: RemotePlayer
	func take_damage(amount: float, attacker: Node = null, is_headshot: bool = false) -> void:
		if rp and is_instance_valid(rp) and NetSession.I:
			NetSession.I.send_hit(rp.peer_id, amount, is_headshot, attacker)

static var _tracer_mat: StandardMaterial3D

var is_teammate := false

# Teammates: green tag visible through walls. Enemies: red tag, hidden by walls.
func set_team(mate: bool) -> void:
	is_teammate = mate
	if hitbox:
		if mate:
			hitbox.add_to_group("teammate_hitbox")
		elif hitbox.is_in_group("teammate_hitbox"):
			hitbox.remove_from_group("teammate_hitbox")
	if _label:
		# Only teammates get a name tag; an enemy tag gives their position away.
		_label.visible = mate
		_label.modulate = Color(0.45, 1.0, 0.55)
		_label.no_depth_test = mate

func get_weapon() -> String:
	return _cur_weapon

func setup(p_name: String, char_id: String, p_id: int = 0) -> void:
	display_name = p_name
	peer_id = p_id
	_char_id = char_id
	_model = Node3D.new()
	add_child(_model)
	hitbox = Hitbox.new()
	hitbox.rp = self
	hitbox.collision_layer = 1
	hitbox.collision_mask = 0
	hitbox.add_to_group("remote_hitbox")
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.36
	_hit_shape = CollisionShape3D.new()
	_hit_shape.shape = _capsule
	_hit_shape.disabled = true
	hitbox.add_child(_hit_shape)
	add_child(hitbox)
	_set_stance(0)
	_parts = Characters.build_character_rig(char_id, _model)
	_weapons = Characters.build_weapon_set(_parts["weapon_mount"])
	_label = Label3D.new()
	_label.text = p_name
	_label.position = Vector3(0, 2.25, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 42
	_label.outline_size = 10
	_label.modulate = Color(0.55, 0.85, 1.0)
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.visible = false # shown by set_team() for teammates only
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
	_label.visible = mstate != 0 and is_teammate
	if _hit_shape.disabled != (mstate == 0):
		_hit_shape.disabled = mstate == 0
	_set_stance(2 if (flags & 2) != 0 else (1 if (flags & 1) != 0 else 0))
	var driving := mstate == MS_DRIVING
	var swimming := mstate == MS_SWIMMING
	var moving := speed > 0.3 and not driving
	if moving:
		_phase += delta * clampf(speed * (1.0 if swimming else 1.6), 3.0 if swimming else 5.0, 11.5)
	var skydiving := mstate == MS_FREEFALL
	var chuting := mstate == MS_PARACHUTE
	_set_chute(chuting)
	Characters.animate(
		_parts, _phase, speed / (3.8 if swimming else 4.2), moving, skydiving, _cur_weapon != "unarmed" and _cur_weapon != "" and not swimming,
		(flags & 1) != 0, (flags & 2) != 0, (flags & 4) != 0, 0.0, false, driving, 0.0,
		0.0, -pitch, 0.0, 0.0, 0.0, Time.get_ticks_msec() * 0.001,
		swimming, false, NAN, NAN, 0.0, 0.0, 0.0, false, 0.0, chuting)

# 0 stand, 1 crouch, 2 prone: hitbox height follows the pose.
func _set_stance(s: int) -> void:
	if s == _stance:
		return
	_stance = s
	var h: float = [1.8, 1.25, 0.72][s]
	_capsule.height = h
	_hit_shape.position = Vector3(0, h * 0.5, 0)

# Another player fired: tracer + positional gunshot + radar ping.
func show_shot(from: Vector3, to: Vector3, weapon: String, suppressed: bool) -> void:
	Sfx.play_at(Sfx.gun_name(weapon, suppressed), from, 0.0 if not suppressed else -8.0, 140.0 if not suppressed else 35.0)
	if not suppressed:
		var gm := get_tree().get_first_node_in_group("game_manager")
		if gm and gm.has_method("report_shot"):
			gm.report_shot(from)
	var length := from.distance_to(to)
	if length < 0.5:
		return
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.85, 0.45)
	var tr := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, length)
	bm.material = _tracer_mat
	tr.mesh = bm
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(tr)
	tr.global_position = (from + to) * 0.5
	var dir := (to - from).normalized()
	tr.look_at(to, Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT)
	get_tree().create_timer(0.06).timeout.connect(tr.queue_free)

func _set_chute(on: bool) -> void:
	if on and _chute == null:
		_chute = Characters.build_parachute_rig(_char_id)
		_model.add_child(_chute)
	elif not on and _chute != null:
		_chute.queue_free()
		_chute = null
