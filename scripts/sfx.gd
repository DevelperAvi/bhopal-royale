extends RefCounted
class_name Sfx

# Plays the baked sound effects (assets/sfx/*.wav, built by tools/sfx_build.gd)
# from small reusable player pools — far cheaper than the per-sample GDScript
# synth, and with real layered sounds. play_ui() is for the local player's own
# actions (non-positional, always clear); play_at() is positional (enemies,
# doors, impacts) so direction and distance can be heard.

const BASE := "res://assets/sfx/"
const POOL_3D := 18
const POOL_2D := 8

static var _cache: Dictionary = {}
static var _root: Node = null
static var _p3: Array = []
static var _p2: Array = []
static var _i3 := 0
static var _i2 := 0

static func _stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var path := BASE + name + ".wav"
		_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[name]

static func _ensure() -> bool:
	if _root != null and is_instance_valid(_root):
		return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	_root = Node.new()
	_root.name = "SfxPool"
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_root)
	_p3.clear()
	_p2.clear()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_distance = 70.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_root.add_child(p)
		_p3.append(p)
	for i in POOL_2D:
		var q := AudioStreamPlayer.new()
		_root.add_child(q)
		_p2.append(q)
	return true

# Random variation of a numbered sound set: "foot_run" -> foot_run_0..3
static func pick(base: String, count: int = 4) -> String:
	return "%s_%d" % [base, randi() % count]

static func play_ui(name: String, vol_db: float = 0.0, pitch_var: float = 0.05) -> void:
	if not _ensure():
		return
	var s := _stream(name)
	if s == null:
		return
	var p: AudioStreamPlayer = _p2[_i2]
	_i2 = (_i2 + 1) % _p2.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

static func play_at(name: String, pos: Vector3, vol_db: float = 0.0, max_dist: float = 70.0, pitch_var: float = 0.06) -> void:
	if not _ensure():
		return
	var s := _stream(name)
	if s == null:
		return
	# Skip sounds beyond hearing range of the listener (saves voices).
	var vp := (Engine.get_main_loop() as SceneTree).root.get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam and cam.global_position.distance_to(pos) > max_dist:
		return
	var p: AudioStreamPlayer3D = _p3[_i3]
	_i3 = (_i3 + 1) % _p3.size()
	p.stream = s
	p.global_position = pos
	p.max_distance = max_dist
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

# Gunshot sound per weapon.
static func gun_name(weapon_id: String, suppressed: bool) -> String:
	if suppressed:
		return "gun_suppressed"
	return {"assault_rifle": "gun_ar", "smg": "gun_smg", "pistol": "gun_pistol", "shotgun": "gun_shotgun",
		"dmr": "gun_dmr", "sniper": "gun_sniper", "lmg": "gun_lmg", "unarmed": "punch"}.get(weapon_id, "gun_ar")
