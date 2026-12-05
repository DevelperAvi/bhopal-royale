extends SceneTree

# Bakes res://assets/textures/bhopal_shop_signs.png (2048x512, 4x4 grid of 512x128 wide Old Bhopal shop signboards).
# Run with OpenGL renderer:
#   Godot_v4.7.2-stable_win64_console.exe --path "d:\bhopal-royale" --script "res://tools/make_signs.gd"

const OUT_PATH := "res://assets/textures/bhopal_shop_signs.png"
const CELL_W := 512
const CELL_H := 128

const SIGNS := [
	{"bg": Color(0.95, 0.97, 0.99), "bar": Color(0.08, 0.36, 0.72), "fg": Color(0.06, 0.14, 0.28), "accent": Color(0.86, 0.12, 0.14), "title": "HAMIDIA MEDICAL STORE", "sub": "24x7 CHEMIST & SURGICAL • SULTANIA RD", "cross": true},
	{"bg": Color(0.94, 0.42, 0.10), "bar": Color(0.45, 0.08, 0.06), "fg": Color(1.0, 0.96, 0.85), "accent": Color(1.0, 0.84, 0.22), "title": "NAWAB CHAI & POHA", "sub": "HOT JALEBI • SAMOSA • BHOPAL SPECIAL", "cross": false},
	{"bg": Color(0.46, 0.08, 0.10), "bar": Color(0.88, 0.70, 0.20), "fg": Color(1.0, 0.90, 0.45), "accent": Color(1.0, 0.95, 0.82), "title": "CHOWK SARAF JEWELLERS", "sub": "22K GOLD & HERITAGE SILVER • CHOWK", "cross": false},
	{"bg": Color(0.10, 0.46, 0.28), "bar": Color(0.96, 0.94, 0.84), "fg": Color(1.0, 0.98, 0.92), "accent": Color(1.0, 0.84, 0.25), "title": "BHOPAL DAIRY & SWEETS", "sub": "FRESH LASSI • MAWA JALEBI • RABRI", "cross": false},
	{"bg": Color(0.14, 0.26, 0.56), "bar": Color(0.96, 0.78, 0.14), "fg": Color(1.0, 0.92, 0.35), "accent": Color(1.0, 1.0, 1.0), "title": "ITWARA HARDWARE MART", "sub": "TOOLS • PIPES • ASIAN PAINTS DEALER", "cross": false},
	{"bg": Color(0.76, 0.14, 0.14), "bar": Color(0.96, 0.86, 0.25), "fg": Color(1.0, 0.98, 0.92), "accent": Color(1.0, 0.85, 0.22), "title": "PEER GATE TRADERS", "sub": "DRY FRUITS • MASALA • GENERAL MART", "cross": false},
	{"bg": Color(0.08, 0.36, 0.38), "bar": Color(0.94, 0.86, 0.68), "fg": Color(0.98, 0.95, 0.86), "accent": Color(0.98, 0.80, 0.28), "title": "JUMERATI EMPORIUM", "sub": "COTTON KURTAS • SHERWANI • FABRICS", "cross": false},
	{"bg": Color(0.96, 0.98, 0.98), "bar": Color(0.80, 0.12, 0.14), "fg": Color(0.10, 0.16, 0.24), "accent": Color(0.84, 0.12, 0.14), "title": "SULTANIA CLINIC & LAB", "sub": "DIAGNOSTICS • X-RAY • EMERGENCY", "cross": true},
	{"bg": Color(0.08, 0.14, 0.28), "bar": Color(0.10, 0.62, 0.86), "fg": Color(0.95, 0.98, 1.0), "accent": Color(0.32, 0.88, 1.0), "title": "IBRAHIMPURA MOBILE CARE", "sub": "5G PHONES • REPAIR • RECHARGE POINT", "cross": false},
	{"bg": Color(0.36, 0.10, 0.26), "bar": Color(0.92, 0.74, 0.24), "fg": Color(1.0, 0.92, 0.76), "accent": Color(1.0, 0.85, 0.25), "title": "TAJ CLOTH HOUSE", "sub": "BRIDAL SUITS & SAREES • SINCE 1978", "cross": false},
	{"bg": Color(0.16, 0.19, 0.24), "bar": Color(0.90, 0.72, 0.22), "fg": Color(0.98, 0.96, 0.90), "accent": Color(0.95, 0.78, 0.24), "title": "ROYAL BHOPAL OPTICALS", "sub": "FRAMES • LENSES • COMPUTER EYE TEST", "cross": false},
	{"bg": Color(0.18, 0.10, 0.08), "bar": Color(0.92, 0.44, 0.10), "fg": Color(1.0, 0.90, 0.66), "accent": Color(1.0, 0.62, 0.18), "title": "BISMILLAH BAKERY & KEBAB", "sub": "SHEERMAL • SHAMI KEBAB • IRANI CHAI", "cross": false},
	{"bg": Color(0.12, 0.30, 0.60), "bar": Color(0.96, 0.96, 0.96), "fg": Color(1.0, 1.0, 1.0), "accent": Color(1.0, 0.86, 0.24), "title": "LAKESIDE BOOK DEPOT", "sub": "TEXTBOOKS • COMPETITIVE • STATIONERY", "cross": false},
	{"bg": Color(0.96, 0.82, 0.16), "bar": Color(0.12, 0.36, 0.16), "fg": Color(0.10, 0.14, 0.08), "accent": Color(0.75, 0.12, 0.10), "title": "AZAD MARKET MANDI", "sub": "WHOLESALE GRAIN • PULSES • SPICES", "cross": false},
	{"bg": Color(0.56, 0.34, 0.14), "bar": Color(0.92, 0.76, 0.28), "fg": Color(1.0, 0.94, 0.78), "accent": Color(1.0, 0.84, 0.28), "title": "PEETAL NAGRI BRASSWARE", "sub": "COPPER • KALAI • POOJA UTENSILS", "cross": false},
	{"bg": Color(0.08, 0.34, 0.46), "bar": Color(0.16, 0.72, 0.62), "fg": Color(0.96, 0.99, 1.0), "accent": Color(1.0, 0.88, 0.30), "title": "KAMLA PARK CAFE", "sub": "UPPER LAKE VIEW • FRESH MANGO SHAKE", "cross": false},
]

func _init() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL_W * 4, CELL_H * 4)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)

	var canvas := Control.new()
	canvas.size = Vector2(vp.size)
	canvas.draw.connect(func():
		var f := ThemeDB.fallback_font
		for idx in SIGNS.size():
			var col_i: int = idx % 4
			var row_i: int = idx / 4
			var origin := Vector2(float(col_i * CELL_W), float(row_i * CELL_H))
			var s: Dictionary = SIGNS[idx]
			var bg: Color = s["bg"]
			var bar: Color = s["bar"]
			var fg: Color = s["fg"]
			var acc: Color = s["accent"]
			canvas.draw_rect(Rect2(origin, Vector2(CELL_W, CELL_H)), bg)
			canvas.draw_rect(Rect2(origin + Vector2(6, 6), Vector2(CELL_W - 12, CELL_H - 12)), bar, false, 4.0)
			canvas.draw_rect(Rect2(origin + Vector2(6, CELL_H - 36), Vector2(CELL_W - 12, 30)), bar)
			if bool(s["cross"]):
				var cx: float = origin.x + 42.0
				var cy: float = origin.y + 46.0
				canvas.draw_rect(Rect2(cx - 18.0, cy - 6.0, 36.0, 12.0), acc)
				canvas.draw_rect(Rect2(cx - 6.0, cy - 18.0, 12.0, 36.0), acc)
			var title_x: float = origin.x + (74.0 if bool(s["cross"]) else 20.0)
			var title_w: float = CELL_W - (90.0 if bool(s["cross"]) else 40.0)
			var t_str: String = String(s["title"])
			var t_fs: int = 30
			while f.get_string_size(t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs).x > title_w and t_fs > 16:
				t_fs -= 2
			canvas.draw_string(f, Vector2(title_x, origin.y + 56.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, fg)
			var sub_str: String = String(s["sub"])
			var sub_col: Color = Color(0.08, 0.12, 0.18) if bar.get_luminance() > 0.45 else Color(0.98, 0.96, 0.90)
			canvas.draw_string(f, Vector2(origin.x + 20.0, origin.y + CELL_H - 15.0), sub_str, HORIZONTAL_ALIGNMENT_LEFT, CELL_W - 40.0, 15, sub_col)
	)
	vp.add_child(canvas)
	canvas.queue_redraw()
	for _i in range(4):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/textures"))
	img.save_png(OUT_PATH)
	print("SIGNS baked: %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])
	quit(0)
