extends Node
class_name UITheme

# Bhopal Royale design system — one place to tune the whole app's look.
#
# Principles: dark glass surfaces separated by depth (fill + soft shadow),
# not by bright outlines; hairline (1 px, low-alpha) edges only; gold is the
# brand accent and is reserved for the primary action, selection and key
# values; everything else is calm neutral. Text gets a soft shadow instead of
# a hard outline so it stays readable over the 3D world without looking heavy.

# ---- palette ----
const COL_FIRE := Color(0.93, 0.33, 0.27)
const COL_UTILITY := Color(0.38, 0.66, 0.93)
const COL_HEAL := Color(0.30, 0.80, 0.50)
const COL_THROW := Color(0.95, 0.62, 0.20)
const COL_GOLD := Color(0.96, 0.75, 0.29)
const COL_NEUTRAL := Color(0.78, 0.82, 0.88)
const COL_DANGER := Color(0.93, 0.33, 0.33)

const PANEL_BG := Color(0.055, 0.068, 0.095, 0.90)    # main surfaces
const SURFACE_RAISED := Color(0.105, 0.125, 0.165, 0.80) # cards / rows inside a panel
const CONTROL_BG := Color(0.13, 0.15, 0.20, 0.86)      # neutral buttons
const FIELD_BG := Color(1, 1, 1, 0.055)                # text inputs
const HAIRLINE := Color(1, 1, 1, 0.075)
const TEXT := Color(0.93, 0.95, 0.98)
const TEXT_MUTED := Color(0.60, 0.66, 0.74)
const TEXT_ON_GOLD := Color(0.10, 0.08, 0.03)

static func _hairline(sb: StyleBoxFlat, col: Color = HAIRLINE, w: int = 1) -> void:
	sb.border_width_left = w
	sb.border_width_top = w
	sb.border_width_right = w
	sb.border_width_bottom = w
	sb.border_color = col

static func _is_gold(c: Color) -> bool:
	return c.is_equal_approx(COL_GOLD)

static func _is_neutral(c: Color) -> bool:
	return c.is_equal_approx(COL_NEUTRAL) or c.is_equal_approx(COL_UTILITY)

# Text colour that goes with an accent on a dark control.
static func accent_text(accent: Color) -> Color:
	if _is_neutral(accent):
		return TEXT
	return accent.lightened(0.18)

# ---- buttons ----
# Secondary / HUD button: a solid dark-glass fill gently tinted by the accent,
# hairline edge. Gold-accented buttons read as "selected / emphasised".
static func button_style(accent: Color, pressed_state: bool = false, disabled: bool = false, corner: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var tint := 0.0 if _is_neutral(accent) else (0.16 if _is_gold(accent) else 0.12)
	if pressed_state:
		tint += 0.22
	sb.bg_color = CONTROL_BG.lerp(Color(accent, 1.0), tint)
	sb.bg_color.a = 0.45 if disabled else CONTROL_BG.a
	sb.set_corner_radius_all(corner)
	var edge := HAIRLINE if _is_neutral(accent) else Color(accent, 0.42 if _is_gold(accent) else 0.30)
	if pressed_state:
		edge = Color(accent, 0.7)
	if disabled:
		edge.a *= 0.5
	_hairline(sb, edge)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.anti_aliasing_size = 0.8
	return sb

static func apply_action_button(btn: Button, accent: Color, corner: int = 18, font_size: int = 13) -> void:
	# HUD code calls this every frame to show toggle state. Re-applying 11 theme
	# overrides forces a theme/layout recompute each time, which cost ~40ms/tick
	# on mobile — so skip when the style is already the one requested.
	var style_key := "%s|%d|%d" % [accent.to_html(), corner, font_size]
	if btn.get_meta("_ui_style_key", "") == style_key:
		return
	btn.set_meta("_ui_style_key", style_key)
	btn.add_theme_stylebox_override("normal", button_style(accent, false, false, corner))
	var hover := button_style(accent, false, false, corner)
	hover.bg_color = hover.bg_color.lightened(0.08)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", button_style(accent, true, false, corner))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("disabled", button_style(accent, false, true, corner))
	var fc := accent_text(accent)
	btn.add_theme_color_override("font_color", fc)
	btn.add_theme_color_override("font_hover_color", fc.lightened(0.15))
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(fc, 0.38))
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	btn.add_theme_constant_override("outline_size", 2)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.clip_text = true

# In-match HUD button: same language, but see-through glass so the world stays
# visible, with a slightly brighter hairline for definition over busy scenes.
static func apply_hud_button(btn: Button, accent: Color, corner: int = 18, font_size: int = 13) -> void:
	var style_key := "hud|%s|%d|%d" % [accent.to_html(), corner, font_size]
	if btn.get_meta("_ui_style_key", "") == style_key:
		return
	apply_action_button(btn, accent, corner, font_size)
	btn.set_meta("_ui_style_key", style_key)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := (btn.get_theme_stylebox(st) as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.bg_color.a = 0.62 if st == "pressed" else 0.42
		if _is_neutral(accent):
			sb.border_color = Color(1, 1, 1, 0.22)
		else:
			sb.border_color.a = maxf(sb.border_color.a, 0.55)
		sb.shadow_size = 0
		btn.add_theme_stylebox_override(st, sb)

# Primary call to action (START MATCH, LOG IN, HOST…): solid gold, dark text.
static func primary_style(corner: int, state: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = [COL_GOLD, COL_GOLD.lightened(0.10), COL_GOLD.darkened(0.14), Color(COL_GOLD.darkened(0.45), 0.6)][state]
	sb.set_corner_radius_all(corner)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 3)
	sb.shadow_color = Color(COL_GOLD.darkened(0.6), 0.45)
	sb.anti_aliasing_size = 0.8
	return sb

static func apply_primary_button(btn: Button, corner: int = 10, font_size: int = 14) -> void:
	var style_key := "primary|%d|%d" % [corner, font_size]
	if btn.get_meta("_ui_style_key", "") == style_key:
		return
	btn.set_meta("_ui_style_key", style_key)
	btn.add_theme_stylebox_override("normal", primary_style(corner, 0))
	btn.add_theme_stylebox_override("hover", primary_style(corner, 1))
	btn.add_theme_stylebox_override("pressed", primary_style(corner, 2))
	btn.add_theme_stylebox_override("disabled", primary_style(corner, 3))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		btn.add_theme_color_override(k, TEXT_ON_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(TEXT_ON_GOLD, 0.5))
	btn.add_theme_constant_override("outline_size", 0)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.clip_text = true

# ---- surfaces ----
# Main panel. `border_accent` is kept for call compatibility; panels no
# longer wear coloured borders — depth comes from fill + shadow.
static func panel_style(border_accent: Color = COL_GOLD, corner: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.set_corner_radius_all(corner)
	_hairline(sb)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 6)
	sb.shadow_color = Color(0, 0, 0, 0.38)
	sb.anti_aliasing_size = 0.8
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb

static func apply_panel(panel: PanelContainer, border_accent: Color = COL_GOLD, corner: int = 16) -> void:
	panel.add_theme_stylebox_override("panel", panel_style(border_accent, corner))

# Compact panel for lobby side widgets (tighter padding).
static func apply_compact_panel(panel: PanelContainer, corner: int = 12, pad: int = 14) -> void:
	var sb := panel_style(COL_GOLD, corner)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad - 4
	sb.content_margin_bottom = pad - 2
	panel.add_theme_stylebox_override("panel", sb)

# A card/row inside a panel. Selected cards get a quiet gold tint + edge.
static func card_style(selected: bool = false, corner: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = SURFACE_RAISED.lerp(Color(COL_GOLD, SURFACE_RAISED.a), 0.12) if selected else SURFACE_RAISED
	sb.set_corner_radius_all(corner)
	_hairline(sb, Color(COL_GOLD, 0.55) if selected else Color(1, 1, 1, 0.05))
	sb.anti_aliasing_size = 0.8
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

static func apply_card(panel: PanelContainer, selected: bool = false, corner: int = 12) -> void:
	panel.add_theme_stylebox_override("panel", card_style(selected, corner))

static func style_progress_bar(bar: ProgressBar, fill_color: Color, corner: int = 8) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.set_corner_radius_all(corner)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_color
	fg.set_corner_radius_all(corner)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.show_percentage = false

# ---- text ----
static func _soft_shadow(label: Control) -> void:
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)

# Brand-accent text: titles, names, key values.
static func apply_gold_text(label: Control) -> void:
	label.add_theme_color_override("font_color", COL_GOLD)
	_soft_shadow(label)

# Small muted caption heading a section ("PLAY WITH FRIENDS").
static func apply_section_title(label: Control, size: int = 11) -> void:
	label.add_theme_color_override("font_color", TEXT_MUTED)
	label.add_theme_font_size_override("font_size", size)
	_soft_shadow(label)

# ---- app-wide defaults (inputs, tabs, sliders, scrollbars, plain buttons) ----
static func make_theme() -> Theme:
	var t := Theme.new()
	# Text inputs: soft filled field, gold hairline when focused.
	var le := StyleBoxFlat.new()
	le.bg_color = FIELD_BG
	le.set_corner_radius_all(8)
	_hairline(le, Color(1, 1, 1, 0.06))
	le.content_margin_left = 12
	le.content_margin_right = 12
	le.content_margin_top = 6
	le.content_margin_bottom = 6
	var le_focus := le.duplicate() as StyleBoxFlat
	le_focus.draw_center = false
	le_focus.border_color = Color(COL_GOLD, 0.65)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_stylebox("read_only", "LineEdit", le)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXT_MUTED, 0.75))
	t.set_color("caret_color", "LineEdit", COL_GOLD)
	t.set_color("selection_color", "LineEdit", Color(COL_GOLD, 0.30))
	# Plain buttons (anything not explicitly styled) look like neutral controls.
	t.set_stylebox("normal", "Button", button_style(COL_NEUTRAL, false, false, 8))
	var bh := button_style(COL_NEUTRAL, false, false, 8)
	bh.bg_color = bh.bg_color.lightened(0.08)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", button_style(COL_GOLD, true, false, 8))
	t.set_stylebox("disabled", "Button", button_style(COL_NEUTRAL, false, true, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	# Tabs: selected tab is a raised chip, the rest are quiet text.
	var tab_sel := StyleBoxFlat.new()
	tab_sel.bg_color = Color(1, 1, 1, 0.09)
	tab_sel.set_corner_radius_all(8)
	tab_sel.border_width_bottom = 2
	tab_sel.border_color = COL_GOLD
	tab_sel.content_margin_left = 14
	tab_sel.content_margin_right = 14
	tab_sel.content_margin_top = 6
	tab_sel.content_margin_bottom = 6
	var tab_off := tab_sel.duplicate() as StyleBoxFlat
	tab_off.bg_color = Color(0, 0, 0, 0)
	tab_off.border_width_bottom = 0
	var tab_hover := tab_off.duplicate() as StyleBoxFlat
	tab_hover.bg_color = Color(1, 1, 1, 0.05)
	for cls in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", cls, tab_sel)
		t.set_stylebox("tab_unselected", cls, tab_off)
		t.set_stylebox("tab_hovered", cls, tab_hover)
		t.set_color("font_selected_color", cls, TEXT)
		t.set_color("font_unselected_color", cls, TEXT_MUTED)
		t.set_color("font_hovered_color", cls, TEXT)
	var tc_panel := StyleBoxFlat.new()
	tc_panel.bg_color = Color(1, 1, 1, 0.03)
	tc_panel.set_corner_radius_all(10)
	tc_panel.content_margin_left = 10
	tc_panel.content_margin_right = 10
	tc_panel.content_margin_top = 10
	tc_panel.content_margin_bottom = 10
	t.set_stylebox("panel", "TabContainer", tc_panel)
	# Sliders: thin track, gold progress.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = COL_GOLD
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	# Scrollbars: slim, unobtrusive.
	var sc_bg := StyleBoxFlat.new()
	sc_bg.bg_color = Color(1, 1, 1, 0.03)
	sc_bg.set_corner_radius_all(3)
	sc_bg.content_margin_left = 3
	sc_bg.content_margin_right = 3
	var sc_grab := StyleBoxFlat.new()
	sc_grab.bg_color = Color(1, 1, 1, 0.18)
	sc_grab.set_corner_radius_all(3)
	var sc_hi := sc_grab.duplicate() as StyleBoxFlat
	sc_hi.bg_color = Color(1, 1, 1, 0.30)
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, sc_bg)
		t.set_stylebox("grabber", cls, sc_grab)
		t.set_stylebox("grabber_highlight", cls, sc_hi)
		t.set_stylebox("grabber_pressed", cls, sc_hi)
	t.set_color("font_color", "Label", TEXT)
	return t

# Install the defaults for every control in the app (call once). Merged into
# the engine's default theme because a theme set on a Window does not reach
# controls living under CanvasLayers (all of our menus and HUD).
static var _installed := false
static func install(_win: Window = null) -> void:
	if _installed:
		return
	_installed = true
	ThemeDB.get_default_theme().merge_with(make_theme())
