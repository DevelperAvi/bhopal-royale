extends Node3D
class_name BuildingDoor

# Hinged door for an EnterableBuildings shell. This node is the hinge (placed
# at the doorway's left edge); the panel extends along local +X. Rotating the
# hinge by +OPEN_ANGLE swings the panel inward (towards local -Z = inside).
# Players toggle it via BuildingInteractHUD; bots open it automatically.

const OPEN_ANGLE := 1.65 # ~95 degrees
const SWING_TIME := 0.35
const BOT_OPEN_RANGE := 2.4

static var _wood_mat: StandardMaterial3D = null
static var _handle_mat: StandardMaterial3D = null

var is_open: bool = false
var width: float = 2.2
var height: float = 2.6
var _tween: Tween = null
var _body: AnimatableBody3D = null

func setup(w: float, h: float) -> void:
	width = w
	height = h

func _ready() -> void:
	if _wood_mat == null:
		_wood_mat = StandardMaterial3D.new()
		_wood_mat.albedo_color = Color(0.42, 0.27, 0.15)
		_wood_mat.roughness = 0.75
		_handle_mat = StandardMaterial3D.new()
		_handle_mat.albedo_color = Color(0.85, 0.72, 0.35)
		_handle_mat.metallic = 0.8
		_handle_mat.roughness = 0.3
	# The hinge node stays still; the body itself rotates. AnimatableBody3D only
	# syncs to physics when its OWN transform changes, not its parent's.
	var body := AnimatableBody3D.new()
	# Follow ANY transform change (incl. parents), not only its own local one.
	body.sync_to_physics = false
	_body = body
	add_child(body)
	var panel := Vector3(width - 0.04, height - 0.04, 0.08)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = panel
	cs.shape = shape
	cs.position = Vector3(width * 0.5, height * 0.5, 0)
	body.add_child(cs)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = panel
	mesh.mesh = bm
	mesh.material_override = _wood_mat
	mesh.position = cs.position
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 42.0
	body.add_child(mesh)
	# Handle on both faces, on the free (non-hinge) side.
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.14, 0.05, 0.2)
	handle.mesh = hm
	handle.material_override = _handle_mat
	handle.position = Vector3(width - 0.22, 1.05, 0)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	handle.visibility_range_end = 16.0
	body.add_child(handle)

func centre_world() -> Vector3:
	# Doorway centre (fixed point, independent of the swing).
	var p: Node3D = get_parent()
	var local := position + Vector3(width * 0.5, 1.0, 0)
	return p.global_transform * local if p else global_position

func toggle(_by: Node = null) -> void:
	set_open(not is_open)

func set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_body, "rotation:y", OPEN_ANGLE if open else 0.0, SWING_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_play_sound(open)

func _play_sound(open: bool) -> void:
	# Creak + latch when opening, thud + latch when closing (baked SFX).
	Sfx.play_at("door_open" if open else "door_close", to_global(Vector3(width * 0.5, 1.2, 0)), -2.0, 40.0)
# (Bot auto-open is done centrally by BuildingInteractHUD at 4 Hz so 160+
# doors don't each run a per-tick callback.)
