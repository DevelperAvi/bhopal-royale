extends CharacterBody3D
class_name Player

enum MoveState { PLANE, FREEFALL, PARACHUTE, GROUND, DRIVING, SWIMMING }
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

@export var character_id: String = Avatar.default_id()
@export var walk_speed: float = 5.2
@export var sprint_multiplier: float = 1.6
@export var jump_velocity: float = 4.9
var _jump_buffer: float = 0.0 # s left on a queued jump press
var _coyote: float = 0.0 # s left to jump after leaving the ground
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
var auto_pickup: bool = true
var _auto_pickup_timer: float = 0.0
var _pickup_feed: VBoxContainer = null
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
var _motion: CharacterMotion = CharacterMotion.new()
var _combat_aim_timer: float = 0.0
var _freelook_heading_yaw: float = 0.0
var _reload_total: float = 0.0
var _target_spring_length: float = 3.7
var _sprint_fov_bonus: float = 0.0
var _hit_roll: float = 0.0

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
var _equip_duration_cur: float = EQUIP_DURATION
var _fire_held: bool = false
var _fire_buffer_timer: float = 0.0
var _single_shot_ready: bool = true
var _dry_fire_ready: bool = true
var _recoil_recover_x: float = 0.0
var _recoil_recover_y: float = 0.0
var _bloom: float = 0.0
var _crosshair_dirty: bool = true
var _last_crosshair_key: String = ""
var _last_hud_sync_key: String = ""
var _last_weapon_text: String = ""
var _last_slots_text: String = ""
var _last_alive_text: String = ""
var _last_zone_text: String = ""
var _last_prompt_text: String = ""
var _last_fps_text: String = ""
var _footstep_timer: float = 0.0
var _was_on_floor_sfx: bool = true
var _step_parity: int = 0
var _anim_phase: float = 0.0
var _bob_timer: float = 0.0
var _cam_base_y: float = 1.92
var _land_dip: float = 0.0
var rig_parts: Dictionary = {}
var _weapon_nodes: Dictionary = {}
var _parachute_mesh: Node3D = null
var _freefall_time: float = 0.0
var _parachute_time: float = 0.0
var _parachute_stalled_time: float = 0.0
var _max_fall_speed_seen: float = 0.0

var current_vehicle: Node3D = null
var _chase_pivot: Node3D = null
var _chase_yaw: float = 0.0
var brake_held: bool = false

func set_brake_held(held: bool) -> void:
	brake_held = held
var _nearby_interactable: Node = null
var _touch_hud: TouchHUD = null

var _touch_move: Vector2 = Vector2.ZERO
var _auto_sprint_touch: bool = false

var gyro_enabled: bool = true
var gyro_ads_only: bool = false
var gyro_sensitivity: float = 2.0
var aim_assist: bool = true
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
var _map_hint: Label = null
var _key_hint_re: RegEx = null
var _hp_bar: ProgressBar
var _armor_bar: ProgressBar
var _boost_bar: ProgressBar
var _stamina_bar: ProgressBar
var _weapon_label: Label
var _slots_label: Label
var _alive_label: Label
var _zone_label: Label
var _prompt_label: Label
var _kill_toast: Label
var _nade_warn_label: Label
var _fps_label: Label
var _breath_bar: ProgressBar
var _kill_feed_vbox: VBoxContainer
var _radar: Control
var _compass: Control
var _crosshair: Control
var _hitmarker: Control
var _scope_overlay: Control
var _dmg_dir_ctrl: Control
var _hitmarker_timer: float = 0.0
var _hitmarker_headshot: bool = false
var _vignette: ColorRect
var _vignette_alpha: float = 0.0
var _zone_vignette: ColorRect
var _flash_overlay: ColorRect
var _flash_alpha: float = 0.0
var _pause_layer: CanvasLayer = null
var _inventory_ui: InventoryUI = null
var _settings_layer: CanvasLayer = null
var _quick_chat: QuickChat = null
var _enemy_ping_pos: Vector3 = Vector3.ZERO
var _enemy_ping_timer: float = 0.0

var energy_drinks: int = 1
var painkillers: int = 0
var boost: float = 0.0
var damage_dealt: float = 0.0
var breath: float = 100.0
var max_breath: float = 100.0
var weapon_suppressor: Dictionary = {}
var weapon_quickdraw: Dictionary = {}
var weapon_red_dot: Dictionary = {}

const LOCAL_SETTINGS_PATH := "user://player_controls.cfg"
var ads_sens_mult: float = 0.72
var scope_sens_mult: float = 0.55
var invert_y: bool = false
var hold_to_ads: bool = false
var hold_to_lean: bool = true
var show_fps: bool = true
var render_scale: float = 1.0
var shadows_enabled: bool = true
var _rebind_action: String = ""
var _rebind_btn: Button = null

var _tracer_pool: Array = []
var _tracer_timers: PackedFloat32Array = PackedFloat32Array()
var _tracer_idx: int = 0
var _flash_pool: Array = []
var _flash_timers: PackedFloat32Array = PackedFloat32Array()
var _flash_idx: int = 0
var _flash_light: OmniLight3D = null
var _flash_light_timer: float = 0.0
var _interact_timer: float = 0.0
var _radar_timer: float = 0.0
var _nade_scan_timer: float = 0.0
var _near_frag_cached: bool = false
var _swim_phase: float = 0.0
var _swim_audio_cd: float = 0.0
var _cooking_grenade: bool = false
var _cook_fuse_left: float = 2.4

var next_zone_center: Vector3 = Vector3.ZERO
var next_zone_radius: float = 400.0
var map_waypoint: Vector3 = Vector3.ZERO
var has_map_waypoint: bool = false
var _map_layer: CanvasLayer = null
var _map_canvas: Control = null
var _damage_dirs: Array = []
var _kill_toast_timer: float = 0.0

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
	camera.near = 0.18 # boosts GLES3 mobile depth precision to eliminate Z-fighting at roads
	_target_fov = camera_default_fov
	spring_arm.position = Vector3(0.55, 1.92, 0.0)
	spring_arm.spring_length = 4.0
	_target_spring_length = 4.0
	_cam_base_y = 1.92
	spring_arm.collision_mask = 1
	spring_arm.add_excluded_object(get_rid())
	_motion.reset(rotation.y)

	_gun_audio = AudioSynth.spawn(self)
	_footstep_audio = AudioSynth.spawn(self)
	_wind_audio = AudioSynth.spawn(self)
	_parachute_audio = AudioSynth.spawn(self)

	_build_hud()
	_touch_hud = TouchHUD.new()
	add_child(_touch_hud)
	_touch_hud.bind_player(self)
	_load_local_settings()
	_sync_from_settings_manager()
	call_deferred("_init_fx_pools")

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
		next_zone_center = info.get("next_center", safe_zone_center)
		next_zone_radius = float(info.get("next_radius", safe_zone_radius))
		if game_manager.plane or not game_manager.match_started:
			_enter_plane_state()
		else:
			await get_tree().physics_frame
			global_position = game_manager.get_random_safe_spawn(true)
			move_state = MoveState.GROUND
	else:
		move_state = MoveState.GROUND

	refresh_input_mode()

func _init_fx_pools() -> void:
	var scene_root := _get_scene_root()
	if not scene_root:
		return
	var tracer_mesh := BoxMesh.new()
	tracer_mesh.size = Vector3(0.028, 0.028, 1.0)
	var tracer_mat := Characters._mat(Color(1.0, 0.95, 0.6), 0.0, 0.2, 2.0)
	for _i in range(12):
		var tr := MeshInstance3D.new()
		tr.mesh = tracer_mesh
		tr.material_override = tracer_mat
		tr.visible = false
		scene_root.add_child(tr)
		_tracer_pool.append(tr)
	_tracer_timers.resize(_tracer_pool.size())
	_tracer_timers.fill(0.0)

	var fl_mesh := SphereMesh.new()
	fl_mesh.radius = 0.12
	fl_mesh.height = 0.24
	var fl_mat := Characters._mat(Color(1.0, 0.88, 0.35), 0.0, 0.2, 2.5)
	for _i in range(4):
		var fl := MeshInstance3D.new()
		fl.mesh = fl_mesh
		fl.material_override = fl_mat
		fl.visible = false
		scene_root.add_child(fl)
		_flash_pool.append(fl)
	_flash_timers.resize(_flash_pool.size())
	_flash_timers.fill(0.0)

	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.8, 0.3)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 4.0
	_flash_light.shadow_enabled = false
	scene_root.add_child(_flash_light)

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
	_sync_armor_visuals()

func _sync_armor_visuals() -> void:
	var a_lvl: int = Characters.armor_tier(armor_capacity) if armor > 0.5 else 0
	var h_lvl: int = Characters.armor_tier(helmet_capacity) if helmet > 0.5 else 0
	Characters.update_armor_visuals(rig_parts, a_lvl, h_lvl)

func refresh_input_mode() -> void:
	var touch_on := _is_touch_device() or (_touch_hud != null and _touch_hud.visible)
	if touch_on or get_tree().paused or (_map_layer != null and is_instance_valid(_map_layer)) or (_settings_layer != null and is_instance_valid(_settings_layer)):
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
	spring_arm.position = Vector3(0.0, 3.4, 0.0)
	spring_arm.rotation = Vector3(-0.32, 0.0, 0.0)
	spring_arm.spring_length = 22.0
	_target_spring_length = 22.0
	if game_manager and game_manager.plane:
		if _wind_audio:
			_wind_audio.start_continuous(62.0, 0.08, true)
		global_position = game_manager.plane.global_position
		rotation.y = game_manager.plane.rotation.y

func is_airborne_immune() -> bool:
	return move_state == MoveState.PLANE or move_state == MoveState.FREEFALL or move_state == MoveState.PARACHUTE

# ---------- weapons ----------

func _build_weapons() -> void:
	_weapon_nodes = Characters.build_weapon_set(rig_parts["weapon_mount"])

func _update_weapon_visual() -> void:
	for key in _weapon_nodes:
		var wn = _weapon_nodes[key]
		if is_instance_valid(wn):
			var active_w: bool = (key == current_weapon)
			wn.visible = active_w
			if active_w:
				var supp = wn.get_node_or_null("SuppressorMesh")
				if supp:
					supp.visible = weapon_suppressor.get(key, false)
				var rdot = wn.get_node_or_null("RedDotMesh")
				if rdot:
					rdot.visible = weapon_red_dot.get(key, false) or (weapon_scope.get(key, 0) == 1)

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

	# Top-Center: Compass & Kill/Grenade banners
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

	_kill_toast = Label.new()
	_kill_toast.anchor_left = 0.5
	_kill_toast.anchor_top = 0.0
	_kill_toast.anchor_right = 0.5
	_kill_toast.anchor_bottom = 0.0
	_kill_toast.offset_left = -220.0
	_kill_toast.offset_top = 64.0
	_kill_toast.offset_right = 220.0
	_kill_toast.offset_bottom = 96.0
	_kill_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kill_toast.add_theme_font_size_override("font_size", 18)
	_kill_toast.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	_kill_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_kill_toast.add_theme_constant_override("outline_size", 3)
	_kill_toast.visible = false
	_hud_root.add_child(_kill_toast)

	_nade_warn_label = Label.new()
	_nade_warn_label.anchor_left = 0.5
	_nade_warn_label.anchor_top = 0.5
	_nade_warn_label.anchor_right = 0.5
	_nade_warn_label.anchor_bottom = 0.5
	_nade_warn_label.offset_left = -140.0
	_nade_warn_label.offset_top = 42.0
	_nade_warn_label.offset_right = 140.0
	_nade_warn_label.offset_bottom = 68.0
	_nade_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nade_warn_label.text = "! FRAG GRENADE NEARBY !"
	_nade_warn_label.add_theme_font_size_override("font_size", 15)
	_nade_warn_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.15))
	_nade_warn_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_nade_warn_label.add_theme_constant_override("outline_size", 3)
	_nade_warn_label.visible = false
	_hud_root.add_child(_nade_warn_label)

	# Top-Right: Live Old Bhopal Minimap / Radar (click to open Bhopal Map Guide [M])
	_radar = Control.new()
	_radar.anchor_left = 1.0
	_radar.anchor_top = 0.0
	_radar.anchor_right = 1.0
	_radar.anchor_bottom = 0.0
	_radar.offset_left = -164.0
	_radar.offset_top = 18.0
	_radar.offset_right = -20.0
	_radar.offset_bottom = 162.0
	_radar.clip_contents = true
	_radar.mouse_filter = Control.MOUSE_FILTER_STOP
	_radar.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			toggle_map()
		elif ev is InputEventScreenTouch and ev.pressed:
			toggle_map()
	)
	_radar.draw.connect(_draw_radar)
	_hud_root.add_child(_radar)

	_map_hint = Label.new()
	var map_hint := _map_hint
	map_hint.anchor_left = 1.0
	map_hint.anchor_top = 0.0
	map_hint.anchor_right = 1.0
	map_hint.anchor_bottom = 0.0
	map_hint.offset_left = -164.0
	map_hint.offset_top = 164.0
	map_hint.offset_right = -20.0
	map_hint.offset_bottom = 182.0
	map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_hint.text = "[M] MAP   [O] CONTROLS"
	map_hint.add_theme_font_size_override("font_size", 11)
	map_hint.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95, 0.85))
	map_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	map_hint.add_theme_constant_override("outline_size", 2)
	_hud_root.add_child(map_hint)

	_fps_label = Label.new()
	_fps_label.anchor_left = 1.0
	_fps_label.anchor_top = 0.0
	_fps_label.anchor_right = 1.0
	_fps_label.anchor_bottom = 0.0
	_fps_label.offset_left = -164.0
	_fps_label.offset_top = 184.0
	_fps_label.offset_right = -20.0
	_fps_label.offset_bottom = 202.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_label.text = "FPS: --"
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
	_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps_label.add_theme_constant_override("outline_size", 2)
	_hud_root.add_child(_fps_label)

	# Bottom-Center: Context prompt + Breath / Boost / HP / Armor / Stamina + Weapon status
	_bottom_center = VBoxContainer.new()
	_bottom_center.anchor_left = 0.5
	_bottom_center.anchor_top = 1.0
	_bottom_center.anchor_right = 0.5
	_bottom_center.anchor_bottom = 1.0
	_bottom_center.offset_left = -180.0
	_bottom_center.offset_top = -185.0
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

	_breath_bar = ProgressBar.new()
	_breath_bar.max_value = 100.0
	_breath_bar.value = 100.0
	_breath_bar.custom_minimum_size = Vector2(300, 4)
	_breath_bar.visible = false
	UITheme.style_progress_bar(_breath_bar, Color(0.2, 0.85, 1.0), 4)
	_bottom_center.add_child(_breath_bar)

	_boost_bar = ProgressBar.new()
	_boost_bar.max_value = 100.0
	_boost_bar.value = 0.0
	_boost_bar.custom_minimum_size = Vector2(300, 4)
	UITheme.style_progress_bar(_boost_bar, Color(1.0, 0.62, 0.12), 4)
	_bottom_center.add_child(_boost_bar)

	_hp_bar = ProgressBar.new()
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_bar.custom_minimum_size = Vector2(300, 11)
	UITheme.style_progress_bar(_hp_bar, Color(0.95, 0.95, 0.95), 3)
	_bottom_center.add_child(_hp_bar)

	_armor_bar = ProgressBar.new()
	_armor_bar.max_value = 100.0
	_armor_bar.value = armor
	_armor_bar.visible = armor > 0.5
	_armor_bar.custom_minimum_size = Vector2(300, 5)
	UITheme.style_progress_bar(_armor_bar, UITheme.COL_UTILITY, 2)
	_bottom_center.add_child(_armor_bar)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.max_value = max_stamina
	_stamina_bar.value = stamina
	_stamina_bar.visible = stamina < max_stamina - 0.5
	_stamina_bar.custom_minimum_size = Vector2(300, 4)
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

	# Center: Scope overlay, Crosshair, Hitmarker, Directional Damage Arcs
	_scope_overlay = Control.new()
	_scope_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.visible = false
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.draw.connect(_draw_scope_overlay)
	_hud_root.add_child(_scope_overlay)

	_dmg_dir_ctrl = Control.new()
	_dmg_dir_ctrl.anchor_left = 0.5
	_dmg_dir_ctrl.anchor_top = 0.5
	_dmg_dir_ctrl.anchor_right = 0.5
	_dmg_dir_ctrl.anchor_bottom = 0.5
	_dmg_dir_ctrl.offset_left = -160.0
	_dmg_dir_ctrl.offset_top = -160.0
	_dmg_dir_ctrl.offset_right = 160.0
	_dmg_dir_ctrl.offset_bottom = 160.0
	_dmg_dir_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dmg_dir_ctrl.draw.connect(_draw_damage_dirs)
	_hud_root.add_child(_dmg_dir_ctrl)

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

	_quick_chat = QuickChat.new()
	_quick_chat.message_triggered.connect(func(msg_id: String, _spec: Dictionary): send_quick_chat(msg_id))
	_hud_root.add_child(_quick_chat)

func _draw_compass() -> void:
	var w := 300.0
	var ppd := w / 180.0
	_compass.draw_rect(Rect2(0, 0, w, 24), Color(0, 0, 0, 0.4))
	for deg in COMPASS_DIRS.keys():
		var rel: float = wrapf(deg - _heading_deg, -180.0, 180.0)
		if abs(rel) <= 90.0:
			var x := w * 0.5 + rel * ppd
			_compass.draw_string(ThemeDB.fallback_font, Vector2(x - 10, 18), COMPASS_DIRS[deg], HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(1, 1, 1))
	if has_map_waypoint:
		var to_wp := map_waypoint - global_position
		var wp_deg: float = wrapf(rad_to_deg(atan2(to_wp.x, -to_wp.z)), 0.0, 360.0)
		var wp_rel: float = wrapf(wp_deg - _heading_deg, -180.0, 180.0)
		if abs(wp_rel) <= 90.0:
			var wx := w * 0.5 + wp_rel * ppd
			_compass.draw_circle(Vector2(wx, 6.0), 4.5, Color(1.0, 0.85, 0.1))
	if _enemy_ping_timer > 0.0:
		var to_ep := _enemy_ping_pos - global_position
		var ep_deg: float = wrapf(rad_to_deg(atan2(to_ep.x, -to_ep.z)), 0.0, 360.0)
		var ep_rel: float = wrapf(ep_deg - _heading_deg, -180.0, 180.0)
		if abs(ep_rel) <= 90.0:
			var ex := w * 0.5 + ep_rel * ppd
			var diamond := PackedVector2Array([Vector2(ex, 2.0), Vector2(ex + 5.0, 7.0), Vector2(ex, 12.0), Vector2(ex - 5.0, 7.0)])
			_compass.draw_colored_polygon(diamond, Color(1.0, 0.22, 0.20))
	_compass.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, 24), Color(1, 0.9, 0.2), 2.0)

func _draw_radar() -> void:
	var r := 72.0
	var center := Vector2(r, r)
	var scale := r / RADAR_WORLD_RADIUS
	var sz := Vector2(r * 2.0, r * 2.0)
	_radar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.08, 0.11, 0.90))

	# Live Old Bhopal street & water minimap crop centered on the player
	var tex: Texture2D = RealMap.minimap_texture()
	if tex:
		var half_w: float = RealMap.half()
		var map_span: float = half_w * 2.0
		var tex_sz: Vector2 = tex.get_size()
		var px: float = global_position.x
		var pz: float = global_position.z
		var w_min := Vector2(maxf(px - RADAR_WORLD_RADIUS, -half_w), maxf(pz - RADAR_WORLD_RADIUS, -half_w))
		var w_max := Vector2(minf(px + RADAR_WORLD_RADIUS, half_w), minf(pz + RADAR_WORLD_RADIUS, half_w))
		if w_max.x > w_min.x and w_max.y > w_min.y:
			var dst := Rect2(center + (w_min - Vector2(px, pz)) * scale, (w_max - w_min) * scale)
			var src := Rect2(
				(w_min + Vector2(half_w, half_w)) / map_span * tex_sz,
				(w_max - w_min) / map_span * tex_sz
			)
			_radar.draw_texture_rect_region(tex, dst, src, Color(0.95, 0.97, 1.0, 0.88))

	# Subtle tactical crosshair & border frame
	_radar.draw_line(Vector2(center.x, 4.0), Vector2(center.x, sz.y - 4.0), Color(1.0, 1.0, 1.0, 0.08), 1.0)
	_radar.draw_line(Vector2(4.0, center.y), Vector2(sz.x - 4.0, center.y), Color(1.0, 1.0, 1.0, 0.08), 1.0)
	_radar.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.85, 0.92, 1.0, 0.55), false, 1.5)
	var rf := ThemeDB.fallback_font
	_radar.draw_string_outline(rf, Vector2(center.x - 3.0, 11.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color(0, 0, 0, 0.85))
	_radar.draw_string(rf, Vector2(center.x - 3.0, 11.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.88, 0.35))

	var zone_offset := Vector2(safe_zone_center.x - global_position.x, safe_zone_center.z - global_position.z) * scale
	_draw_clipped_ring(center, r, center + zone_offset, safe_zone_radius * scale, Color(0.2, 0.9, 1.0, 0.9), 2.0)

	if next_zone_radius > 0.0 and next_zone_radius < safe_zone_radius:
		var next_off := Vector2(next_zone_center.x - global_position.x, next_zone_center.z - global_position.z) * scale
		_draw_clipped_ring(center, r, center + next_off, next_zone_radius * scale, Color(1.0, 1.0, 1.0, 0.75), 1.2)

	if game_manager:
		var rzs = game_manager.get("active_redzones")
		if rzs is Array:
			for rz in rzs:
				var rp: Vector3 = rz["pos"]
				var roff := Vector2(rp.x - global_position.x, rp.z - global_position.z)
				if roff.length() <= RADAR_WORLD_RADIUS:
					_radar.draw_circle(center + roff * scale, float(rz["radius"]) * scale, Color(1.0, 0.18, 0.1, 0.35))
		var pings = game_manager.get("shot_pings")
		if pings is Array:
			for sp in pings:
				var sp_pos: Vector3 = sp["pos"]
				var soff := Vector2(sp_pos.x - global_position.x, sp_pos.z - global_position.z)
				if soff.length() <= RADAR_WORLD_RADIUS and soff.length() > 1.8:
					_radar.draw_circle(center + soff * scale, 3.2, Color(1.0, 0.42, 0.12, clampf(float(sp["timer"]), 0.2, 1.0)))

	var crate_list: Array = game_manager.get_cached_crates() if game_manager and game_manager.has_method("get_cached_crates") else get_tree().get_nodes_in_group("loot_crate")
	for c in crate_list:
		if not is_instance_valid(c):
			continue
		var off := Vector2(c.global_position.x - global_position.x, c.global_position.z - global_position.z)
		if off.length() <= RADAR_WORLD_RADIUS:
			var is_drop: bool = c.is_in_group("airdrop")
			if is_drop:
				_radar.draw_rect(Rect2(center + off * scale - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.2, 0.18))
			else:
				_radar.draw_circle(center + off * scale, 2.2, Color(1, 0.9, 0.2))

	_draw_enemy_footprints(center, scale)

	var veh_list: Array = game_manager.get_cached_vehicles() if game_manager and game_manager.has_method("get_cached_vehicles") else get_tree().get_nodes_in_group("vehicle")
	for v in veh_list:
		if not is_instance_valid(v):
			continue
		var off2 := Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z)
		if absf(off2.x) <= RADAR_WORLD_RADIUS and absf(off2.y) <= RADAR_WORLD_RADIUS:
			var vp := center + off2 * scale
			var vc: String = str(v.get("vehicle_variant"))
			var vcol := Color(0.22, 0.85, 1.0) if vc == "boat" else Color(0.22, 1.0, 0.36)
			_radar.draw_rect(Rect2(vp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), vcol)

	if game_manager and game_manager.plane and is_instance_valid(game_manager.plane):
		var poff := Vector2(game_manager.plane.global_position.x - global_position.x, game_manager.plane.global_position.z - global_position.z)
		if absf(poff.x) <= RADAR_WORLD_RADIUS and absf(poff.y) <= RADAR_WORLD_RADIUS:
			_radar.draw_circle(center + poff * scale, 4.0, Color(1.0, 0.5, 0.1))

	if has_map_waypoint:
		var woff := Vector2(map_waypoint.x - global_position.x, map_waypoint.z - global_position.z)
		if absf(woff.x) > RADAR_WORLD_RADIUS - 4.0 or absf(woff.y) > RADAR_WORLD_RADIUS - 4.0:
			var m_edge := maxf(absf(woff.x), absf(woff.y))
			woff = woff / maxf(m_edge, 0.001) * (RADAR_WORLD_RADIUS - 5.0)
		_radar.draw_circle(center + woff * scale, 4.0, Color(1.0, 0.92, 0.1))
	if _enemy_ping_timer > 0.0:
		var eoff := Vector2(_enemy_ping_pos.x - global_position.x, _enemy_ping_pos.z - global_position.z)
		if absf(eoff.x) > RADAR_WORLD_RADIUS - 4.0 or absf(eoff.y) > RADAR_WORLD_RADIUS - 4.0:
			var me_edge := maxf(absf(eoff.x), absf(eoff.y))
			eoff = eoff / maxf(me_edge, 0.001) * (RADAR_WORLD_RADIUS - 5.0)
		var ep := center + eoff * scale
		var ed := PackedVector2Array([ep + Vector2(0, -5), ep + Vector2(5, 0), ep + Vector2(0, 5), ep + Vector2(-5, 0)])
		_radar.draw_colored_polygon(ed, Color(1.0, 0.22, 0.20))

	var fwd := -global_transform.basis.z
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	var right2 := Vector2(-f2.y, f2.x)
	var tri := PackedVector2Array([
		center + f2 * 7.5,
		center - f2 * 4.5 + right2 * 4.5,
		center - f2 * 2.5,
		center - f2 * 4.5 - right2 * 4.5,
	])
	_radar.draw_colored_polygon(tri, Color(1.0, 1.0, 1.0))
	_radar.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0.05, 0.08, 0.12, 0.9), 1.2)

func _draw_damage_dirs() -> void:
	if _damage_dirs.is_empty():
		return
	var c := Vector2(160, 160)
	var look_f := -camera.global_transform.basis.z
	var cam_fwd2 := Vector2(look_f.x, look_f.z).normalized()
	var cam_right2 := Vector2(-cam_fwd2.y, cam_fwd2.x)
	for entry in _damage_dirs:
		var src: Vector3 = entry["pos"]
		var alpha: float = clampf(float(entry["timer"]) / 1.4, 0.0, 1.0)
		var to_src := Vector2(src.x - global_position.x, src.z - global_position.z)
		if to_src.length_squared() < 0.01:
			continue
		to_src = to_src.normalized()
		var local_x: float = to_src.dot(cam_right2)
		var local_y: float = -to_src.dot(cam_fwd2)
		var ang: float = atan2(local_y, local_x)
		var p1 := c + Vector2(cos(ang), sin(ang)) * 105.0
		var col := Color(1.0, 0.15, 0.12, alpha * 0.92)
		_dmg_dir_ctrl.draw_arc(c, 118.0, ang - 0.22, ang + 0.22, 10, col, 7.0)
		_dmg_dir_ctrl.draw_circle(p1, 3.5, col)

func _draw_crosshair() -> void:
	if move_state != MoveState.GROUND or (_scope_overlay and _scope_overlay.visible):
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
	if tier <= 1 and weapon_red_dot.get(current_weapon, false):
		# Open Red-Dot reflex housing: clear peripheral vision + crisp glowing dot
		var r_housing: float = minf(sz.x, sz.y) * 0.20
		_scope_overlay.draw_arc(center, r_housing, 0, TAU, 48, Color(0.06, 0.07, 0.09, 0.82), 5.0)
		_scope_overlay.draw_circle(center, 5.5, Color(1.0, 0.12, 0.10, 0.28))
		_scope_overlay.draw_circle(center, 2.4, Color(1.0, 0.18, 0.15, 0.98))
		return

	# Magnified scope (2x / 4x / 8x): dark outer peripheral mask + stadia crosshair
	var rad: float = minf(sz.x, sz.y) * (0.38 if tier <= 1 else (0.34 if tier == 2 else 0.29))
	var outer_r: float = maxf(sz.x, sz.y) * 0.85
	var segs := 48
	var mask_col := Color(0.01, 0.01, 0.02, 0.88 if tier >= 2 else 0.62)
	for i in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var p0 := center + Vector2(cos(a0), sin(a0)) * rad
		var p1 := center + Vector2(cos(a1), sin(a1)) * rad
		var q1 := center + Vector2(cos(a1), sin(a1)) * outer_r
		var q0 := center + Vector2(cos(a0), sin(a0)) * outer_r
		_scope_overlay.draw_colored_polygon(PackedVector2Array([p0, p1, q1, q0]), mask_col)

	_scope_overlay.draw_arc(center, rad, 0, TAU, 64, Color(0, 0, 0, 0.96), 5.0)
	_scope_overlay.draw_line(Vector2(center.x - rad, center.y), Vector2(center.x + rad, center.y), Color(0, 0, 0, 0.82), 1.4)
	_scope_overlay.draw_line(Vector2(center.x, center.y - rad), Vector2(center.x, center.y + rad), Color(0, 0, 0, 0.82), 1.4)
	# Thick outer duplex posts
	var post_in: float = rad * 0.52
	_scope_overlay.draw_line(Vector2(center.x - rad, center.y), Vector2(center.x - post_in, center.y), Color(0, 0, 0, 0.95), 4.0)
	_scope_overlay.draw_line(Vector2(center.x + post_in, center.y), Vector2(center.x + rad, center.y), Color(0, 0, 0, 0.95), 4.0)
	_scope_overlay.draw_line(Vector2(center.x, center.y + post_in), Vector2(center.x, center.y + rad), Color(0, 0, 0, 0.95), 4.0)
	if tier >= 2:
		var ticks := [-4, -3, -2, -1, 1, 2, 3, 4] if tier >= 3 else [-3, -2, -1, 1, 2, 3]
		for t in ticks:
			var off := float(t) * rad * 0.13
			var h_sz := 6.0 if abs(t) == 2 or abs(t) == 4 else 4.0
			_scope_overlay.draw_line(Vector2(center.x + off, center.y - h_sz), Vector2(center.x + off, center.y + h_sz), Color(0, 0, 0, 0.85), 1.4)
			_scope_overlay.draw_line(Vector2(center.x - h_sz, center.y + off), Vector2(center.x + h_sz, center.y + off), Color(0, 0, 0, 0.85), 1.4)
	_scope_overlay.draw_circle(center, 2.4, Color(1.0, 0.15, 0.15, 0.98))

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
	t.timeout.connect(lbl.queue_free) # dropped automatically if the label is already gone

func _refresh_hud(delta: float = 0.0) -> void:
	if not _hp_bar:
		return
	var touch_on := _touch_hud != null and _touch_hud.visible
	var __ob: float = -78.0 if touch_on else -18.0
	if _bottom_center.offset_bottom != __ob:
		_bottom_center.offset_bottom = __ob
		_bottom_center.offset_top = -230.0 if touch_on else -170.0
	_slots_label.visible = not touch_on
	_weapon_label.visible = not touch_on
	if _map_hint:
		_map_hint.visible = not touch_on

	_hp_bar.value = hp
	var hp_frac: float = hp / max(max_hp, 1.0)
	var hp_col: Color = Color(0.95, 0.95, 0.95) if hp_frac > 0.5 else (UITheme.COL_THROW if hp_frac > 0.25 else UITheme.COL_DANGER)
	var hp_fill: StyleBoxFlat = _hp_bar.get_theme_stylebox("fill")
	if hp_fill and hp_fill.bg_color != hp_col:
		UITheme.style_progress_bar(_hp_bar, hp_col, 3)
	if _breath_bar:
		_breath_bar.visible = (move_state == MoveState.SWIMMING and breath < 99.5)
		_breath_bar.value = breath
	if _boost_bar:
		_boost_bar.value = boost
		_boost_bar.visible = boost > 0.5
	_armor_bar.max_value = max(armor_capacity, 1.0)
	_armor_bar.value = armor
	_armor_bar.visible = armor > 0.5
	_stamina_bar.value = stamina
	_stamina_bar.visible = stamina < max_stamina - 0.5

	if _fps_label:
		_fps_label.visible = show_fps
		if show_fps:
			var fps_txt := "FPS: %d  |  Boost: %d%%" % [Engine.get_frames_per_second(), int(boost)]
			if fps_txt != _last_fps_text:
				_last_fps_text = fps_txt
				_fps_label.text = fps_txt

	var status_str := ""
	if _reload_timer > 0.0:
		status_str = " [RELOADING %.1fs]" % _reload_timer
	elif _equip_timer > 0.0:
		status_str = " [DRAWING...]"
	var mode_str := ""
	if bool(WEAPON_TABLE.get(current_weapon, {}).get("auto", false)):
		mode_str = " [AUTO]" if fire_mode_auto.get(current_weapon, true) else " [SINGLE]"
	var att_str := ""
	if current_weapon != "unarmed":
		if weapon_suppressor.get(current_weapon, false):
			att_str += " [SUP]"
		if weapon_quickdraw.get(current_weapon, false):
			att_str += " [QD]"
	var ammo_str := "%d/%d" % [ammo.get(current_weapon, 0), reserve_ammo.get(current_weapon, 0)] if current_weapon != "unarmed" else "--"
	var stance_str := "SWIM" if move_state == MoveState.SWIMMING else ("PRONE" if is_proning else ("SIT" if is_sitting else ("CROUCH" if is_crouching else ("WALK" if is_walking_slow else "STAND"))))
	var w_txt := "%s (%s)%s%s%s | %s | Med:%d Bnd:%d En:%d Pk:%d | Arm:%d Hlm:%d | [4]%s:%d" % [current_weapon.replace("_", " ").capitalize(), ammo_str, mode_str, att_str, status_str, stance_str, medkits, bandages, energy_drinks, painkillers, int(armor), int(helmet), active_throwable.capitalize(), throwables.get(active_throwable, 0)]
	if w_txt != _last_weapon_text:
		_last_weapon_text = w_txt
		_weapon_label.text = w_txt

	var s_parts: Array = []
	for i in range(weapon_slots.size()):
		var wname: String = weapon_slots[i]
		var lbl: String = WEAPON_TABLE[wname]["label"] if wname != "unarmed" else ("Fists" if i == 2 else "Empty")
		var key_tag := "X" if i == 2 else str(i + 1)
		if i == active_slot:
			s_parts.append(">%s:%s<" % [key_tag, lbl])
		else:
			s_parts.append("[%s:%s]" % [key_tag, lbl])
	var slots_txt := "  ".join(s_parts)
	if slots_txt != _last_slots_text:
		_last_slots_text = slots_txt
		_slots_label.text = slots_txt

	if game_manager:
		var info: Dictionary = game_manager.get_safe_zone_info()
		next_zone_center = info.get("next_center", safe_zone_center)
		next_zone_radius = float(info.get("next_radius", safe_zone_radius))
		var alive_txt := "Alive: %d | Kills: %d" % [game_manager.alive_count, kills]
		if alive_txt != _last_alive_text:
			_last_alive_text = alive_txt
			_alive_label.text = alive_txt
		var dist_zone := Vector2(global_position.x - safe_zone_center.x, global_position.z - safe_zone_center.z).length()
		_outside_zone = dist_zone > safe_zone_radius
		var z_txt := ""
		if _outside_zone and not is_airborne_immune():
			z_txt = "OUTSIDE SAFE ZONE! (%.0fm)" % (dist_zone - safe_zone_radius)
			_set_label_color(_zone_label, Color(1.0, 0.35, 0.35))
		else:
			z_txt = "Zone Phase %d | Shrink in %ds" % [game_manager.zone_phase + 1, int(ceil(game_manager.zone_countdown))]
			_set_label_color(_zone_label, Color(0.5, 0.92, 1.0))
		if z_txt != _last_zone_text:
			_last_zone_text = z_txt
			_zone_label.text = z_txt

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
		MoveState.SWIMMING:
			_prompt_label.text = "SWIMMING BHOJTAL — [WASD] Swim | [SHIFT] Sprint | [SPACE] Surface | [C] Dive | O2: %d%%" % int(breath)
		MoveState.GROUND:
			_interact_timer -= delta
			if _interact_timer <= 0.0:
				_update_nearby_interactable()
				_interact_timer = 0.1
			if is_scoped and weapon_scope.get(current_weapon, 0) >= 1:
				_prompt_label.text = "HOLDING BREATH (%.1fs)" % max(0.0, MAX_BREATH_HOLD - breath_held_time) if Input.is_action_pressed("sprint") else "[SPRINT] Hold Breath to Steady Aim"
			elif _nearby_interactable and is_instance_valid(_nearby_interactable):
				if _nearby_interactable.is_in_group("airdrop"):
					_prompt_label.text = "[F] Open SUPPLY CARE PACKAGE"
				elif _nearby_interactable.is_in_group("loot_crate"):
					var lt: String = str(_nearby_interactable.get("loot_type"))
					if lt == "death_crate":
						_prompt_label.text = "[F] Loot Enemy Crate"
					else:
						_prompt_label.text = "[F] Pick up %s" % lt.replace("_", " ").capitalize()
				elif _nearby_interactable.is_in_group("vehicle"):
					var vname: String = _nearby_interactable.get_display_name() if _nearby_interactable.has_method("get_display_name") else "Auto-Rickshaw"
					_prompt_label.text = "[F] Drive %s" % vname
			elif auto_run:
				_prompt_label.text = "AUTO-RUN ON ([=] or S to Cancel)"
			else:
				_prompt_label.text = ""

	_radar_timer -= delta
	var radar_due := _radar_timer <= 0.0
	if touch_on and _prompt_label.text != "":
		_prompt_label.text = _touch_prompt(_prompt_label.text)
	if _touch_hud:
		var hkey := "%d|%s|%s|%s|%s|%d|%d" % [move_state, current_weapon, is_scoped, is_crouching, is_proning, 1 if _nearby_interactable != null else 0, active_slot]
		if radar_due or hkey != _last_hud_sync_key:
			_last_hud_sync_key = hkey
			_touch_hud.sync_hud(self)

	var look_fwd := -camera.global_transform.basis.z
	_heading_deg = wrapf(rad_to_deg(atan2(look_fwd.x, -look_fwd.z)), 0.0, 360.0)
	var xhair_key := "%d|%s|%s|%s|%s|%s" % [move_state, is_scoped, is_proning, is_crouching, _nearby_interactable != null, current_weapon]
	if xhair_key != _last_crosshair_key or _bloom > 0.001 or _crosshair_dirty:
		_last_crosshair_key = xhair_key
		_crosshair_dirty = false
		_crosshair.queue_redraw()
	if radar_due:
		_radar_timer = 0.066 # 15 Hz throttle avoids per-frame Canvas draw churn
		_compass.queue_redraw()
		_radar.queue_redraw()
		if _dmg_dir_ctrl:
			_dmg_dir_ctrl.queue_redraw()
		if _map_canvas and _map_layer and is_instance_valid(_map_layer):
			_map_canvas.queue_redraw()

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

	if _kill_toast and _kill_toast_timer > 0.0:
		_kill_toast_timer -= delta
		if _kill_toast_timer <= 0.0:
			_kill_toast.visible = false

func _on_alive_count_changed(count: int) -> void:
	if _alive_label:
		_alive_label.text = "Alive: %d | Kills: %d" % [count, kills]

func _on_safe_zone_updated(center: Vector3, radius: float) -> void:
	safe_zone_center = center
	safe_zone_radius = radius
	if game_manager:
		var info: Dictionary = game_manager.get_safe_zone_info()
		next_zone_center = info.get("next_center", safe_zone_center)
		next_zone_radius = float(info.get("next_radius", safe_zone_radius))

func toggle_quick_chat() -> void:
	if _quick_chat == null or not is_instance_valid(_quick_chat):
		return
	_quick_chat.toggle()
	if _quick_chat.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		refresh_input_mode()

func send_quick_chat(msg_id: String) -> void:
	var spec := QuickChat.lookup(msg_id)
	if spec.is_empty():
		return
	var has_ping: bool = bool(spec.get("ping", false))
	var ping_pos := global_position
	if has_ping and camera and is_instance_valid(camera):
		var origin := camera.global_position
		var aim_dir := -camera.global_transform.basis.z
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(origin, origin + aim_dir * 180.0)
		q.exclude = [self]
		var res := space.intersect_ray(q)
		ping_pos = Vector3(res.position) if res else origin + aim_dir * 70.0
	receive_quick_chat("You", msg_id, ping_pos, has_ping)
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("send_quick_chat"):
		net.send_quick_chat(msg_id, ping_pos, has_ping)
	refresh_input_mode()

func receive_quick_chat(sender_name: String, msg_id: String, ping_pos: Vector3, has_ping: bool) -> void:
	if _quick_chat and is_instance_valid(_quick_chat):
		_quick_chat.play_radio_message(sender_name, msg_id)
	if has_ping:
		_enemy_ping_pos = ping_pos
		_enemy_ping_timer = 8.0

func toggle_map() -> void:
	if _map_layer and is_instance_valid(_map_layer):
		_map_layer.queue_free()
		_map_layer = null
		_map_canvas = null
		refresh_input_mode()
		return

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_map_layer = CanvasLayer.new()
	_map_layer.layer = 26
	_map_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_map_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.06, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(536, 576)
	UITheme.apply_panel(panel, UITheme.COL_GOLD, 12)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "BHOPAL CITY MAP GUIDE — Tap to Pin  |  [M] Close"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	UITheme.apply_gold_text(title)
	hdr.add_child(title)

	var set_btn := Button.new()
	set_btn.text = "Controls"
	set_btn.pressed.connect(func(): open_settings_menu())
	hdr.add_child(set_btn)

	var clr_btn := Button.new()
	clr_btn.text = "Clear Pin"
	clr_btn.pressed.connect(func():
		has_map_waypoint = false
		if _map_canvas:
			_map_canvas.queue_redraw()
	)
	hdr.add_child(clr_btn)

	var cls_btn := Button.new()
	cls_btn.text = "Close"
	cls_btn.pressed.connect(toggle_map)
	hdr.add_child(cls_btn)

	# Quick-pin strip for iconic Old Bhopal landmarks (wraps cleanly across rows)
	var pin_flow := HFlowContainer.new()
	pin_flow.custom_minimum_size = Vector2(520, 0)
	pin_flow.add_theme_constant_override("h_separation", 4)
	pin_flow.add_theme_constant_override("v_separation", 4)
	vbox.add_child(pin_flow)

	var seen_lm := {}
	for lm in MapData.LANDMARKS:
		var lm_name: String = String(lm["name"])
		if seen_lm.has(lm_name):
			continue
		seen_lm[lm_name] = true
		var lm_pos: Vector2 = lm["pos"] as Vector2
		var btn := Button.new()
		btn.text = " %s " % lm_name
		btn.custom_minimum_size = Vector2(0, 22)
		btn.add_theme_font_size_override("font_size", 10)
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(0.10, 0.16, 0.24, 0.92)
		pill.border_color = Color(0.95, 0.76, 0.28, 0.55)
		pill.set_border_width_all(1)
		pill.set_corner_radius_all(5)
		pill.content_margin_left = 7
		pill.content_margin_right = 7
		pill.content_margin_top = 2
		pill.content_margin_bottom = 2
		btn.add_theme_stylebox_override("normal", pill)
		var pill_h: StyleBoxFlat = pill.duplicate()
		pill_h.bg_color = Color(0.18, 0.28, 0.42, 0.98)
		btn.add_theme_stylebox_override("hover", pill_h)
		btn.add_theme_color_override("font_color", Color(0.96, 0.92, 0.78))
		var target_pos := lm_pos
		btn.pressed.connect(func():
			map_waypoint = Vector3(target_pos.x, 0.0, target_pos.y)
			has_map_waypoint = true
			if _map_canvas:
				_map_canvas.queue_redraw()
		)
		pin_flow.add_child(btn)

	_map_canvas = Control.new()
	_map_canvas.custom_minimum_size = Vector2(468, 468)
	_map_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_map_canvas.draw.connect(_draw_tactical_map)
	_map_canvas.gui_input.connect(_on_map_input)
	vbox.add_child(_map_canvas)

	var legend := Label.new()
	legend.text = "● You    ◆ Landmark    ■ 4W / SUV    ● Bike / Auto    ▲ Boat    ■ Airdrop    ○ Safe Zone"
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 11)
	legend.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96, 0.92))
	vbox.add_child(legend)

func open_settings_menu() -> void:
	if _settings_layer and is_instance_valid(_settings_layer):
		_settings_layer.queue_free()
		_settings_layer = null
		_rebind_action = ""
		_rebind_btn = null
		get_tree().paused = (_pause_layer != null and is_instance_valid(_pause_layer))
		refresh_input_mode()
		return

	if ResourceLoader.exists("res://scripts/settings_ui.gd"):
		var sui_script: Script = load("res://scripts/settings_ui.gd") as Script
		if sui_script and sui_script.can_instantiate():
			var ui_inst: Node = sui_script.new()
			if ui_inst and ui_inst.has_method("open_in_match"):
				_settings_layer = ui_inst as CanvasLayer
				add_child(ui_inst)
				ui_inst.call("open_in_match", self, func():
					_settings_layer = null
					_sync_from_settings_manager()
					get_tree().paused = (_pause_layer != null and is_instance_valid(_pause_layer))
					refresh_input_mode()
				)
				return
			elif ui_inst:
				ui_inst.queue_free()

	_open_builtin_settings_ui()

func _sync_from_settings_manager() -> void:
	if not ResourceLoader.exists("res://scripts/settings_manager.gd"):
		return
	var sm: Script = load("res://scripts/settings_manager.gd") as Script
	if not sm:
		return
	sm.call("ensure_loaded")
	sm.call("apply_to_player", self)
	sm.call("apply_graphics", _get_scene_root())
	ads_sens_mult = float(sm.get("ads_sensitivity_mult")) if sm.get("ads_sensitivity_mult") != null else ads_sens_mult
	scope_sens_mult = float(sm.get("scoped_sensitivity_mult")) if sm.get("scoped_sensitivity_mult") != null else scope_sens_mult
	gyro_ads_only = bool(sm.get("gyro_ads_only")) if sm.get("gyro_ads_only") != null else gyro_ads_only
	aim_assist = bool(sm.get("aim_assist")) if sm.get("aim_assist") != null else aim_assist
	invert_y = bool(sm.get("invert_y")) if sm.get("invert_y") != null else invert_y
	hold_to_ads = bool(sm.get("ads_hold_mode")) if sm.get("ads_hold_mode") != null else hold_to_ads
	hold_to_lean = bool(sm.get("lean_hold_mode")) if sm.get("lean_hold_mode") != null else hold_to_lean
	show_fps = bool(sm.get("show_fps")) if sm.get("show_fps") != null else show_fps
	render_scale = float(sm.get("render_scale")) if sm.get("render_scale") != null else render_scale

func _open_builtin_settings_ui() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_settings_layer = CanvasLayer.new()
	_settings_layer.layer = 31
	_settings_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_settings_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 520)
	UITheme.apply_panel(panel, UITheme.COL_UTILITY, 16)
	center.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	panel.add_child(root_vb)

	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "IN-MATCH CONTROLS, SENSITIVITY & FPS SETTINGS"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 16)
	UITheme.apply_gold_text(ttl)
	hdr.add_child(ttl)

	var close_btn := Button.new()
	close_btn.text = "Save & Close"
	UITheme.apply_action_button(close_btn, UITheme.COL_HEAL, 12, 13)
	close_btn.pressed.connect(func():
		_save_local_settings()
		open_settings_menu()
	)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 440)
	root_vb.add_child(scroll)
	TouchScroll.attach(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	_add_slider_row(list, "Look Sensitivity", 0.001, 0.010, 0.0005, mouse_sensitivity, func(v: float): mouse_sensitivity = v)
	_add_slider_row(list, "ADS Sensitivity Mult", 0.2, 1.5, 0.05, ads_sens_mult, func(v: float): ads_sens_mult = v)
	_add_slider_row(list, "Scope (2x-8x) Mult", 0.15, 1.2, 0.05, scope_sens_mult, func(v: float): scope_sens_mult = v)
	_add_slider_row(list, "Gyro Sensitivity", 0.5, 5.0, 0.1, gyro_sensitivity, func(v: float): gyro_sensitivity = v)
	_add_slider_row(list, "Camera FOV", 60.0, 95.0, 1.0, camera_default_fov, func(v: float):
		camera_default_fov = v
		if not is_scoped:
			_target_fov = v
	)
	_add_slider_row(list, "Render Scale (FPS Boost)", 0.55, 1.0, 0.05, render_scale, func(v: float):
		render_scale = v
		get_viewport().scaling_3d_scale = v
	)

	var chk_row := GridContainer.new()
	chk_row.columns = 2
	list.add_child(chk_row)
	_add_check(chk_row, "Invert Y-Axis", invert_y, func(on: bool): invert_y = on)
	_add_check(chk_row, "Hold to ADS", hold_to_ads, func(on: bool): hold_to_ads = on)
	_add_check(chk_row, "Hold to Lean (Q/E)", hold_to_lean, func(on: bool): hold_to_lean = on)
	_add_check(chk_row, "Gyroscope Look", gyro_enabled, func(on: bool): set_gyro_enabled(on))
	_add_check(chk_row, "Show FPS Counter", show_fps, func(on: bool): show_fps = on)
	_add_check(chk_row, "Dynamic Shadows", shadows_enabled, func(on: bool):
		shadows_enabled = on
		var sr := _get_scene_root()
		var sun = sr.get_node_or_null("DirectionalLight3D") if sr else null
		if sun and sun is DirectionalLight3D:
			sun.shadow_enabled = on
	)

	var kb_hdr := Label.new()
	kb_hdr.text = "KEYBINDS (Click any key to rebind live in-match):"
	kb_hdr.add_theme_color_override("font_color", Color(0.5, 0.92, 1.0))
	list.add_child(kb_hdr)

	var kb_grid := GridContainer.new()
	kb_grid.columns = 2
	kb_grid.add_theme_constant_override("h_separation", 10)
	kb_grid.add_theme_constant_override("v_separation", 6)
	list.add_child(kb_grid)

	for act in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "walk", "crouch", "sit", "prone", "lean_left", "lean_right", "interact", "reload", "use_medkit", "use_bandage", "use_boost", "throw_grenade", "cycle_throwable", "toggle_map", "toggle_inventory", "headlight", "freelook", "auto_run"]:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.text = act.replace("_", " ").capitalize()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var kbtn := Button.new()
		kbtn.custom_minimum_size = Vector2(90, 30)
		kbtn.text = _action_key_label(act)
		var a_name: String = act
		kbtn.pressed.connect(func():
			_rebind_action = a_name
			_rebind_btn = kbtn
			kbtn.text = "Press Key..."
		)
		row.add_child(kbtn)
		kb_grid.add_child(row)

	if _touch_hud:
		var th_btn := Button.new()
		th_btn.text = "Customize Touch HUD Buttons"
		th_btn.custom_minimum_size = Vector2(0, 36)
		th_btn.pressed.connect(func():
			_save_local_settings()
			open_settings_menu()
			_touch_hud.visible = true
			_touch_hud.enter_edit_mode()
		)
		list.add_child(th_btn)

func _add_slider_row(parent: Control, label_txt: String, min_v: float, max_v: float, step_v: float, init_v: float, cb: Callable) -> void:
	var h := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "%s: %.3f" % [label_txt, init_v] if step_v < 0.01 else "%s: %.2f" % [label_txt, init_v]
	lbl.custom_minimum_size = Vector2(220, 0)
	h.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = init_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(val: float):
		lbl.text = "%s: %.3f" % [label_txt, val] if step_v < 0.01 else "%s: %.2f" % [label_txt, val]
		cb.call(val)
	)
	h.add_child(sl)
	parent.add_child(h)

func _add_check(parent: Control, txt: String, init_val: bool, cb: Callable) -> void:
	var c := CheckBox.new()
	c.text = txt
	c.button_pressed = init_val
	c.toggled.connect(cb)
	parent.add_child(c)

func _action_key_label(action: String) -> String:
	var evs := InputMap.action_get_events(action)
	for ev in evs:
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.keycode if ev.keycode != 0 else ev.physical_keycode)
	return "--"

func apply_settings(cfg: Dictionary) -> void:
	if cfg.has("mouse_sensitivity"):
		mouse_sensitivity = float(cfg["mouse_sensitivity"])
	if cfg.has("ads_sens_mult"):
		ads_sens_mult = float(cfg["ads_sens_mult"])
	if cfg.has("scope_sens_mult"):
		scope_sens_mult = float(cfg["scope_sens_mult"])
	if cfg.has("gyro_enabled"):
		set_gyro_enabled(bool(cfg["gyro_enabled"]))
	if cfg.has("gyro_sensitivity"):
		gyro_sensitivity = float(cfg["gyro_sensitivity"])
	if cfg.has("invert_y"):
		invert_y = bool(cfg["invert_y"])
	if cfg.has("hold_to_ads"):
		hold_to_ads = bool(cfg["hold_to_ads"])
	if cfg.has("hold_to_lean"):
		hold_to_lean = bool(cfg["hold_to_lean"])
	if cfg.has("fov"):
		camera_default_fov = float(cfg["fov"])
		if not is_scoped:
			_target_fov = camera_default_fov
	if cfg.has("show_fps"):
		show_fps = bool(cfg["show_fps"])
	if cfg.has("render_scale"):
		render_scale = clampf(float(cfg["render_scale"]), 0.5, 1.0)
		get_viewport().scaling_3d_scale = render_scale
	if cfg.has("shadows_enabled"):
		shadows_enabled = bool(cfg["shadows_enabled"])
		var sr := _get_scene_root()
		var sun = sr.get_node_or_null("DirectionalLight3D") if sr else null
		if sun and sun is DirectionalLight3D:
			sun.shadow_enabled = shadows_enabled

func _save_local_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "ads_sens_mult", ads_sens_mult)
	cfg.set_value("controls", "scope_sens_mult", scope_sens_mult)
	cfg.set_value("controls", "gyro_enabled", gyro_enabled)
	cfg.set_value("controls", "gyro_sensitivity", gyro_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "hold_to_ads", hold_to_ads)
	cfg.set_value("controls", "hold_to_lean", hold_to_lean)
	cfg.set_value("controls", "fov", camera_default_fov)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "shadows_enabled", shadows_enabled)
	for act in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "walk", "crouch", "sit", "prone", "lean_left", "lean_right", "interact", "reload", "use_medkit", "use_bandage", "use_boost", "throw_grenade", "cycle_throwable", "toggle_map", "toggle_inventory", "headlight", "freelook", "auto_run"]:
		var evs := InputMap.action_get_events(act)
		for ev in evs:
			if ev is InputEventKey:
				cfg.set_value("keys", act, int(ev.keycode if ev.keycode != 0 else ev.physical_keycode))
				break
	cfg.save(LOCAL_SETTINGS_PATH)

func _load_local_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LOCAL_SETTINGS_PATH) != OK:
		return
	var d := {
		"mouse_sensitivity": float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)),
		"ads_sens_mult": float(cfg.get_value("controls", "ads_sens_mult", ads_sens_mult)),
		"scope_sens_mult": float(cfg.get_value("controls", "scope_sens_mult", scope_sens_mult)),
		"gyro_enabled": bool(cfg.get_value("controls", "gyro_enabled", gyro_enabled)),
		"gyro_sensitivity": float(cfg.get_value("controls", "gyro_sensitivity", gyro_sensitivity)),
		"invert_y": bool(cfg.get_value("controls", "invert_y", invert_y)),
		"hold_to_ads": bool(cfg.get_value("controls", "hold_to_ads", hold_to_ads)),
		"hold_to_lean": bool(cfg.get_value("controls", "hold_to_lean", hold_to_lean)),
		"fov": float(cfg.get_value("controls", "fov", camera_default_fov)),
		"show_fps": bool(cfg.get_value("graphics", "show_fps", show_fps)),
		"render_scale": float(cfg.get_value("graphics", "render_scale", render_scale)),
		"shadows_enabled": bool(cfg.get_value("graphics", "shadows_enabled", shadows_enabled))
	}
	apply_settings(d)
	if cfg.has_section("keys"):
		for act in cfg.get_section_keys("keys"):
			var kc: int = int(cfg.get_value("keys", act, 0))
			if kc > 0 and InputMap.has_action(act):
				InputMap.action_erase_events(act)
				var ev := InputEventKey.new()
				ev.keycode = kc
				InputMap.action_add_event(act, ev)

func _on_map_input(event: InputEvent) -> void:
	var click_pos := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
	if click_pos.x < 0.0 or not _map_canvas:
		return
	var sz := _map_canvas.size
	var m_size: float = RealMap.half() * 2.0
	var side: float = minf(sz.x, sz.y)
	var org := sz * 0.5
	var sc: float = side / m_size
	var wx: float = clampf((click_pos.x - org.x) / maxf(sc, 0.001), -RealMap.half(), RealMap.half())
	var wz: float = clampf((click_pos.y - org.y) / maxf(sc, 0.001), -RealMap.half(), RealMap.half())
	map_waypoint = Vector3(wx, 0.0, wz)
	has_map_waypoint = true
	_map_canvas.queue_redraw()

func _draw_tactical_map() -> void:
	if not _map_canvas:
		return
	var sz := _map_canvas.size
	var m_size: float = RealMap.half() * 2.0
	var sc: float = minf(sz.x, sz.y) / m_size
	var org := sz * 0.5
	var map_rect := Rect2(org - Vector2(m_size, m_size) * 0.5 * sc, Vector2(m_size, m_size) * sc)

	# Real Old Bhopal City Map Guide (OSM roads, lakes, landmarks, mohallas)
	_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.07, 0.09))
	RealMap.draw_map(_map_canvas, map_rect, true, 12)

	# Tactical 6x6 coordinate grid (A-F across, 1-6 down, ~217m per sector)
	var mf := ThemeDB.fallback_font
	var cols := ["A", "B", "C", "D", "E", "F"]
	var step: float = map_rect.size.x / 6.0
	for gi in range(7):
		var gx: float = map_rect.position.x + float(gi) * step
		var gy: float = map_rect.position.y + float(gi) * step
		_map_canvas.draw_line(Vector2(gx, map_rect.position.y), Vector2(gx, map_rect.end.y), Color(1.0, 1.0, 1.0, 0.14), 1.0)
		_map_canvas.draw_line(Vector2(map_rect.position.x, gy), Vector2(map_rect.end.x, gy), Color(1.0, 1.0, 1.0, 0.14), 1.0)
		if gi < 6:
			_map_canvas.draw_string_outline(mf, Vector2(gx + step * 0.5 - 3.0, map_rect.position.y + 12.0), cols[gi], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(0, 0, 0, 0.85))
			_map_canvas.draw_string(mf, Vector2(gx + step * 0.5 - 3.0, map_rect.position.y + 12.0), cols[gi], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.90, 0.55, 0.92))
			_map_canvas.draw_string_outline(mf, Vector2(map_rect.position.x + 5.0, gy + step * 0.5 + 4.0), str(gi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(0, 0, 0, 0.85))
			_map_canvas.draw_string(mf, Vector2(map_rect.position.x + 5.0, gy + step * 0.5 + 4.0), str(gi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.90, 0.55, 0.92))
	_map_canvas.draw_rect(map_rect, Color(0.95, 0.76, 0.25, 0.72), false, 1.6)

	# Blue Zone & White Next Safe Zone
	var zc := org + Vector2(safe_zone_center.x, safe_zone_center.z) * sc
	_map_canvas.draw_circle(zc, safe_zone_radius * sc, Color(0.15, 0.65, 1.0, 0.12))
	_map_canvas.draw_arc(zc, safe_zone_radius * sc, 0, TAU, 64, Color(0.25, 0.85, 1.0, 0.92), 2.2)
	if next_zone_radius > 0.0 and next_zone_radius < safe_zone_radius:
		var nc := org + Vector2(next_zone_center.x, next_zone_center.z) * sc
		_map_canvas.draw_arc(nc, next_zone_radius * sc, 0, TAU, 64, Color(1.0, 1.0, 1.0, 0.92), 1.8)

	# Redzone danger circles
	if game_manager:
		var rzs = game_manager.get("active_redzones")
		if rzs is Array:
			for rz in rzs:
				var rp: Vector3 = rz["pos"]
				_map_canvas.draw_circle(org + Vector2(rp.x, rp.z) * sc, float(rz["radius"]) * sc, Color(1.0, 0.15, 0.1, 0.38))

	# Real drivable Vehicles differentiated by class (SUV/4W, Bike/Auto, Upper Lake Boat)
	for v in get_tree().get_nodes_in_group("vehicle"):
		if not is_instance_valid(v):
			continue
		var vp := org + Vector2(v.global_position.x, v.global_position.z) * sc
		var vc: String = str(v.get("vehicle_variant"))
		if vc == "boat":
			var btri := PackedVector2Array([vp + Vector2(0, -5), vp + Vector2(4.5, 4), vp + Vector2(-4.5, 4)])
			_map_canvas.draw_colored_polygon(btri, Color(0.22, 0.86, 1.0))
			_map_canvas.draw_polyline(PackedVector2Array([btri[0], btri[1], btri[2], btri[0]]), Color(0.02, 0.12, 0.18), 1.1)
		elif vc == "motorcycle" or vc == "auto_rickshaw":
			_map_canvas.draw_circle(vp, 3.6, Color(0.05, 0.14, 0.06))
			_map_canvas.draw_circle(vp, 2.7, Color(0.45, 1.0, 0.32))
		else:
			_map_canvas.draw_rect(Rect2(vp - Vector2(4.0, 3.0), Vector2(8.0, 6.0)), Color(0.04, 0.14, 0.05))
			_map_canvas.draw_rect(Rect2(vp - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), Color(0.22, 1.0, 0.36))

	for d in get_tree().get_nodes_in_group("airdrop"):
		if is_instance_valid(d):
			var dp := org + Vector2(d.global_position.x, d.global_position.z) * sc
			_map_canvas.draw_rect(Rect2(dp - Vector2(5.5, 5.5), Vector2(11.0, 11.0)), Color(0.15, 0.02, 0.02))
			_map_canvas.draw_rect(Rect2(dp - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), Color(1.0, 0.22, 0.16))
	if game_manager and game_manager.plane and is_instance_valid(game_manager.plane):
		var pp := org + Vector2(game_manager.plane.global_position.x, game_manager.plane.global_position.z) * sc
		_map_canvas.draw_circle(pp, 6.5, Color(1.0, 0.55, 0.1))

	# Scale Bar (200m) + North badge
	var sb_len: float = 200.0 * sc
	var sb_p := Vector2(map_rect.position.x + 10.0, map_rect.end.y - 12.0)
	_map_canvas.draw_rect(Rect2(sb_p - Vector2(4.0, 13.0), Vector2(sb_len + 8.0, 17.0)), Color(0, 0, 0, 0.55))
	_map_canvas.draw_line(sb_p, sb_p + Vector2(sb_len, 0.0), Color.WHITE, 2.0)
	_map_canvas.draw_line(sb_p, sb_p - Vector2(0.0, 4.0), Color.WHITE, 1.5)
	_map_canvas.draw_line(sb_p + Vector2(sb_len, 0.0), sb_p + Vector2(sb_len, -4.0), Color.WHITE, 1.5)
	_map_canvas.draw_string(mf, sb_p + Vector2(3.0, -3.0), "200m", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

	var n_pos := Vector2(map_rect.end.x - 18.0, map_rect.position.y + 18.0)
	_map_canvas.draw_circle(n_pos, 11.0, Color(0.05, 0.08, 0.12, 0.80))
	_map_canvas.draw_string(mf, n_pos + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.30))

	# Waypoint & dotted route + live distance readout
	var pl_p := org + Vector2(global_position.x, global_position.z) * sc
	if has_map_waypoint:
		var wp := org + Vector2(map_waypoint.x, map_waypoint.z) * sc
		_map_canvas.draw_dashed_line(pl_p, wp, Color(1.0, 0.9, 0.15, 0.82), 1.8, 5.0)
		_map_canvas.draw_circle(wp, 6.5, Color(1.0, 0.88, 0.15))
		_map_canvas.draw_arc(wp, 9.0, 0, TAU, 24, Color(0.1, 0.08, 0.0, 0.9), 1.5)
		var dist_m: int = roundi(Vector2(map_waypoint.x - global_position.x, map_waypoint.z - global_position.z).length())
		var dlbl: String = "%dm" % dist_m
		_map_canvas.draw_string_outline(mf, wp + Vector2(8.0, -4.0), dlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color(0, 0, 0, 0.85))
		_map_canvas.draw_string(mf, wp + Vector2(8.0, -4.0), dlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.92, 0.25))

	# Player directional chevron marker
	var fwd := -global_transform.basis.z
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	var r2 := Vector2(-f2.y, f2.x)
	var ptri := PackedVector2Array([
		pl_p + f2 * 10.0,
		pl_p - f2 * 6.0 + r2 * 6.0,
		pl_p - f2 * 3.0,
		pl_p - f2 * 6.0 - r2 * 6.0,
	])
	_map_canvas.draw_colored_polygon(ptri, Color(1.0, 1.0, 1.0))
	_map_canvas.draw_polyline(PackedVector2Array([ptri[0], ptri[1], ptri[2], ptri[3], ptri[0]]), Color(0.05, 0.08, 0.12), 1.5)

# ---------- input ----------

func apply_look_delta(delta: Vector2) -> void:
	var zoom_scale: float = camera.fov / max(camera_default_fov, 1.0)
	var sens_mult: float = 1.0
	if is_scoped:
		var stier: int = weapon_scope.get(current_weapon, 0)
		sens_mult = scope_sens_mult if stier >= 2 else ads_sens_mult
	var sens: float = mouse_sensitivity * zoom_scale * sens_mult
	var dy: float = -delta.y if invert_y else delta.y
	if dy > 0.0 and _recoil_recover_x > 0.0:
		_recoil_recover_x = maxf(0.0, _recoil_recover_x - dy * sens)
	if move_state == MoveState.DRIVING:
		_cam_orbit_yaw = wrapf(_cam_orbit_yaw - delta.x * sens, -PI, PI)
		_cam_orbit_pitch = clamp(_cam_orbit_pitch - dy * sens, -0.85, 0.45)
		_drive_look_idle = 0.0
		spring_arm.rotation.y = _cam_orbit_yaw
		spring_arm.rotation.x = _cam_orbit_pitch
	elif move_state == MoveState.PLANE or freelook_active:
		spring_arm.rotation.y = wrapf(spring_arm.rotation.y - delta.x * sens, -PI, PI)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - dy * sens, -1.25, 1.15)
	else:
		rotate_y(-delta.x * sens)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - dy * sens, -1.25, 1.15)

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
	if gyro_ads_only and not is_scoped:
		return
	var gyro := Input.get_gyroscope()
	if gyro.length_squared() < 0.000001:
		return
	if not _gyro_calibrated:
		# Only capture stationary drift (< 0.06 rad/s) as zero-bias so moving hands don't lock in offset
		if gyro.length() < 0.06:
			_gyro_bias = gyro
			_gyro_calibrated = true
			return
	var g := gyro - _gyro_bias
	if g.length_squared() < 0.00015: # deadzone (~0.012 rad/s) prevents hand micro-drift
		return
	g.x = clampf(g.x, -6.0, 6.0)
	g.y = clampf(g.y, -6.0, 6.0)
	var zoom_scale: float = camera.fov / maxf(camera_default_fov, 1.0)
	var sens_mult: float = 1.0
	if is_scoped:
		var stier: int = weapon_scope.get(current_weapon, 0)
		sens_mult = scope_sens_mult if stier >= 2 else ads_sens_mult
	# Flipped from the initial guess after on-device testing reported inverted look.
	var yaw := g.y * gyro_sensitivity * zoom_scale * sens_mult * delta
	var pitch := g.x * gyro_sensitivity * zoom_scale * sens_mult * delta
	if move_state == MoveState.PLANE or freelook_active:
		spring_arm.rotation.y = wrapf(spring_arm.rotation.y + yaw, -PI, PI)
	else:
		rotate_y(yaw)
	spring_arm.rotation.x = clamp(spring_arm.rotation.x + pitch, -1.25, 1.15)

func _apply_aim_assist(delta: float) -> void:
	if not aim_assist or current_weapon == "unarmed" or freelook_active:
		return
	if not (is_scoped or _fire_held or _combat_aim_timer > 0.0):
		return
	var max_range: float = minf(float(WEAPON_TABLE[current_weapon]["range"]), 140.0)
	var cam_from := camera.global_position
	var cam_dir := -camera.global_transform.basis.z
	var ray_start := cam_from + cam_dir * maxf(0.4, spring_arm.get_hit_length() + 0.40)
	var min_cos: float = cos(deg_to_rad(3.4 if is_scoped else 4.8))
	var best_dot := min_cos
	var best_pt := Vector3.ZERO
	var found := false
	var space_state := get_world_3d().direct_space_state
	for b in get_tree().get_nodes_in_group("bot"):
		if not is_instance_valid(b) or (b.has_method("is_airborne_immune") and b.is_airborne_immune()):
			continue
		if b.get("hp") != null and float(b.get("hp")) <= 0.0:
			continue
		var tgt: Vector3 = b.global_position + Vector3(0.0, 1.32, 0.0)
		var to_b := tgt - cam_from
		var dist := to_b.length()
		if dist < 1.2 or dist > max_range:
			continue
		var d_val := cam_dir.dot(to_b / dist)
		if d_val > best_dot:
			var los_q := PhysicsRayQueryParameters3D.create(ray_start, tgt)
			los_q.collision_mask = 1
			los_q.exclude = [self]
			var los := space_state.intersect_ray(los_q)
			if los.is_empty() or los.collider == b:
				best_dot = d_val
				best_pt = tgt
				found = true
	if not found:
		return
	var aim_vec := (best_pt - cam_from).normalized()
	var target_yaw: float = atan2(-aim_vec.x, -aim_vec.z)
	var target_pitch: float = clampf(atan2(aim_vec.y, maxf(Vector2(aim_vec.x, aim_vec.z).length(), 0.01)), -1.25, 1.15)
	var max_step: float = (2.2 if is_scoped else 3.2) * delta
	var dyaw: float = clampf(angle_difference(rotation.y, target_yaw), -max_step, max_step)
	var dpitch: float = clampf(target_pitch - spring_arm.rotation.x, -max_step, max_step)
	rotate_y(dyaw * 0.65)
	spring_arm.rotation.x = clampf(spring_arm.rotation.x + dpitch * 0.65, -1.25, 1.15)

func _find_aim_assist_point(cam_from: Vector3, cam_dir: Vector3, max_range: float) -> Dictionary:
	var out := {"found": false, "point": Vector3.ZERO}
	if not aim_assist or current_weapon == "unarmed":
		return out
	var scan_range: float = minf(max_range, 160.0)
	var min_cos: float = cos(deg_to_rad(1.5 if is_scoped else 2.3))
	var best_dot := min_cos
	var space_state := get_world_3d().direct_space_state
	for b in get_tree().get_nodes_in_group("bot"):
		if not is_instance_valid(b) or (b.has_method("is_airborne_immune") and b.is_airborne_immune()):
			continue
		if b.get("hp") != null and float(b.get("hp")) <= 0.0:
			continue
		var chest_pt: Vector3 = b.global_position + Vector3(0.0, 1.26, 0.0)
		var head_pt: Vector3 = b.global_position + Vector3(0.0, 1.58, 0.0)
		for pt in [head_pt, chest_pt]:
			var to_p: Vector3 = pt - cam_from
			var dist := to_p.length()
			if dist < 0.8 or dist > scan_range:
				continue
			var d_val := cam_dir.dot(to_p / dist)
			if d_val > best_dot:
				var q := PhysicsRayQueryParameters3D.create(cam_from, pt)
				q.collision_mask = 1
				q.exclude = [self]
				var res := space_state.intersect_ray(q)
				if res.is_empty() or res.collider == b:
					best_dot = d_val
					out["found"] = true
					out["point"] = pt
	return out

func set_touch_move(v: Vector2) -> void:
	_touch_move = v
	_auto_sprint_touch = v.y < -0.9

func set_fire_held(held: bool) -> void:
	if held:
		_fire_buffer_timer = 0.13
	else:
		_single_shot_ready = true
		_dry_fire_ready = true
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
			# Applied in _process_ground after the floor check (which clamps
			# vertical speed while grounded and used to swallow the jump).
			_jump_buffer = 0.15

func _try_vault_ledge() -> void:
	var space := get_world_3d().direct_space_state
	var fwd := -global_transform.basis.z
	var low_q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.55, 0), global_position + Vector3(0, 0.55, 0) + fwd * 1.1)
	low_q.exclude = [self]
	var high_q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.45, 0), global_position + Vector3(0, 1.45, 0) + fwd * 1.1)
	high_q.exclude = [self]
	if not space.intersect_ray(low_q).is_empty() and space.intersect_ray(high_q).is_empty():
		velocity.y = max(velocity.y, jump_velocity * 1.32)
		velocity.x += fwd.x * 2.8
		velocity.z += fwd.z * 2.8
		_land_dip = maxf(_land_dip, 0.08)

func _set_stance(new_stance: int) -> void:
	if new_stance != stance and move_state == MoveState.GROUND:
		if new_stance == Stance.PRONE:
			Sfx.play_ui("stance_prone", -6.0, 0.05)
		else:
			Sfx.play_ui("stance", -10.0, 0.06)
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
	if bool(WEAPON_TABLE.get(current_weapon, {}).get("auto", false)):
		fire_mode_auto[current_weapon] = not fire_mode_auto.get(current_weapon, true)
		Sfx.play_ui("switch_click", -6.0)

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
	var base_rt: float = float(WEAPON_TABLE[current_weapon]["reload_time"])
	if weapon_quickdraw.get(current_weapon, false):
		base_rt *= 0.70
	_reload_total = base_rt
	_reload_timer = base_rt
	Sfx.play_ui("shell_in" if current_weapon == "shotgun" else "mag_out", -5.0)

func request_interact() -> void:
	_interact()

func request_medkit() -> void:
	_use_medkit()

func _set_scoped(scoped: bool) -> void:
	if scoped and (move_state != MoveState.GROUND or current_weapon == "unarmed" or _reload_timer > 0.0):
		scoped = false
	is_scoped = scoped
	var tier: int = weapon_scope.get(current_weapon, 0)
	_target_fov = SCOPE_FOV.get(tier, 55.0) if is_scoped else camera_default_fov
	if _scope_overlay:
		_scope_overlay.visible = is_scoped and (tier >= 1 or weapon_red_dot.get(current_weapon, false))
		if _scope_overlay.visible:
			_scope_overlay.queue_redraw()
	if model_root and is_instance_valid(model_root) and move_state != MoveState.PLANE:
		model_root.visible = not (is_scoped and tier >= 2)
	_crosshair_dirty = true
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
	if move_state != MoveState.GROUND or current_weapon == "unarmed" or _reload_timer > 0.0:
		return
	_set_scoped(not is_scoped)

func _equip_duration_for(weapon_id: String) -> float:
	match weapon_id:
		"unarmed":
			return 0.12
		"pistol":
			return 0.22
		"smg", "shotgun":
			return 0.28
		"sniper", "lmg":
			return 0.42
		_:
			return EQUIP_DURATION

func _cycle_weapon_slot(dir: int) -> void:
	if move_state != MoveState.GROUND:
		return
	var occupied: Array = []
	for i in range(weapon_slots.size()):
		if i == 2 or weapon_slots[i] != "unarmed":
			occupied.append(i)
	if occupied.size() <= 1:
		return
	var cur_pos: int = occupied.find(active_slot)
	if cur_pos == -1:
		cur_pos = 0
	var next_idx: int = occupied[(cur_pos + dir + occupied.size()) % occupied.size()]
	select_slot(next_idx)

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
	_fire_buffer_timer = 0.0
	active_slot = n
	current_weapon = weapon_slots[n]
	_equip_duration_cur = _equip_duration_for(current_weapon)
	_equip_timer = _equip_duration_cur
	_set_scoped(false)
	_update_weapon_visual()
	_crosshair_dirty = true
	Sfx.play_ui("draw", -6.0)

func _unhandled_input(event: InputEvent) -> void:
	if _rebind_action != "" and event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode if event.keycode != 0 else event.physical_keycode
		if kc != KEY_ESCAPE and kc != 0 and InputMap.has_action(_rebind_action):
			InputMap.action_erase_events(_rebind_action)
			var ne := InputEventKey.new()
			ne.keycode = kc
			InputMap.action_add_event(_rebind_action, ne)
			if _rebind_btn and is_instance_valid(_rebind_btn):
				_rebind_btn.text = OS.get_keycode_string(kc)
		elif _rebind_btn and is_instance_valid(_rebind_btn):
			_rebind_btn.text = _action_key_label(_rebind_action)
		_rebind_action = ""
		_rebind_btn = null
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_V:
			toggle_quick_chat()
			return
		elif event.keycode == KEY_ESCAPE and not _is_touch_device():
			if _quick_chat and _quick_chat.is_open():
				_quick_chat.set_open(false)
			elif _settings_layer and is_instance_valid(_settings_layer):
				open_settings_menu()
			elif _map_layer and is_instance_valid(_map_layer):
				toggle_map()
			else:
				_toggle_pause_menu()
			return
		elif event.keycode == KEY_F2 and _touch_hud:
			_touch_hud.visible = not _touch_hud.visible
			refresh_input_mode()
			return

	if event.is_action_pressed("settings_menu"):
		open_settings_menu()
		return

	if event.is_action_pressed("freelook"):
		if not freelook_active:
			_freelook_heading_yaw = rotation.y
		freelook_active = true
	elif event.is_action_released("freelook"):
		freelook_active = false

	if move_state == MoveState.DRIVING:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			apply_look_delta(event.relative)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var touch_ui_on := _touch_hud != null and _touch_hud.visible
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_touch_device() and not touch_ui_on and event.pressed and not get_tree().paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				set_fire_held(event.pressed)
		if event.is_action_pressed("interact") or event.is_action_pressed("skydive"):
			request_interact()
		elif event.is_action_pressed("toggle_map"):
			toggle_map()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look_delta(event.relative)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var touch_ui_on := _touch_hud != null and _touch_hud.visible
			# On phones Godot turns the first finger's touch into a fake mouse
			# click (DEVICE_ID_EMULATION). Treating that as the trigger made the
			# gun fire whenever the joystick was touched or released. Touch
			# firing is handled only by the HUD fire pads.
			if event.device == InputEvent.DEVICE_ID_EMULATION or touch_ui_on:
				pass
			elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_touch_device() and event.pressed and not get_tree().paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				set_fire_held(event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if hold_to_ads:
				_set_scoped(event.pressed)
			elif event.pressed:
				request_scope_toggle()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_weapon_slot(-1)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_weapon_slot(1)

	if event.is_action_pressed("toggle_map"):
		toggle_map()
		return
	elif event.is_action_pressed("use_boost"):
		request_use_boost()
		return
	elif event.is_action_pressed("cycle_throwable"):
		request_cycle_throwable()
		return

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
		start_cook_grenade()
	elif event.is_action_released("throw_grenade"):
		release_cook_grenade()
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
	elif event.is_action_pressed("lean_left"):
		if not hold_to_lean:
			request_lean_toggle(-1.0)
		else:
			_touch_lean = 0.0
	elif event.is_action_pressed("lean_right"):
		if not hold_to_lean:
			request_lean_toggle(1.0)
		else:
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
	panel.custom_minimum_size = Vector2(320, 370)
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

	var ctrl_btn := Button.new()
	ctrl_btn.text = "Controls, Keys & FPS Settings [O]"
	ctrl_btn.custom_minimum_size = Vector2(230, 40)
	UITheme.apply_action_button(ctrl_btn, UITheme.COL_GOLD, 14, 14)
	ctrl_btn.pressed.connect(func(): open_settings_menu())
	vbox.add_child(ctrl_btn)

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
	_physics_process_impl(delta)

func _physics_process_impl(delta: float) -> void:
	_fire_timer = max(0.0, _fire_timer - delta)
	_fire_buffer_timer = maxf(0.0, _fire_buffer_timer - delta)
	_equip_timer = max(0.0, _equip_timer - delta)
	_combat_aim_timer = maxf(0.0, _combat_aim_timer - delta)
	_hit_roll = lerpf(_hit_roll, 0.0, minf(1.0, 10.0 * delta))
	_bloom = max(0.0, _bloom - delta * 2.2)

	for i in range(_tracer_timers.size()):
		if _tracer_timers[i] > 0.0:
			_tracer_timers[i] -= delta
			if _tracer_timers[i] <= 0.0 and i < _tracer_pool.size() and is_instance_valid(_tracer_pool[i]):
				_tracer_pool[i].visible = false
	for i in range(_flash_timers.size()):
		if _flash_timers[i] > 0.0:
			_flash_timers[i] -= delta
			if _flash_timers[i] <= 0.0 and i < _flash_pool.size() and is_instance_valid(_flash_pool[i]):
				_flash_pool[i].visible = false
	if _flash_light_timer > 0.0:
		_flash_light_timer -= delta
		if _flash_light_timer <= 0.0 and _flash_light and is_instance_valid(_flash_light):
			_flash_light.light_energy = 0.0

	if gyro_enabled and move_state != MoveState.DRIVING and not get_tree().paused:
		_apply_gyro_look(delta)

	# Smooth PUBG-style ADS zoom & sprint FOV transition
	var desired_fov: float = _target_fov + (_sprint_fov_bonus if ((move_state == MoveState.GROUND or move_state == MoveState.FREEFALL) and not is_scoped) else 0.0)
	if abs(camera.fov - desired_fov) > 0.05:
		camera.fov = lerp(camera.fov, desired_fov, min(1.0, delta * 9.0))
	if absf(spring_arm.spring_length - _target_spring_length) > 0.01:
		spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_spring_length, minf(1.0, delta * 10.0))

	_update_scope_sway(delta)

	# Smooth PUBG recoil recovery
	if abs(_recoil_recover_x) > 0.0005 or abs(_recoil_recover_y) > 0.0005:
		var rx: float = _recoil_recover_x * min(1.0, delta * 9.0)
		var ry: float = _recoil_recover_y * min(1.0, delta * 9.0)
		spring_arm.rotation.x = clamp(spring_arm.rotation.x - rx, -1.2, 1.2)
		rotate_y(-ry)
		_recoil_recover_x -= rx
		_recoil_recover_y -= ry

	# PUBG Boost regeneration & decay + directional damage timers
	if boost > 0.0:
		var heal_rate: float = 3.8 if boost >= 60.0 else 1.8
		if hp > 0.0 and hp < max_hp:
			hp = minf(max_hp, hp + heal_rate * delta)
		boost = maxf(0.0, boost - 1.4 * delta)

	for i in range(_damage_dirs.size() - 1, -1, -1):
		_damage_dirs[i]["timer"] = float(_damage_dirs[i]["timer"]) - delta
		if float(_damage_dirs[i]["timer"]) <= 0.0:
			_damage_dirs.remove_at(i)
	if _enemy_ping_timer > 0.0:
		_enemy_ping_timer = maxf(0.0, _enemy_ping_timer - delta)

	if _cooking_grenade:
		_cook_fuse_left -= delta
		if _cook_fuse_left <= 0.05:
			_cook_fuse_left = 0.05
			release_cook_grenade()

	_nade_scan_timer -= delta
	if _nade_scan_timer <= 0.0:
		_nade_scan_timer = 0.1
		_near_frag_cached = false
		for g in get_tree().get_nodes_in_group("grenade"):
			if is_instance_valid(g) and str(g.get("grenade_type")) == "frag" and global_position.distance_to(g.global_position) <= 9.5:
				_near_frag_cached = true
				break
	if _nade_warn_label:
		if _cooking_grenade:
			_nade_warn_label.text = "COOKING FRAG: %.1fs (Release [G] to Throw)" % _cook_fuse_left
			_nade_warn_label.visible = true
		else:
			_nade_warn_label.text = "! FRAG GRENADE NEARBY !"
			_nade_warn_label.visible = _near_frag_cached

	if not freelook_active and move_state != MoveState.PLANE and move_state != MoveState.DRIVING and absf(spring_arm.rotation.y) > 0.0005:
		spring_arm.rotation.y = lerp_angle(spring_arm.rotation.y, 0.0, minf(1.0, delta * 14.0))
		if absf(spring_arm.rotation.y) <= 0.002:
			spring_arm.rotation.y = 0.0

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
			if current_weapon != "shotgun" and current_weapon != "sniper":
				Sfx.play_ui("mag_in", -5.0)
			Sfx.play_ui({"sniper": "bolt", "shotgun": "pump", "pistol": "pistol_slide"}.get(current_weapon, "charge"), -4.0)

	match move_state:
		MoveState.DRIVING:
			_process_driving(delta)
		MoveState.SWIMMING:
			_process_swimming(delta)
		MoveState.PLANE:
			_process_plane(delta)
		MoveState.FREEFALL:
			_process_freefall(delta)
		MoveState.PARACHUTE:
			_process_parachute(delta)
		MoveState.GROUND:
			_process_ground(delta)
			_auto_pickup_tick(delta)
	_refresh_hud(delta)

func _is_in_deep_water() -> bool:
	return global_position.y <= 0.35 and RealMap.is_water(global_position.x, global_position.z)

func _enter_swimming() -> void:
	if move_state != MoveState.SWIMMING:
		Sfx.play_ui("water_enter", -4.5, 0.06)
	move_state = MoveState.SWIMMING
	_reload_timer = 0.0
	_fire_buffer_timer = 0.0
	_fire_held = false
	_set_scoped(false)
	_set_stance(Stance.STAND)
	auto_run = false
	for wn in _weapon_nodes.values():
		if is_instance_valid(wn):
			wn.visible = false

func _process_swimming(delta: float) -> void:
	_idle_time += delta
	var m_size: float = float(game_manager.get("map_size")) if game_manager and game_manager.get("map_size") != null else 1000.0
	var cx: float = -m_size * 0.48
	if absf(global_position.x - cx) > 152.0 or absf(global_position.z - 120.0) > 420.0:
		move_state = MoveState.GROUND
		global_position.y = maxf(global_position.y, 0.05)
		breath = max_breath
		_update_weapon_visual()
		return

	var kb := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	var input_dir := (kb + _touch_move).limit_length(1.0)
	var swim_yaw := _freelook_heading_yaw if freelook_active else rotation.y
	var direction := CharacterMotion.compute_camera_move_dir(swim_yaw, input_dir)
	var sprinting: bool = (Input.is_action_pressed("sprint") or _auto_sprint_touch) and stamina > 0.0 and input_dir.length() > 0.1
	var swim_spd: float = (5.4 if sprinting else 3.8) * speed_mult
	if sprinting:
		stamina = maxf(0.0, stamina - 14.0 * delta)
	else:
		stamina = minf(max_stamina, stamina + 10.0 * delta)

	var vert: float = 0.0
	if Input.is_action_pressed("jump"):
		vert = 2.8
	elif Input.is_action_pressed("crouch"):
		vert = -2.4
	elif global_position.y < -0.15:
		vert = 0.35 # gentle buoyancy toward surface

	velocity.x = move_toward(velocity.x, direction.x * swim_spd, swim_spd * 6.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * swim_spd, swim_spd * 6.0 * delta)
	velocity.y = move_toward(velocity.y, vert, 8.0 * delta)
	move_and_slide()
	global_position.y = clampf(global_position.y, -1.4, 0.08)

	if global_position.y < -0.35:
		breath = maxf(0.0, breath - 10.0 * delta)
		if breath <= 0.0:
			take_damage(8.0 * delta, null, false)
	else:
		breath = minf(max_breath, breath + 24.0 * delta)

	var flat_spd: float = Vector2(velocity.x, velocity.z).length()
	var moving: bool = flat_spd > 0.25
	if moving:
		_swim_phase += delta * (7.5 if sprinting else 5.0)
		_swim_audio_cd -= delta
		if _swim_audio_cd <= 0.0:
			_footstep_audio.play_swim(0.75 if sprinting else 0.45)
			_swim_audio_cd = 0.42 if sprinting else 0.62

	var target_swim_yaw := atan2(-direction.x, -direction.z) if (moving and input_dir.y <= 0.2) else swim_yaw
	_body_yaw = lerp_angle(_body_yaw, target_swim_yaw, minf(1.0, 9.0 * delta))
	model_root.rotation.y = wrapf(PI + angle_difference(rotation.y, _body_yaw), -PI, PI)
	var swim_look := _motion.update_air_or_vehicle(delta, _body_yaw, rotation.y + spring_arm.rotation.y, spring_arm.rotation.x)
	Characters.animate(rig_parts, _swim_phase, flat_spd / 3.8, moving, false, false, false, false, false, 0.0, false, false, 0.0, angle_difference(_body_yaw, rotation.y), spring_arm.rotation.x, input_dir.x, 0.0, 0.0, _idle_time, true, false, swim_look["head_yaw_rel"], swim_look["head_pitch"], swim_look["head_impulse_x"])

	_target_spring_length = 4.2
	spring_arm.position.y = lerpf(spring_arm.position.y, 0.95, minf(1.0, 8.0 * delta))
	spring_arm.position.x = lerpf(spring_arm.position.x, 0.50, minf(1.0, 8.0 * delta))

func _process_driving(delta: float) -> void:
	if not current_vehicle or not is_instance_valid(current_vehicle):
		exit_vehicle(global_position + Vector3(0, 1.0, 0))
		return
	global_position = current_vehicle.global_position
	if _chase_pivot and is_instance_valid(_chase_pivot):
		var mount: Node3D = current_vehicle.get("camera_mount")
		var target_pos: Vector3 = mount.global_position if mount else current_vehicle.global_position
		# Position: tight follow (slight vertical smoothing over bumps).
		var cp: Vector3 = _chase_pivot.global_position
		cp.x = target_pos.x
		cp.z = target_pos.z
		cp.y = lerpf(cp.y, target_pos.y, clampf(10.0 * delta, 0.0, 1.0))
		_chase_pivot.global_position = cp
		# Heading: ease toward the vehicle yaw; stay level (no roll/pitch).
		_chase_yaw = lerp_angle(_chase_yaw, _vehicle_heading(current_vehicle), 1.0 - exp(-5.0 * delta))
		_chase_pivot.global_rotation = Vector3(0.0, _chase_yaw, 0.0)
	var v_spd: float = current_vehicle.linear_velocity.length() if current_vehicle is RigidBody3D else 0.0
	var v_var: String = str(current_vehicle.get("vehicle_variant")) if current_vehicle.get("vehicle_variant") != null else ""
	_target_spring_length = 5.2 if (v_var == "bhopal_jeep" or v_var == "boat") else 4.5
	_drive_look_idle += delta
	if _drive_look_idle > 2.2 and v_spd > 5.0 and not freelook_active:
		_cam_orbit_yaw = lerp_angle(_cam_orbit_yaw, 0.0, minf(1.0, 2.5 * delta))
		_cam_orbit_pitch = lerpf(_cam_orbit_pitch, -0.15, minf(1.0, 2.5 * delta))
	spring_arm.rotation.y = _cam_orbit_yaw
	spring_arm.rotation.x = _cam_orbit_pitch
	var steer_val: float = float(current_vehicle.get("steering")) if current_vehicle.get("steering") != null else 0.0
	var drv_look := _motion.update_air_or_vehicle(delta, 0.0, _cam_orbit_yaw, _cam_orbit_pitch)
	Characters.animate(rig_parts, 0.0, 0.0, false, false, false, false, false, false, 0.0, false, true, -steer_val * 1.5, _cam_orbit_yaw * 0.4, _cam_orbit_pitch * 0.4, 0.0, 0.0, 0.0, _idle_time, false, false, drv_look["head_yaw_rel"], drv_look["head_pitch"], drv_look["head_impulse_x"])

func _process_plane(_delta: float) -> void:
	_target_spring_length = 22.0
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
	_sprint_fov_bonus = 0.0
	model_root.visible = true
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	global_position += Vector3(0, -3.5, 0)
	velocity = Vector3(0, -5.0, 0)
	spring_arm.position = Vector3(0.45, 1.65, 0.0)
	spring_arm.rotation.y = 0.0
	spring_arm.spring_length = 5.8
	_target_spring_length = 5.8
	_wind_audio.start_continuous(88.0, 0.13, true)

func _try_skydive() -> void:
	if move_state == MoveState.PLANE:
		move_state = MoveState.FREEFALL
		_freefall_time = 0.0
		_sprint_fov_bonus = 0.0
		model_root.visible = true
		set_collision_layer_value(1, true)
		set_collision_mask_value(1, true)
		rotation.y = wrapf(rotation.y + spring_arm.rotation.y, -PI, PI)
		spring_arm.rotation.y = 0.0
		global_position += Vector3(0, -3.5, 0)
		velocity = game_manager.plane_velocity * 0.45 if game_manager else Vector3.ZERO
		velocity.y = -5.0
		spring_arm.position = Vector3(0.45, 1.65, 0.0)
		spring_arm.spring_length = 5.8
		_target_spring_length = 5.8
		_wind_audio.start_continuous(88.0, 0.13, true)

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

	var target_vy := -58.0 if diving_steep else (-28.0 if steer.y < -0.2 else -42.0)
	velocity.y = move_toward(velocity.y, target_vy, 30.0 * delta)
	var horiz_speed := 18.0 if diving_steep else 28.0
	var sky_yaw := _freelook_heading_yaw if freelook_active else rotation.y
	var dir := CharacterMotion.compute_camera_move_dir(sky_yaw, steer)
	velocity.x = move_toward(velocity.x, dir.x * horiz_speed, 32.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * horiz_speed, 32.0 * delta)
	move_and_slide()

	var dive_frac: float = clampf((absf(velocity.y) - 24.0) / 34.0, 0.0, 1.0)
	_sprint_fov_bonus = lerpf(_sprint_fov_bonus, dive_frac * 9.5, minf(1.0, 5.0 * delta))
	_target_spring_length = lerpf(5.6, 6.5, dive_frac)
	model_root.rotation.x = lerp(model_root.rotation.x, deg_to_rad(-12.0 if diving_steep else 0.0), 8.0 * delta)
	model_root.rotation.z = lerp(model_root.rotation.z, deg_to_rad(-steer.x * 16.0), 8.0 * delta)
	var sky_look := _motion.update_air_or_vehicle(delta, rotation.y, rotation.y + spring_arm.rotation.y, spring_arm.rotation.x)
	Characters.animate(rig_parts, 0.0, dive_frac, false, true, false, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, steer.x, 0.0, 0.0, _freefall_time, false, false, sky_look["head_yaw_rel"], sky_look["head_pitch"], 0.0, 0.0, 0.0, false, 0.0, false)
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
	_sprint_fov_bonus = 0.0
	model_root.rotation.x = 0.0
	model_root.rotation.z = 0.0
	spring_arm.position = Vector3(0.45, 1.45, 0.0)
	_target_spring_length = 6.2
	_wind_audio.stop_continuous()
	_parachute_audio.burst(300.0, 0.24, 0.38, true)
	_build_parachute_mesh()
	if _parachute_mesh and _parachute_mesh.has_meta("canopy"):
		var c: Node3D = _parachute_mesh.get_meta("canopy") as Node3D
		if c:
			c.scale = Vector3(0.22, 0.38, 0.18)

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
	var chute_yaw := _freelook_heading_yaw if freelook_active else rotation.y
	var dir := CharacterMotion.compute_camera_move_dir(chute_yaw, steer)
	var horiz_speed := 15.0 if steer.y < -0.2 else (6.5 if steer.y > 0.3 else 9.8)
	velocity.x = move_toward(velocity.x, dir.x * horiz_speed, 22.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * horiz_speed, 22.0 * delta)

	var target_vy := -8.2
	if steer.y < -0.3:
		target_vy = -11.8
	elif steer.y > 0.3:
		target_vy = -4.8
	var arrest_rate := 64.0 if _parachute_time < 0.65 else 18.0
	velocity.y = move_toward(velocity.y, target_vy, arrest_rate * delta)

	move_and_slide()
	_target_spring_length = 6.2
	spring_arm.position.y = lerpf(spring_arm.position.y, 1.95, minf(1.0, 5.0 * delta))

	var cloth_sway := sin(_parachute_time * 3.1) * deg_to_rad(2.2)
	var flare_deg: float = -9.5 if steer.y < -0.25 else (12.0 if steer.y > 0.25 else 1.5)
	model_root.rotation.z = lerpf(model_root.rotation.z, deg_to_rad(-steer.x * 12.0), 5.5 * delta)
	model_root.rotation.x = lerpf(model_root.rotation.x, deg_to_rad(flare_deg * 0.45), 5.5 * delta)
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		var canopy: Node3D = _parachute_mesh.get_meta("canopy", _parachute_mesh) as Node3D
		if canopy and is_instance_valid(canopy):
			var unfurl_t := clampf(_parachute_time / 0.55, 0.0, 1.0)
			var bloom := 1.0 - pow(1.0 - unfurl_t, 3.0) + sin(unfurl_t * PI) * 0.08
			canopy.scale = Vector3(lerpf(0.22, 1.0, bloom), lerpf(0.38, 1.0, bloom), lerpf(0.18, 1.0, bloom))
			canopy.rotation.z = lerpf(canopy.rotation.z, deg_to_rad(-steer.x * 16.0) + cloth_sway, 5.5 * delta)
			canopy.rotation.x = lerpf(canopy.rotation.x, deg_to_rad(flare_deg), 5.5 * delta)
	var chute_look := _motion.update_air_or_vehicle(delta, rotation.y, rotation.y + spring_arm.rotation.y, spring_arm.rotation.x)
	Characters.animate(rig_parts, 0.0, 0.0, false, true, false, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, steer.x, 0.0, 0.0, _parachute_time, false, false, chute_look["head_yaw_rel"], chute_look["head_pitch"], 0.0, 0.0, 0.0, false, 0.0, true)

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
	_motion.reset(rotation.y)
	model_root.rotation = Vector3(0.0, PI, 0.0)
	spring_arm.position = Vector3(0.55, 1.92, 0.0)
	_target_spring_length = 4.0
	_sprint_fov_bonus = 0.0
	_cam_base_y = 1.92
	_land_dip = 0.0
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
		_parachute_mesh = null
	_wind_audio.stop_continuous()
	Sfx.play_ui("land", -3.0)

func _detect_foot_surface() -> String:
	if RealMap.is_water(global_position.x, global_position.z) and global_position.y <= 0.25:
		return "water"
	for ci in get_slide_collision_count():
		var kcol := get_slide_collision(ci)
		if kcol and kcol.get_normal().y > 0.55:
			var obj := kcol.get_collider()
			if obj is Node:
				var nd := obj as Node
				if nd.is_in_group("enterable_building") or (nd.get_parent() and nd.get_parent().is_in_group("enterable_building")):
					return "wood" if global_position.y > 1.35 else "tile"
	if global_position.y > 1.35:
		return "wood"
	if global_position.y > 0.22:
		return "tile"
	for rs in MapData.ROAD_SPAWNS:
		var rp: Vector2 = rs.get("pos", Vector2.ZERO)
		var dx: float = global_position.x - rp.x
		var dz: float = global_position.z - rp.y
		if dx * dx + dz * dz <= 324.0:
			return "asphalt"
	return "dirt"

func _play_movement_step(sprinting: bool, slow_walk: bool) -> void:
	var surf := _detect_foot_surface()
	if surf == "water":
		Sfx.play_ui(Sfx.pick("foot_water"), -4.0 if sprinting else -7.0, 0.08)
		return
	if is_proning:
		Sfx.play_ui(Sfx.pick("foot_prone"), -9.5, 0.07)
		return
	var soft := slow_walk or is_crouching
	if soft:
		Sfx.play_ui(Sfx.pick("foot_crouch"), -12.5, 0.08)
		return
	var step_key := "foot_wood" if surf == "wood" else ("foot_tile" if surf == "tile" else ("foot_asphalt" if surf == "asphalt" else ("foot_run" if sprinting else "foot_walk")))
	Sfx.play_ui(Sfx.pick(step_key), -2.5 if sprinting else -6.0, 0.08)
	_step_parity = (_step_parity + 1) & 1
	if sprinting and _step_parity == 0:
		Sfx.play_ui("gear_rustle_%d" % (randi() % 2), -15.5, 0.08)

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
	var on_floor_now := is_on_floor()
	if not on_floor_now:
		velocity.y -= gravity * delta
		_max_fall_speed_seen = min(_max_fall_speed_seen, velocity.y)
	else:
		if not _was_on_floor_sfx and _max_fall_speed_seen < -3.2:
			if _max_fall_speed_seen < -9.5:
				var hdb: float = clampf(-3.0 + (absf(_max_fall_speed_seen) - 9.5) * 0.4, -3.5, 1.0)
				Sfx.play_ui("land_hard", hdb, 0.05)
			else:
				var ldb: float = clampf(-9.5 + (absf(_max_fall_speed_seen) - 3.2) * 0.75, -10.0, -3.5)
				Sfx.play_ui("land", ldb, 0.07)
		if _max_fall_speed_seen < -9.0:
			_land_dip = clamp(abs(_max_fall_speed_seen) * 0.012, 0.0, 0.3)
		if _max_fall_speed_seen < -18.0:
			var fall_dmg: float = (abs(_max_fall_speed_seen) - 17.0) * 3.5
			take_damage(fall_dmg, null)
		_max_fall_speed_seen = 0.0
		velocity.y = min(velocity.y, 0.0)
	_was_on_floor_sfx = on_floor_now

	if is_on_floor():
		_coyote = 0.12
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if _jump_buffer > 0.0:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
		if _coyote > 0.0 and velocity.y <= 0.5:
			_jump_buffer = 0.0
			_coyote = 0.0
			velocity.y = jump_velocity
			Sfx.play_ui("jump", -7.0)
			_try_vault_ledge()

	if global_position.y < -2.0:
		global_position = game_manager.get_safe_spawn_position(global_position.x, global_position.z, false) if game_manager else Vector3(global_position.x, 0.25, global_position.z)
		velocity.y = 0.0

	var kb := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	if kb.y > 0.2 or _touch_move.length() > 0.1:
		auto_run = false
	if auto_run and kb.length() < 0.1:
		kb.y = -1.0
	var input_dir := (kb + _touch_move).limit_length(1.0)
	var move_yaw: float = _freelook_heading_yaw if freelook_active else rotation.y
	var direction := CharacterMotion.compute_camera_move_dir(move_yaw, input_dir)

	var slow_walk: bool = Input.is_action_pressed("walk") or is_walking_slow or (_touch_move.length() > 0.05 and _touch_move.length() < 0.48)
	var sprinting := (Input.is_action_pressed("sprint") or _auto_sprint_touch or auto_run) and stamina > 0.0 and not is_crouching and not is_proning and not is_scoped and not slow_walk and input_dir.y < -0.2
	if sprinting and is_sitting:
		_set_stance(Stance.STAND)
	elif is_sitting and input_dir.length() > 0.65:
		_set_stance(Stance.STAND)

	var current_speed: float = walk_speed * speed_mult
	if current_weapon == "unarmed":
		current_speed *= 1.10 # PUBG unarmed sprint boost
	if boost >= 60.0:
		current_speed *= 1.10 # PUBG Energy/Painkiller speed tier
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

	# Lean input (Q / E or touch lean buttons; supports Hold or Toggle mode)
	var kb_lean: float = Input.get_action_strength("lean_right") - Input.get_action_strength("lean_left")
	if is_proning or sprinting:
		lean_target = 0.0
	elif hold_to_lean and absf(kb_lean) > 0.05:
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

	# Shared PUBG camera-wise body lag, torso aim, and anatomical head tracking
	var combat_locked: bool = is_scoped or _fire_held or _combat_aim_timer > 0.0
	var motion_res: Dictionary = _motion.update_ground(
		delta, rotation.y, rotation.y + spring_arm.rotation.y, spring_arm.rotation.x,
		direction, input_dir, moving, combat_locked, freelook_active, is_proning, absf(lean_target) > 0.1
	)
	_body_yaw = motion_res["body_yaw"]
	var body_turn_rate: float = motion_res["body_turn_rate"]
	if moving and is_on_floor():
		var stride_spd: float = clampf(flat_speed / maxf(walk_speed, 0.1), 0.35, 1.8)
		_anim_phase += delta * (4.2 + stride_spd * 4.0)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_play_movement_step(sprinting, slow_walk)
			_footstep_timer = 0.48 if is_proning else (0.26 if sprinting else (0.58 if slow_walk else 0.42))
	elif body_turn_rate > 0.65 and is_on_floor():
		_anim_phase += delta * clampf(body_turn_rate * 2.5, 4.0, 11.0)

	var rel_aim_yaw: float = motion_res["aim_yaw_rel"]
	model_root.rotation.y = wrapf(PI + angle_difference(rotation.y, _body_yaw), -PI, PI)

	var slope_p: float = _ground_slope_pitch() if is_proning else 0.0
	var equip_frac: float = clampf(_equip_timer / maxf(_equip_duration_cur, 0.01), 0.0, 1.0)
	var reload_frac: float = clampf(1.0 - (_reload_timer / maxf(_reload_total, 0.01)), 0.0, 1.0) if _reload_timer > 0.0 else 0.0
	Characters.animate(
		rig_parts, _anim_phase, flat_speed / maxf(walk_speed, 0.1),
		moving, false, current_weapon != "unarmed", is_crouching, is_proning, is_scoped, equip_frac,
		is_sitting, false, lean_amount, rel_aim_yaw, spring_arm.rotation.x, input_dir.x,
		body_turn_rate, slope_p, _idle_time, false, false,
		motion_res["head_yaw_rel"], motion_res["head_pitch"], motion_res["head_impulse_x"] + _land_dip * 0.6, reload_frac,
		motion_res["body_turn_vel"], not is_on_floor(), velocity.y
	)

	if not is_on_floor():
		_bloom = max(_bloom, 0.8)
	elif moving:
		_bloom = max(_bloom, 0.55 if sprinting else (0.14 if slow_walk else 0.28))

	var target_cam_y: float = 0.62 if is_proning else (1.02 if is_sitting else (1.36 if is_crouching else (1.74 if (is_scoped and weapon_scope.get(current_weapon, 0) >= 2) else 1.92)))
	_cam_base_y = lerpf(_cam_base_y, target_cam_y, minf(1.0, 10.0 * delta))

	var bob: float = 0.0
	if moving and is_on_floor():
		_bob_timer += delta * (11.0 if sprinting else (5.0 if slow_walk else 7.5))
		bob = sin(_bob_timer) * (0.038 if sprinting else (0.010 if slow_walk else 0.02))
	_land_dip = lerpf(_land_dip, 0.0, minf(1.0, delta * 8.0))

	# Dynamic PUBG TPP spring-arm framing per stance / sprint / scope tier
	var target_cam_x: float = 0.55 + lean_amount * 0.48
	if is_scoped:
		var stier: int = weapon_scope.get(current_weapon, 0)
		if stier >= 2:
			_target_spring_length = 0.48
			target_cam_x = 0.32 + lean_amount * 0.28
		elif stier == 1:
			_target_spring_length = 1.40
			target_cam_x = 0.34 + lean_amount * 0.34
		else:
			_target_spring_length = 2.20
			target_cam_x = 0.42 + lean_amount * 0.40
		_sprint_fov_bonus = 0.0
	elif is_proning:
		_target_spring_length = 3.0
		target_cam_x = 0.45 + lean_amount * 0.38
		_sprint_fov_bonus = 0.0
	elif sprinting and moving:
		_target_spring_length = 4.30
		_sprint_fov_bonus = 4.0
	else:
		_target_spring_length = 4.00
		_sprint_fov_bonus = 0.0

	_apply_aim_assist(delta)

	spring_arm.position.y = _cam_base_y + bob - _land_dip
	spring_arm.position.x = lerpf(spring_arm.position.x, target_cam_x, minf(1.0, delta * 12.0))
	spring_arm.rotation.z = lerpf(spring_arm.rotation.z, -lean_amount * deg_to_rad(2.6) + _hit_roll, minf(1.0, delta * 12.0))

	if _is_in_deep_water():
		_enter_swimming()
		return

	if _fire_held or (_fire_buffer_timer > 0.0 and not fire_mode_auto.get(current_weapon, false)):
		_fire()

# ---------- combat ----------

func _fire() -> void:
	if _fire_timer > 0.0 or _reload_timer > 0.0 or _equip_timer > 0.0:
		return

	var is_auto: bool = fire_mode_auto.get(current_weapon, false)
	if not is_auto and not _single_shot_ready:
		return
	_fire_buffer_timer = 0.0

	if current_weapon != "unarmed" and ammo.get(current_weapon, 0) <= 0:
		if reserve_ammo.get(current_weapon, 0) > 0:
			request_reload()
		elif _dry_fire_ready:
			_dry_fire_ready = false
			Sfx.play_ui("dry_click", -4.0)
		_single_shot_ready = false
		return

	var w: Dictionary = WEAPON_TABLE[current_weapon]
	_fire_timer = float(w["fire_cooldown"])
	_combat_aim_timer = 1.1
	_motion.on_fire(0.09 if (current_weapon == "sniper" or current_weapon == "shotgun") else 0.045)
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

	# Determine aim point from camera crosshair ahead of player's face plane so
	# cover behind the shoulder never hijacks aim; bullets ignore smoke layer (10).
	var cam_from := camera.global_position
	var cam_dir := -camera.global_transform.basis.z
	var aim_start := cam_from + cam_dir * maxf(0.35, spring_arm.get_hit_length() + 0.40)
	var aim_q := PhysicsRayQueryParameters3D.create(aim_start, aim_start + cam_dir * weapon_range)
	aim_q.collision_mask = 1
	aim_q.exclude = [self]
	var aim_res := space_state.intersect_ray(aim_q)
	var base_target: Vector3 = aim_res.position if aim_res else (aim_start + cam_dir * weapon_range)

	# Magnetic Aim Assist when crosshair grazes close to an enemy body/head
	var direct_enemy_hit: bool = (not aim_res.is_empty()) and aim_res.collider != null and (aim_res.collider.is_in_group("bot") or aim_res.collider.is_in_group("player"))
	if not direct_enemy_hit:
		var assist := _find_aim_assist_point(aim_start, cam_dir, weapon_range)
		if bool(assist["found"]):
			base_target = assist["point"]

	var fire_h: float = 0.50 if is_proning else (0.86 if is_sitting else (1.16 if is_crouching else 1.62))
	var chest_origin := global_position + Vector3(0, fire_h, 0) + global_transform.basis.x * (lean_amount * 0.42)
	var target_dist: float = chest_origin.distance_to(base_target)
	# Subtle ballistic gravity drop compensation on Sniper/DMR past 55m
	var bullet_drop_y: float = 0.0
	if (current_weapon == "sniper" or current_weapon == "dmr") and target_dist > 55.0:
		var over: float = target_dist - 55.0
		bullet_drop_y = -over * over * 0.00018
	var base_dir := ((base_target + Vector3(0.0, bullet_drop_y, 0.0)) - chest_origin).normalized()
	if base_dir.length_squared() < 0.01:
		base_dir = cam_dir

	var suppressed: bool = weapon_suppressor.get(current_weapon, false)
	if current_weapon == "unarmed":
		Sfx.play_ui("punch", -6.0)
	else:
		if not suppressed:
			_spawn_muzzle_flash()
		Sfx.play_ui(Sfx.gun_name(current_weapon, suppressed), -2.0 if not suppressed else -6.0, 0.04)
		if not suppressed and game_manager and game_manager.has_method("report_shot"):
			game_manager.report_shot(global_position)

	var hit_any := false
	var headshot_any := false
	var scene_root := _get_scene_root()
	for _p in range(pellets):
		var dir := base_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
		dir = dir.normalized()
		var to := chest_origin + dir * weapon_range
		var query := PhysicsRayQueryParameters3D.create(chest_origin, to)
		query.collision_mask = 1
		query.exclude = [self]
		var result := space_state.intersect_ray(query)

		var hit_point := to
		if result:
			hit_point = result.position
			if result.collider and result.collider.has_method("take_damage") and not NetSession.is_friendly(result.collider):
				var dmg := float(w["damage"])
				var is_hs: bool = result.position.y >= (result.collider.global_position.y + 1.50)
				if is_hs and current_weapon != "unarmed":
					dmg *= 1.8
					headshot_any = true
				damage_dealt += dmg
				result.collider.take_damage(dmg, self, is_hs and current_weapon != "unarmed")
				if result.collider.is_in_group("bot") or result.collider.is_in_group("player") or result.collider.is_in_group("remote_hitbox"):
					Characters.spawn_blood(scene_root, result.position, result.normal, is_hs and current_weapon != "unarmed")
				hit_any = true
		if current_weapon != "unarmed":
			_spawn_tracer(_muzzle_world_position(), hit_point)
			if _p == 0 and NetSession.active():
				NetSession.I.local_shot(_muzzle_world_position(), hit_point, current_weapon, suppressed)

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
		Sfx.play_ui("hit_head" if headshot_any else "hit_tick", -6.0 if headshot_any else -9.0, 0.02)

func _get_scene_root() -> Node:
	if get_tree().current_scene:
		return get_tree().current_scene
	if get_parent():
		return get_parent()
	return null

func _spawn_muzzle_flash() -> void:
	if _flash_pool.is_empty():
		return
	var pos := _muzzle_world_position()
	var idx := _flash_idx
	var fl: MeshInstance3D = _flash_pool[idx]
	_flash_idx = (idx + 1) % _flash_pool.size()
	if is_instance_valid(fl):
		fl.global_position = pos
		fl.visible = true
		if idx < _flash_timers.size():
			_flash_timers[idx] = 0.045
	if _flash_light and is_instance_valid(_flash_light):
		_flash_light.global_position = pos
		_flash_light.light_energy = 2.8
		_flash_light_timer = 0.045

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	if _tracer_pool.is_empty():
		return
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var idx := _tracer_idx
	var tr: MeshInstance3D = _tracer_pool[idx]
	_tracer_idx = (idx + 1) % _tracer_pool.size()
	if not is_instance_valid(tr):
		return
	tr.visible = true
	tr.global_position = (from + to) * 0.5
	var dir := (to - from).normalized()
	var up_vec := Vector3.UP if abs(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	tr.look_at(to, up_vec)
	tr.scale = Vector3(1.0, 1.0, length)
	if idx < _tracer_timers.size():
		_tracer_timers[idx] = 0.04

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

	if move_state != MoveState.GROUND and move_state != MoveState.SWIMMING:
		return

	var target := _find_nearby_interactable()
	if not target or not is_instance_valid(target):
		return
	if target.is_in_group("loot_crate") and game_manager:
		pickup_crate(target)
	elif target.is_in_group("vehicle"):
		target.enter(self)

# Picks up everything in one specific crate (used by the interact key and
# the touch HUD's nearby-loot list). Returns false if it's out of reach.
func pickup_crate(crate: Node) -> bool:
	if not game_manager or not is_instance_valid(crate) or crate.is_queued_for_deletion():
		return false
	if move_state != MoveState.GROUND and move_state != MoveState.SWIMMING:
		return false
	if global_position.distance_to(crate.global_position) > interact_range + 0.5:
		return false
	var items: Array = []
	if game_manager.has_method("collect_loot_bundle"):
		items = game_manager.collect_loot_bundle(crate)
	else:
		var lt: String = game_manager.collect_loot(crate)
		if lt != "":
			items = [lt]
	for item in items:
		_apply_loot(str(item))
		_show_pickup(str(item))
	if items.size() > 0:
		Sfx.play_ui("pickup", -6.0)
	return items.size() > 0

# Crates in reach that the touch HUD should list, nearest first.
func get_nearby_loot_crates(max_count: int = 5) -> Array:
	var out: Array = []
	if not game_manager:
		return out
	var crates: Array = game_manager.get_cached_crates() if game_manager.has_method("get_cached_crates") else get_tree().get_nodes_in_group("loot_crate")
	for c in crates:
		if not is_instance_valid(c) or c.is_queued_for_deletion():
			continue
		var d := global_position.distance_to(c.global_position)
		if d <= interact_range:
			out.append([d, c])
	out.sort_custom(func(a, b): return a[0] < b[0])
	var res: Array = []
	for pair in out.slice(0, max_count):
		res.append(pair[1])
	return res

func set_starting_loadout(weapon_id: String) -> void:
	if weapon_id in WEAPON_TABLE and weapon_id != "unarmed":
		_apply_loot(weapon_id)

func _apply_loot(loot_type: String) -> void:
	if LootModels.AMMO_FOR.has(loot_type):
		# Ammo box: a reserve pack for every gun of that calibre.
		for wid in LootModels.AMMO_FOR[loot_type]:
			reserve_ammo[wid] = reserve_ammo.get(wid, 0) + int(WEAPON_TABLE[wid]["reserve_pack"])
		return
	match loot_type:
		"medkit":
			medkits += 1
		"bandage":
			bandages += 1
		"energy_drink":
			energy_drinks += 1
		"painkiller":
			painkillers += 1
		"armor1":
			if armor < 30.0:
				armor_capacity = 30.0
				armor = 30.0
			_sync_armor_visuals()
		"armor2":
			if armor < 60.0:
				armor_capacity = 60.0
				armor = 60.0
			_sync_armor_visuals()
		"armor3":
			armor_capacity = 100.0
			armor = 100.0
			_sync_armor_visuals()
		"helmet1":
			if helmet < 30.0:
				helmet_capacity = 30.0
				helmet = 30.0
			_sync_armor_visuals()
		"helmet2":
			if helmet < 60.0:
				helmet_capacity = 60.0
				helmet = 60.0
			_sync_armor_visuals()
		"helmet3":
			helmet_capacity = 100.0
			helmet = 100.0
			_sync_armor_visuals()
		"scope_2x", "scope_4x", "scope_8x":
			if current_weapon != "unarmed":
				var tier: int = {"scope_2x": 1, "scope_4x": 2, "scope_8x": 3}[loot_type]
				weapon_scope[current_weapon] = max(weapon_scope.get(current_weapon, 0), tier)
				_update_weapon_visual()
				if is_scoped:
					_set_scoped(true)
		"red_dot":
			if current_weapon != "unarmed":
				weapon_red_dot[current_weapon] = true
				weapon_scope[current_weapon] = max(weapon_scope.get(current_weapon, 0), 1)
				_update_weapon_visual()
				if is_scoped:
					_set_scoped(true)
		"suppressor":
			if current_weapon != "unarmed" and current_weapon != "shotgun":
				weapon_suppressor[current_weapon] = true
				_update_weapon_visual()
		"quickdraw_mag":
			if current_weapon != "unarmed":
				weapon_quickdraw[current_weapon] = true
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

func request_use_boost() -> void:
	if painkillers > 0 and boost < 100.0:
		painkillers -= 1
		boost = minf(100.0, boost + 60.0)
		Sfx.play_ui("pills", -6.0)
	elif energy_drinks > 0 and boost < 100.0:
		energy_drinks -= 1
		boost = minf(100.0, boost + 40.0)
		Sfx.play_ui("can_open", -6.0)

func request_cycle_throwable() -> void:
	var order := ["frag", "smoke", "flashbang"]
	var cur_i: int = order.find(active_throwable)
	active_throwable = order[(cur_i + 1) % order.size()]
	Sfx.play_ui("switch_click", -6.0)

func _use_medkit() -> void:
	if medkits > 0 and hp < max_hp:
		medkits -= 1
		hp = min(max_hp, hp + 50.0)
		Sfx.play_ui("medkit", -5.0)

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
		Sfx.play_ui("bandage", -5.0)

func start_cook_grenade() -> void:
	if move_state != MoveState.GROUND:
		return
	if throwables.get(active_throwable, 0) <= 0:
		for k in throwables:
			if throwables[k] > 0:
				active_throwable = k
				break
	if throwables.get(active_throwable, 0) <= 0:
		return
	_cooking_grenade = true
	_cook_fuse_left = Grenade.FUSE_TIME
	if _footstep_audio:
		Sfx.play_ui("pin_pull", -5.0)

func release_cook_grenade() -> void:
	if not _cooking_grenade:
		return
	_cooking_grenade = false
	request_throw_grenade(_cook_fuse_left)

func request_throw_grenade(fuse_sec: float = Grenade.FUSE_TIME) -> void:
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
	Grenade.spawn(scene_root, active_throwable, from_pos, vel, self, fuse_sec)
	Sfx.play_ui("throw", -6.0)

func apply_flashbang(intensity: float) -> void:
	_flash_alpha = max(_flash_alpha, intensity)

func enter_vehicle(vehicle: Node3D, seat: Node3D) -> void:
	move_state = MoveState.DRIVING
	current_vehicle = vehicle
	_reload_timer = 0.0
	_fire_buffer_timer = 0.0
	_fire_held = false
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
	# Smooth chase camera: a level pivot that follows the vehicle and eases
	# toward its heading (was parented rigidly to the vehicle, so every yaw,
	# wobble and body roll swung the whole view).
	if _chase_pivot == null or not is_instance_valid(_chase_pivot):
		_chase_pivot = Node3D.new()
		_chase_pivot.name = "ChasePivot"
		_chase_pivot.top_level = true
		add_child(_chase_pivot)
	_chase_pivot.global_position = vehicle.camera_mount.global_position
	_chase_yaw = _vehicle_heading(vehicle)
	_chase_pivot.global_rotation = Vector3(0.0, _chase_yaw, 0.0)
	_chase_pivot.add_child(spring_arm)
	if vehicle is CollisionObject3D:
		spring_arm.add_excluded_object((vehicle as CollisionObject3D).get_rid())
	spring_arm.position = Vector3.ZERO
	spring_arm.rotation = Vector3(_cam_orbit_pitch, _cam_orbit_yaw, 0.0)
	spring_arm.spring_length = 4.6
	_target_spring_length = 4.6
	_motion.reset(0.0)

func exit_vehicle(drop_pos: Vector3) -> void:
	var prev_veh: Node3D = current_vehicle
	move_state = MoveState.GROUND
	current_vehicle = null
	if prev_veh and is_instance_valid(prev_veh) and prev_veh is CollisionObject3D:
		spring_arm.remove_excluded_object((prev_veh as CollisionObject3D).get_rid())
	if model_root and is_instance_valid(model_root) and model_root.get_parent() != self:
		model_root.get_parent().remove_child(model_root)
		add_child(model_root)
	if model_root and is_instance_valid(model_root):
		model_root.position = Vector3.ZERO
		model_root.rotation = Vector3(0.0, PI, 0.0)
	_body_yaw = rotation.y
	_motion.reset(rotation.y)
	global_position = drop_pos
	velocity = Vector3.ZERO
	visible = true
	if collision_shape:
		collision_shape.disabled = false
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	spring_arm.get_parent().remove_child(spring_arm)
	add_child(spring_arm)
	spring_arm.position = Vector3(0.55, 1.92, 0.0)
	if _chase_pivot and is_instance_valid(_chase_pivot):
		_chase_pivot.queue_free()
	_chase_pivot = null
	spring_arm.rotation = Vector3.ZERO
	spring_arm.spring_length = 4.0
	_target_spring_length = 4.0
	_cam_base_y = 1.92

func add_kill() -> void:
	kills += 1
	if game_manager:
		game_manager.report_kill()
	if _kill_toast:
		_kill_toast.text = "ELIMINATED!  |  %d KILLS  |  DMG %.0f" % [kills, damage_dealt]
		_kill_toast.visible = true
		_kill_toast_timer = 2.6

func take_damage(amount: float, attacker: Node = null, is_headshot: bool = false) -> void:
	if hp <= 0.0:
		return
	if attacker and is_instance_valid(attacker):
		last_attacker = attacker
		if attacker is Node3D and attacker != self:
			_damage_dirs.append({"pos": attacker.global_position, "timer": 1.4})
			if _damage_dirs.size() > 6:
				_damage_dirs.remove_at(0)
	var dmg := amount
	if is_headshot and helmet > 0.0:
		var absorbed_h = min(dmg * 0.35, helmet)
		helmet -= absorbed_h
		dmg -= absorbed_h
	if armor > 0.0:
		var absorbed = min(dmg * 0.5, armor)
		armor -= absorbed
		dmg -= absorbed
	_sync_armor_visuals()
	hp = max(0.0, hp - dmg)
	_vignette_alpha = 0.85
	_motion.on_hit(clampf(dmg * 0.008, 0.08, 0.28))
	_hit_roll = randf_range(-0.045, 0.045)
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

func _set_label_color(lbl: Label, col: Color) -> void:
	if lbl.get_meta("_col", Color.TRANSPARENT) != col:
		lbl.set_meta("_col", col)
		lbl.add_theme_color_override("font_color", col)

# Draws a circle outline on the radar, keeping only the parts inside the radar disc.
func _draw_clipped_ring(disc_c: Vector2, disc_r: float, c: Vector2, rad: float, col: Color, width: float) -> void:
	if rad <= 0.0 or c.distance_to(disc_c) - rad > disc_r or rad - c.distance_to(disc_c) > disc_r:
		return # ring entirely outside the disc, or the disc lies fully inside the ring
	var segs := 96
	var prev := c + Vector2(rad, 0)
	var prev_in := prev.distance_to(disc_c) <= disc_r
	for i in range(1, segs + 1):
		var a := TAU * float(i) / float(segs)
		var pt := c + Vector2(cos(a), sin(a)) * rad
		var pt_in := pt.distance_to(disc_c) <= disc_r
		if prev_in and pt_in:
			_radar.draw_line(prev, pt, col, width)
		prev = pt
		prev_in = pt_in

# Touch players have no keyboard: strip "[F]" / "[F / SPACE]" key hints and keep
# long status lines (e.g. vehicle readout) to their first three parts.
func _touch_prompt(t: String) -> String:
	if _key_hint_re == null:
		_key_hint_re = RegEx.new()
		_key_hint_re.compile(r"\[[^\]]*\]\s*")
	var out := _key_hint_re.sub(t, "", true).strip_edges()
	out = out.replace("()", "").replace("— —", "—")
	var parts := out.split(" | ")
	if parts.size() > 3:
		out = " | ".join(parts.slice(0, 3))
	return out

# ---------------- PUBG-style auto pick-up ----------------
# Walking over loot grabs what is clearly useful (consumables, throwables,
# ammo, attachments for a gun you carry, better armour/helmet, a gun for an
# empty slot). Gun swaps and care packages / death crates stay manual.

const AUTO_PICKUP_RANGE := 1.9

func _auto_pickup_tick(delta: float) -> void:
	if not auto_pickup or not game_manager:
		return
	_auto_pickup_timer -= delta
	if _auto_pickup_timer > 0.0:
		return
	_auto_pickup_timer = 0.2
	var crates: Array = game_manager.get_cached_crates() if game_manager.has_method("get_cached_crates") else get_tree().get_nodes_in_group("loot_crate")
	for crate in crates:
		if not is_instance_valid(crate) or crate.is_queued_for_deletion():
			continue
		var cp: Vector3 = crate.global_position
		if absf(cp.y - global_position.y) > 2.2:
			continue
		if Vector2(cp.x - global_position.x, cp.z - global_position.z).length() > AUTO_PICKUP_RANGE:
			continue
		var main_type: String = str(crate.get("loot_type"))
		if main_type == "airdrop" or main_type == "death_crate":
			continue
		var items: Array = []
		var extras = crate.get("extra_loot")
		if extras is Array and extras.size() > 0:
			items = extras.duplicate()
		else:
			items = [main_type]
		var all_wanted := true
		for it in items:
			if not _auto_wants(str(it)):
				all_wanted = false
				break
		if not all_wanted:
			continue
		var got: Array = game_manager.collect_loot_bundle(crate)
		for it in got:
			_apply_loot(str(it))
			_show_pickup(str(it))
		if got.size() > 0:
			Sfx.play_ui("pickup", -7.0)
		return # one crate per scan keeps the feed readable

func _auto_wants(item: String) -> bool:
	if LootModels.AMMO_FOR.has(item):
		for wid in LootModels.AMMO_FOR[item]:
			if weapon_slots.has(wid):
				return true
		return false
	match item:
		"medkit", "bandage", "energy_drink", "painkiller", "grenade_frag", "grenade_smoke", "grenade_flash":
			return true
		"armor1":
			return armor_capacity < 30.0
		"armor2":
			return armor_capacity < 60.0
		"armor3":
			return armor_capacity < 100.0
		"helmet1":
			return helmet_capacity < 30.0
		"helmet2":
			return helmet_capacity < 60.0
		"helmet3":
			return helmet_capacity < 100.0
		"scope_2x", "scope_4x", "scope_8x":
			if current_weapon == "unarmed":
				return false
			var tier: int = {"scope_2x": 1, "scope_4x": 2, "scope_8x": 3}[item]
			return int(weapon_scope.get(current_weapon, 0)) < tier
		"red_dot":
			return current_weapon != "unarmed" and not weapon_red_dot.get(current_weapon, false)
		"suppressor":
			return current_weapon != "unarmed" and current_weapon != "shotgun" and not weapon_suppressor.get(current_weapon, false)
		"quickdraw_mag":
			return current_weapon != "unarmed" and not weapon_quickdraw.get(current_weapon, false)
		"extended_mag":
			return current_weapon != "unarmed" and int(weapon_mag_bonus.get(current_weapon, 0)) == 0
	if item in WEAPON_TABLE and item != "unarmed":
		# Same gun = ammo top-up; otherwise only fill an empty primary slot.
		return weapon_slots.has(item) or weapon_slots[0] == "unarmed" or weapon_slots[1] == "unarmed"
	return false

func _loot_display_name(item: String) -> String:
	if LootModels.AMMO_NAMES.has(item):
		return LootModels.AMMO_NAMES[item]
	var names := {
		"armor1": "Level 1 Vest", "armor2": "Level 2 Vest", "armor3": "Level 3 Vest",
		"helmet1": "Level 1 Helmet", "helmet2": "Level 2 Helmet", "helmet3": "Level 3 Helmet",
		"grenade_frag": "Frag Grenade", "grenade_smoke": "Smoke Grenade", "grenade_flash": "Stun Grenade",
		"scope_2x": "2x Scope", "scope_4x": "4x Scope", "scope_8x": "8x Scope",
		"red_dot": "Red Dot Sight", "extended_mag": "Extended Mag", "quickdraw_mag": "Quickdraw Mag",
		"energy_drink": "Energy Drink", "assault_rifle": "Assault Rifle", "smg": "SMG",
		"dmr": "DMR", "lmg": "LMG"
	}
	return names.get(item, item.replace("_", " ").capitalize())

# Right-side pickup feed: each entry slides in, holds, then fades out.
func _show_pickup(item: String) -> void:
	if not _hud_root:
		return
	if _pickup_feed == null or not is_instance_valid(_pickup_feed):
		_pickup_feed = VBoxContainer.new()
		# Left-centre, clear of the peek buttons; the right side holds the loot list.
		_pickup_feed.anchor_left = 0.0
		_pickup_feed.anchor_right = 0.0
		_pickup_feed.anchor_top = 0.5
		_pickup_feed.anchor_bottom = 0.5
		_pickup_feed.offset_left = 24.0
		_pickup_feed.offset_right = 214.0
		_pickup_feed.offset_top = -200.0
		_pickup_feed.offset_bottom = -40.0
		_pickup_feed.alignment = BoxContainer.ALIGNMENT_END
		_pickup_feed.add_theme_constant_override("separation", 3)
		_pickup_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud_root.add_child(_pickup_feed)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.08, 0.62)
	sb.border_width_left = 3
	sb.border_color = UITheme.COL_GOLD
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	lbl.text = "+  " + _loot_display_name(item)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	panel.add_child(lbl)
	_pickup_feed.add_child(panel)
	while _pickup_feed.get_child_count() > 5:
		var old := _pickup_feed.get_child(0)
		_pickup_feed.remove_child(old)
		old.queue_free()
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.8)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(panel.queue_free)

# Chase-camera yaw for a vehicle: its forward (+Z) axis on the ground plane,
# turned 180 deg like CameraMount, since a camera looks down its pivot's -Z.
func _vehicle_heading(v: Node3D) -> float:
	var f: Vector3 = v.global_transform.basis.z
	return atan2(f.x, f.z) + PI

# PUBG-style footprints: red marks on the radar where enemies are moving
# within FOOTSTEP_RADAR_RANGE (they must have stepped in the last 0.7 s).
const FOOTSTEP_RADAR_RANGE := 50.0
func _draw_enemy_footprints(center: Vector2, scale: float) -> void:
	var now := Time.get_ticks_msec()
	for b in get_tree().get_nodes_in_group("bot"):
		if not is_instance_valid(b) or float(b.get("hp")) <= 0.0:
			continue
		if now - int(b.get("last_step_msec")) > 700:
			continue
		var bp: Vector3 = (b as Node3D).global_position
		var off := Vector2(bp.x - global_position.x, bp.z - global_position.z)
		var d := off.length()
		if d > FOOTSTEP_RADAR_RANGE or d < 2.0:
			continue
		var bv: Vector3 = b.get("velocity")
		var dir := Vector2(bv.x, bv.z)
		dir = dir.normalized() if dir.length() > 0.1 else Vector2(0, -1)
		var side := Vector2(-dir.y, dir.x)
		var a := clampf(1.15 - d / FOOTSTEP_RADAR_RANGE, 0.35, 1.0)
		var col := Color(1.0, 0.16, 0.12, a)
		var p := center + off * scale
		# Two staggered shoe prints pointing the way the enemy is moving.
		for k in [-1.0, 1.0]:
			var fp: Vector2 = p + side * k * 3.2 + dir * k * 2.6
			_radar.draw_set_transform(fp, dir.angle() + PI * 0.5, Vector2(1.0, 1.6))
			_radar.draw_circle(Vector2.ZERO, 2.6, col)
			_radar.draw_circle(Vector2(0, 3.3), 1.7, col)
		_radar.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# Touch HUD eye button (same as holding the free-look key).
func set_freelook(on: bool) -> void:
	if on and not freelook_active:
		_freelook_heading_yaw = rotation.y
	freelook_active = on

# Touch HUD throwables list.
func select_throwable(kind: String) -> void:
	if THROWABLE_TABLE.has(kind) and kind != active_throwable:
		active_throwable = kind
		Sfx.play_ui("switch_click", -6.0)

# Touch HUD heal slot: the selected heal item (medkit / bandage / energy).
var active_heal: String = "medkit"

func heal_count(kind: String) -> int:
	match kind:
		"medkit": return medkits
		"bandage": return bandages
		"energy": return energy_drinks
	return 0

func select_heal(kind: String) -> void:
	if kind != active_heal and kind in ["medkit", "bandage", "energy"]:
		active_heal = kind
		Sfx.play_ui("switch_click", -6.0)

func use_active_heal() -> void:
	if heal_count(active_heal) <= 0:
		for k in ["medkit", "bandage", "energy"]:
			if heal_count(k) > 0:
				active_heal = k
				break
	match active_heal:
		"medkit": request_medkit()
		"bandage": request_bandage()
		"energy":
			if energy_drinks > 0 and boost < 100.0:
				energy_drinks -= 1
				boost = minf(100.0, boost + 40.0)
				Sfx.play_ui("can_open", -6.0)
