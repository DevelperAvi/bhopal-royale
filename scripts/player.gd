extends CharacterBody3D
class_name Player

enum MoveState { PLANE, FREEFALL, PARACHUTE, GROUND, DRIVING }
enum Stance { STAND, CROUCH, SIT, PRONE }

const WEAPON_TABLE := {
	"assault_rifle": {
		"label": "AR", "damage": 18.0, "range": 100.0, "ammo_max": 30, "reserve_init": 60, "reserve_pack": 30,
		"pellets": 1, "spread": 0.022, "fire_cooldown": 0.105, "reload_time": 1.35,
		"recoil_v": 0.018, "recoil_h": 0.007, "auto": true
	},
	"sniper": {
		"label": "SR", "damage": 75.0, "range": 250.0, "ammo_max": 5, "reserve_init": 15, "reserve_pack": 10,
		"pellets": 1, "spread": 0.002, "fire_cooldown": 1.0, "reload_time": 1.85,
		"recoil_v": 0.055, "recoil_h": 0.012, "auto": false
	},
	"shotgun": {
		"label": "SG", "damage": 12.0, "range": 28.0, "ammo_max": 8, "reserve_init": 16, "reserve_pack": 12,
		"pellets": 7, "spread": 0.075, "fire_cooldown": 0.65, "reload_time": 1.5,
		"recoil_v": 0.042, "recoil_h": 0.015, "auto": false
	},
	"smg": {
		"label": "SMG", "damage": 14.0, "range": 45.0, "ammo_max": 35, "reserve_init": 70, "reserve_pack": 35,
		"pellets": 1, "spread": 0.035, "fire_cooldown": 0.07, "reload_time": 1.1,
		"recoil_v": 0.012, "recoil_h": 0.010, "auto": true
	},
	"dmr": {
		"label": "DMR", "damage": 42.0, "range": 160.0, "ammo_max": 10, "reserve_init": 30, "reserve_pack": 20,
		"pellets": 1, "spread": 0.008, "fire_cooldown": 0.28, "reload_time": 1.6,
		"recoil_v": 0.030, "recoil_h": 0.009, "auto": false
	},
	"pistol": {
		"label": "PST", "damage": 20.0, "range": 35.0, "ammo_max": 12, "reserve_init": 24, "reserve_pack": 12,
		"pellets": 1, "spread": 0.030, "fire_cooldown": 0.18, "reload_time": 0.9,
		"recoil_v": 0.020, "recoil_h": 0.012, "auto": false
	},
	"lmg": {
		"label": "LMG", "damage": 20.0, "range": 90.0, "ammo_max": 45, "reserve_init": 90, "reserve_pack": 45,
		"pellets": 1, "spread": 0.030, "fire_cooldown": 0.095, "reload_time": 2.1,
		"recoil_v": 0.020, "recoil_h": 0.009, "auto": true
	},
	"unarmed": {
		"label": "Fists", "damage": 22.0, "range": 2.6, "ammo_max": 0, "reserve_init": 0, "reserve_pack": 0,
		"pellets": 1, "spread": 0.0, "fire_cooldown": 0.42, "reload_time": 0.0,
		"recoil_v": 0.0, "recoil_h": 0.0, "auto": false
	}
}

const THROWABLE_TABLE := {
	"frag": {"label": "Frag"},
	"smoke": {"label": "Smoke"},
	"flashbang": {"label": "Flash"}
}
const SCOPE_FOV := {0: 55.0, 1: 38.0, 2: 22.0, 3: 12.0}

const COMPASS_DIRS := {0.0: "N", 45.0: "NE", 90.0: "E", 135.0: "SE", 180.0: "S", 225.0: "SW", 270.0: "W", 315.0: "NW"}
const RADAR_WORLD_RADIUS := 180.0
const PARACHUTE_DEPLOY_ALTITUDE := 42.0
const PARACHUTE_MAX_MANUAL_ALT := 185.0
const PARACHUTE_FORCE_LAND_TIMEOUT := 14.0
const EQUIP_DURATION := 0.35

@export var character_id: String = "nawab_e_bhopal"
@export var walk_speed: float = 5.2
@export var sprint_multiplier: float = 1.6
@export var jump_velocity: float = 4.9
@export var mouse_sensitivity: float = 0.003
@export var max_hp: float = 100.0
@export var interact_range: float = 3.8

var gravity: float = 9.8
var hp: float
var stamina: float
var max_stamina: float = 100.0
var speed_mult: float = 1.0
var accuracy_mult: float = 1.0
var hp_regen: float = 0.0
var medkits: int = 1
var bandages: int = 2
var armor: float = 0.0
var armor_capacity: float = 0.0
var helmet: float = 0.0
var helmet_capacity: float = 0.0
var throwables: Dictionary = {"frag": 0, "smoke": 0, "flashbang": 0}
var active_throwable: String = "frag"
var kills: int = 0
var display_name: String = "Player"
var last_attacker: Node = null

var move_state: int = MoveState.GROUND
var stance: int = Stance.STAND
var is_crouching: bool = false
var is_sitting: bool = false
var is_proning: bool = false
var is_walking_slow: bool = false
var is_scoped: bool = false
var auto_run: bool = false
var freelook_active: bool = false
var camera_default_fov: float = 75.0
var lean_target: float = 0.0
var lean_amount: float = 0.0
var _touch_lean: float = 0.0
var _body_yaw: float = 0.0
var _turn_shuffle_phase: float = 0.0
var _idle_time: float = 0.0
var _drive_look_idle: float = 0.0
var _cam_orbit_yaw: float = 0.0
var _cam_orbit_pitch: float = -0.15

# PUBG-style 2 Primary slots (0, 1) + Holster/Fists slot (2)
var weapon_slots: Array = ["unarmed", "unarmed", "unarmed"]
var active_slot: int = 2
var current_weapon: String = "unarmed"
var fire_mode_auto: Dictionary = {
	"assault_rifle": true, "sniper": false, "shotgun": false, "unarmed": false,
	"smg": true, "dmr": false, "pistol": false, "lmg": true
}
var ammo: Dictionary = {"assault_rifle": 0, "sniper": 0, "shotgun": 0, "smg": 0, "dmr": 0, "pistol": 0, "lmg": 0}
var reserve_ammo: Dictionary = {"assault_rifle": 0, "sniper": 0, "shotgun": 0, "smg": 0, "dmr": 0, "pistol": 0, "lmg": 0}
var weapon_scope: Dictionary = {"assault_rifle": 0, "sniper": 2, "shotgun": 0, "smg": 0, "dmr": 1, "pistol": 0, "lmg": 0}
var weapon_mag_bonus: Dictionary = {"assault_rifle": 0, "sniper": 0, "shotgun": 0, "smg": 0, "dmr": 0, "pistol": 0, "lmg": 0}

var _fire_timer: float = 0.0
var _reload_timer: float = 0.0
var _equip_timer: float = 0.0
var _fire_held: bool = false
var _single_shot_ready: bool = true
var _recoil_recover_x: float = 0.0
var _recoil_recover_y: float = 0.0
var _bloom: float = 0.0
var _footstep_timer: float = 0.0
var _anim_phase: float = 0.0
var _bob_timer: float = 0.0
var _cam_base_y: float = 1.65
var _land_dip: float = 0.0
var rig_parts: Dictionary = {}
var _weapon_nodes: Dictionary = {}
var _parachute_mesh: Node3D = null
var _freefall_time: float = 0.0
var _parachute_time: float = 0.0
var _parachute_stalled_time: float = 0.0
var _max_fall_speed_seen: float = 0.0

var current_vehicle: Node3D = null
var brake_held: bool = false

func set_brake_held(held: bool) -> void:
	brake_held = held
var _nearby_interactable: Node = null
var _touch_hud: TouchHUD = null

var _touch_move: Vector2 = Vector2.ZERO
var _auto_sprint_touch: bool = false

var gyro_enabled: bool = false
var gyro_sensitivity: float = 2.0
var _gyro_calibrated: bool = false
var _gyro_bias: Vector3 = Vector3.ZERO

var _target_fov: float = 75.0
var _sway_time: float = 0.0
var _prev_sway_pitch: float = 0.0
var _prev_sway_yaw: float = 0.0
var breath_held_time: float = 0.0
const MAX_BREATH_HOLD := 4.0

var game_manager: Node = null
var safe_zone_center: Vector3 = Vector3.ZERO
var safe_zone_radius: float = 500.0
var _heading_deg: float = 0.0
var _outside_zone: bool = false

var _gun_audio: AudioSynth
var _footstep_audio: AudioSynth
var _wind_audio: AudioSynth
var _parachute_audio: AudioSynth

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D
@onready var model_root: Node3D = $Model
@onready var hud: CanvasLayer = $HUD
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var _hud_root: Control
var _bottom_center: VBoxContainer
var _hp_bar: ProgressBar
var _armor_bar: ProgressBar
var _stamina_bar: ProgressBar
var _weapon_label: Label
var _slots_label: Label
var _alive_label: Label
var _zone_label: Label
var _prompt_label: Label
var _kill_feed_vbox: VBoxContainer
var _radar: Control
var _compass: Control
var _crosshair: Control
var _hitmarker: Control
var _scope_overlay: Control
var _hitmarker_timer: float = 0.0
var _hitmarker_headshot: bool = false
var _vignette: ColorRect
var _vignette_alpha: float = 0.0
var _zone_vignette: ColorRect
var _flash_overlay: ColorRect
var _flash_alpha: float = 0.0
var _pause_layer: CanvasLayer = null
var _inventory_ui: InventoryUI = null

func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25
	hp = max_hp
	model_root.rotation.y = PI # Rig faces +Z while Godot forward is -Z
	_apply_character_stats()
	rig_parts = Characters.build_character_rig(character_id, model_root)
	_build_weapons()
	_update_weapon_visual()
	camera_default_fov = camera.fov
	spring_arm.position = Vector3(0.55, 1.65, 0.0)
	spring_arm.spring_length = 4.0

	_gun_audio = AudioSynth.spawn(self)
	_footstep_audio = AudioSynth.spawn(self)
	_wind_audio = AudioSynth.spawn(self)
	_parachute_audio = AudioSynth.spawn(self)

	_build_hud()
	_touch_hud = TouchHUD.new()
	add_child(_touch_hud)
	_touch_hud.bind_player(self)

	game_manager = get_tree().get_first_node_in_group("game_manager")
	if game_manager:
		game_manager.register_combatant(self)
		game_manager.alive_count_changed.connect(_on_alive_count_changed)
		game_manager.safe_zone_updated.connect(_on_safe_zone_updated)
		game_manager.kill_feed.connect(_on_kill_feed)
		game_manager.plane_spawned.connect(_on_plane_spawned)
		var info: Dictionary = game_manager.get_safe_zone_info()
		safe_zone_center = info["center"]
		safe_zone_radius = info["radius"]
		if game_manager.plane or not game_manager.match_started:
			_enter_plane_state()
		else:
			await get_tree().physics_frame
			global_position = game_manager.get_random_safe_spawn(true)
			move_state = MoveState.GROUND
	else:
		move_state = MoveState.GROUND

	refresh_input_mode()

func _on_plane_spawned(_p: Node3D) -> void:
	_enter_plane_state()

func on_match_started() -> void:
	if game_manager and game_manager.plane:
		_enter_plane_state()

func set_character(id: String) -> void:
	character_id = id
	_apply_character_stats()
	rig_parts = Characters.build_character_rig(character_id, model_root)
	_build_weapons()
	_update_weapon_visual()

func refresh_input_mode() -> void:
	var touch_on := _is_touch_device() or (_touch_hud != null and _touch_hud.visible)
	if touch_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _is_touch_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()

func _apply_character_stats() -> void:
	var data := Characters.get_data(character_id)
	display_name = data["display_name"]
	walk_speed = data["base_speed"]
	jump_velocity = data["base_jump"]
	max_stamina = data["base_stamina"]
	stamina = max_stamina
	hp_regen = data["base_hp_regen"]
	speed_mult = 1.0
	accuracy_mult = 1.0
	match data["perk"]:
		"speed":
			speed_mult = 1.0 + data["perk_value"]
		"accuracy":
			accuracy_mult = 1.0 + data["perk_value"]
		"jump_stamina":
			pass

func _enter_plane_state() -> void:
	move_state = MoveState.PLANE
	velocity = Vector3.ZERO
	model_root.visible = false
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	spring_arm.position = Vector3(0.0, 2.5, 0.0)
	spring_arm.rotation = Vector3(-0.35, 0.0, 0.0)
	spring_arm.spring_length = 12.0
	if game_manager and game_manager.plane:
		global_position = game_manager.plane.global_position
		rotation.y = game_manager.plane.rotation.y

func is_airborne_immune() -> bool:
	return move_state == MoveState.PLANE or move_state == MoveState.FREEFALL or move_state == MoveState.PARACHUTE

# ---------- weapons ----------

func _build_weapons() -> void:
	_weapon_nodes = Characters.build_weapon_set(rig_parts["weapon_mount"])

func _update_weapon_visual() -> void:
	for key in _weapon_nodes:
		if is_instance_valid(_weapon_nodes[key]):
			_weapon_nodes[key].visible = (key == current_weapon)

func _muzzle_world_position() -> Vector3:
	var node = _weapon_nodes.get(current_weapon)
	if node and is_instance_valid(node):
		var mp = node.get_node_or_null("MuzzlePoint")
		if mp:
			return mp.global_position
	return global_position + Vector3(0, 1.35, 0) + (-global_transform.basis.z * 0.5)

# ---------- hud ----------

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hud_root)

	_vignette = ColorRect.new()
	_vignette.color = Color(0.75, 0.05, 0.05, 0.0)
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_vignette)

	_zone_vignette = ColorRect.new()
	_zone_vignette.color = Color(0.1, 0.65, 1.0, 0.0)
	_zone_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zone_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_zone_vignette)

	# Top-Left: Alive / Kills / Zone Timer / Kill Feed
	var top_left := VBoxContainer.new()
	top_left.anchor_left = 0.0
	top_left.anchor_top = 0.0
	top_left.anchor_right = 0.0
	top_left.anchor_bottom = 0.0
	top_left.offset_left = 20.0
	top_left.offset_top = 18.0
	top_left.offset_right = 340.0
	top_left.offset_bottom = 240.0
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_left)

	_alive_label = Label.new()
	_alive_label.text = "Alive: 20 | Kills: 0"
	_alive_label.add_theme_font_size_override("font_size", 18)
	_alive_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_alive_label.add_theme_constant_override("outline_size", 3)
	top_left.add_child(_alive_label)

	_zone_label = Label.new()
	_zone_label.text = "Safe Zone: 65s"
	_zone_label.add_theme_font_size_override("font_size", 14)
	_zone_label.add_theme_color_override("font_color", Color(0.5, 0.92, 1.0))
	_zone_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_zone_label.add_theme_constant_override("outline_size", 2)
	top_left.add_child(_zone_label)

	_kill_feed_vbox = VBoxContainer.new()
	_kill_feed_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(_kill_feed_vbox)

	# Top-Center: Compass
	_compass = Control.new()
	_compass.anchor_left = 0.5
	_compass.anchor_top = 0.0
	_compass.anchor_right = 0.5
	_compass.anchor_bottom = 0.0
	_compass.offset_left = -150.0
	_compass.offset_top = 14.0
	_compass.offset_right = 150.0
	_compass.offset_bottom = 42.0
	_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass.draw.connect(_draw_compass)
	_hud_root.add_child(_compass)

	# Top-Right: Radar
	_radar = Control.new()
	_radar.anchor_left = 1.0
	_radar.anchor_top = 0.0
	_radar.anchor_right = 1.0
	_radar.anchor_bottom = 0.0
	_radar.offset_left = -164.0
	_radar.offset_top = 18.0
	_radar.offset_right = -20.0
	_radar.offset_bottom = 162.0
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar.draw.connect(_draw_radar)
	_hud_root.add_child(_radar)

	# Bottom-Center: Context prompt + HP / Armor / Stamina + Weapon status
	_bottom_center = VBoxContainer.new()
	_bottom_center.anchor_left = 0.5
	_bottom_center.anchor_top = 1.0
	_bottom_center.anchor_right = 0.5
	_bottom_center.anchor_bottom = 1.0
	_bottom_center.offset_left = -180.0
	_bottom_center.offset_top = -170.0
	_bottom_center.offset_right = 180.0
	_bottom_center.offset_bottom = -20.0
	_bottom_center.alignment = BoxContainer.ALIGNMENT_END
	_bottom_center.add_theme_constant_override("separation", 4)
	_bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_bottom_center)

	_prompt_label = Label.new()
	_prompt_label.text = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt_label.add_theme_constant_override("outline_size", 3)
	_bottom_center.add_child(_prompt_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_bar.custom_minimum_size = Vector2(320, 18)
	UITheme.style_progress_bar(_hp_bar, UITheme.COL_HEAL, 8)
	_bottom_center.add_child(_hp_bar)

	_armor_bar = ProgressBar.new()
	_armor_bar.max_value = 100.0
	_armor_bar.value = armor
	_armor_bar.custom_minimum_size = Vector2(320, 12)
	UITheme.style_progress_bar(_armor_bar, UITheme.COL_UTILITY, 6)
	_bottom_center.add_child(_armor_bar)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.max_value = max_stamina
	_stamina_bar.value = stamina
	_stamina_bar.custom_minimum_size = Vector2(320, 8)
	UITheme.style_progress_bar(_stamina_bar, UITheme.COL_GOLD, 4)
	_bottom_center.add_child(_stamina_bar)

	_weapon_label = Label.new()
	_weapon_label.text = "Fists | Medkits: 1 | Armor: 0"
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_weapon_label.add_theme_constant_override("outline_size", 2)
	_bottom_center.add_child(_weapon_label)

	_slots_label = Label.new()
	_slots_label.text = "[1] Empty   [2] Empty   [X] Fists"
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_label.add_theme_font_size_override("font_size", 13)
	_slots_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))
	_slots_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_slots_label.add_theme_constant_override("outline_size", 2)
	_bottom_center.add_child(_slots_label)

	# Center: Scope overlay, Crosshair & Hitmarker
	_scope_overlay = Control.new()
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.visible = false
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.draw.connect(_draw_scope_overlay)
	_hud_root.add_child(_scope_overlay)

	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -24.0
	_crosshair.offset_top = -24.0
	_crosshair.offset_right = 24.0
	_crosshair.offset_bottom = 24.0
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_hud_root.add_child(_crosshair)

	_hitmarker = Control.new()
	_hitmarker.anchor_left = 0.5
	_hitmarker.anchor_top = 0.5
	_hitmarker.anchor_right = 0.5
	_hitmarker.anchor_bottom = 0.5
	_hitmarker.offset_left = -16.0
	_hitmarker.offset_top = -16.0
	_hitmarker.offset_right = 16.0
	_hitmarker.offset_bottom = 16.0
	_hitmarker.visible = false
	_hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hitmarker.draw.connect(_draw_hitmarker)
	_hud_root.add_child(_hitmarker)

	_flash_overlay = ColorRect.new()
	_flash_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_flash_overlay)

func _draw_compass() -> void:
	var w := 300.0
	var ppd := w / 180.0
	_compass.draw_rect(Rect2(0, 0, w, 24), Color(0, 0, 0, 0.4))
	for deg in COMPASS_DIRS.keys():
		var rel: float = wrapf(deg - _heading_deg, -180.0, 180.0)
		if abs(rel) <= 90.0:
			var x := w * 0.5 + rel * ppd
			_compass.draw_string(ThemeDB.fallback_font, Vector2(x - 10, 18), COMPASS_DIRS[deg], HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(1, 1, 1))
	_compass.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, 24), Color(1, 0.9, 0.2), 2.0)

func _draw_radar() -> void:
	var r := 72.0
	var center := Vector2(r, r)
	var scale := r / RADAR_WORLD_RADIUS
	_radar.draw_circle(center, r, Color(0.0, 0.05, 0.08, 0.65))
	_radar.draw_arc(center, r, 0, TAU, 48, Color(0.8, 0.9, 1.0, 0.4), 1.5)

	var zone_offset := Vector2(safe_zone_center.x - global_position.x, safe_zone_center.z - global_position.z) * scale
	_radar.draw_circle(center + zone_offset, safe_zone_radius * scale, Color(0.2, 0.9, 1.0, 0.18))
	_radar.draw_arc(center + zone_offset, safe_zone_radius * scale, 0, TAU, 48, Color(0.2, 0.9, 1.0, 0.9), 2.0)

	for c in get_tree().get_nodes_in_group("loot_crate"):
		if not is_instance_valid(c):
			continue
		var off := Vector2(c.global_position.x - global_position.x, c.global_position.z - global_position.z)
		if off.length() <= RADAR_WORLD_RADIUS:
			_radar.draw_circle(center + off * scale, 2.5, Color(1, 0.9, 0.2))

	for v in get_tree().get_nodes_in_group("vehicle"):
		if not is_instance_valid(v):
			continue
		var off2 := Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z)
		if off2.length() <= RADAR_WORLD_RADIUS:
			_radar.draw_rect(Rect2(center + off2 * scale - Vector2(3, 3), Vector2(6, 6)), Color(0.2, 1.0, 0.3))

	if game_manager and game_manager.plane and is_instance_valid(game_manager.plane):
		var poff := Vector2(game_manager.plane.global_position.x - global_position.x, game_manager.plane.global_position.z - global_position.z)
		if poff.length() <= RADAR_WORLD_RADIUS:
			_radar.draw_circle(center + poff * scale, 4.0, Color(1.0, 0.5, 0.1))

	var fwd := -global_transform.basis.z
	var fwd2 := Vector2(fwd.x, fwd.z).normalized() * 10.0
	_radar.draw_line(center, center + fwd2, Color(1, 1, 1), 2.0)
	_radar.draw_circle(center, 4, Color(1, 1, 1))

func _draw_crosshair() -> void:
	if is_scoped and current_weapon == "sniper":
		return
	var c := Vector2(24, 24)
	var base_gap := 3.0 if is_scoped else (4.5 if is_proning else (5.5 if is_crouching else 7.5))
	var gap: float = clamp(base_gap + _bloom * 12.0, 2.0, 18.0)
	var col := Color(0.2, 1.0, 0.4, 0.95) if _nearby_interactable else Color(1, 1, 1, 0.90)
	_crosshair.draw_line(c + Vector2(-gap - 6, 0), c + Vector2(-gap, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(gap, 0), c + Vector2(gap + 6, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, -gap - 6), c + Vector2(0, -gap), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + 6), col, 2.0)
	_crosshair.draw_circle(c, 1.5, col)

func _draw_scope_overlay() -> void:
	var tier: int = weapon_scope.get(current_weapon, 0)
	var sz := _scope_overlay.size
	var center := sz * 0.5
	# Higher zoom tiers look through a narrower scope tube, like PUBG's 4x/8x.
	var rad: float = min(sz.x, sz.y) * (0.42 if tier <= 1 else (0.36 if tier == 2 else 0.30))
	_scope_overlay.draw_arc(center, rad, 0, TAU, 64, Color(0, 0, 0, 0.92), 6.0)
	_scope_overlay.draw_line(Vector2(center.x - rad, center.y), Vector2(center.x + rad, center.y), Color(0, 0, 0, 0.8), 1.5)
	_scope_overlay.draw_line(Vector2(center.x, center.y - rad), Vector2(center.x, center.y + rad), Color(0, 0, 0, 0.8), 1.5)
	if tier >= 2:
		# Mildot range ticks on 4x/8x only
		for t in [-3, -2, -1, 1, 2, 3]:
			var off := float(t) * rad * 0.16
			_scope_overlay.draw_line(Vector2(center.x + off, center.y - 5), Vector2(center.x + off, center.y + 5), Color(0, 0, 0, 0.8), 1.5)
			_scope_overlay.draw_line(Vector2(center.x - 5, center.y + off), Vector2(center.x + 5, center.y + off), Color(0, 0, 0, 0.8), 1.5)
	_scope_overlay.draw_circle(center, 2.5, Color(1.0, 0.15, 0.15, 0.95))

func _draw_hitmarker() -> void:
	var c := Vector2(16, 16)
	var col := Color(1.0, 0.85, 0.15, 0.98) if _hitmarker_headshot else Color(1, 0.15, 0.15, 0.95)
	_hitmarker.draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), col, 3.0)
	_hitmarker.draw_line(c + Vector2(9, -9), c + Vector2(-9, 9), col, 3.0)

func _show_hitmarker(headshot: bool = false) -> void:
	_hitmarker_headshot = headshot
	if _hitmarker:
		_hitmarker.visible = true
		_hitmarker_timer = 0.18
		_hitmarker.queue_redraw()

func _on_kill_feed(text: String) -> void:
	if not _kill_feed_vbox:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 2)
	_kill_feed_vbox.add_child(lbl)
	if _kill_feed_vbox.get_child_count() > 5:
		_kill_feed_vbox.get_child(0).queue_free()
	var t := get_tree().create_timer(6.0)
	t.timeout.connect(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)

func _refresh_hud(delta: float = 0.0) -> void:
	if not _hp_bar:
		return
	var touch_on := _touch_hud != null and _touch_hud.visible
	_bottom_center.offset_bottom = -78.0 if touch_on else -18.0
	_bottom_center.offset_top = -230.0 if touch_on else -170.0
	_slots_label.visible = not touch_on

	_hp_bar.value = hp
	var hp_frac: float = hp / max(max_hp, 1.0)
	var hp_col: Color = UITheme.COL_HEAL if hp_frac > 0.5 else (UITheme.COL_THROW if hp_frac > 0.25 else UITheme.COL_DANGER)
	var hp_fill: StyleBoxFlat = _hp_bar.get_theme_stylebox("fill")
	if hp_fill and hp_fill.bg_color != hp_col:
		UITheme.style_progress_bar(_hp_bar, hp_col, 8)
	_armor_bar.max_value = max(armor_capacity, 1.0)
	_armor_bar.value = armor
	_stamina_bar.value = stamina

	var w_info: Dictionary = WEAPON_TABLE[current_weapon]
	var status_str := ""
	if _reload_timer > 0.0:
		status_str = " [RELOADING %.1fs]" % _reload_timer
	elif _equip_timer > 0.0:
		status_str = " [DRAWING...]"
	var mode_str := ""
	if current_weapon == "assault_rifle":
		mode_str = " [AUTO]" if fire_mode_auto.get("assault_rifle", true) else " [SINGLE]"
	var ammo_str := "%d/%d" % [ammo.get(current_weapon, 0), reserve_ammo.get(current_weapon, 0)] if current_weapon != "unarmed" else "--"
	var stance_str := "PRONE" if is_proning else ("SIT" if is_sitting else ("CROUCH" if is_crouching else ("WALK" if is_walking_slow else "STAND")))
	_weapon_label.text = "%s (%s)%s%s | %s | Med:%d Bnd:%d | Arm:%d Hlm:%d | %s:%d" % [current_weapon.replace("_", " ").capitalize(), ammo_str, mode_str, status_str, stance_str, medkits, bandages, int(armor), int(helmet), active_throwable.capitalize(), throwables.get(active_throwable, 0)]

	var s_parts: Array = []
	for i in range(weapon_slots.size()):
		var wname: String = weapon_slots[i]
		var lbl: String = WEAPON_TABLE[wname]["label"] if wname != "unarmed" else ("Fists" if i == 2 else "Empty")
		var key_tag := "X" if i == 2 else str(i + 1)
		if i == active_slot:
			s_parts.append(">%s:%s<" % [key_tag, lbl])
		else:
			s_parts.append("[%s:%s]" % [key_tag, lbl])
	_slots_label.text = "  ".join(s_parts)

	if game_manager:
		_alive_label.text = "Alive: %d | Kills: %d" % [game_manager.alive_count, kills]
		var dist_zone := Vector2(global_position.x - safe_zone_center.x, global_position.z - safe_zone_center.z).length()
		_outside_zone = dist_zone > safe_zone_radius
		if _outside_zone and not is_airborne_immune():
			_zone_label.text = "OUTSIDE SAFE ZONE! (%.0fm)" % (dist_zone - safe_zone_radius)
			_zone_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		else:
			_zone_label.text = "Zone Phase %d | Shrink in %ds" % [game_manager.zone_phase + 1, int(ceil(game_manager.zone_countdown))]
			_zone_label.add_theme_color_override("font_color", Color(0.5, 0.92, 1.0))

	if _zone_vignette:
		var target_z := 0.22 if (_outside_zone and not is_airborne_immune()) else 0.0
		_zone_vignette.color.a = lerp(_zone_vignette.color.a, target_z, min(1.0, delta * 6.0))

	# Prompt text
	match move_state:
		MoveState.PLANE:
			_prompt_label.text = "DROP PLANE — [F / SPACE] JUMP"
		MoveState.FREEFALL:
			var alt := _height_above_ground()
			if alt <= PARACHUTE_MAX_MANUAL_ALT and _freefall_time >= 0.45:
				_prompt_label.text = "ALT: %.0fm — [F / SPACE] PULL CHUTE (Auto at %dm)" % [alt, int(PARACHUTE_DEPLOY_ALTITUDE)]
			else:
				_prompt_label.text = "FREEFALL — ALT: %.0fm (Look down + W to Dive)" % alt
		MoveState.PARACHUTE:
			_prompt_label.text = "PARACHUTE — ALT: %.0fm (WASD Steer | Alt Free-Look)" % _height_above_ground()
		MoveState.DRIVING:
			if current_vehicle and is_instance_valid(current_vehicle):
				var vname: String = current_vehicle.get_display_name() if current_vehicle.has_method("get_display_name") else "Vehicle"
				var kmh: float = current_vehicle.get_speed_kmh() if current_vehicle.has_method("get_speed_kmh") else 0.0
				var vhp: float = float(current_vehicle.get("hp")) if current_vehicle.get("hp") != null else 100.0
				var vmax: float = float(current_vehicle.get("max_hp")) if current_vehicle.get("max_hp") != null else 100.0
				_prompt_label.text = "%s | %.0f km/h | HP %d/%d | [F] Exit | [SPACE] Brake | [SHIFT] Boost | [L] Lights | [H] Horn" % [vname.to_upper(), kmh, int(vhp), int(vmax)]
			else:
				_prompt_label.text = "DRIVING — [F] Exit"
		MoveState.GROUND:
			_update_nearby_interactable()
			if is_scoped and weapon_scope.get(current_weapon, 0) >= 1:
				_prompt_label.text = "HOLDING BREATH (%.1fs)" % max(0.0, MAX_BREATH_HOLD - breath_held_time) if Input.is_action_pressed("sprint") else "[SPRINT] Hold Breath to Steady Aim"
			elif _nearby_interactable:
				if _nearby_interactable.is_in_group("loot_crate"):
					var lt: String = _nearby_interactable.get("loot_type")
					_prompt_label.text = "[F] Pick up %s" % lt.replace("_", " ").capitalize()
				elif _nearby_interactable.is_in_group("vehicle"):
					var vname: String = _nearby_interactable.get_display_name() if _nearby_interactable.has_method("get_display_name") else "Auto-Rickshaw"
					_prompt_label.text = "[F] Drive %s" % vname
			elif auto_run:
				_prompt_label.text = "AUTO-RUN ON ([=] or S to Cancel)"
			else:
				_prompt_label.text = ""

	if _touch_hud:
		_touch_hud.sync_hud(self)

	var look_fwd := -camera.global_transform.basis.z
	_heading_deg = wrapf(rad_to_deg(atan2(look_fwd.x, -look_fwd.z)), 0.0, 360.0)
	_compass.queue_redraw()
	_radar.queue_redraw()
	_crosshair.queue_redraw()

	if _vignette_alpha > 0.0:
		_vignette_alpha = max(0.0, _vignette_alpha - delta * 1.4)
		_vignette.color.a = _vignette_alpha * 0.55

	if _hitmarker_timer > 0.0:
		_hitmarker_timer -= delta
		if _hitmarker_timer <= 0.0:
			_hitmarker.visible = false

	if _flash_alpha > 0.0:
		_flash_alpha = max(0.0, _flash_alpha - delta * 0.35)
		_flash_overlay.color.a = _flash_alpha

func _on_alive_count_changed(count: int) -> void:
	if _alive_label:
		_alive_label.text = "Alive: %d | Kills: %d" % [count, kills]

func _on_safe_zone_updated(center: Vector3, radius: float) -> void:
	safe_zone_center = center
	safe_zone_radius = radius

# ---------- input ----------

func apply_look_delta(delta: Vector2) -> void:
	var zoom_scale: float = camera.fov / max(camera_default_fov, 1.0)
	var sens := mouse_sensitivity * zoom_scale
	if move_state == MoveState.DRIVING:
		_cam_orbit_yaw = wrapf(_cam_orbit_yaw - delta.x * sens, -PI, PI)
		_cam_orbit_pitch = clamp(_cam_orbit_pitch - delta.y * sens, -0.85, 0.45)
		_drive_look_idle = 0.0
		spring_arm.rotation.y = _cam_orbit_yaw
		spring_arm.rotation.x = _cam_orbit_pitch
	elif move_state == MoveState.PLANE or freelook_active:
		spring_arm.rotation.y = wrapf(spring_arm.rotation.y - delta.x * sens, -PI, PI)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - delta.y * sens, -1.2, 1.2)
	else:
		rotate_y(-delta.x * sens)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - delta.y * sens, -1.2, 1.2)

func _update_scope_sway(delta: float) -> void:
	var tier: int = weapon_scope.get(current_weapon, 0)
	if not is_scoped or tier < 1 or move_state != MoveState.GROUND:
		if _prev_sway_pitch != 0.0 or _prev_sway_yaw != 0.0:
			spring_arm.rotation.x -= _prev_sway_pitch
			rotate_y(-_prev_sway_yaw)
			_prev_sway_pitch = 0.0
			_prev_sway_yaw = 0.0
		return

	# PUBG-style hold-breath: holding Sprint while scoped steadies the sway for a
	# few seconds (same key PUBG uses, since you can't sprint while aiming anyway).
	var holding_breath := Input.is_action_pressed("sprint") and breath_held_time < MAX_BREATH_HOLD
	if holding_breath:
		breath_held_time += delta
	else:
		breath_held_time = max(0.0, breath_held_time - delta * 2.0)
	var sway_mult := 0.12 if holding_breath else 1.0

	_sway_time += delta
	var sway_amt: float = 0.0032 * sway_mult * float(tier)
	var new_pitch := sin(_sway_time * 1.3) * sway_amt
	var new_yaw := cos(_sway_time * 0.9) * sway_amt * 0.7

	spring_arm.rotation.x += new_pitch - _prev_sway_pitch
	rotate_y(new_yaw - _prev_sway_yaw)
	_prev_sway_pitch = new_pitch
	_prev_sway_yaw = new_yaw

func set_gyro_enabled(enabled: bool) -> void:
	gyro_enabled = enabled
	_gyro_calibrated = false

func _apply_gyro_look(delta: float) -> void:
	var gyro := Input.get_gyroscope()
	if not _gyro_calibrated:
		_gyro_bias = gyro
		_gyro_calibrated = true
	var g := gyro - _gyro_bias
	# Flipped from the initial guess after on-device testing reported inverted look.
	var yaw := g.y * gyro_sensitivity * delta
	var pitch := g.x * gyro_sensitivity * delta
	if move_state == MoveState.PLANE or freelook_active:
		spring_arm.rotation.y = wrapf(spring_arm.rotation.y + yaw, -PI, PI)
	else:
		rotate_y(yaw)
	spring_arm.rotation.x = clamp(spring_arm.rotation.x + pitch, -1.2, 1.2)

func set_touch_move(v: Vector2) -> void:
	_touch_move = v
	_auto_sprint_touch = v.y < -0.9

func set_fire_held(held: bool) -> void:
	if not held:
		_single_shot_ready = true
	_fire_held = held

func request_jump() -> void:
	match move_state:
		MoveState.PLANE:
			_try_skydive()
		MoveState.FREEFALL:
			if _freefall_time >= 0.45 and _height_above_ground() <= PARACHUTE_MAX_MANUAL_ALT:
				_deploy_parachute()
		MoveState.GROUND:
			if is_proning:
				_set_stance(Stance.CROUCH)
				return
			if is_sitting or is_crouching:
				_set_stance(Stance.STAND)
				return
			if is_on_floor():
				velocity.y = jump_velocity
				_try_vault_ledge()

func _try_vault_ledge() -> void:
	var space := get_world_3d().direct_space_state
	var fwd := -global_transform.basis.z
	var low_q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.55, 0), global_position + Vector3(0, 0.55, 0) + fwd * 1.1)
	low_q.exclude = [self]
	var high_q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.45, 0), global_position + Vector3(0, 1.45, 0) + fwd * 1.1)
	high_q.exclude = [self]
	if not space.intersect_ray(low_q).is_empty() and space.intersect_ray(high_q).is_empty():
		velocity.y = max(velocity.y, jump_velocity * 1.32)

func _set_stance(new_stance: int) -> void:
	stance = new_stance
	is_crouching = (stance == Stance.CROUCH)
	is_sitting = (stance == Stance.SIT)
	is_proning = (stance == Stance.PRONE)
	if is_proning or is_sitting:
		auto_run = false
	if is_proning:
		_touch_lean = 0.0
	if collision_shape and collision_shape.shape is CapsuleShape3D:
		var cap := collision_shape.shape as CapsuleShape3D
		if is_proning:
			cap.height = 0.72
			collision_shape.position.y = 0.36
		elif is_sitting:
			cap.height = 1.02
			collision_shape.position.y = 0.51
		elif is_crouching:
			cap.height = 1.25
			collision_shape.position.y = 0.63
		else:
			cap.height = 1.80
			collision_shape.position.y = 0.90

func request_crouch_toggle() -> void:
	if move_state == MoveState.GROUND:
		_set_stance(Stance.STAND if is_crouching else Stance.CROUCH)

func request_sit_toggle() -> void:
	if move_state == MoveState.GROUND:
		_set_stance(Stance.STAND if is_sitting else Stance.SIT)

func request_prone_toggle() -> void:
	if move_state == MoveState.GROUND:
		_set_stance(Stance.STAND if is_proning else Stance.PRONE)

func request_walk_toggle() -> void:
	is_walking_slow = not is_walking_slow
	if is_walking_slow:
		auto_run = false

func request_lean_toggle(dir: float) -> void:
	if move_state == MoveState.GROUND and not is_proning:
		_touch_lean = 0.0 if absf(_touch_lean - dir) < 0.1 else dir

func request_fire_mode_toggle() -> void:
	if current_weapon == "assault_rifle":
		fire_mode_auto["assault_rifle"] = not fire_mode_auto.get("assault_rifle", true)
		_footstep_audio.burst(420.0, 0.05, 0.2, false)

func request_holster_toggle() -> void:
	if active_slot == 2:
		if weapon_slots[0] != "unarmed":
			select_slot(0)
		elif weapon_slots[1] != "unarmed":
			select_slot(1)
	else:
		select_slot(2)

func request_reload() -> void:
	if current_weapon == "unarmed" or _reload_timer > 0.0:
		return
	var max_a: int = _effective_ammo_max(current_weapon)
	if ammo.get(current_weapon, 0) >= max_a or reserve_ammo.get(current_weapon, 0) <= 0:
		return
	if is_scoped:
		_set_scoped(false)
	_reload_timer = float(WEAPON_TABLE[current_weapon]["reload_time"])
	_footstep_audio.burst(240.0, 0.08, 0.25, false)

func request_interact() -> void:
	_interact()

func request_medkit() -> void:
	_use_medkit()

func _set_scoped(scoped: bool) -> void:
	if scoped and (move_state != MoveState.GROUND or current_weapon == "unarmed"):
		scoped = false
	is_scoped = scoped
	var tier: int = weapon_scope.get(current_weapon, 0)
	_target_fov = SCOPE_FOV.get(tier, 55.0) if is_scoped else camera_default_fov
	if _scope_overlay:
		_scope_overlay.visible = is_scoped and tier >= 1
	if not is_scoped:
		# Clean up any residual aim sway so exiting scope never leaves a drifted camera.
		if _prev_sway_pitch != 0.0 or _prev_sway_yaw != 0.0:
			spring_arm.rotation.x -= _prev_sway_pitch
			rotate_y(-_prev_sway_yaw)
			_prev_sway_pitch = 0.0
			_prev_sway_yaw = 0.0
		breath_held_time = 0.0

func _effective_ammo_max(weapon_id: String) -> int:
	return int(WEAPON_TABLE[weapon_id]["ammo_max"]) + int(weapon_mag_bonus.get(weapon_id, 0))

func request_scope_toggle() -> void:
	if move_state != MoveState.GROUND or current_weapon == "unarmed":
		return
	_set_scoped(not is_scoped)

func select_slot(n: int) -> void:
	if n < 0 or n >= weapon_slots.size():
		return
	if n == active_slot and n < 2:
		# Tapping active gun slot holsters to Fists like PUBG Mobile
		select_slot(2)
		return
	if n < 2 and weapon_slots[n] == "unarmed":
		return
	_reload_timer = 0.0
	active_slot = n
	current_weapon = weapon_slots[n]
	_equip_timer = EQUIP_DURATION if current_weapon != "unarmed" else 0.15
	_set_scoped(false)
	_update_weapon_visual()
	_footstep_audio.burst(340.0, 0.05, 0.18, false)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and not _is_touch_device():
			_toggle_pause_menu()
			return
		elif event.keycode == KEY_F2 and _touch_hud:
			_touch_hud.visible = not _touch_hud.visible
			refresh_input_mode()
			return

	if event.is_action_pressed("freelook"):
		freelook_active = true
	elif event.is_action_released("freelook"):
		freelook_active = false
		if move_state != MoveState.PLANE and move_state != MoveState.DRIVING:
			spring_arm.rotation.y = 0.0

	if move_state == MoveState.DRIVING:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			apply_look_delta(event.relative)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var touch_ui_on := _touch_hud != null and _touch_hud.visible
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_touch_device() and not touch_ui_on and event.pressed and not get_tree().paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if event.is_action_pressed("interact") or event.is_action_pressed("skydive"):
			request_interact()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look_delta(event.relative)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var touch_ui_on := _touch_hud != null and _touch_hud.visible
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_touch_device() and not touch_ui_on and event.pressed and not get_tree().paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				set_fire_held(event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			request_scope_toggle()

	if event.is_action_pressed("skydive"):
		if move_state == MoveState.PLANE or move_state == MoveState.FREEFALL:
			request_jump()
		else:
			request_interact()
	elif event.is_action_pressed("interact"):
		request_interact()
	elif event.is_action_pressed("use_medkit"):
		request_medkit()
	elif event.is_action_pressed("use_bandage"):
		request_bandage()
	elif event.is_action_pressed("throw_grenade"):
		request_throw_grenade()
	elif event.is_action_pressed("toggle_inventory"):
		request_inventory_toggle()
	elif event.is_action_pressed("jump"):
		request_jump()
	elif event.is_action_pressed("crouch"):
		request_crouch_toggle()
	elif event.is_action_pressed("sit"):
		request_sit_toggle()
	elif event.is_action_pressed("prone"):
		request_prone_toggle()
	elif event.is_action_pressed("lean_left") or event.is_action_pressed("lean_right"):
		_touch_lean = 0.0
	elif event.is_action_pressed("holster"):
		request_holster_toggle()
	elif event.is_action_pressed("fire_mode"):
		request_fire_mode_toggle()
	elif event.is_action_pressed("auto_run"):
		auto_run = not auto_run
	elif event.is_action_pressed("reload"):
		request_reload()
	elif event.is_action_pressed("weapon_slot_1"):
		select_slot(0)
	elif event.is_action_pressed("weapon_slot_2"):
		select_slot(1)
	elif event.is_action_pressed("weapon_slot_3"):
		select_slot(2)

func _toggle_pause_menu() -> void:
	if _pause_layer and is_instance_valid(_pause_layer):
		_pause_layer.queue_free()
		_pause_layer = null
		get_tree().paused = false
		refresh_input_mode()
		return

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 28
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.65)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(320, 320)
	UITheme.apply_panel(panel, UITheme.COL_GOLD, 18)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	UITheme.apply_gold_text(lbl)
	vbox.add_child(lbl)

	var resume_btn := Button.new()
	resume_btn.text = "Resume Match"
	resume_btn.custom_minimum_size = Vector2(230, 40)
	UITheme.apply_action_button(resume_btn, UITheme.COL_HEAL, 14, 15)
	resume_btn.pressed.connect(_toggle_pause_menu)
	vbox.add_child(resume_btn)

	var touch_btn := Button.new()
	touch_btn.text = "Toggle Touch Controls (F2)"
	touch_btn.custom_minimum_size = Vector2(230, 40)
	UITheme.apply_action_button(touch_btn, UITheme.COL_UTILITY, 14, 14)
	touch_btn.pressed.connect(func():
		if _touch_hud:
			_touch_hud.visible = not _touch_hud.visible
	)
	vbox.add_child(touch_btn)

	if _touch_hud:
		var hud_edit_btn := Button.new()
		hud_edit_btn.text = "Customize HUD Layout"
		hud_edit_btn.custom_minimum_size = Vector2(230, 40)
		UITheme.apply_action_button(hud_edit_btn, UITheme.COL_GOLD, 14, 14)
		hud_edit_btn.pressed.connect(func():
			_touch_hud.visible = true
			_toggle_pause_menu()
			_touch_hud.enter_edit_mode()
		)
		vbox.add_child(hud_edit_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart Match"
	restart_btn.custom_minimum_size = Vector2(230, 40)
	UITheme.apply_action_button(restart_btn, UITheme.COL_THROW, 14, 15)
	restart_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	vbox.add_child(restart_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit Game"
	quit_btn.custom_minimum_size = Vector2(230, 40)
	UITheme.apply_action_button(quit_btn, UITheme.COL_DANGER, 14, 15)
	quit_btn.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_btn)

# ---------- movement states ----------

func _physics_process(delta: float) -> void:
	_fire_timer = max(0.0, _fire_timer - delta)
	_equip_timer = max(0.0, _equip_timer - delta)
	_bloom = max(0.0, _bloom - delta * 2.2)

	if gyro_enabled and move_state != MoveState.DRIVING and not get_tree().paused:
		_apply_gyro_look(delta)

	# Smooth PUBG-style ADS zoom transition instead of an instant FOV snap
	if abs(camera.fov - _target_fov) > 0.05:
		camera.fov = lerp(camera.fov, _target_fov, min(1.0, delta * 9.0))

	_update_scope_sway(delta)

	# Smooth PUBG recoil recovery
	if abs(_recoil_recover_x) > 0.0005 or abs(_recoil_recover_y) > 0.0005:
		var rx: float = _recoil_recover_x * min(1.0, delta * 9.0)
		var ry: float = _recoil_recover_y * min(1.0, delta * 9.0)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - rx, -1.2, 1.2)
		rotate_y(-ry)
		_recoil_recover_x -= rx
		_recoil_recover_y -= ry

	if not freelook_active and move_state != MoveState.PLANE and move_state != MoveState.DRIVING and abs(spring_arm.rotation.y) > 0.001:
		spring_arm.rotation.y = lerp_angle(spring_arm.rotation.y, 0.0, min(1.0, delta * 12.0))

	if _reload_timer > 0.0:
		_reload_timer -= delta
		if _reload_timer <= 0.0 and current_weapon != "unarmed":
			_reload_timer = 0.0
			var max_a: int = _effective_ammo_max(current_weapon)
			var cur_a: int = ammo.get(current_weapon, 0)
			var res_a: int = reserve_ammo.get(current_weapon, 0)
			var take: int = min(max_a - cur_a, res_a)
			ammo[current_weapon] = cur_a + take
			reserve_ammo[current_weapon] = res_a - take

	match move_state:
		MoveState.DRIVING:
			_process_driving(delta)
		MoveState.PLANE:
			_process_plane(delta)
		MoveState.FREEFALL:
			_process_freefall(delta)
		MoveState.PARACHUTE:
			_process_parachute(delta)
		MoveState.GROUND:
			_process_ground(delta)
	_refresh_hud(delta)

func _process_driving(delta: float) -> void:
	if not current_vehicle or not is_instance_valid(current_vehicle):
		exit_vehicle(global_position + Vector3(0, 1.0, 0))
		return
	global_position = current_vehicle.global_position
	var v_spd: float = current_vehicle.linear_velocity.length() if current_vehicle is RigidBody3D else 0.0
	_drive_look_idle += delta
	if _drive_look_idle > 2.2 and v_spd > 5.0 and not freelook_active:
		_cam_orbit_yaw = lerp_angle(_cam_orbit_yaw, 0.0, minf(1.0, 2.5 * delta))
		_cam_orbit_pitch = lerpf(_cam_orbit_pitch, -0.15, minf(1.0, 2.5 * delta))
	spring_arm.rotation.y = _cam_orbit_yaw
	spring_arm.rotation.x = _cam_orbit_pitch
	var steer_val: float = float(current_vehicle.get("steering")) if current_vehicle.get("steering") != null else 0.0
	Characters.animate(rig_parts, 0.0, 0.0, false, false, false, false, false, false, 0.0, false, true, -steer_val * 1.5, _cam_orbit_yaw * 0.4, _cam_orbit_pitch * 0.4)

func _process_plane(_delta: float) -> void:
	if game_manager and game_manager.plane and is_instance_valid(game_manager.plane):
		global_position = game_manager.plane.global_position
		rotation.y = game_manager.plane.rotation.y
	elif game_manager and game_manager.match_started:
		_try_skydive_force()

func force_eject_from_plane() -> void:
	if move_state == MoveState.PLANE:
		_try_skydive()

func _try_skydive_force() -> void:
	move_state = MoveState.FREEFALL
	_freefall_time = 0.0
	model_root.visible = true
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	global_position += Vector3(0, -3.0, 0)
	velocity = Vector3(0, -4.0, 0)
	spring_arm.position = Vector3(0.45, 1.65, 0.0)
	spring_arm.rotation.y = 0.0
	spring_arm.spring_length = 5.5
	_wind_audio.start_continuous(80.0, 0.12, true)

func _try_skydive() -> void:
	if move_state == MoveState.PLANE:
		move_state = MoveState.FREEFALL
		_freefall_time = 0.0
		model_root.visible = true
		set_collision_layer_value(1, true)
		set_collision_mask_value(1, true)
		rotation.y = wrapf(rotation.y + spring_arm.rotation.y, -PI, PI)
		spring_arm.rotation.y = 0.0
		global_position += Vector3(0, -3.0, 0)
		velocity = game_manager.plane_velocity * 0.45 if game_manager else Vector3.ZERO
		velocity.y = -4.0
		spring_arm.position = Vector3(0.45, 1.65, 0.0)
		spring_arm.spring_length = 5.5
		_wind_audio.start_continuous(80.0, 0.12, true)

func _height_above_ground() -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -400.0, 0))
	q.exclude = [self]
	var res := space.intersect_ray(q)
	if res:
		return max(0.0, global_position.y - res.position.y)
	return max(0.0, global_position.y)

func _process_freefall(delta: float) -> void:
	_freefall_time += delta
	var steer := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")) + _touch_move
	steer = steer.limit_length(1.0)
	var look_down_factor: float = clamp(-spring_arm.rotation.x / 1.1, 0.0, 1.0)
	var diving_steep := steer.y < -0.35 and look_down_factor > 0.45

	var target_vy := -56.0 if diving_steep else (-28.0 if steer.y < -0.2 else -42.0)
	velocity.y = move_toward(velocity.y, target_vy, 28.0 * delta)
	var horiz_speed := 18.0 if diving_steep else 28.0
	var dir := (transform.basis * Vector3(steer.x, 0, steer.y))
	velocity.x = move_toward(velocity.x, dir.x * horiz_speed, 32.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * horiz_speed, 32.0 * delta)
	move_and_slide()
	model_root.rotation.x = lerp(model_root.rotation.x, deg_to_rad(-28.0 if diving_steep else -12.0), 8.0 * delta)
	model_root.rotation.z = lerp(model_root.rotation.z, deg_to_rad(-steer.x * 18.0), 8.0 * delta)
	Characters.animate(rig_parts, 0.0, 0.0, false, true)
	if is_on_floor():
		_land()
		return
	if _height_above_ground() <= PARACHUTE_DEPLOY_ALTITUDE or global_position.y <= PARACHUTE_DEPLOY_ALTITUDE:
		_deploy_parachute()

func _deploy_parachute() -> void:
	if move_state == MoveState.PARACHUTE:
		return
	move_state = MoveState.PARACHUTE
	_parachute_time = 0.0
	_parachute_stalled_time = 0.0
	velocity.y = -8.5
	model_root.rotation.x = 0.0
	model_root.rotation.z = 0.0
	spring_arm.spring_length = 5.8
	_wind_audio.stop_continuous()
	_parachute_audio.burst(300.0, 0.2, 0.35, true)
	_build_parachute_mesh()

func _build_parachute_mesh() -> void:
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
	_parachute_mesh = Characters.build_parachute_rig(character_id)
	add_child(_parachute_mesh)

func _process_parachute(delta: float) -> void:
	_parachute_time += delta
	var prev_y := global_position.y
	var steer := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")) + _touch_move
	steer = steer.limit_length(1.0)
	var dir := (transform.basis * Vector3(steer.x, 0, steer.y))
	var horiz_speed := 14.0 if steer.y < -0.2 else 9.5
	velocity.x = move_toward(velocity.x, dir.x * horiz_speed, 22.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * horiz_speed, 22.0 * delta)

	var target_vy := -8.5
	if steer.y < -0.3:
		target_vy = -11.5
	elif steer.y > 0.3:
		target_vy = -5.5
	velocity.y = move_toward(velocity.y, target_vy, 18.0 * delta)

	move_and_slide()
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.rotation.z = lerp(_parachute_mesh.rotation.z, deg_to_rad(-steer.x * 12.0), 6.0 * delta)
		_parachute_mesh.rotation.x = lerp(_parachute_mesh.rotation.x, deg_to_rad(steer.y * 10.0), 6.0 * delta)
	Characters.animate(rig_parts, 0.0, 0.0, false, true)

	var landed := is_on_floor() or _has_ground_under_feet(0.35)
	if not landed and get_slide_collision_count() > 0 and abs(global_position.y - prev_y) < 0.03:
		_parachute_stalled_time += delta
		if _parachute_stalled_time >= 0.35:
			landed = true
	else:
		_parachute_stalled_time = 0.0

	if global_position.y < -1.0:
		if game_manager:
			global_position = game_manager.get_safe_spawn_position(global_position.x, global_position.z, false)
		else:
			global_position.y = 0.25
		landed = true
	elif _parachute_time >= PARACHUTE_FORCE_LAND_TIMEOUT and _height_above_ground() < 5.0:
		landed = true

	if landed:
		_land()

func _has_ground_under_feet(dist: float) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.25, 0), global_position + Vector3(0, -dist, 0))
	q.exclude = [self]
	var res := space.intersect_ray(q)
	return not res.is_empty() and res.normal.y > 0.4

func _land() -> void:
	move_state = MoveState.GROUND
	velocity = Vector3.ZERO
	_max_fall_speed_seen = 0.0
	_body_yaw = rotation.y
	model_root.rotation = Vector3(0.0, PI, 0.0)
	spring_arm.position = Vector3(0.55, 1.65, 0.0)
	spring_arm.spring_length = 4.0
	_cam_base_y = 1.65
	_land_dip = 0.0
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
		_parachute_mesh = null
	_wind_audio.stop_continuous()
	_footstep_audio.burst(100.0, 0.12, 0.35, true)

func _ground_slope_pitch() -> float:
	var space := get_world_3d().direct_space_state
	var fwd_flat := -Vector3(sin(_body_yaw), 0.0, cos(_body_yaw))
	var f_pos := global_position + fwd_flat * 0.55 + Vector3(0.0, 0.65, 0.0)
	var b_pos := global_position - fwd_flat * 0.55 + Vector3(0.0, 0.65, 0.0)
	var qf := PhysicsRayQueryParameters3D.create(f_pos, f_pos + Vector3(0.0, -1.6, 0.0))
	qf.exclude = [self]
	var qb := PhysicsRayQueryParameters3D.create(b_pos, b_pos + Vector3(0.0, -1.6, 0.0))
	qb.exclude = [self]
	var rf := space.intersect_ray(qf)
	var rb := space.intersect_ray(qb)
	if rf and rb:
		return clampf(-atan2(float(rf.position.y) - float(rb.position.y), 1.10), -0.45, 0.45)
	return 0.0

func _process_ground(delta: float) -> void:
	_idle_time += delta
	if not is_on_floor():
		velocity.y -= gravity * delta
		_max_fall_speed_seen = min(_max_fall_speed_seen, velocity.y)
	else:
		if _max_fall_speed_seen < -9.0:
			_land_dip = clamp(abs(_max_fall_speed_seen) * 0.012, 0.0, 0.3)
		if _max_fall_speed_seen < -18.0:
			var fall_dmg: float = (abs(_max_fall_speed_seen) - 17.0) * 3.5
			take_damage(fall_dmg, null)
		_max_fall_speed_seen = 0.0
		velocity.y = min(velocity.y, 0.0)

	if global_position.y < -2.0:
		global_position = game_manager.get_safe_spawn_position(global_position.x, global_position.z, false) if game_manager else Vector3(global_position.x, 0.25, global_position.z)
		velocity.y = 0.0

	var kb := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	if kb.y > 0.2 or _touch_move.length() > 0.1:
		auto_run = false
	if auto_run and kb.length() < 0.1:
		kb.y = -1.0
	var input_dir := (kb + _touch_move).limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var slow_walk: bool = Input.is_action_pressed("walk") or is_walking_slow or (_touch_move.length() > 0.05 and _touch_move.length() < 0.48)
	var sprinting := (Input.is_action_pressed("sprint") or _auto_sprint_touch or auto_run) and stamina > 0.0 and not is_crouching and not is_proning and not is_scoped and not slow_walk and input_dir.y < -0.2
	if sprinting and is_sitting:
		_set_stance(Stance.STAND)
	elif is_sitting and input_dir.length() > 0.65:
		_set_stance(Stance.STAND)

	var current_speed: float = walk_speed * speed_mult
	if current_weapon == "unarmed":
		current_speed *= 1.10 # PUBG unarmed sprint boost
	if is_sitting:
		current_speed = 0.0
	elif is_proning:
		current_speed *= 0.38
	elif is_crouching:
		current_speed *= 0.60
	elif is_scoped:
		current_speed *= 0.62
	elif slow_walk:
		current_speed *= 0.48

	if sprinting:
		current_speed *= sprint_multiplier
		stamina = max(0.0, stamina - 20.0 * delta)
	else:
		stamina = min(max_stamina, stamina + 12.0 * delta)

	# Lean input (Q / E or touch lean buttons; cancelled during sprint or prone)
	var kb_lean: float = Input.get_action_strength("lean_right") - Input.get_action_strength("lean_left")
	if is_proning or sprinting:
		lean_target = 0.0
	elif absf(kb_lean) > 0.05:
		lean_target = kb_lean
	else:
		lean_target = _touch_lean
	lean_amount = lerpf(lean_amount, lean_target, minf(1.0, 12.0 * delta))

	var accel_rate := 16.0 if is_on_floor() else 3.5
	if direction != Vector3.ZERO and current_speed > 0.0:
		velocity.x = move_toward(velocity.x, direction.x * current_speed, current_speed * accel_rate * delta)
		velocity.z = move_toward(velocity.z, direction.z * current_speed, current_speed * accel_rate * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, maxf(walk_speed, current_speed) * accel_rate * delta)
		velocity.z = move_toward(velocity.z, 0.0, maxf(walk_speed, current_speed) * accel_rate * delta)

	move_and_slide()

	if hp_regen > 0.0 and hp < max_hp:
		hp = min(max_hp, hp + hp_regen * delta)

	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	var moving: bool = flat_speed > 0.25 and not is_sitting

	# Natural human lower-body lag + turn-around foot pivot
	var prev_body_yaw: float = _body_yaw
	var yaw_gap: float = angle_difference(_body_yaw, rotation.y)
	if moving:
		# Lower body angles slightly into strafe while upper torso keeps facing aim
		var strafe_angle: float = clampf(-input_dir.x * 0.35, -0.45, 0.45) if not is_scoped else 0.0
		var desired_yaw: float = rotation.y + strafe_angle
		_body_yaw = lerp_angle(_body_yaw, desired_yaw, minf(1.0, 11.0 * delta))
	elif absf(yaw_gap) > deg_to_rad(38.0) or absf(lean_target) > 0.1 or is_proning:
		_body_yaw = lerp_angle(_body_yaw, rotation.y, minf(1.0, 7.5 * delta))

	var body_turn_rate: float = absf(angle_difference(prev_body_yaw, _body_yaw)) / maxf(delta, 0.001)
	if moving and is_on_floor():
		var stride_spd: float = clampf(flat_speed / maxf(walk_speed, 0.1), 0.35, 1.8)
		_anim_phase += delta * (4.2 + stride_spd * 4.0)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			var step_vol: float = 0.08 if slow_walk else (0.13 if is_crouching or is_proning else 0.22)
			_footstep_audio.burst(90.0, 0.06, step_vol, true)
			_footstep_timer = 0.26 if sprinting else (0.58 if slow_walk else 0.42)
	elif body_turn_rate > 0.65 and is_on_floor():
		_anim_phase += delta * clampf(body_turn_rate * 2.5, 4.0, 11.0)

	var rel_aim_yaw: float = angle_difference(_body_yaw, rotation.y)
	model_root.rotation.y = wrapf(PI + angle_difference(rotation.y, _body_yaw), -PI, PI)

	var slope_p: float = _ground_slope_pitch() if is_proning else 0.0
	var equip_frac: float = clampf(_equip_timer / EQUIP_DURATION, 0.0, 1.0)
	Characters.animate(
		rig_parts, _anim_phase, flat_speed / maxf(walk_speed, 0.1),
		moving, false, current_weapon != "unarmed", is_crouching, is_proning, is_scoped, equip_frac,
		is_sitting, false, lean_amount, rel_aim_yaw, spring_arm.rotation.x, input_dir.x,
		body_turn_rate, slope_p, _idle_time
	)

	if not is_on_floor():
		_bloom = max(_bloom, 0.8)
	elif moving:
		_bloom = max(_bloom, 0.55 if sprinting else (0.14 if slow_walk else 0.28))

	var target_cam_y: float = 0.48 if is_proning else (0.78 if is_sitting else (1.12 if is_crouching else 1.65))
	_cam_base_y = lerpf(_cam_base_y, target_cam_y, minf(1.0, 10.0 * delta))

	var bob: float = 0.0
	if moving and is_on_floor():
		_bob_timer += delta * (11.0 if sprinting else (5.0 if slow_walk else 7.5))
		bob = sin(_bob_timer) * (0.038 if sprinting else (0.010 if slow_walk else 0.02))
	_land_dip = lerpf(_land_dip, 0.0, minf(1.0, delta * 8.0))
	spring_arm.position.y = _cam_base_y + bob - _land_dip
	spring_arm.position.x = lerpf(spring_arm.position.x, 0.55 + lean_amount * 0.48, minf(1.0, delta * 12.0))
	spring_arm.rotation.z = lerpf(spring_arm.rotation.z, -lean_amount * deg_to_rad(2.6), minf(1.0, delta * 12.0))

	if _fire_held:
		_fire()

# ---------- combat ----------

func _fire() -> void:
	if _fire_timer > 0.0 or _reload_timer > 0.0 or _equip_timer > 0.0:
		return

	var is_auto: bool = fire_mode_auto.get(current_weapon, false)
	if not is_auto and not _single_shot_ready:
		return

	if current_weapon != "unarmed" and ammo.get(current_weapon, 0) <= 0:
		request_reload()
		_single_shot_ready = false
		return

	var w: Dictionary = WEAPON_TABLE[current_weapon]
	_fire_timer = float(w["fire_cooldown"])
	if not is_auto:
		_single_shot_ready = false
	if current_weapon != "unarmed":
		ammo[current_weapon] -= 1

	var space_state := get_world_3d().direct_space_state
	var stance_mult := 0.48 if is_proning else (0.68 if is_sitting else (0.72 if is_crouching else 1.0))
	var move_mult := 1.0 if Vector2(velocity.x, velocity.z).length() < 0.3 else 1.5
	var air_mult := 1.0 if is_on_floor() else 2.2
	var scope_tier: int = weapon_scope.get(current_weapon, 0)
	var scope_mult: float = (0.30 - 0.06 * scope_tier) if is_scoped else 1.0
	var spread: float = (float(w["spread"]) / accuracy_mult) * stance_mult * move_mult * air_mult * scope_mult
	var pellets := int(w["pellets"])
	var weapon_range := float(w["range"])

	# Determine aim point from camera crosshair first, then validate from chest/muzzle
	var cam_from := camera.global_position
	var cam_dir := -camera.global_transform.basis.z
	var aim_q := PhysicsRayQueryParameters3D.create(cam_from, cam_from + cam_dir * weapon_range)
	aim_q.exclude = [self]
	var aim_res := space_state.intersect_ray(aim_q)
	var base_target: Vector3 = aim_res.position if aim_res else (cam_from + cam_dir * weapon_range)

	var chest_h: float = 0.42 if is_proning else (0.72 if is_sitting else (1.0 if is_crouching else 1.4))
	var chest_origin := global_position + Vector3(0, chest_h, 0) + global_transform.basis.x * (lean_amount * 0.42)
	var base_dir := (base_target - chest_origin).normalized()
	if base_dir.length_squared() < 0.01:
		base_dir = cam_dir

	if current_weapon == "unarmed":
		_gun_audio.burst(110.0, 0.06, 0.25, true)
	else:
		_spawn_muzzle_flash()
		_gun_audio.play_gun(220.0 if current_weapon == "sniper" else 160.0, 0.44)

	var hit_any := false
	var headshot_any := false
	for _p in range(pellets):
		var dir := base_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
		dir = dir.normalized()
		var to := chest_origin + dir * weapon_range
		var query := PhysicsRayQueryParameters3D.create(chest_origin, to)
		query.exclude = [self]
		var result := space_state.intersect_ray(query)

		var hit_point := to
		if result:
			hit_point = result.position
			if result.collider and result.collider.has_method("take_damage"):
				var dmg := float(w["damage"])
				var is_hs: bool = result.position.y >= (result.collider.global_position.y + 1.50)
				if is_hs and current_weapon != "unarmed":
					dmg *= 1.8
					headshot_any = true
				result.collider.take_damage(dmg, self, is_hs and current_weapon != "unarmed")
				hit_any = true
		if current_weapon != "unarmed":
			_spawn_tracer(_muzzle_world_position(), hit_point)

	if current_weapon != "unarmed":
		var rec_mult: float = stance_mult * (0.75 if is_scoped else 1.0)
		var kick_v: float = float(w["recoil_v"]) * rec_mult
		var kick_h: float = randf_range(-1.0, 1.0) * float(w["recoil_h"]) * rec_mult
		spring_arm.rotation.x = clamp(spring_arm.rotation.x + kick_v, -1.2, 1.2)
		rotate_y(kick_h)
		_recoil_recover_x += kick_v * 0.65
		_recoil_recover_y += kick_h * 0.65
		_bloom = min(1.2, _bloom + 0.35)

	if hit_any:
		_show_hitmarker(headshot_any)
		if headshot_any:
			_footstep_audio.burst(880.0, 0.05, 0.25, false)

func _get_scene_root() -> Node:
	if get_tree().current_scene:
		return get_tree().current_scene
	if get_parent():
		return get_parent()
	return null

func _spawn_muzzle_flash() -> void:
	var scene_root := _get_scene_root()
	if not scene_root:
		return
	var pos := _muzzle_world_position()
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.3)
	light.light_energy = 3.0
	light.omni_range = 4.0
	scene_root.add_child(light)
	light.global_position = pos

	var flash := CSGSphere3D.new()
	flash.radius = 0.12
	flash.material = Characters._mat(Color(1.0, 0.9, 0.4))
	scene_root.add_child(flash)
	flash.global_position = pos

	var t := get_tree().create_timer(0.05)
	t.timeout.connect(func():
		if is_instance_valid(light):
			light.queue_free()
		if is_instance_valid(flash):
			flash.queue_free()
	)

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var scene_root := _get_scene_root()
	if not scene_root:
		return
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var tracer := CSGBox3D.new()
	tracer.size = Vector3(0.03, 0.03, length)
	tracer.material = Characters._mat(Color(1.0, 0.95, 0.6))
	scene_root.add_child(tracer)
	tracer.global_position = (from + to) * 0.5
	var dir := (to - from).normalized()
	var up_vec := Vector3.UP if abs(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	tracer.look_at(to, up_vec)

	var t := get_tree().create_timer(0.04)
	t.timeout.connect(func():
		if is_instance_valid(tracer):
			tracer.queue_free()
	)

func _find_nearby_interactable() -> Node:
	var best: Node = null
	var best_score := INF
	var cam_fwd := -camera.global_transform.basis.z

	for crate in get_tree().get_nodes_in_group("loot_crate"):
		if not is_instance_valid(crate):
			continue
		var d := global_position.distance_to(crate.global_position)
		if d <= interact_range:
			var align: float = 1.0 - max(0.0, (crate.global_position - global_position).normalized().dot(cam_fwd))
			var score: float = d + align * 1.5
			if score < best_score:
				best_score = score
				best = crate

	for veh in get_tree().get_nodes_in_group("vehicle"):
		if not is_instance_valid(veh):
			continue
		if veh.get("driver") != null:
			continue
		var d := global_position.distance_to(veh.global_position)
		if d <= interact_range + 1.2:
			var align: float = 1.0 - max(0.0, (veh.global_position - global_position).normalized().dot(cam_fwd))
			var score: float = d + align * 1.5
			if score < best_score:
				best_score = score
				best = veh

	return best

func _update_nearby_interactable() -> void:
	_nearby_interactable = _find_nearby_interactable()

func _interact() -> void:
	if move_state == MoveState.DRIVING:
		if current_vehicle and is_instance_valid(current_vehicle) and current_vehicle.has_method("request_exit"):
			current_vehicle.request_exit()
		return

	if move_state != MoveState.GROUND:
		return

	var target := _find_nearby_interactable()
	if not target or not is_instance_valid(target):
		return
	if target.is_in_group("loot_crate") and game_manager:
		var loot_type: String = game_manager.collect_loot(target)
		if loot_type != "":
			_apply_loot(loot_type)
			_footstep_audio.burst(420.0, 0.08, 0.25, false)
	elif target.is_in_group("vehicle"):
		target.enter(self)

func set_starting_loadout(weapon_id: String) -> void:
	if weapon_id in WEAPON_TABLE and weapon_id != "unarmed":
		_apply_loot(weapon_id)

func _apply_loot(loot_type: String) -> void:
	match loot_type:
		"medkit":
			medkits += 1
		"bandage":
			bandages += 1
		"armor1":
			if armor < 30.0:
				armor_capacity = 30.0
				armor = 30.0
		"armor2":
			if armor < 60.0:
				armor_capacity = 60.0
				armor = 60.0
		"armor3":
			armor_capacity = 100.0
			armor = 100.0
		"helmet1":
			if helmet < 30.0:
				helmet_capacity = 30.0
				helmet = 30.0
		"helmet2":
			if helmet < 60.0:
				helmet_capacity = 60.0
				helmet = 60.0
		"helmet3":
			helmet_capacity = 100.0
			helmet = 100.0
		"scope_2x", "scope_4x", "scope_8x":
			if current_weapon != "unarmed":
				var tier: int = {"scope_2x": 1, "scope_4x": 2, "scope_8x": 3}[loot_type]
				weapon_scope[current_weapon] = max(weapon_scope.get(current_weapon, 0), tier)
		"extended_mag":
			if current_weapon != "unarmed":
				weapon_mag_bonus[current_weapon] = int(float(WEAPON_TABLE[current_weapon]["ammo_max"]) * 0.3)
		"grenade_frag":
			throwables["frag"] = throwables.get("frag", 0) + 1
		"grenade_smoke":
			throwables["smoke"] = throwables.get("smoke", 0) + 1
		"grenade_flash":
			throwables["flashbang"] = throwables.get("flashbang", 0) + 1
		"assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg":
			var w: Dictionary = WEAPON_TABLE[loot_type]
			var existing := weapon_slots.find(loot_type)
			if existing != -1:
				reserve_ammo[loot_type] = reserve_ammo.get(loot_type, 0) + int(w["reserve_pack"])
				select_slot(existing)
				return
			ammo[loot_type] = _effective_ammo_max(loot_type)
			reserve_ammo[loot_type] = reserve_ammo.get(loot_type, 0) + int(w["reserve_init"])
			# Fill Primary 1 (0) or Primary 2 (1) first, else replace active primary slot
			var slot := -1
			for idx in [0, 1]:
				if weapon_slots[idx] == "unarmed":
					slot = idx
					break
			if slot == -1:
				slot = active_slot if active_slot < 2 else 0
			weapon_slots[slot] = loot_type
			active_slot = -1 # force select_slot to draw the newly looted weapon
			select_slot(slot)

func _use_medkit() -> void:
	if medkits > 0 and hp < max_hp:
		medkits -= 1
		hp = min(max_hp, hp + 50.0)
		_footstep_audio.burst(520.0, 0.12, 0.25, false)

func request_bandage() -> void:
	_use_bandage()

func request_inventory_toggle() -> void:
	if _inventory_ui and is_instance_valid(_inventory_ui):
		_inventory_ui.close()
		_inventory_ui = null
		return
	_inventory_ui = InventoryUI.new()
	add_child(_inventory_ui)
	_inventory_ui.open(self)

func _use_bandage() -> void:
	if bandages > 0 and hp < max_hp * 0.8:
		bandages -= 1
		hp = min(max_hp * 0.8, hp + 15.0)
		_footstep_audio.burst(480.0, 0.1, 0.2, false)

func request_throw_grenade() -> void:
	if move_state != MoveState.GROUND:
		return
	if throwables.get(active_throwable, 0) <= 0:
		for k in throwables:
			if throwables[k] > 0:
				active_throwable = k
				break
	if throwables.get(active_throwable, 0) <= 0:
		return
	var scene_root := _get_scene_root()
	if not scene_root:
		return
	throwables[active_throwable] -= 1
	var from_pos := camera.global_position + (-camera.global_transform.basis.z) * 0.6
	var dir := -camera.global_transform.basis.z
	var vel := dir * 16.0 + Vector3(0, 4.5, 0) + velocity * 0.4
	Grenade.spawn(scene_root, active_throwable, from_pos, vel, self)
	_footstep_audio.burst(300.0, 0.08, 0.2, false)

func apply_flashbang(intensity: float) -> void:
	_flash_alpha = max(_flash_alpha, intensity)

func enter_vehicle(vehicle: Node3D, seat: Node3D) -> void:
	move_state = MoveState.DRIVING
	current_vehicle = vehicle
	auto_run = false
	_touch_lean = 0.0
	lean_amount = 0.0
	lean_target = 0.0
	_set_scoped(false)
	_set_stance(Stance.STAND)
	visible = true
	if collision_shape:
		collision_shape.disabled = true
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	if model_root and is_instance_valid(model_root) and seat and is_instance_valid(seat):
		model_root.get_parent().remove_child(model_root)
		seat.add_child(model_root)
		model_root.position = Vector3.ZERO
		model_root.rotation = Vector3.ZERO
	_cam_orbit_yaw = 0.0
	_cam_orbit_pitch = -0.15
	_drive_look_idle = 0.0
	spring_arm.get_parent().remove_child(spring_arm)
	vehicle.camera_mount.add_child(spring_arm)
	spring_arm.position = Vector3.ZERO
	spring_arm.rotation = Vector3(_cam_orbit_pitch, _cam_orbit_yaw, 0.0)
	spring_arm.spring_length = 4.6

func exit_vehicle(drop_pos: Vector3) -> void:
	move_state = MoveState.GROUND
	current_vehicle = null
	if model_root and is_instance_valid(model_root) and model_root.get_parent() != self:
		model_root.get_parent().remove_child(model_root)
		add_child(model_root)
	if model_root and is_instance_valid(model_root):
		model_root.position = Vector3.ZERO
		model_root.rotation = Vector3(0.0, PI, 0.0)
	_body_yaw = rotation.y
	global_position = drop_pos
	velocity = Vector3.ZERO
	visible = true
	if collision_shape:
		collision_shape.disabled = false
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	spring_arm.get_parent().remove_child(spring_arm)
	add_child(spring_arm)
	spring_arm.position = Vector3(0.55, 1.65, 0.0)
	spring_arm.rotation = Vector3.ZERO
	spring_arm.spring_length = 4.0

func add_kill() -> void:
	kills += 1
	if game_manager:
		game_manager.report_kill()

func take_damage(amount: float, attacker: Node = null, is_headshot: bool = false) -> void:
	if hp <= 0.0:
		return
	if attacker:
		last_attacker = attacker
	var dmg := amount
	if is_headshot and helmet > 0.0:
		var absorbed_h = min(dmg * 0.35, helmet)
		helmet -= absorbed_h
		dmg -= absorbed_h
	if armor > 0.0:
		var absorbed = min(dmg * 0.5, armor)
		armor -= absorbed
		dmg -= absorbed
	hp = max(0.0, hp - dmg)
	_vignette_alpha = 0.85
	if hp <= 0.0:
		_die()

func _die() -> void:
	set_physics_process(false)
	_wind_audio.stop_continuous()

	var scene_root := _get_scene_root()
	if scene_root and is_instance_valid(camera):
		var cam_tf := camera.global_transform
		camera.get_parent().remove_child(camera)
		scene_root.add_child(camera)
		camera.global_transform = cam_tf
		camera.current = true

	if model_root and is_instance_valid(model_root) and model_root.get_parent() != self:
		model_root.queue_free()

	if current_vehicle and is_instance_valid(current_vehicle) and current_vehicle.has_method("request_exit"):
		current_vehicle.driver = null

	if game_manager:
		var killer_name := "The Safe Zone"
		if last_attacker and is_instance_valid(last_attacker):
			var dn = last_attacker.get("display_name")
			killer_name = dn if dn != null else "Unknown"
			if last_attacker != self and last_attacker.has_method("add_kill"):
				last_attacker.add_kill()
		game_manager.kill_feed.emit("%s eliminated %s" % [killer_name, display_name])
		game_manager.report_death(self)
	queue_free()
