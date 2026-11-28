extends CanvasLayer
class_name MatchResults

# End-of-match score screen (win or loss), then an automatic return to the
# lobby after RETURN_SECONDS (or immediately via LOBBY NOW).
# GameManager fills `data` and calls show_results(); when the countdown ends
# it calls back GameManager.return_to_lobby_now().

const RETURN_SECONDS := 8.0
const COUNT_UP_TIME := 0.9

var data: Dictionary = {}
var game_manager: Node = null

var _root: Control
var _card_values: Array = []   # [Label, target value, format]
var _xp_bar: ProgressBar
var _xp_from := 0.0
var _xp_to := 0.0
var _ring: Control
var _countdown_lbl: Label
var _t := 0.0
var _left := RETURN_SECONDS
var _done := false

func show_results(d: Dictionary, gm: Node) -> void:
	data = d
	game_manager = gm

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	var won: bool = data.get("won", false)
	var accent: Color = UITheme.COL_GOLD if won else UITheme.COL_DANGER

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.modulate.a = 0.0
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.05, 0.96) # hide the match HUD underneath
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	# Accent band behind the title
	var band := ColorRect.new()
	band.color = Color(accent.r, accent.g, accent.b, 0.10)
	band.anchor_right = 1.0
	band.offset_top = 30.0
	band.offset_bottom = 150.0
	_root.add_child(band)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 24)
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	# ---- header ----
	var kicker := _label("MATCH COMPLETE  •  %s  •  SOLO" % str(data.get("map_name", "BHOPAL ROYALE")), 13, Color(0.62, 0.78, 0.95))
	col.add_child(kicker)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	col.add_child(head)
	var title := _label("BHOPAL CHAMPION" if won else "ELIMINATED", 46, accent)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var place_box := VBoxContainer.new()
	place_box.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(place_box)
	var place := _label("#%d" % int(data.get("placement", 0)), 46, Color.WHITE)
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place_box.add_child(place)
	var of_lbl := _label("OF %d FIGHTERS" % int(data.get("total", 0)), 12, Color(0.7, 0.78, 0.9))
	of_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place_box.add_child(of_lbl)
	var sub := _label(str(data.get("tagline", "")), 15, Color(0.88, 0.92, 1.0, 0.9))
	col.add_child(sub)

	# ---- stat cards ----
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	_card(grid, "KILLS", float(data.get("kills", 0)), "%d", UITheme.COL_FIRE)
	_card(grid, "DAMAGE", float(data.get("damage", 0.0)), "%d", UITheme.COL_THROW)
	_card(grid, "SURVIVED", float(data.get("time", 0.0)), "time", UITheme.COL_UTILITY)
	_card(grid, "HEADSHOTS", float(data.get("headshots", 0)), "%d", UITheme.COL_GOLD)
	_card(grid, "LONGEST KILL", float(data.get("longest", 0.0)), "%dm", UITheme.COL_NEUTRAL)
	_card(grid, "SURVIVAL BONUS", float(data.get("bonus", 0)), "+%d", UITheme.COL_HEAL)

	# ---- XP panel ----
	var xp_panel := PanelContainer.new()
	UITheme.apply_panel(xp_panel, UITheme.COL_HEAL, 12)
	col.add_child(xp_panel)
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 22)
	xp_panel.add_child(xp_row)
	var xp_left := VBoxContainer.new()
	xp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_row.add_child(xp_left)
	var lvl_line := "LEVEL %d" % int(data.get("level", 1))
	if data.get("leveled_up", false):
		lvl_line += "   ▲ LEVEL UP!"
	xp_left.add_child(_label(lvl_line, 18, UITheme.COL_GOLD if data.get("leveled_up", false) else Color.WHITE))
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 14)
	_xp_bar.max_value = 1.0
	_xp_bar.step = 0.001
	UITheme.style_progress_bar(_xp_bar, UITheme.COL_HEAL, 7)
	xp_left.add_child(_xp_bar)
	_xp_from = float(data.get("xp_from", 0.0))
	_xp_to = float(data.get("xp_to", 0.0))
	_xp_bar.value = _xp_from
	xp_left.add_child(_label("%d / %d XP to next level" % [int(data.get("xp_now", 0)), int(data.get("xp_need", 500))], 12, Color(0.72, 0.8, 0.9)))
	var xp_right := VBoxContainer.new()
	xp_row.add_child(xp_right)
	xp_right.add_child(_label("+%d XP" % int(data.get("xp_gain", 0)), 26, UITheme.COL_HEAL))
	var bd := "Match 50  •  Kills %d  •  %s" % [int(data.get("kills", 0)) * 25, "Victory 200" if won else "Victory 0"]
	xp_right.add_child(_label(bd, 11, Color(0.7, 0.8, 0.9)))

	# ---- footer: countdown + button ----
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 16)
	col.add_child(foot)
	_ring = Control.new()
	_ring.custom_minimum_size = Vector2(46, 46)
	_ring.draw.connect(_draw_ring)
	foot.add_child(_ring)
	_countdown_lbl = _label("", 15, Color(0.86, 0.92, 1.0))
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_countdown_lbl)
	var btn := Button.new()
	btn.text = "LOBBY NOW  ▸"
	btn.custom_minimum_size = Vector2(220, 54)
	UITheme.apply_action_button(btn, UITheme.COL_GOLD, 12, 18)
	btn.pressed.connect(_go)
	foot.add_child(btn)

	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.35)

func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _card(parent: Control, title: String, value: float, fmt: String, col: Color) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(150, 92)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_panel(p, col, 12)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(_label(title, 11, Color(0.72, 0.8, 0.92)))
	var val := _label("0", 28, Color.WHITE)
	v.add_child(val)
	_card_values.append([val, value, fmt])

func _fmt(v: float, fmt: String) -> String:
	if fmt == "time":
		var s := int(v)
		return "%d:%02d" % [s / 60, s % 60]
	return fmt % int(round(v))

func _draw_ring() -> void:
	var c := _ring.size * 0.5
	var r := minf(c.x, c.y) - 3.0
	_ring.draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.15), 4.0)
	var frac := clampf(_left / RETURN_SECONDS, 0.0, 1.0)
	_ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, UITheme.COL_GOLD, 4.0)
	var txt := str(int(ceil(_left)))
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_ring.draw_string(font, Vector2(c.x - w * 0.5, c.y + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var k := clampf((_t - 0.3) / COUNT_UP_TIME, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	for cv in _card_values:
		(cv[0] as Label).text = _fmt(float(cv[1]) * ease_k, cv[2])
	if _xp_bar:
		var xk := clampf((_t - 0.8) / 1.0, 0.0, 1.0)
		_xp_bar.value = lerpf(_xp_from, _xp_to, 1.0 - pow(1.0 - xk, 2.0))
	_left = maxf(0.0, RETURN_SECONDS - _t)
	var txt := "RETURNING TO LOBBY IN %ds" % int(ceil(_left))
	if _countdown_lbl.text != txt:
		_countdown_lbl.text = txt
	_ring.queue_redraw()
	if _left <= 0.0:
		_go()

func _go() -> void:
	if _done:
		return
	_done = true
	if game_manager and game_manager.has_method("return_to_lobby_now"):
		game_manager.return_to_lobby_now()
