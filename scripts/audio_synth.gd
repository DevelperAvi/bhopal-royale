extends AudioStreamPlayer3D
class_name AudioSynth

var continuous: bool = false
var _freq: float = 440.0
var _volume: float = 0.2
var _noise: bool = false
var _phase: float = 0.0
var _playback: AudioStreamGeneratorPlayback
const MIX_RATE := 22050.0

func _ready() -> void:
	max_distance = 60.0
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.25
	stream = gen
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if continuous and _playback:
		_fill(_playback.get_frames_available(), false)

func burst(freq: float, duration: float, volume: float = 0.25, noise: bool = false) -> void:
	if not _playback:
		return
	_freq = freq
	_volume = clamp(volume, 0.0, 0.5)
	_noise = noise
	var count: int = min(int(MIX_RATE * duration), _playback.get_frames_available())
	_fill(count, true)

func start_continuous(freq: float, volume: float, noise: bool = false) -> void:
	_freq = freq
	_volume = clamp(volume, 0.0, 0.5)
	_noise = noise
	continuous = true

func stop_continuous() -> void:
	continuous = false

func set_tone(freq: float, volume: float) -> void:
	_freq = freq
	_volume = clamp(volume, 0.0, 0.5)

func _fill(frames: int, envelope: bool) -> void:
	if frames <= 0:
		return
	for i in range(frames):
		var env := 1.0
		if envelope:
			env = 1.0 - (float(i) / float(frames))
		var sample: float
		if _noise:
			sample = randf_range(-1.0, 1.0) * _volume * env
		else:
			sample = sin(_phase) * _volume * env
			_phase = fmod(_phase + TAU * _freq / MIX_RATE, TAU)
		_playback.push_frame(Vector2(sample, sample))

static func spawn(parent: Node3D) -> AudioSynth:
	var s := AudioSynth.new()
	parent.add_child(s)
	return s
