extends RefCounted
class_name SettingsManager

# Static-only helper: no autoload, no project.godot edits needed. Any script
# reaches it as `SettingsManager.xxx` once this file exists in res://scripts/.

const SAVE_PATH := "user://settings.cfg"

const REBINDABLE_ACTIONS: Array = [
	"move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "walk",
	"crouch", "sit", "prone", "lean_left", "lean_right", "interact", "reload", "fire_mode",
	"holster", "use_medkit", "use_bandage", "use_boost", "throw_grenade", "cycle_throwable",
	"toggle_inventory", "toggle_map", "headlight", "freelook", "auto_run"
]

# ---------- controls & sensitivity ----------
static var look_sensitivity: float = 0.003
static var ads_sensitivity_mult: float = 0.7
static var scoped_sensitivity_mult: float = 0.5
static var gyro_enabled: bool = true
static var gyro_ads_only: bool = false
static var gyro_sensitivity: float = 2.0
static var aim_assist: bool = true
static var invert_y: bool = false
static var camera_fov: float = 75.0
static var ads_hold_mode: bool = true
static var lean_hold_mode: bool = true
static var auto_run: bool = false
static var auto_pickup: bool = true
static var touch_hud_scale: float = 1.0
static var touch_hud_opacity: float = 1.0

# ---------- graphics ----------
static var quality_preset: String = "balanced"
static var render_scale: float = 0.85
static var dynamic_shadows: bool = true
static var draw_distance: float = 400.0
static var msaa_enabled: bool = false
static var show_fps: bool = false

# ---------- keybinds ----------
static var custom_keybinds: Dictionary = {}
static var _default_binds: Dictionary = {}
static var _settings_version: int = 2
static var _defaults_captured: bool = false
static var _settings_loaded: bool = false

static var _fps_layer: CanvasLayer = null
static var _fps_label: Label = null

# ================= persistence =================

static func ensure_loaded() -> void:
	if not _settings_loaded:
		load_settings()

static func load_settings() -> void:
	_capture_defaults()
	_settings_loaded = true
	var cfg := ConfigFile.new()
	var err: int = cfg.load(SAVE_PATH)
	if err != OK:
		return

	var saved_ver: int = int(cfg.get_value("controls", "settings_version", 1))
	look_sensitivity = float(cfg.get_value("controls", "look_sensitivity", look_sensitivity))
	ads_sensitivity_mult = float(cfg.get_value("controls", "ads_sensitivity_mult", ads_sensitivity_mult))
	scoped_sensitivity_mult = float(cfg.get_value("controls", "scoped_sensitivity_mult", scoped_sensitivity_mult))
	if saved_ver >= _settings_version:
		gyro_enabled = bool(cfg.get_value("controls", "gyro_enabled", gyro_enabled))
	else:
		# Upgrade older configs that defaulted gyro_enabled to false
		gyro_enabled = true
	gyro_ads_only = bool(cfg.get_value("controls", "gyro_ads_only", gyro_ads_only))
	gyro_sensitivity = float(cfg.get_value("controls", "gyro_sensitivity", gyro_sensitivity))
	aim_assist = bool(cfg.get_value("controls", "aim_assist", aim_assist))
	invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
	camera_fov = float(cfg.get_value("controls", "camera_fov", camera_fov))
	ads_hold_mode = bool(cfg.get_value("controls", "ads_hold_mode", ads_hold_mode))
	lean_hold_mode = bool(cfg.get_value("controls", "lean_hold_mode", lean_hold_mode))
	auto_run = bool(cfg.get_value("controls", "auto_run", auto_run))
	auto_pickup = bool(cfg.get_value("controls", "auto_pickup", auto_pickup))
	touch_hud_scale = float(cfg.get_value("controls", "touch_hud_scale", touch_hud_scale))
	touch_hud_opacity = float(cfg.get_value("controls", "touch_hud_opacity", touch_hud_opacity))

	quality_preset = String(cfg.get_value("graphics", "quality_preset", quality_preset))
	render_scale = float(cfg.get_value("graphics", "render_scale", render_scale))
	dynamic_shadows = bool(cfg.get_value("graphics", "dynamic_shadows", dynamic_shadows))
	draw_distance = float(cfg.get_value("graphics", "draw_distance", draw_distance))
	if quality_preset == "low" and draw_distance < 240.0:
		draw_distance = 240.0 # older saves used 180 m
	msaa_enabled = bool(cfg.get_value("graphics", "msaa_enabled", msaa_enabled))
	show_fps = bool(cfg.get_value("graphics", "show_fps", show_fps))

	var kb = cfg.get_value("keybinds", "custom", {})
	if kb is Dictionary:
		custom_keybinds = kb
	_apply_keybinds_to_inputmap()
	if saved_ver < _settings_version:
		save_settings()

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "settings_version", _settings_version)
	cfg.set_value("controls", "look_sensitivity", look_sensitivity)
	cfg.set_value("controls", "ads_sensitivity_mult", ads_sensitivity_mult)
	cfg.set_value("controls", "scoped_sensitivity_mult", scoped_sensitivity_mult)
	cfg.set_value("controls", "gyro_enabled", gyro_enabled)
	cfg.set_value("controls", "gyro_ads_only", gyro_ads_only)
	cfg.set_value("controls", "gyro_sensitivity", gyro_sensitivity)
	cfg.set_value("controls", "aim_assist", aim_assist)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "camera_fov", camera_fov)
	cfg.set_value("controls", "ads_hold_mode", ads_hold_mode)
	cfg.set_value("controls", "lean_hold_mode", lean_hold_mode)
	cfg.set_value("controls", "auto_run", auto_run)
	cfg.set_value("controls", "auto_pickup", auto_pickup)
	cfg.set_value("controls", "touch_hud_scale", touch_hud_scale)
	cfg.set_value("controls", "touch_hud_opacity", touch_hud_opacity)

	cfg.set_value("graphics", "quality_preset", quality_preset)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "dynamic_shadows", dynamic_shadows)
	cfg.set_value("graphics", "draw_distance", draw_distance)
	cfg.set_value("graphics", "msaa_enabled", msaa_enabled)
	cfg.set_value("graphics", "show_fps", show_fps)

	cfg.set_value("keybinds", "custom", custom_keybinds)
	cfg.save(SAVE_PATH)

# ================= apply to live game =================

static func apply_to_player(player: Node) -> void:
	if not player:
		return
	player.set("mouse_sensitivity", look_sensitivity)
	player.set("gyro_enabled", gyro_enabled)
	player.set("gyro_ads_only", gyro_ads_only)
	player.set("gyro_sensitivity", gyro_sensitivity)
	player.set("aim_assist", aim_assist)
	player.set("auto_run", auto_run)
	player.set("auto_pickup", auto_pickup)
	var cur_fov: Variant = player.get("camera_default_fov")
	if cur_fov != null:
		player.set("camera_default_fov", camera_fov)
		var cam: Variant = player.get("camera")
		var is_scoped_val: Variant = player.get("is_scoped")
		if cam != null and not (is_scoped_val == true):
			cam.set("fov", camera_fov)
	var hud: Variant = player.get("_touch_hud")
	if hud != null and hud.has_method("apply_global_hud_style"):
		hud.call("apply_global_hud_style", touch_hud_scale, touch_hud_opacity)

static func apply_graphics(scene_root: Node) -> void:
	if not scene_root:
		return
	var vp: Viewport = scene_root.get_viewport()
	if vp:
		vp.scaling_3d_scale = render_scale
		vp.msaa_3d = Viewport.MSAA_4X if msaa_enabled else Viewport.MSAA_DISABLED
	var sun: Node = scene_root.get_node_or_null("DirectionalLight3D")
	if sun:
		sun.set("shadow_enabled", dynamic_shadows)
	var cam: Node = scene_root.get_node_or_null("Player/SpringArm3D/Camera3D")
	if cam:
		cam.set("far", draw_distance)
	# Haze fades fully into the sky colour right at the draw distance, so
	# geometry beyond camera.far never visibly pops in/out.
	var we: Node = scene_root.get_node_or_null("WorldEnvironment")
	if we and we.get("environment"):
		var env: Environment = we.get("environment")
		env.fog_depth_end = draw_distance * 0.95
		# Clear up to half the draw distance, then ease in (curve > 1) so
		# landmarks at 150-250 m stay readable instead of milky.
		env.fog_depth_begin = draw_distance * 0.5
		env.fog_depth_curve = 1.8
	set_show_fps(show_fps, scene_root)

static func set_quality_preset(preset: String) -> void:
	quality_preset = preset
	match preset:
		"low":
			render_scale = 0.65
			dynamic_shadows = false
			draw_distance = 240.0 # was 180: landmarks across Old Bhopal vanished in haze
			msaa_enabled = false
		"high":
			render_scale = 1.0
			dynamic_shadows = true
			draw_distance = 650.0
			msaa_enabled = true
		_:
			quality_preset = "balanced"
			render_scale = 0.85
			dynamic_shadows = true
			draw_distance = 400.0
			msaa_enabled = false
	save_settings()

static func set_show_fps(enabled: bool, scene_root: Node = null) -> void:
	show_fps = enabled
	if not enabled:
		if _fps_layer and is_instance_valid(_fps_layer):
			_fps_layer.queue_free()
		_fps_layer = null
		_fps_label = null
		return
	if _fps_label and is_instance_valid(_fps_label):
		return
	if not scene_root:
		return
	_fps_layer = CanvasLayer.new()
	_fps_layer.layer = 50
	_fps_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	scene_root.add_child(_fps_layer)
	_fps_label = Label.new()
	_fps_label.position = Vector2(12, 12)
	_fps_label.add_theme_color_override("font_color", Color(0.25, 1.0, 0.35))
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_fps_label.add_theme_constant_override("outline_size", 3)
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_layer.add_child(_fps_label)

	var label_ref: Label = _fps_label
	var timer := Timer.new()
	timer.wait_time = 0.3
	timer.autostart = true
	timer.timeout.connect(func():
		if is_instance_valid(label_ref):
			label_ref.text = "FPS: %d" % int(Engine.get_frames_per_second())
	)
	_fps_layer.add_child(timer)

# ================= keybinding =================

static func _capture_defaults() -> void:
	if _defaults_captured:
		return
	for action in REBINDABLE_ACTIONS:
		var action_name: String = String(action)
		if InputMap.has_action(action_name):
			var events: Array = InputMap.action_get_events(action_name)
			_default_binds[action_name] = events.duplicate()
	_defaults_captured = true

static func _apply_keybinds_to_inputmap() -> void:
	_capture_defaults()
	for action in custom_keybinds:
		var action_name: String = String(action)
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var ev: Variant = custom_keybinds[action_name]
		if ev is InputEvent:
			InputMap.action_erase_events(action_name)
			InputMap.action_add_event(action_name, ev)

static func rebind_action(action: String, event: InputEvent) -> void:
	_capture_defaults()
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	custom_keybinds[action] = event
	save_settings()

static func get_action_display(action: String) -> String:
	if not InputMap.has_action(action):
		return "--"
	var events: Array = InputMap.action_get_events(action)
	if events.is_empty():
		return "--"
	var first_event: InputEvent = events[0]
	return first_event.as_text()

static func reset_keybind_defaults() -> void:
	_capture_defaults()
	for action in REBINDABLE_ACTIONS:
		var action_name: String = String(action)
		if InputMap.has_action(action_name) and _default_binds.has(action_name):
			InputMap.action_erase_events(action_name)
			var defaults: Array = _default_binds[action_name]
			for e in defaults:
				InputMap.action_add_event(action_name, e)
	custom_keybinds.clear()
	save_settings()
