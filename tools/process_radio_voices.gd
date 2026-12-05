extends SceneTree
# Converts raw SAPI speech WAVs in %TEMP%/bhopal_voices_raw into crisp
# PUBG-style tactical radio voice callouts saved to res://assets/sfx/msg_*.wav.

const RATE := 22050
const KEYS := [
	"msg_enemies_ahead", "msg_help", "msg_follow_me", "msg_get_in",
	"msg_stay_alert", "msg_cover_me", "msg_need_weapon", "msg_need_meds",
	"msg_zone", "msg_fall_back", "msg_nice_shot", "msg_lets_go",
]

func _init() -> void:
	var raw_dir := OS.get_environment("TEMP").path_join("bhopal_voices_raw")
	var sfx_dir := ProjectSettings.globalize_path("res://assets/sfx")
	DirAccess.make_dir_recursive_absolute(sfx_dir)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9191
	var built := 0
	for k in KEYS:
		var in_path := raw_dir.path_join("%s.wav" % k)
		var samples := _read_pcm16_wav(in_path)
		if samples.is_empty():
			push_warning("Missing raw voice WAV: %s" % in_path)
			continue
		var processed := _radio_fx(samples, rng)
		_save_wav("res://assets/sfx/%s.wav" % k, processed)
		built += 1
	print("RADIO VOICES baked %d files" % built)
	quit()

func _read_pcm16_wav(path: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var bytes := f.get_buffer(f.get_length())
	if bytes.size() < 44:
		return out
	# Scan chunks cleanly to locate "data"
	var off := 12
	while off + 8 <= bytes.size():
		var cid := bytes.slice(off, off + 4).get_string_from_ascii()
		var csz := bytes.decode_u32(off + 4)
		if cid == "data":
			var data_start := off + 8
			var data_end := mini(bytes.size(), data_start + int(csz))
			var frames := (data_end - data_start) / 2
			out.resize(frames)
			for i in frames:
				out[i] = float(bytes.decode_s16(data_start + i * 2)) / 32768.0
			return out
		off += 8 + int(csz) + (int(csz) & 1)
	return out

func _radio_fx(raw: PackedFloat32Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 1. Trim leading and trailing silence above -42 dB threshold
	var thr := 0.008
	var s0 := 0
	while s0 < raw.size() and absf(raw[s0]) < thr:
		s0 += 1
	var s1 := raw.size() - 1
	while s1 > s0 and absf(raw[s1]) < thr:
		s1 -= 1
	s0 = maxi(0, s0 - int(0.015 * RATE))
	s1 = mini(raw.size() - 1, s1 + int(0.03 * RATE))
	if s1 <= s0:
		return raw

	# 2. Bandpass (320 Hz high-pass, 3600 Hz low-pass) + soft walkie-talkie compression
	var hp_a := clampf(1.0 - exp(-TAU * 320.0 / RATE), 0.001, 1.0)
	var lp_a := clampf(1.0 - exp(-TAU * 3600.0 / RATE), 0.001, 1.0)
	var hp_state := 0.0
	var lp_state := 0.0
	var body := PackedFloat32Array()
	var n := s1 - s0 + 1
	body.resize(n)
	var peak := 0.001
	for i in n:
		var x := raw[s0 + i]
		hp_state += (x - hp_state) * hp_a
		var hp_out := x - hp_state
		lp_state += (hp_out - lp_state) * lp_a
		var comp := tanh(lp_state * 2.15)
		var grit := rng.randf_range(-0.009, 0.009) # faint tactical radio carrier hiss
		body[i] = comp + grit
		peak = maxf(peak, absf(body[i]))
	var gain := 0.85 / peak
	for i in n:
		body[i] *= gain

	# 3. Prepend short crisp tactical radio PTT chirp (34 ms) & append squelch tail (55 ms)
	var pre_n := int(0.042 * RATE)
	var post_n := int(0.058 * RATE)
	var out := PackedFloat32Array()
	out.resize(pre_n + n + post_n)
	for i in pre_n:
		var t := float(i) / RATE
		var chirp := sin(TAU * (1520.0 if t < 0.016 else 2040.0) * t) * 0.26 * exp(-t * 35.0)
		var sq := rng.randf_range(-1.0, 1.0) * 0.14 * exp(-t * 95.0)
		out[i] = chirp + sq
	for i in n:
		out[pre_n + i] = body[i]
	for i in post_n:
		var t := float(i) / RATE
		var tail_click := sin(TAU * 1180.0 * t) * 0.12 * exp(-t * 140.0)
		var sq_out := rng.randf_range(-1.0, 1.0) * 0.20 * exp(-t * 48.0)
		out[pre_n + n + i] = clampf(tail_click + sq_out, -0.9, 0.9)
	return out

func _save_wav(res_path: String, b: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.save_to_wav(res_path)
