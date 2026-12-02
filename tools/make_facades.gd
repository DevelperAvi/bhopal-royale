extends SceneTree
# Bakes the Old Bhopal facade textures used by BhopalMap's architecture
# palette (and so by every OSM building in the city).
#
#   godot --headless --path . --script res://tools/make_facades.gd
#
# Writes res://assets/textures/facade_oldcity_<0..3>.png — 256 px tiles that
# repeat every 12.5 m (uv1_scale 0.08, world triplanar): 4 storeys x 4 bays.
# Each bay is an arched window with wooden shutters (open / closed / barred),
# some with a small balcony; floors have a cornice band and a chhajja shadow;
# lime plaster carries noise and rain streaks.

const SZ := 256
const BAY := 64
const STYLES := [
	# lime-washed cream, green shutters, timber frames
	{"wall": Color(0.88, 0.84, 0.74), "trim": Color(0.97, 0.95, 0.90), "shut": Color(0.22, 0.42, 0.30), "frame": Color(0.55, 0.42, 0.30)},
	# Bhopali salmon pink, white trim, blue shutters
	{"wall": Color(0.86, 0.62, 0.56), "trim": Color(0.96, 0.92, 0.86), "shut": Color(0.20, 0.38, 0.55), "frame": Color(0.93, 0.89, 0.82)},
	# mint / pistachio green, white trim, brown shutters
	{"wall": Color(0.66, 0.79, 0.67), "trim": Color(0.94, 0.94, 0.90), "shut": Color(0.40, 0.26, 0.16), "frame": Color(0.90, 0.90, 0.86)},
	# weathered ochre, terracotta trim, teal shutters
	{"wall": Color(0.85, 0.69, 0.44), "trim": Color(0.66, 0.36, 0.26), "shut": Color(0.16, 0.40, 0.42), "frame": Color(0.62, 0.34, 0.24)},
]

func _h(a: int, b: int, c: int) -> int:
	return absi((a * 73856093) ^ (b * 19349663) ^ (c * 83492791))

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/textures"))
	for si in STYLES.size():
		var s: Dictionary = STYLES[si]
		var img := Image.create(SZ, SZ, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + si
		# Rain streaks: per-column darkening strength (wraps horizontally).
		var streak := PackedFloat32Array()
		streak.resize(SZ)
		for x in SZ:
			streak[x] = 0.0
		for k in 22:
			var cx := rng.randi_range(0, SZ - 1)
			var wdt := rng.randi_range(2, 7)
			var amt := rng.randf_range(0.04, 0.12)
			for dx in range(-wdt, wdt + 1):
				var xx := (cx + dx + SZ) % SZ
				streak[xx] = maxf(streak[xx], amt * (1.0 - absf(float(dx)) / float(wdt + 1)))
		for y in SZ:
			for x in SZ:
				var fy := y % BAY            # 0 = top of the storey
				var fx := x % BAY
				var bay := x / BAY
				var floor_i := y / BAY
				var hv := _h(bay, floor_i, si)
				var kind := hv % 6          # 0-1 closed, 2-3 open, 4 barred, 5 balcony+open
				# Plaster with grain, blotches and streaks below each cornice.
				var n := (sin(float(x) * 1.7 + float(y) * 0.3) * cos(float(y) * 1.3 - float(x) * 0.2)) * 0.02
				n += (float(_h(x / 6, y / 6, si + 11) % 100) / 100.0 - 0.5) * 0.035
				var col: Color = s["wall"]
				col = col.darkened(streak[x] * (0.4 + 0.6 * float(fy) / float(BAY)))
				col = Color(clampf(col.r + n, 0, 1), clampf(col.g + n, 0, 1), clampf(col.b + n, 0, 1))
				# Cornice band + chhajja shadow under it.
				if fy < 5:
					col = (s["trim"] as Color).darkened(0.05 if fy == 4 else 0.0)
				elif fy < 9:
					col = col.darkened(0.28 - float(fy - 5) * 0.06)
				# Arched window: x 19..44, body y 22..56, arch centre y 30 r 12.5.
				var wx0 := 19
				var wx1 := 44
				var wy1 := 56
				var acx := 31.5
				var acy := 30.0
				var r := 12.5
				var inside := false
				var on_frame := false
				if fx >= wx0 and fx <= wx1 and fy <= wy1:
					if float(fy) >= acy:
						inside = true
						on_frame = fx <= wx0 + 1 or fx >= wx1 - 1 or fy >= wy1 - 1
					else:
						var d := Vector2(float(fx) - acx, float(fy) - acy).length()
						inside = d <= r + 0.5
						on_frame = inside and d >= r - 1.6
				if inside:
					if on_frame:
						col = s["frame"]
					else:
						var dark := Color(0.09, 0.09, 0.11)
						var leaf := (s["shut"] as Color)
						var mid := absf(float(fx) - acx)
						if kind <= 1: # closed shutters with louvres
							col = leaf.darkened(0.25 if fy % 3 == 0 else 0.0)
							if mid < 0.8:
								col = leaf.darkened(0.5)
						elif kind == 4: # barred opening
							col = dark
							if fx % 4 == 0 or (fy > int(acy) and fy % 6 == 0):
								col = Color(0.18, 0.18, 0.18)
						else: # open: dark opening, leaves folded at the sides
							col = dark
							if mid > r - 4.5 and float(fy) >= acy - 4.0:
								col = leaf
				# Balcony: slab + railing in front of the lower window.
				if kind == 5 and fx >= wx0 - 5 and fx <= wx1 + 5:
					if fy >= 57 and fy <= 58:
						col = (s["trim"] as Color).darkened(0.1)
					elif fy >= 48 and fy < 57:
						if fy == 48 or fx % 3 == 0:
							col = Color(0.15, 0.15, 0.16)
					elif fy >= 59 and fy <= 61:
						col = col.darkened(0.3)
				img.set_pixel(x, y, col)
		var path := "res://assets/textures/facade_oldcity_%d.png" % si
		img.save_png(ProjectSettings.globalize_path(path))
		print("FACADE saved ", path)
	_surface_textures()
	quit()

# Neutral (near-white) detail tiles that tint landmark materials: 128 px = 1 m.
func _surface_textures() -> void:
	var specs := {"brick": 0, "stone": 1, "plaster": 2}
	for nm in specs:
		var kind: int = specs[nm]
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		for y in 128:
			for x in 128:
				var g := 0.92 + (float(_h(x / 2, y / 2, 31 + kind) % 100) / 100.0 - 0.5) * 0.10
				g += sin(float(x) * 0.21 + float(y) * 0.13) * 0.02
				var v := g
				if kind == 0: # bricks 32 x 10 px (25 x 7.5 cm), running bond, mortar
					var row := y / 10
					var off := 16 if row % 2 == 1 else 0
					var bx := (x + off) % 32
					var by := y % 10
					if bx < 2 or by < 2:
						v = 1.08
					else:
						v = g * (0.86 + float(_h((x + off) / 32, row, 7) % 30) / 100.0)
				elif kind == 1: # dressed stone blocks 64 x 32 px with fine joints
					var srow := y / 32
					var soff := 32 if srow % 2 == 1 else 0
					var sx := (x + soff) % 64
					var sy := y % 32
					if sx < 1 or sy < 1:
						v = 0.72
					else:
						v = g * (0.93 + float(_h((x + soff) / 64, srow, 9) % 14) / 100.0)
				else: # lime plaster: soft blotches
					v = g * (0.97 + 0.05 * sin(float(x) * 0.09) * cos(float(y) * 0.07))
				img.set_pixel(x, y, Color(clampf(v, 0, 1), clampf(v, 0, 1), clampf(v * 0.99, 0, 1)))
		var p := "res://assets/textures/surface_%s.png" % nm
		img.save_png(ProjectSettings.globalize_path(p))
		print("SURFACE saved ", p)
