extends Node3D
class_name VehicleAudio

# Vehicle sound from the baked samples (assets/sfx, tools/sfx_build.gd):
# a seamless engine loop whose pitch follows RPM, an engine-start sound when
# it fires up, plus horn / skid / crash / splash one-shots. Same calls as the
# old AudioSynth voices (start_engine, stop_continuous, play_horn, ...), so
# the driving code is unchanged.

# Idle RPM tone the driving code passes for each profile (pitch 1.0 there).
const IDLE_HZ := {"auto_rickshaw": 34.0, "bhopal_jeep": 38.0, "motorcycle": 28.0, "boat": 30.0}

var continuous := false
var _profile := "bhopal_jeep"
var _engine: AudioStreamPlayer3D
var _pitch := 1.0
var _vol_db := -8.0

static var _loops: Dictionary = {}

static func spawn(parent: Node3D, profile: String) -> VehicleAudio:
	var a := VehicleAudio.new()
	a._profile = profile if IDLE_HZ.has(profile) else "bhopal_jeep"
	parent.add_child(a)
	return a

static func _loop_stream(profile: String) -> AudioStream:
	if not _loops.has(profile):
		var path := "res://assets/sfx/engine_%s.wav" % profile
		var s: AudioStreamWAV = null
		if ResourceLoader.exists(path):
			s = (load(path) as AudioStreamWAV).duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = s.data.size() / 2 # 16-bit mono frames
		_loops[profile] = s
	return _loops[profile]

func _ready() -> void:
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = _loop_stream(_profile)
	_engine.unit_size = 9.0
	_engine.max_distance = 95.0
	_engine.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_engine.position = Vector3(0, 0.6, 0)
	add_child(_engine)

# rpm_hz / volume use the old synth's scale: idle ~30 Hz, volume 0.14-0.32.
func start_engine(rpm_hz: float, volume: float, _profile_override: String = "") -> void:
	if _engine == null or _engine.stream == null:
		return
	var target_pitch: float = clampf(rpm_hz / float(IDLE_HZ[_profile]), 0.75, 3.2)
	var target_db: float = linear_to_db(clampf(volume / 0.30, 0.25, 1.4)) - 4.0
	if not continuous:
		continuous = true
		_pitch = target_pitch
		_vol_db = target_db
		Sfx.play_at("engine_start_%s" % _profile, global_position, -2.0, 70.0, 0.03)
		_engine.pitch_scale = _pitch
		_engine.volume_db = _vol_db
		_engine.play(randf() * 0.9)
	# Ease toward the target so gear changes / bumps don't zipper.
	_pitch = lerpf(_pitch, target_pitch, 0.15)
	_vol_db = lerpf(_vol_db, target_db, 0.15)
	_engine.pitch_scale = _pitch
	_engine.volume_db = _vol_db

func stop_continuous() -> void:
	if continuous:
		continuous = false
		if _engine:
			_engine.stop()

func play_horn(_variant: String = "") -> void:
	Sfx.play_at("horn_%s" % _profile, global_position, 2.0, 120.0, 0.0)

func play_skid(strength: float) -> void:
	Sfx.play_at("tyre_skid", global_position, linear_to_db(clampf(strength, 0.2, 1.0)) - 3.0, 60.0, 0.08)

func play_impact(strength: float) -> void:
	Sfx.play_at("car_crash", global_position, linear_to_db(clampf(strength, 0.2, 1.0)), 80.0, 0.08)

func play_splash(strength: float) -> void:
	Sfx.play_at("boat_splash", global_position, linear_to_db(clampf(strength, 0.2, 1.0)) - 4.0, 50.0, 0.12)

# Small switch click (headlights).
func burst(_f: float = 0.0, _a: float = 0.0, _b: float = 0.0, _c: bool = false) -> void:
	Sfx.play_at("switch_click", global_position, -6.0, 15.0, 0.05)
