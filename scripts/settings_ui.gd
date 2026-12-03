extends CanvasLayer
class_name SettingsUI

var _player: Node = null
var _on_closed: Callable = Callable()
var _in_match: bool = false
var _rebind_target: String = ""
var _rebind_buttons: Dictionary = {}
var _was_paused: bool = false

func open_in_match(player: Node, on_closed: Callable = Callable()) -> void:
	_player = player
	_on_closed = on_closed
	_in_match = true
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()

func open_in_lobby(on_closed: Callable = Callable()) -> void:
	_player = null
	_on_closed = on_closed
	_in_match = false
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

func _ready() -> void:
	SettingsManager.ensure_loaded()

func _input(event: InputEvent) -> void:
	if _rebind_target == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		SettingsManager.rebind_action(_rebind_target, event)
		if _rebind_buttons.has(_rebind_target):
			var btn: Button = _rebind_buttons[_rebind_target]
			btn.text = SettingsManager.get_action_display(_rebind_target)
		_rebind_target = ""
		get_viewport().set_input_as_handled()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 540)
	UITheme.apply_panel(panel, UITheme.COL_GOLD, 16)
	center.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)

	var title := Label.new()
	title.text = "SETTINGS & CONTROLS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	UITheme.apply_gold_text(title)
	outer.add_child(title)

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 430)
	outer.add_child(tabs)

	var controls_scroll := ScrollContainer.new()
	controls_scroll.name = "Controls"
	tabs.add_child(controls_scroll)
	TouchScroll.attach(controls_scroll)
	_build_controls_tab(controls_scroll)

	var keybind_scroll := ScrollContainer.new()
	keybind_scroll.name = "Keybinds"
	tabs.add_child(keybind_scroll)
	TouchScroll.attach(keybind_scroll)
	_build_keybinds_tab(keybind_scroll)

	var graphics_scroll := ScrollContainer.new()
	graphics_scroll.name = "Graphics"
	tabs.add_child(graphics_scroll)
	TouchScroll.attach(graphics_scroll)
	_build_graphics_tab(graphics_scroll)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	outer.add_child(bottom)
	var quit_btn := Button.new()
	quit_btn.text = "QUIT GAME"
	quit_btn.custom_minimum_size = Vector2(170, 44)
	UITheme.apply_action_button(quit_btn, UITheme.COL_DANGER, 10, 14)
	quit_btn.pressed.connect(_confirm_quit)
	bottom.add_child(quit_btn)
	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_primary_button(close_btn, 10, 14)
	close_btn.pressed.connect(_close)
	bottom.add_child(close_btn)

# "Quit the game?" — only YES exits.
func _confirm_quit() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(380, 0)
	UITheme.apply_panel(box, UITheme.COL_GOLD, 14)
	(box.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.98
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	box.add_child(col)
	var q := Label.new()
	q.text = "Quit Bhopal Royale?"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 19)
	col.add_child(q)
	var sub := Label.new()
	sub.text = "Your settings and progress are saved." if not _in_match else "You'll leave the current match."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	col.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var no := Button.new()
	no.text = "NO"
	no.custom_minimum_size = Vector2(0, 44)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(no, UITheme.COL_NEUTRAL, 10, 14)
	no.pressed.connect(shade.queue_free)
	row.add_child(no)
	var yes := Button.new()
	yes.text = "YES, QUIT"
	yes.custom_minimum_size = Vector2(0, 44)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(yes, UITheme.COL_DANGER, 10, 14)
	yes.pressed.connect(func():
		SettingsManager.save_settings()
		get_tree().quit())
	row.add_child(yes)

func _close() -> void:
	SettingsManager.save_settings()
	if _in_match:
		get_tree().paused = _was_paused
		if _player and _player.has_method("refresh_input_mode"):
			_player.refresh_input_mode()
	if _on_closed.is_valid():
		_on_closed.call()
	queue_free()

# ================= controls tab =================

func _build_controls_tab(parent: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(vbox)

	_slider(vbox, "Look Sensitivity", 0.001, 0.012, SettingsManager.look_sensitivity, func(v: float) -> void:
		SettingsManager.look_sensitivity = v
		_apply_live()
	)
	_slider(vbox, "ADS Sensitivity Multiplier", 0.2, 1.5, SettingsManager.ads_sensitivity_mult, func(v: float) -> void:
		SettingsManager.ads_sensitivity_mult = v
		_apply_live()
	)
	_slider(vbox, "Scoped Sensitivity Multiplier", 0.2, 1.5, SettingsManager.scoped_sensitivity_mult, func(v: float) -> void:
		SettingsManager.scoped_sensitivity_mult = v
		_apply_live()
	)
	_slider(vbox, "Camera FOV", 60.0, 95.0, SettingsManager.camera_fov, func(v: float) -> void:
		SettingsManager.camera_fov = v
		_apply_live()
	)
	_slider(vbox, "Gyroscope Sensitivity", 0.5, 5.0, SettingsManager.gyro_sensitivity, func(v: float) -> void:
		SettingsManager.gyro_sensitivity = v
		_apply_live()
	)

	_toggle(vbox, "Gyroscope Enabled", SettingsManager.gyro_enabled, func(v: bool) -> void:
		SettingsManager.gyro_enabled = v
		_apply_live()
	)
	_toggle(vbox, "Gyro Scope-Only (off = Always)", SettingsManager.gyro_ads_only, func(v: bool) -> void:
		SettingsManager.gyro_ads_only = v
		_apply_live()
	)
	_toggle(vbox, "Aim Assist", SettingsManager.aim_assist, func(v: bool) -> void:
		SettingsManager.aim_assist = v
		_apply_live()
	)
	_toggle(vbox, "Invert Y-Axis", SettingsManager.invert_y, func(v: bool) -> void:
		SettingsManager.invert_y = v
		_apply_live()
	)
	_toggle(vbox, "Hold ADS (off = Toggle)", SettingsManager.ads_hold_mode, func(v: bool) -> void:
		SettingsManager.ads_hold_mode = v
		SettingsManager.save_settings()
	)
	_toggle(vbox, "Hold Lean Q/E (off = Toggle)", SettingsManager.lean_hold_mode, func(v: bool) -> void:
		SettingsManager.lean_hold_mode = v
		SettingsManager.save_settings()
	)
	_toggle(vbox, "Auto Pick-Up (meds, ammo, attachments, better gear)", SettingsManager.auto_pickup, func(v: bool) -> void:
		SettingsManager.auto_pickup = v
		_apply_live()
	)
	_toggle(vbox, "Auto-Run", SettingsManager.auto_run, func(v: bool) -> void:
		SettingsManager.auto_run = v
		_apply_live()
	)

	_slider(vbox, "Touch HUD Scale", 0.6, 1.4, SettingsManager.touch_hud_scale, func(v: float) -> void:
		SettingsManager.touch_hud_scale = v
		_apply_live()
	)
	_slider(vbox, "Touch HUD Opacity", 0.3, 1.0, SettingsManager.touch_hud_opacity, func(v: float) -> void:
		SettingsManager.touch_hud_opacity = v
		_apply_live()
	)
	if _in_match and _player and _player.get("_touch_hud") != null:
		var custom_btn := Button.new()
		custom_btn.text = "CUSTOMIZE ON-SCREEN CONTROLS (DRAG & RESIZE)"
		custom_btn.custom_minimum_size = Vector2(0, 42)
		UITheme.apply_action_button(custom_btn, UITheme.COL_GOLD, 12, 13)
		custom_btn.pressed.connect(func():
			var p: Node = _player
			var hud: Node = p.get("_touch_hud")
			var pause_node: Variant = p.get("_pause_layer")
			_close()
			if pause_node != null and is_instance_valid(pause_node) and p.has_method("_toggle_pause_menu"):
				p.call("_toggle_pause_menu")
			get_tree().paused = false
			if hud and is_instance_valid(hud):
				hud.visible = true
				if hud.has_method("enter_edit_mode"):
					hud.call("enter_edit_mode")
		)
		vbox.add_child(custom_btn)

func _apply_live() -> void:
	SettingsManager.save_settings()
	if _player:
		SettingsManager.apply_to_player(_player)

# ================= keybinds tab =================

func _build_keybinds_tab(parent: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(vbox)

	var hint := Label.new()
	hint.text = "Click a key, then press any key to rebind — works mid-match."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	vbox.add_child(hint)

	for action in SettingsManager.REBINDABLE_ACTIONS:
		var action_name: String = String(action)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = action_name.replace("_", " ").capitalize()
		lbl.custom_minimum_size = Vector2(220, 0)
		row.add_child(lbl)

		var key_btn := Button.new()
		key_btn.text = SettingsManager.get_action_display(action_name)
		key_btn.custom_minimum_size = Vector2(160, 34)
		key_btn.pressed.connect(func():
			_rebind_target = action_name
			key_btn.text = "Press any key..."
		)
		row.add_child(key_btn)
		_rebind_buttons[action_name] = key_btn

	var reset_btn := Button.new()
	reset_btn.text = "RESET ALL DEFAULTS"
	reset_btn.custom_minimum_size = Vector2(0, 40)
	reset_btn.pressed.connect(func():
		SettingsManager.reset_keybind_defaults()
		for action in SettingsManager.REBINDABLE_ACTIONS:
			var action_name2: String = String(action)
			if _rebind_buttons.has(action_name2):
				var b: Button = _rebind_buttons[action_name2]
				b.text = SettingsManager.get_action_display(action_name2)
	)
	vbox.add_child(reset_btn)

# ================= graphics tab =================

func _build_graphics_tab(parent: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(vbox)

	var preset_lbl := Label.new()
	preset_lbl.text = "Quality Preset"
	vbox.add_child(preset_lbl)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	vbox.add_child(preset_row)
	for preset_id in ["low", "balanced", "high"]:
		var pbtn := Button.new()
		pbtn.text = "Low (High FPS)" if preset_id == "low" else (preset_id.capitalize())
		pbtn.custom_minimum_size = Vector2(0, 40)
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var p_id: String = preset_id
		pbtn.pressed.connect(func():
			SettingsManager.set_quality_preset(p_id)
			var scene_root: Node = get_tree().current_scene
			SettingsManager.apply_graphics(scene_root)
		)
		preset_row.add_child(pbtn)

	_slider(vbox, "Render Resolution Scale", 0.65, 1.0, SettingsManager.render_scale, func(v: float) -> void:
		SettingsManager.render_scale = v
		SettingsManager.save_settings()
		SettingsManager.apply_graphics(get_tree().current_scene)
	)
	_slider(vbox, "Draw Distance (m)", 180.0, 650.0, SettingsManager.draw_distance, func(v: float) -> void:
		SettingsManager.draw_distance = v
		SettingsManager.save_settings()
		SettingsManager.apply_graphics(get_tree().current_scene)
	)
	_toggle(vbox, "Dynamic Shadows", SettingsManager.dynamic_shadows, func(v: bool) -> void:
		SettingsManager.dynamic_shadows = v
		SettingsManager.save_settings()
		SettingsManager.apply_graphics(get_tree().current_scene)
	)
	_toggle(vbox, "MSAA (Anti-Aliasing)", SettingsManager.msaa_enabled, func(v: bool) -> void:
		SettingsManager.msaa_enabled = v
		SettingsManager.save_settings()
		SettingsManager.apply_graphics(get_tree().current_scene)
	)
	_toggle(vbox, "Show FPS Counter", SettingsManager.show_fps, func(v: bool) -> void:
		SettingsManager.set_show_fps(v, get_tree().current_scene)
		SettingsManager.save_settings()
	)

# ================= shared widgets =================

func _slider(parent: Control, label_text: String, min_v: float, max_v: float, default_v: float, on_change: Callable) -> void:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var lbl := Label.new()
	lbl.text = label_text
	box.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = (max_v - min_v) / 100.0
	slider.value = default_v
	slider.custom_minimum_size = Vector2(0, 24)
	slider.value_changed.connect(func(v: float) -> void: on_change.call(v))
	box.add_child(slider)

func _toggle(parent: Control, label_text: String, default_v: bool, on_change: Callable) -> void:
	var btn := CheckButton.new()
	btn.text = label_text
	btn.button_pressed = default_v
	btn.toggled.connect(func(v: bool) -> void: on_change.call(v))
	parent.add_child(btn)
