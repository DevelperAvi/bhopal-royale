extends SceneTree
# Bakes the game's sound effects into res://assets/sfx/*.wav (mono, 16-bit,
# 32 kHz). Everything is synthesised from layered noise / filtered thumps /
# metallic partials, with several random variations per footstep so repeats
# never sound identical. Run once:
#   godot --headless --path . --script res://tools/sfx_build.gd

const RATE := 32000
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 4242
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/sfx"))
	var n := 0
	# ---- footsteps & locomotion ----
	for i in 4:
		_save("foot_walk_%d" % i, _footstep(0.75, 2600.0, false, 0.0)); n += 1
		_save("foot_run_%d" % i, _footstep(1.05, 4100.0, true, 0.0)); n += 1
		_save("foot_crouch_%d" % i, _footstep(0.42, 1400.0, false, 0.0)); n += 1
		_save("foot_wood_%d" % i, _footstep(0.85, 2200.0, false, 1.0)); n += 1
		_save("foot_tile_%d" % i, _footstep_tile()); n += 1
		_save("foot_asphalt_%d" % i, _footstep_asphalt()); n += 1
		_save("foot_prone_%d" % i, _prone_crawl()); n += 1
		_save("foot_water_%d" % i, _water_step()); n += 1
	for i in 2:
		_save("gear_rustle_%d" % i, _mix([_cloth(0.16, 0.38), _delay(_click(3100.0 + i * 380.0, 0.22, 0.025), 0.03)])); n += 1
	_save("jump", _jump()); n += 1
	_save("land", _land()); n += 1
	_save("land_hard", _land_hard()); n += 1
	_save("stance", _cloth(0.22, 0.35)); n += 1
	_save("stance_prone", _mix([_thump(72.0, 0.16, 0.72), _cloth(0.26, 0.55), _delay(_rattle(0.16, 0.28), 0.02)])); n += 1
	_save("water_enter", _splash(0.75)); n += 1
	# ---- weapon handling ----
	_save("draw", _mix([_cloth(0.18, 0.5), _delay(_click(2400.0, 0.9, 0.05), 0.12)])); n += 1
	_save("switch_click", _click(3200.0, 0.6, 0.03)); n += 1
	_save("dry_click", _click(4200.0, 0.55, 0.025)); n += 1
	_save("mag_out", _mix([_click(1800.0, 0.8, 0.05), _delay(_slide(0.12, 0.35), 0.03)])); n += 1
	_save("mag_in", _mix([_slide(0.08, 0.3), _delay(_clack(1400.0, 1.0), 0.07)])); n += 1
	_save("charge", _mix([_slide(0.10, 0.45), _delay(_clack(1700.0, 1.0), 0.11), _delay(_click(2600.0, 0.6, 0.03), 0.16)])); n += 1
	_save("bolt", _mix([_clack(1300.0, 0.8), _delay(_slide(0.14, 0.5), 0.05), _delay(_slide(0.12, 0.5), 0.26), _delay(_clack(1500.0, 1.0), 0.40)])); n += 1
	_save("pump", _mix([_slide(0.11, 0.6), _delay(_clack(1100.0, 1.0), 0.12), _delay(_slide(0.10, 0.6), 0.2), _delay(_clack(1250.0, 1.0), 0.31)])); n += 1
	_save("shell_in", _mix([_click(2100.0, 0.7, 0.04), _delay(_slide(0.05, 0.3), 0.02)])); n += 1
	_save("pistol_slide", _mix([_slide(0.07, 0.4), _delay(_clack(2000.0, 0.9), 0.08)])); n += 1
	# ---- gunshots (dry + tail) ----
	_save("gun_ar", _gun(140.0, 0.9, 0.55, 0.45)); n += 1
	_save("gun_smg", _gun(190.0, 0.75, 0.40, 0.35)); n += 1
	_save("gun_pistol", _gun(230.0, 0.7, 0.35, 0.35)); n += 1
	_save("gun_shotgun", _gun(85.0, 1.0, 0.75, 0.6)); n += 1
	_save("gun_dmr", _gun(120.0, 1.0, 0.7, 0.6)); n += 1
	_save("gun_sniper", _gun(95.0, 1.0, 1.1, 0.75)); n += 1
	_save("gun_lmg", _gun(125.0, 0.95, 0.6, 0.5)); n += 1
	_save("gun_suppressed", _suppressed()); n += 1
	_save("punch", _mix([_cloth(0.12, 0.6), _delay(_thump(90.0, 0.08, 0.9), 0.06)])); n += 1
	_save("hit_tick", _click(5200.0, 0.45, 0.02)); n += 1
	_save("hit_head", _ding(1760.0, 0.35, 0.5)); n += 1
	_save("bullet_impact", _mix([_noise_burst(0.05, 5000.0, 0.7), _thump(220.0, 0.04, 0.5)])); n += 1
	# ---- items ----
	_save("pickup", _mix([_cloth(0.14, 0.45), _delay(_click(2800.0, 0.5, 0.03), 0.08)])); n += 1
	_save("medkit", _mix([_zipper(0.45), _delay(_cloth(0.3, 0.4), 0.45)])); n += 1
	_save("bandage", _tear(0.5)); n += 1
	_save("can_open", _mix([_click(3000.0, 0.8, 0.02), _delay(_hiss(0.35, 0.55), 0.01)])); n += 1
	_save("pills", _rattle(0.45)); n += 1
	_save("pin_pull", _mix([_ding(3400.0, 0.12, 0.35), _delay(_click(2500.0, 0.6, 0.03), 0.05)])); n += 1
	_save("throw", _whoosh(0.35)); n += 1
	_save("explosion", _explosion()); n += 1
	# ---- world ----
	_save("door_open", _mix([_click(1600.0, 0.8, 0.04), _delay(_creak(0.55, 0.45), 0.05)])); n += 1
	_save("door_close", _mix([_thump(110.0, 0.12, 1.0), _delay(_click(1500.0, 0.8, 0.04), 0.03)])); n += 1
	_save("glass_break", _glass()); n += 1
	# ---- vehicles (per-model engine loops, starters, horns & tires/water) ----
	for prof in ENGINES:
		if prof == "chetak":
			_save("engine_chetak", _ev_scooter_loop(), false); n += 1
			_save("engine_start_chetak", _ev_scooter_start()); n += 1
		else:
			_save("engine_%s" % prof, _engine_loop(ENGINES[prof]), false); n += 1
			_save("engine_start_%s" % prof, _engine_start(ENGINES[prof])); n += 1
	_save("horn_auto_rickshaw", _horn([520.0, 548.0], 0.13, 2, 0.08)); n += 1
	_save("horn_thar", _horn([330.0, 415.0], 0.58, 1, 0.0)); n += 1
	_save("horn_scorpio", _horn([385.0, 480.0], 0.54, 1, 0.0)); n += 1
	_save("horn_suv_refined", _horn([420.0, 525.0], 0.48, 1, 0.0)); n += 1
	_save("horn_nexon", _horn([485.0, 610.0], 0.40, 1, 0.0)); n += 1
	_save("horn_bhopal_jeep", _horn([420.0, 525.0], 0.55, 1, 0.0)); n += 1
	_save("horn_duke", _horn([640.0, 810.0], 0.26, 1, 0.0)); n += 1
	_save("horn_karizma", _horn([590.0, 745.0], 0.28, 1, 0.0)); n += 1
	_save("horn_commuter_bike", _horn([670.0], 0.14, 2, 0.07)); n += 1
	_save("horn_motorcycle", _horn([610.0, 770.0], 0.32, 1, 0.0)); n += 1
	_save("horn_chetak", _horn([745.0], 0.15, 2, 0.08)); n += 1
	_save("horn_boat", _horn([185.0, 233.0], 0.95, 1, 0.0)); n += 1
	_save("tyre_skid", _skid(0.7)); n += 1
	_save("car_crash", _crash()); n += 1
	_save("boat_splash", _splash(0.6)); n += 1
	print("SFX baked %d sounds" % n)
	quit()

# ---------------- building blocks (arrays of floats, -1..1) ----------------
func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b

func _noise_burst(sec: float, lp_hz: float, vol: float, attack: float = 0.002, decay: float = 0.0) -> PackedFloat32Array:
	var b := _buf(sec)
	var a := _lp_coef(lp_hz)
	var s := 0.0
	var dk := decay if decay > 0.0 else sec * 0.3
	for i in b.size():
		var t := float(i) / RATE
		s += (rng.randf_range(-1.0, 1.0) - s) * a
		b[i] = s * vol * minf(t / attack, 1.0) * exp(-t / dk)
	return b

func _thump(f0: float, sec: float, vol: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := f0 * (1.0 + 1.2 * exp(-t * 40.0))
		ph += TAU * f / RATE
		b[i] = sin(ph) * vol * exp(-t / (sec * 0.35)) * minf(t / 0.002, 1.0)
	return b

func _click(f: float, vol: float, sec: float) -> PackedFloat32Array:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		var v := sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.37 * t) * 0.3 + rng.randf_range(-1.0, 1.0) * 0.35
		b[i] = v * vol * exp(-t / (sec * 0.25))
	return b

func _clack(f: float, vol: float) -> PackedFloat32Array:
	# Heavier metal-on-metal impact with inharmonic ring.
	var sec := 0.12
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		var ring := sin(TAU * f * t) * 0.35 + sin(TAU * f * 1.73 * t) * 0.25 + sin(TAU * f * 2.91 * t) * 0.15
		var hit := rng.randf_range(-1.0, 1.0) * exp(-t * 180.0)
		b[i] = (ring * exp(-t * 38.0) + hit * 0.8) * vol
	return b

func _slide(sec: float, vol: float) -> PackedFloat32Array:
	# Metal sliding on metal: band-limited noise with a rising pitch grain.
	var b := _buf(sec)
	var a := _lp_coef(6000.0)
	var s := 0.0
	var hp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		s += (rng.randf_range(-1.0, 1.0) - s) * a
		hp += (s - hp) * 0.08
		var env := sin(PI * t / sec)
		b[i] = (s - hp) * vol * env * (1.0 + 0.4 * sin(TAU * (300.0 + 900.0 * t / sec) * t))
	return b

func _cloth(sec: float, vol: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var a := _lp_coef(2200.0)
	var s := 0.0
	for i in b.size():
		var t := float(i) / RATE
		s += (rng.randf_range(-1.0, 1.0) - s) * a
		var flutter := 0.7 + 0.3 * sin(TAU * 23.0 * t + rng.randf() * 0.2)
		b[i] = s * vol * sin(PI * t / sec) * flutter
	return b

func _footstep(strength: float, grit_hz: float, run: bool, wood: float) -> PackedFloat32Array:
	var sec := 0.22
	var heel := _thump(rng.randf_range(65.0, 90.0) + wood * 90.0, 0.09, 0.55 * strength)
	var grit := _noise_burst(0.07, grit_hz * rng.randf_range(0.85, 1.15), 0.45 * strength, 0.003, 0.018)
	var parts: Array = [heel, _delay(grit, 0.004)]
	if run:
		parts.append(_delay(_noise_burst(0.05, 5200.0, 0.22 * strength, 0.004, 0.012), 0.05 + rng.randf() * 0.02)) # toe scuff
	if wood > 0.0:
		parts.append(_delay(_ring(rng.randf_range(170.0, 230.0), 0.14, 0.18 * wood), 0.003)) # hollow floor
	var out := _mix(parts)
	out.resize(int(sec * RATE))
	return out

func _footstep_tile() -> PackedFloat32Array:
	var heel := _thump(rng.randf_range(135.0, 175.0), 0.06, 0.52)
	var click := _click(rng.randf_range(1650.0, 2150.0), 0.36, 0.032)
	var grit := _noise_burst(0.035, 3400.0, 0.22, 0.002, 0.01)
	var room := _ring(rng.randf_range(340.0, 440.0), 0.09, 0.14)
	var out := _mix([heel, _delay(click, 0.002), _delay(grit, 0.004), _delay(room, 0.003)])
	out.resize(int(0.18 * RATE))
	return out

func _footstep_asphalt() -> PackedFloat32Array:
	var sole := _thump(rng.randf_range(85.0, 112.0), 0.075, 0.62)
	var grit := _noise_burst(0.055, rng.randf_range(3400.0, 4200.0), 0.44, 0.002, 0.014)
	var slap := _click(rng.randf_range(950.0, 1300.0), 0.22, 0.024)
	var out := _mix([sole, _delay(slap, 0.002), _delay(grit, 0.005)])
	out.resize(int(0.19 * RATE))
	return out

func _prone_crawl() -> PackedFloat32Array:
	var rub := _cloth(0.26, 0.65)
	var grit := _noise_burst(0.22, rng.randf_range(1700.0, 2400.0), 0.42, 0.03, 0.09)
	var strap := _click(rng.randf_range(2400.0, 3200.0), 0.18, 0.025)
	var out := _mix([rub, _delay(grit, 0.02), _delay(strap, 0.08)])
	out.resize(int(0.30 * RATE))
	return out

func _water_step() -> PackedFloat32Array:
	return _mix([_noise_burst(0.25, 2600.0, 0.5, 0.01, 0.07), _delay(_noise_burst(0.15, 1400.0, 0.3, 0.02, 0.05), 0.06)])

func _ring(f: float, sec: float, vol: float) -> PackedFloat32Array:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.1 * t)) * vol * exp(-t * 30.0)
	return b

func _jump() -> PackedFloat32Array:
	return _mix([_thump(95.0, 0.08, 0.48), _noise_burst(0.08, 3200.0, 0.32, 0.003, 0.02), _delay(_cloth(0.24, 0.45), 0.02), _delay(_rattle(0.12, 0.22), 0.04)])

func _land() -> PackedFloat32Array:
	return _mix([_thump(60.0, 0.22, 0.9), _noise_burst(0.12, 2000.0, 0.5, 0.002, 0.03), _delay(_rattle(0.18, 0.35), 0.02)])

func _land_hard() -> PackedFloat32Array:
	return _mix([_thump(48.0, 0.28, 1.15), _delay(_thump(82.0, 0.14, 0.72), 0.03), _noise_burst(0.18, 2800.0, 0.72, 0.002, 0.055), _delay(_cloth(0.25, 0.55), 0.01), _delay(_rattle(0.24, 0.48), 0.02)])

func _rattle(sec: float, vol: float = 0.5) -> PackedFloat32Array:
	var b := _buf(sec)
	var k := 0
	while k < int(sec * 60.0):
		var at := rng.randf_range(0.0, sec * 0.85)
		var c := _click(rng.randf_range(2500.0, 4800.0), vol * rng.randf_range(0.4, 1.0), 0.015)
		b = _add(b, c, at)
		k += 1
	return b

func _gun(f0: float, crack: float, tail: float, boom: float) -> PackedFloat32Array:
	var sec := 0.15 + tail
	var b := _buf(sec)
	var ph := 0.0
	var a_body := _lp_coef(2400.0)
	var a_tail := _lp_coef(900.0)
	var s_body := 0.0
	var s_tail := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		var crack_v := n * crack * exp(-t * 120.0)                       # supersonic crack
		s_body += (n - s_body) * a_body
		var body := s_body * 0.9 * exp(-t * 22.0)                         # muzzle blast
		var f := f0 * (1.0 + 2.0 * exp(-t * 30.0))
		ph += TAU * f / RATE
		var punch := sin(ph) * boom * exp(-t * 14.0)                     # low-end punch
		s_tail += (n - s_tail) * a_tail
		var tail_v := s_tail * 0.55 * exp(-t / maxf(tail * 0.35, 0.05)) * minf(t / 0.03, 1.0) # street echo
		b[i] = clampf(crack_v + body + punch + tail_v, -1.0, 1.0)
	return b

func _suppressed() -> PackedFloat32Array:
	var b := _buf(0.25)
	var a := _lp_coef(1100.0)
	var s := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		s += (rng.randf_range(-1.0, 1.0) - s) * a
		ph += TAU * 160.0 * (1.0 + exp(-t * 40.0)) / RATE
		b[i] = (s * 0.8 * exp(-t * 18.0) + sin(ph) * 0.4 * exp(-t * 25.0)) + _click(2400.0, 0.25, 0.03)[mini(i, int(0.03 * RATE) - 1)] * float(i < int(0.03 * RATE))
	return b

func _ding(f: float, sec: float, vol: float) -> PackedFloat32Array:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.25 + sin(TAU * f * 3.01 * t) * 0.1) * vol * exp(-t * 9.0)
	return b

func _zipper(sec: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var t0 := 0.0
	while t0 < sec - 0.01:
		b = _add(b, _click(rng.randf_range(2600.0, 3400.0), 0.35, 0.01), t0)
		t0 += rng.randf_range(0.008, 0.014)
	return b

func _tear(sec: float) -> PackedFloat32Array:
	var b := _noise_burst(sec, 4500.0, 0.45, 0.02, sec * 0.6)
	var t0 := 0.0
	while t0 < sec - 0.02:
		b = _add(b, _click(rng.randf_range(1800.0, 3000.0), 0.25, 0.008), t0)
		t0 += rng.randf_range(0.01, 0.03)
	return b

func _hiss(sec: float, vol: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var s := 0.0
	var hp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		s += (rng.randf_range(-1.0, 1.0) - s) * 0.8
		hp += (s - hp) * 0.3
		b[i] = (s - hp) * vol * exp(-t * 7.0) * minf(t / 0.005, 1.0)
	return b

func _whoosh(sec: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var s := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var a := _lp_coef(600.0 + 3000.0 * sin(PI * t / sec))
		s += (rng.randf_range(-1.0, 1.0) - s) * a
		b[i] = s * 0.6 * sin(PI * t / sec)
	return b

func _creak(sec: float, vol: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 260.0 + 140.0 * sin(TAU * 1.3 * t) + 40.0 * sin(TAU * 9.0 * t)
		ph += TAU * f / RATE
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var grain := 0.6 + 0.4 * sin(TAU * 37.0 * t)
		b[i] = saw * vol * 0.35 * grain * sin(PI * t / sec)
	return b

func _glass() -> PackedFloat32Array:
	var b := _mix([_noise_burst(0.5, 9000.0, 0.6, 0.001, 0.08), _thump(180.0, 0.06, 0.4)])
	var k := 0
	while k < 60:
		b = _add(b, _ding(rng.randf_range(2500.0, 7000.0), 0.08, rng.randf_range(0.08, 0.25)), rng.randf_range(0.0, 0.45))
		k += 1
	return b

func _explosion() -> PackedFloat32Array:
	var sec := 1.6
	var b := _buf(sec)
	var a := _lp_coef(700.0)
	var s := 0.0
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		s += (n - s) * a
		ph += TAU * (45.0 * (1.0 + 2.0 * exp(-t * 8.0))) / RATE
		b[i] = clampf(n * exp(-t * 40.0) * 0.9 + s * 1.4 * exp(-t * 2.2) + sin(ph) * 0.8 * exp(-t * 4.0), -1.0, 1.0)
	return b

# ---------------- vehicles ----------------
# fire: power pulses per second at idle; res: exhaust/body resonances
# [hz, decay s, amp]; noise: [lowpass hz, amp]; uneven: V-twin offset;
# knock: diesel clatter amp; wash: continuous water noise amp (boat).
const ENGINES := {
	"thar": {"fire": 38, "res": [[88.0, 0.018, 1.05], [225.0, 0.010, 0.72], [540.0, 0.005, 0.44]], "noise": [1650.0, 0.36], "uneven": 0.0, "knock": 0.42, "wash": 0.0},
	"scorpio": {"fire": 44, "res": [[102.0, 0.015, 1.0], [275.0, 0.009, 0.72], [670.0, 0.0045, 0.46]], "noise": [1950.0, 0.34], "uneven": 0.0, "knock": 0.30, "wash": 0.0},
	"suv_refined": {"fire": 54, "res": [[122.0, 0.013, 1.0], [330.0, 0.008, 0.65], [820.0, 0.004, 0.38]], "noise": [2300.0, 0.30], "uneven": 0.0, "knock": 0.14, "wash": 0.0},
	"nexon": {"fire": 60, "res": [[155.0, 0.010, 1.0], [460.0, 0.006, 0.62], [1120.0, 0.003, 0.35]], "noise": [2500.0, 0.28], "uneven": 0.18, "knock": 0.04, "wash": 0.0},
	"bhopal_jeep": {"fire": 56, "res": [[110.0, 0.014, 1.0], [330.0, 0.008, 0.7], [760.0, 0.004, 0.45]], "noise": [1800.0, 0.35], "uneven": 0.0, "knock": 0.25, "wash": 0.0},
	"duke": {"fire": 46, "res": [[135.0, 0.013, 1.05], [390.0, 0.008, 0.78], [1080.0, 0.004, 0.48]], "noise": [4200.0, 0.72], "uneven": 0.38, "knock": 0.0, "wash": 0.0},
	"karizma": {"fire": 56, "res": [[158.0, 0.011, 1.0], [480.0, 0.0065, 0.68], [1220.0, 0.0035, 0.42]], "noise": [3600.0, 0.55], "uneven": 0.16, "knock": 0.0, "wash": 0.0},
	"commuter_bike": {"fire": 64, "res": [[188.0, 0.009, 0.95], [560.0, 0.0055, 0.60], [1400.0, 0.003, 0.36]], "noise": [3200.0, 0.44], "uneven": 0.0, "knock": 0.0, "wash": 0.0},
	"motorcycle": {"fire": 52, "res": [[140.0, 0.012, 1.0], [420.0, 0.007, 0.7], [950.0, 0.004, 0.4]], "noise": [3500.0, 0.6], "uneven": 0.35, "knock": 0.0, "wash": 0.0},
	"chetak": {"fire": 68, "res": [[210.0, 0.010, 0.6], [420.0, 0.006, 0.35]], "noise": [1200.0, 0.12], "uneven": 0.0, "knock": 0.0, "wash": 0.0},
	"auto_rickshaw": {"fire": 34, "res": [[195.0, 0.010, 1.05], [590.0, 0.006, 0.66], [1500.0, 0.003, 0.40], [3100.0, 0.0015, 0.18]], "noise": [2700.0, 0.58], "uneven": 0.25, "knock": 0.0, "wash": 0.0},
	"boat": {"fire": 52, "res": [[92.0, 0.012, 1.0], [215.0, 0.007, 0.65], [620.0, 0.0035, 0.35]], "noise": [2600.0, 0.45], "uneven": 0.0, "knock": 0.0, "wash": 0.42},
}

func _ev_scooter_loop() -> PackedFloat32Array:
	var n := RATE # exact 1s periodic EV hub-motor + inverter whine
	var b := PackedFloat32Array()
	b.resize(n)
	var lp := _lp_coef(1400.0)
	var nz := 0.0
	for i in n:
		var t := float(i) / RATE
		nz += (rng.randf_range(-1.0, 1.0) - nz) * lp
		var hub := sin(TAU * 210.0 * t) * 0.42 + sin(TAU * 420.0 * t) * 0.28 + sin(TAU * 840.0 * t) * 0.16 + sin(TAU * 1260.0 * t) * 0.07
		b[i] = tanh((hub + nz * 0.14) * 1.15)
	return b

func _ev_scooter_start() -> PackedFloat32Array:
	var sec := 0.55
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		var f := 580.0 if t < 0.14 else 880.0
		var env := exp(-fmod(t, 0.14) * 18.0) if t < 0.30 else 0.0
		var hum := sin(TAU * 210.0 * t) * 0.25 * minf(t / 0.25, 1.0)
		b[i] = clampf(sin(TAU * f * t) * 0.45 * env + hum, -1.0, 1.0)
	return b

# One combustion pulse: decaying resonances + a puff of filtered noise.
func _pulse(e: Dictionary, n: int, gain: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(n)
	var lp := _lp_coef(float(e["noise"][0]))
	var nz := 0.0
	for j in n:
		var t := float(j) / RATE
		var v := 0.0
		for r in e["res"]:
			v += float(r[2]) * sin(TAU * float(r[0]) * t) * exp(-t / float(r[1]))
		nz += (rng.randf_range(-1.0, 1.0) - nz) * lp
		v += nz * float(e["noise"][1]) * exp(-t / 0.004)
		if float(e["knock"]) > 0.0:
			v += float(e["knock"]) * sin(TAU * 2600.0 * t) * exp(-t / 0.0015)
		b[j] = v * gain
	return b

# Adds `add` into `base` starting at sample `at`, wrapping around the end.
func _add_wrap(base: PackedFloat32Array, add: PackedFloat32Array, at: int) -> void:
	var n := base.size()
	for j in add.size():
		base[(at + j) % n] += add[j]

func _engine_loop(e: Dictionary) -> PackedFloat32Array:
	var n := RATE # exactly 1 s
	var b := PackedFloat32Array()
	b.resize(n)
	var pulses: int = e["fire"]
	var period := float(n) / pulses
	for k in pulses:
		var at := int(k * period + (period * float(e["uneven"]) if k % 2 == 1 else 0.0))
		_add_wrap(b, _pulse(e, int(period * 1.6), rng.randf_range(0.85, 1.15)), at)
	if float(e["wash"]) > 0.0:
		var lp := _lp_coef(900.0)
		var nz := 0.0
		for i in n:
			nz += (rng.randf_range(-1.0, 1.0) - nz) * lp
			b[i] += nz * float(e["wash"]) * 3.0
	return _shape(b)

# Remove sub-bass (phones can't play it) and add a little grit.
func _shape(b: PackedFloat32Array) -> PackedFloat32Array:
	var lp := _lp_coef(110.0)
	var low := 0.0
	for k in 2: # two passes so the loop's start sees a settled filter
		for i in b.size():
			low += (b[i] - low) * lp
			if k == 1:
				b[i] = tanh((b[i] - low) * 1.6)
	return b

# Starter crank (accelerating whirr) then the engine catching.
func _engine_start(e: Dictionary) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(1.0 * RATE))
	var t := 0.02
	var rate := 7.0
	while t < 0.45: # cranking
		_add_wrap(b, _pulse(e, int(0.05 * RATE), 0.45), int(t * RATE))
		_add_wrap(b, _noise_burst(0.03, 4000.0, 0.15), int(t * RATE))
		t += 1.0 / rate
		rate += 1.2
	var f := 14.0
	while t < 0.98: # catches and revs up to idle
		_add_wrap(b, _pulse(e, int(0.04 * RATE), 1.0), int(t * RATE))
		t += 1.0 / f
		f = minf(float(e["fire"]) * 1.3, f * 1.12)
	return _shape(b)

# Horn: square-ish tones (odd harmonics), `beeps` notes of `sec`.
func _horn(freqs: Array, sec: float, beeps: int, gap: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	for k in beeps:
		var n := int(sec * RATE)
		var note := PackedFloat32Array()
		note.resize(n)
		for i in n:
			var t := float(i) / RATE
			var env := minf(1.0, t / 0.015) * minf(1.0, (sec - t) / 0.03)
			var v := 0.0
			for f in freqs:
				var h := 1
				while float(f) * h < 4000.0:
					v += sin(TAU * float(f) * h * t) / h
					h += 2
			note[i] = v * env
		b = _add(b, note, k * (sec + gap))
	return b

func _skid(sec: float) -> PackedFloat32Array:
	var n := int(sec * RATE)
	var b := PackedFloat32Array()
	b.resize(n)
	var lp1 := _lp_coef(3000.0)
	var lp2 := _lp_coef(900.0)
	var a := 0.0
	var c := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := minf(1.0, t / 0.05) * exp(-maxf(0.0, t - 0.2) / 0.25)
		var r := rng.randf_range(-1.0, 1.0)
		a += (r - a) * lp1
		c += (r - c) * lp2
		ph += TAU * (950.0 + 40.0 * sin(TAU * 9.0 * t)) / RATE
		b[i] = (0.55 * sin(ph) + 0.8 * (a - c)) * env
	return b

func _crash() -> PackedFloat32Array:
	var b := _mix([_noise_burst(0.45, 4000.0, 0.9, 0.001, 0.12), _thump(70.0, 0.25, 1.0)])
	for f in [1180.0, 1730.0, 2610.0, 3390.0]:
		b = _add(b, _ring(f, 0.35, 0.18), rng.randf_range(0.0, 0.05))
	return b

func _splash(sec: float) -> PackedFloat32Array:
	var b := _noise_burst(sec, 1500.0, 0.9, 0.04, sec * 0.35)
	for k in 6: # bubbles
		var bub := PackedFloat32Array()
		var bn := int(0.05 * RATE)
		bub.resize(bn)
		var f0 := rng.randf_range(500.0, 1100.0)
		for i in bn:
			var t := float(i) / RATE
			bub[i] = sin(TAU * (f0 + 3000.0 * t) * t) * exp(-t / 0.015) * 0.3
		b = _add(b, bub, rng.randf_range(0.05, sec * 0.7))
	return b

# ---------------- mixing helpers ----------------
func _lp_coef(hz: float) -> float:
	return clampf(1.0 - exp(-TAU * hz / RATE), 0.001, 1.0)

func _delay(b: PackedFloat32Array, sec: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(sec * RATE))
	out.append_array(b)
	return out

func _add(base: PackedFloat32Array, add: PackedFloat32Array, at_sec: float) -> PackedFloat32Array:
	var off := int(at_sec * RATE)
	if base.size() < off + add.size():
		base.resize(off + add.size())
	for i in add.size():
		base[off + i] += add[i]
	return base

func _mix(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in parts:
		out = _add(out, p, 0.0)
	return out

func _save(name: String, b: PackedFloat32Array, fade_out: bool = true) -> void:
	# Normalise to -1 dBFS peak, short fade-out (not for loops), write 16-bit mono WAV.
	var peak := 0.0001
	for v in b:
		peak = maxf(peak, absf(v))
	var g := 0.89 / peak
	var fade := mini(int(0.01 * RATE), b.size()) if fade_out else 0
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		var v := b[i] * g
		if i >= b.size() - fade:
			v *= float(b.size() - i) / float(fade)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.save_to_wav("res://assets/sfx/%s.wav" % name)
