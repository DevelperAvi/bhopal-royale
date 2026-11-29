extends Node
class_name VoiceChat
# Team voice chat (push-to-talk) for online matches.
#
# Each peer captures its own microphone, downsamples to a compact 16 kHz mono
# int16 stream, and sends ~10 chunks/second over the existing ENet connection
# to its LIVING TEAMMATES only (NetSession routes + filters by team). Every
# teammate plays the incoming voice through a per-speaker AudioStreamGenerator.
#
# Push-to-talk: hold V on desktop, or hold the on-screen MIC button on mobile.
# Nothing is captured or sent unless the button is held, which keeps bandwidth
# and echo down. Solo matches have no teammates, so voice stays silent.

const SEND_RATE := 16000.0          # Hz, mono — compact but intelligible
const CHUNK_FRAMES := 1600          # ~100 ms of 16 kHz audio per packet
const CAPTURE_BUS := "VoiceCapture"

static var I: VoiceChat = null

var _enabled := false               # inside a team match with mic ready
var _talking := false               # push-to-talk held right now
var _perm_asked := false

var _bus_idx := -1
var _capture: AudioEffectCapture = null
var _mic_player: AudioStreamPlayer = null
var _resample_acc := 0.0

# sender peer id -> {player: AudioStreamPlayer, playback: AudioStreamGeneratorPlayback}
var _speakers: Dictionary = {}

# Mobile push-to-talk button.
var _ptt_layer: CanvasLayer = null
var _ptt_btn: Button = null
var _ptt_down := false

func _ready() -> void:
	I = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)

func _net() -> Node:
	return get_node_or_null("/root/Net")

# ---------------- lifecycle ----------------
func _process(_delta: float) -> void:
	var net := _net()
	var want := net != null and bool(net.get("in_match")) and _has_teammates(net)
	if want and not _enabled:
		_start()
	elif not want and _enabled:
		_stop()
	if not _enabled:
		return
	_update_ptt_button()
	var talk := _ptt_held() or Input.is_physical_key_pressed(KEY_V)
	_talking = talk
	if _talking:
		_pump_capture()
	else:
		_resample_acc = 0.0

func _has_teammates(net: Node) -> bool:
	# At least one other LIVING human on my team.
	if not net.has_method("is_teammate"):
		return false
	var me: int = multiplayer.get_unique_id()
	var alive: Dictionary = net.get("alive")
	for id in alive:
		if int(id) > 0 and int(id) != me and alive[id] and net.is_teammate(int(id)):
			return true
	return false

func _start() -> void:
	if OS.has_feature("mobile") and not _perm_asked:
		_perm_asked = true
		OS.request_permissions() # prompts for RECORD_AUDIO on first match
	_ensure_capture_bus()
	if _mic_player == null:
		_mic_player = AudioStreamPlayer.new()
		_mic_player.stream = AudioStreamMicrophone.new()
		_mic_player.bus = CAPTURE_BUS
		add_child(_mic_player)
	if not _mic_player.playing:
		_mic_player.play()
	_build_ptt_button()
	_enabled = true

func _stop() -> void:
	_enabled = false
	_talking = false
	if _mic_player and _mic_player.playing:
		_mic_player.stop()
	for id in _speakers.keys():
		_free_speaker(int(id))
	if _ptt_layer:
		_ptt_layer.visible = false

func _ensure_capture_bus() -> void:
	_bus_idx = AudioServer.get_bus_index(CAPTURE_BUS)
	if _bus_idx == -1:
		_bus_idx = AudioServer.bus_count
		AudioServer.add_bus(_bus_idx)
		AudioServer.set_bus_name(_bus_idx, CAPTURE_BUS)
		AudioServer.set_bus_mute(_bus_idx, true) # don't play my own mic locally (no feedback)
	# Make sure the capture effect is present exactly once.
	if _capture == null:
		_capture = AudioEffectCapture.new()
		AudioServer.add_bus_effect(_bus_idx, _capture)

# ---------------- capture / send ----------------
func _pump_capture() -> void:
	if _capture == null:
		return
	var mix: float = AudioServer.get_mix_rate()
	var step: float = mix / SEND_RATE          # input samples per output sample
	while _capture.get_frames_available() >= int(CHUNK_FRAMES * step) + 2:
		var need_in: int = int(CHUNK_FRAMES * step) + 1
		var src: PackedVector2Array = _capture.get_buffer(need_in)
		if src.is_empty():
			break
		var out := PackedByteArray()
		out.resize(CHUNK_FRAMES * 2)
		var oi := 0
		var idx := _resample_acc
		while oi < CHUNK_FRAMES:
			var si := int(idx)
			if si >= src.size():
				si = src.size() - 1
			var f: Vector2 = src[si]
			var s: float = clampf((f.x + f.y) * 0.5, -1.0, 1.0)
			var v: int = int(s * 32767.0)
			out[oi * 2] = v & 0xFF
			out[oi * 2 + 1] = (v >> 8) & 0xFF
			oi += 1
			idx += step
		_resample_acc = idx - float(src.size())
		if _resample_acc < 0.0:
			_resample_acc = 0.0
		var net := _net()
		if net and net.has_method("send_voice"):
			net.send_voice(out)

# ---------------- receive / play ----------------
# Called by NetSession when a teammate's voice packet arrives.
func receive(sender: int, data: PackedByteArray) -> void:
	if not _enabled or data.size() < 2:
		return
	var sp: Dictionary = _speakers.get(sender, {})
	if sp.is_empty():
		sp = _make_speaker()
		_speakers[sender] = sp
	var playback: AudioStreamGeneratorPlayback = sp["playback"]
	if playback == null:
		return
	var n: int = data.size() / 2
	var frames := PackedVector2Array()
	frames.resize(n)
	for i in n:
		var lo: int = data[i * 2]
		var hi: int = data[i * 2 + 1]
		var val: int = lo | (hi << 8)
		if val >= 32768:
			val -= 65536
		var s: float = float(val) / 32768.0
		frames[i] = Vector2(s, s)
	var room: int = playback.get_frames_available()
	if room > 0:
		if frames.size() > room:
			frames = frames.slice(0, room)
		playback.push_buffer(frames)

func _make_speaker() -> Dictionary:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SEND_RATE
	gen.buffer_length = 0.4
	var p := AudioStreamPlayer.new()
	p.stream = gen
	p.bus = "Master"
	add_child(p)
	p.play()
	return {"player": p, "playback": p.get_stream_playback()}

func _free_speaker(id: int) -> void:
	var sp: Dictionary = _speakers.get(id, {})
	if not sp.is_empty():
		var p: AudioStreamPlayer = sp.get("player")
		if is_instance_valid(p):
			p.queue_free()
	_speakers.erase(id)

# ---------------- push-to-talk button (mobile) ----------------
func _build_ptt_button() -> void:
	if not OS.has_feature("mobile"):
		return
	if _ptt_layer and is_instance_valid(_ptt_layer):
		_ptt_layer.visible = true
		return
	_ptt_layer = CanvasLayer.new()
	_ptt_layer.layer = 6
	add_child(_ptt_layer)
	_ptt_btn = Button.new()
	_ptt_btn.text = "MIC"
	_ptt_btn.toggle_mode = false
	_ptt_btn.focus_mode = Control.FOCUS_NONE
	_ptt_btn.custom_minimum_size = Vector2(118, 118)
	_ptt_btn.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_ptt_btn.position = Vector2(26, 120)
	_ptt_btn.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.12, 0.2, 0.72)
	sb.set_corner_radius_all(59)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.3, 0.8, 1.0, 0.9)
	_ptt_btn.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate()
	sb2.bg_color = Color(0.1, 0.55, 0.3, 0.92)
	sb2.border_color = Color(0.5, 1.0, 0.6, 1.0)
	_ptt_btn.add_theme_stylebox_override("pressed", sb2)
	_ptt_btn.add_theme_stylebox_override("hover", sb)
	_ptt_btn.button_down.connect(func(): _ptt_down = true)
	_ptt_btn.button_up.connect(func(): _ptt_down = false)
	_ptt_layer.add_child(_ptt_btn)

func _ptt_held() -> bool:
	return _ptt_down

func _update_ptt_button() -> void:
	if _ptt_btn == null or not is_instance_valid(_ptt_btn):
		return
	# Visual cue while transmitting.
	_ptt_btn.modulate = Color(0.6, 1.0, 0.7) if _talking else Color(1, 1, 1)
