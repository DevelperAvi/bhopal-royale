extends AudioStreamPlayer3D
class_name AudioSynth

var continuous: bool = false
var _freq: float = 440.0
var _freq2: float = 554.37
var _volume: float = 0.2
var _noise: bool = false
var _mode: String = "tone"
var _profile: String = "default"
var _phase: float = 0.0
var _phase2: float = 0.0
var _sub_phase: float = 0.0
var _cur_freq: float = 440.0
var _cur_vol: float = 0.0
var _lp_state: float = 0.0
var _lp_state2: float = 0.0
var _playback: AudioStreamGeneratorPlayback
const MIX_RATE := 22050.0
const MAX_CONCURRENT_VOICES := 14
static var _active_voices: int = 0

func _enter_tree() -> void:
	_active_voices += 1

func _exit_tree() -> void:
	_active_voices = maxi(0, _active_voices - 1)

func _ready() -> void:
	max_distance = 85.0
	unit_size = 6.0
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.16
	stream = gen
	if _active_voices <= MAX_CONCURRENT_VOICES:
		play()
		_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	_process_impl(_delta)

func _process_impl(_delta: float) -> void:
	if continuous and _playback:
		var avail: int = _playback.get_frames_available()
		if avail > 0:
			_fill(mini(avail, 768), false)

func set_mode(mode_name: String, profile: String = "default") -> void:
	_mode = mode_name
	_profile = profile

func burst(freq: float, duration: float, volume: float = 0.25, noise: bool = false, mode: String = "") -> void:
	if not _playback:
		return
	_freq = maxf(freq, 18.0)
	_cur_freq = _freq
	_volume = clampf(volume, 0.0, 0.55)
	_cur_vol = _volume
	_noise = noise
	if mode != "":
		_mode = mode
	elif noise and duration <= 0.11:
		# Upgrade short noise bursts (e.g. legacy footsteps/clicks) cleanly
		_mode = "gun" if freq >= 120.0 else "noise"
	else:
		_mode = "noise" if noise else "tone"
	var count: int = mini(int(MIX_RATE * duration), _playback.get_frames_available())
	_fill(count, true)

func start_continuous(freq: float, volume: float, noise: bool = false, mode: String = "") -> void:
	_freq = maxf(freq, 18.0)
	_volume = clampf(volume, 0.0, 0.55)
	_noise = noise
	if mode != "":
		_mode = mode
	elif not continuous:
		_mode = "noise" if noise else "tone"
	continuous = true

func start_engine(rpm_hz: float, volume: float, profile: String = "jeep") -> void:
	_mode = "engine"
	_profile = profile
	_noise = false
	_freq = maxf(rpm_hz, 20.0)
	_volume = clampf(volume, 0.0, 0.45)
	if not continuous:
		_cur_freq = _freq
	continuous = true

func play_horn(variant: String = "jeep") -> void:
	_mode = "horn"
	_profile = variant
	match variant:
		"auto_rickshaw":
			_freq = 415.0
			_freq2 = 523.25
		"motorcycle":
			_freq = 480.0
			_freq2 = 605.0
		"boat":
			_freq = 185.0
			_freq2 = 233.08
		_:
			_freq = 392.0
			_freq2 = 493.88
	_cur_freq = _freq
	_volume = 0.36
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * 0.28), _playback.get_frames_available())
		_fill(count, true)

func play_gun(caliber_hz: float = 160.0, volume: float = 0.44, suppressed: bool = false) -> void:
	_mode = "suppressed_gun" if suppressed else "gun"
	_freq = maxf(caliber_hz, 60.0)
	_cur_freq = _freq
	_volume = clampf(volume * (0.65 if suppressed else 1.0), 0.0, 0.55)
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * (0.075 if suppressed else 0.11)), _playback.get_frames_available())
		_fill(count, true)

func play_swim(intensity: float = 0.6) -> void:
	_mode = "swim"
	_freq = 220.0
	_cur_freq = _freq
	_volume = clampf(0.12 + intensity * 0.18, 0.0, 0.35)
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * 0.16), _playback.get_frames_available())
		_fill(count, true)

func play_clink() -> void:
	_mode = "clink"
	_freq = 1480.0
	_cur_freq = _freq
	_volume = 0.22
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * 0.07), _playback.get_frames_available())
		_fill(count, true)

func play_impact(intensity: float = 0.7) -> void:
	_mode = "impact"
	_freq = 135.0
	_cur_freq = _freq
	_volume = clampf(0.18 + intensity * 0.34, 0.0, 0.55)
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * 0.16), _playback.get_frames_available())
		_fill(count, true)

func play_splash(intensity: float = 0.5) -> void:
	_mode = "splash"
	_freq = 280.0
	_cur_freq = _freq
	_volume = clampf(0.10 + intensity * 0.25, 0.0, 0.45)
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * 0.14), _playback.get_frames_available())
		_fill(count, true)

func play_skid(intensity: float = 0.4) -> void:
	_mode = "skid"
	_freq = 760.0 + intensity * 220.0
	_cur_freq = _freq
	_volume = clampf(intensity * 0.28, 0.0, 0.38)
	_cur_vol = _volume
	if _playback:
		var count: int = mini(int(MIX_RATE * 0.09), _playback.get_frames_available())
		_fill(count, true)

func stop_continuous() -> void:
	continuous = false

func set_tone(freq: float, volume: float) -> void:
	_freq = maxf(freq, 18.0)
	_volume = clampf(volume, 0.0, 0.55)

func _fill(frames: int, envelope: bool) -> void:
	if frames <= 0 or not _playback:
		return
	var inv_frames: float = 1.0 / float(maxi(frames, 1))
	for i in range(frames):
		var t: float = float(i) * inv_frames
		var env: float = 1.0
		if envelope:
			env = 1.0 - t
		_cur_freq = lerpf(_cur_freq, _freq, 0.015)
		_cur_vol = lerpf(_cur_vol, _volume, 0.015)
		var sample: float = 0.0
		var raw_noise: float = randf_range(-1.0, 1.0)
		_lp_state = lerpf(_lp_state, raw_noise, 0.18)
		_lp_state2 = lerpf(_lp_state2, _lp_state, 0.10)

		match _mode:
			"engine":
				var dphase: float = TAU * _cur_freq / MIX_RATE
				_phase = wrapf(_phase + dphase, 0.0, TAU)
				_sub_phase = wrapf(_sub_phase + dphase * 0.5, 0.0, TAU)
				var base_wave: float = sin(_phase)
				var h2: float = sin(_phase * 2.0) * 0.42
				var h3: float = sin(_phase * 3.0) * 0.22
				var sub: float = sin(_sub_phase) * 0.38
				var chug: float = 0.72 + 0.28 * sin(_sub_phase)
				var eng: float
				match _profile:
					"auto_rickshaw":
						# Characteristic 2-stroke putt-putt & sporty mid buzz
						eng = (base_wave * 0.55 + h2 * 0.48 + h3 * 0.32 + _lp_state * 0.18) * chug
					"motorcycle":
						# Royal Enfield single-cylinder deep thump
						var pulse: float = maxf(sin(_sub_phase), 0.0)
						eng = (sub * 0.75 + base_wave * 0.55 + h2 * 0.28) * (0.55 + 0.45 * pulse) + _lp_state2 * 0.16
					"boat":
						# Wet outboard burble
						eng = (sub * 0.6 + base_wave * 0.5 + h2 * 0.25) * chug + _lp_state * 0.32
					_:
						# 4x4 Jeep diesel growl
						var clipped: float = clampf((base_wave + h2 * 0.5 + sub * 0.6) * 1.3, -1.0, 1.0)
						eng = clipped * 0.68 + _lp_state2 * 0.24
				sample = clampf(eng, -1.0, 1.0) * _cur_vol * env
			"horn":
				var attack: float = minf(t * 14.0, 1.0)
				var sustain: float = 1.0 - maxf((t - 0.72) / 0.28, 0.0)
				_phase = wrapf(_phase + TAU * _freq / MIX_RATE, 0.0, TAU)
				_phase2 = wrapf(_phase2 + TAU * _freq2 / MIX_RATE, 0.0, TAU)
				var h_wave: float = 0.55 * sin(_phase) + 0.45 * sin(_phase2) + 0.22 * sin(_phase * 2.0) + 0.15 * sin(_phase2 * 2.0)
				sample = clampf(h_wave, -1.0, 1.0) * _cur_vol * attack * sustain
			"gun":
				var g_env: float = exp(-t * 11.5)
				var punch_freq: float = _freq * (1.0 + 1.8 * exp(-t * 18.0))
				_phase = wrapf(_phase + TAU * punch_freq / MIX_RATE, 0.0, TAU)
				var punch: float = sin(_phase) * exp(-t * 16.0)
				var crack: float = clampf(lerpf(_lp_state, raw_noise, 0.42), -1.0, 1.0) * exp(-t * 8.5)
				sample = (punch * 0.52 + crack * 0.65) * _cur_vol * g_env
			"suppressed_gun":
				var sg_env: float = exp(-t * 16.0)
				var sf: float = _freq * (0.85 + 0.9 * exp(-t * 22.0))
				_phase = wrapf(_phase + TAU * sf / MIX_RATE, 0.0, TAU)
				sample = (sin(_phase) * 0.38 + _lp_state2 * 0.65) * _cur_vol * sg_env
			"swim":
				var sw_env: float = sin(t * PI)
				_lp_state = lerpf(_lp_state, raw_noise, 0.14)
				_lp_state2 = lerpf(_lp_state2, _lp_state, 0.08)
				sample = (_lp_state2 * 1.3 + sin(_phase) * 0.15) * _cur_vol * sw_env
				_phase = wrapf(_phase + TAU * 180.0 / MIX_RATE, 0.0, TAU)
			"clink":
				var c_env: float = exp(-t * 24.0)
				_phase = wrapf(_phase + TAU * _cur_freq / MIX_RATE, 0.0, TAU)
				_phase2 = wrapf(_phase2 + TAU * (_cur_freq * 1.48) / MIX_RATE, 0.0, TAU)
				sample = (sin(_phase) * 0.55 + sin(_phase2) * 0.45) * _cur_vol * c_env
			"impact":
				var i_env: float = exp(-t * 9.0)
				var imp_freq: float = lerpf(150.0, 38.0, minf(t * 2.2, 1.0))
				_phase = wrapf(_phase + TAU * imp_freq / MIX_RATE, 0.0, TAU)
				sample = (sin(_phase) * 0.65 + _lp_state * 0.5) * _cur_vol * i_env
			"splash":
				var w_env: float = sin(t * PI)
				_lp_state = lerpf(_lp_state, raw_noise, 0.12)
				sample = _lp_state * _cur_vol * w_env * 1.4
			"skid":
				_phase = wrapf(_phase + TAU * _cur_freq / MIX_RATE, 0.0, TAU)
				sample = sin(_phase + _lp_state * 2.2) * _cur_vol * env * 0.85
			"noise":
				sample = _lp_state * _cur_vol * env
			_:
				sample = sin(_phase) * _cur_vol * env
				_phase = wrapf(_phase + TAU * _cur_freq / MIX_RATE, 0.0, TAU)

		_playback.push_frame(Vector2(sample, sample))

static func spawn(parent: Node) -> AudioSynth:
	var s := AudioSynth.new()
	parent.add_child(s)
	return s
