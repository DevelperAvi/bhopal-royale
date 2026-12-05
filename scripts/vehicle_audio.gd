extends Node3D
class_name VehicleAudio

# Vehicle sound from baked per-model samples (assets/sfx, tools/sfx_build.gd):
# each car, SUV, bike, EV scooter, auto-rickshaw and boat loads its own
# engine loop, starter crank/chime and horn, with simulated gear shifts for
# combustion drivetrains.

const MODEL_PROFILE := {
	"thar": "thar",
	"scorpio": "scorpio",
	"harrier": "suv_refined",
	"safari": "suv_refined",
	"nexon": "nexon",
	"duke": "duke",
	"karizma": "karizma",
	"xtreme": "commuter_bike",
	"cbz": "commuter_bike",
	"chetak": "chetak",
	"auto": "auto_rickshaw",
	"auto_rickshaw": "auto_rickshaw",
	"bhopal_jeep": "bhopal_jeep",
	"motorcycle": "motorcycle",
	"boat": "boat",
}

const IDLE_HZ := {
	"thar": 34.0,
	"scorpio": 36.0,
	"suv_refined": 38.0,
	"nexon": 40.0,
	"bhopal_jeep": 38.0,
	"duke": 28.0,
	"karizma": 30.0,
	"commuter_bike": 32.0,
	"motorcycle": 28.0,
	"chetak": 26.0,
	"auto_rickshaw": 34.0,
	"boat": 30.0,
}

const VOL_BIAS_DB := {
	"thar": 1.0,
	"scorpio": 0.5,
	"suv_refined": -0.5,
	"nexon": -1.5,
	"duke": 1.0,
	"karizma": 0.0,
	"commuter_bike": -1.5,
	"chetak": -7.5,
	"auto_rickshaw": 0.5,
	"boat": -1.0,
}

const GEARED := {
	"thar": true, "scorpio": true, "suv_refined": true, "nexon": true, "bhopal_jeep": true,
	"duke": true, "karizma": true, "commuter_bike": true, "motorcycle": true,
}

var continuous := false
var _profile := "bhopal_jeep"
var _engine: AudioStreamPlayer3D
var _pitch := 1.0
var _vol_db := -8.0
var _gear := 1

static var _loops: Dictionary = {}

static func profile_for(key: String) -> String:
	return MODEL_PROFILE.get(key, "bhopal_jeep")

static func idle_hz_for(key: String) -> float:
	return float(IDLE_HZ.get(profile_for(key), 34.0))

static func spawn(parent: Node3D, profile: String) -> VehicleAudio:
	var a := VehicleAudio.new()
	a._profile = profile_for(profile)
	parent.add_child(a)
	return a

static func _loop_stream(profile: String) -> AudioStream:
	if not _loops.has(profile):
		var path := "res://assets/sfx/engine_%s.wav" % profile
		if not ResourceLoader.exists(path):
			path = "res://assets/sfx/engine_bhopal_jeep.wav"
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
	_engine.max_distance = 75.0 if _profile == "chetak" else 95.0
	_engine.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_engine.position = Vector3(0, 0.6, 0)
	add_child(_engine)

func _geared_pitch(raw_ratio: float) -> float:
	if not GEARED.get(_profile, false):
		return clampf(0.85 + raw_ratio * 0.68, 0.78, 2.35)
	var load_norm: float = clampf((raw_ratio - 1.0) / 1.95, 0.0, 1.25)
	var new_gear := 1
	var span_pos := 0.0
	if load_norm < 0.26:
		new_gear = 1
		span_pos = load_norm / 0.26
	elif load_norm < 0.54:
		new_gear = 2
		span_pos = (load_norm - 0.26) / 0.28
	elif load_norm < 0.84:
		new_gear = 3
		span_pos = (load_norm - 0.54) / 0.30
	else:
		new_gear = 4
		span_pos = clampf((load_norm - 0.84) / 0.41, 0.0, 1.1)
	if continuous and new_gear > _gear:
		Sfx.play_at("switch_click", global_position, -16.0, 22.0, 0.06)
	_gear = new_gear
	var base_g: float = [0.92, 1.18, 1.38, 1.56][new_gear - 1]
	var peak_g: float = [1.85, 2.08, 2.28, 2.58][new_gear - 1]
	return lerpf(base_g, peak_g, span_pos)

# rpm_hz / volume use the driving code's scale: idle ~28-40 Hz, volume 0.14-0.32.
func start_engine(rpm_hz: float, volume: float, _profile_override: String = "") -> void:
	if _engine == null or _engine.stream == null:
		return
	var idle: float = float(IDLE_HZ.get(_profile, 34.0))
	var raw_ratio: float = clampf(rpm_hz / maxf(idle, 1.0), 0.75, 3.2)
	var target_pitch: float = _geared_pitch(raw_ratio)
	var bias: float = float(VOL_BIAS_DB.get(_profile, 0.0))
	var target_db: float = linear_to_db(clampf(volume / 0.30, 0.25, 1.4)) - 4.0 + bias
	if not continuous:
		continuous = true
		_gear = 1
		_pitch = target_pitch
		_vol_db = target_db
		var start_key := "engine_start_%s" % _profile
		Sfx.play_at(start_key, global_position, -5.0 if _profile == "chetak" else -2.0, 70.0, 0.03)
		_engine.pitch_scale = _pitch
		_engine.volume_db = _vol_db
		_engine.play(randf() * 0.9)
	var slew: float = 0.22 if _profile == "chetak" else 0.14
	_pitch = lerpf(_pitch, target_pitch, slew)
	_vol_db = lerpf(_vol_db, target_db, slew)
	_engine.pitch_scale = _pitch
	_engine.volume_db = _vol_db

func stop_continuous() -> void:
	if continuous:
		continuous = false
		_gear = 1
		if _engine:
			_engine.stop()

func play_horn(_variant: String = "") -> void:
	Sfx.play_at("horn_%s" % _profile, global_position, 2.0, 120.0, 0.015)

func play_skid(strength: float) -> void:
	Sfx.play_at("tyre_skid", global_position, linear_to_db(clampf(strength, 0.2, 1.0)) - 3.0, 60.0, 0.08)

func play_impact(strength: float) -> void:
	Sfx.play_at("car_crash", global_position, linear_to_db(clampf(strength, 0.2, 1.0)), 80.0, 0.08)

func play_splash(strength: float) -> void:
	Sfx.play_at("boat_splash", global_position, linear_to_db(clampf(strength, 0.2, 1.0)) - 4.0, 50.0, 0.12)

# Small switch click (headlights).
func burst(_f: float = 0.0, _a: float = 0.0, _b: float = 0.0, _c: bool = false) -> void:
	Sfx.play_at("switch_click", global_position, -6.0, 15.0, 0.05)
