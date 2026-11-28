extends Node
class_name UITheme

# Shared PUBG-style theme: dark glass panels, bright accent borders per action
# category, pill/circular buttons. One place to tune the whole app's look.

const COL_FIRE := Color(0.92, 0.22, 0.12)
const COL_UTILITY := Color(0.20, 0.60, 0.82)
const COL_HEAL := Color(0.24, 0.80, 0.40)
const COL_THROW := Color(0.90, 0.60, 0.08)
const COL_GOLD := Color(0.96, 0.78, 0.22)
const COL_NEUTRAL := Color(0.80, 0.84, 0.90)
const COL_DANGER := Color(0.92, 0.22, 0.22)
const PANEL_BG := Color(0.04, 0.06, 0.10, 0.88)

static func button_style(accent: Color, pressed_state: bool = false, disabled: bool = false, corner: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent.darkened(0.25) if pressed_state else Color(0.05, 0.06, 0.09, 0.55)
	sb.bg_color.a = 0.35 if disabled else (0.75 if pressed_state else 0.48)
	sb.set_corner_radius_all(corner)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = accent
	sb.border_color.a = 0.35 if disabled else 0.9
	sb.shadow_size = 3
	sb.shadow_color = Color(0, 0, 0, 0.5)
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
	btn.add_theme_stylebox_override("hover", button_style(accent.lightened(0.15), false, false, corner))
	btn.add_theme_stylebox_override("pressed", button_style(accent, true, false, corner))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("disabled", button_style(accent, false, true, corner))
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.clip_text = true

static func panel_style(border_accent: Color = COL_GOLD, corner: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.set_corner_radius_all(corner)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border_accent
	sb.border_color.a = 0.55
	sb.shadow_size = 10
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb

static func apply_panel(panel: PanelContainer, border_accent: Color = COL_GOLD, corner: int = 16) -> void:
	panel.add_theme_stylebox_override("panel", panel_style(border_accent, corner))

static func style_progress_bar(bar: ProgressBar, fill_color: Color, corner: int = 8) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.08, 0.7)
	bg.set_corner_radius_all(corner)
	bg.border_width_left = 1
	bg.border_width_top = 1
	bg.border_width_right = 1
	bg.border_width_bottom = 1
	bg.border_color = Color(1, 1, 1, 0.22)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_color
	fg.set_corner_radius_all(corner)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.show_percentage = false

static func apply_gold_text(label: Control) -> void:
	label.add_theme_color_override("font_color", COL_GOLD)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("outline_size", 3)
