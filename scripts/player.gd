extends CharacterBody3D
class_name Player

enum MoveState { PLANE, FREEFALL, PARACHUTE, GROUND, DRIVING }

const WEAPON_TABLE := {
	"assault_rifle": {"label": "AR", "damage": 18.0, "range": 95.0, "ammo_max": 30, "pellets": 1, "spread": 0.02, "fire_cooldown": 0.11, "reload_time": 1.3},
	"sniper": {"label": "SR", "damage": 75.0, "range": 240.0, "ammo_max": 5, "pellets": 1, "spread": 0.002, "fire_cooldown": 1.0, "reload_time": 1.8},
	"shotgun": {"label": "SG", "damage": 12.0, "range": 28.0, "ammo_max": 8, "pellets": 7, "spread": 0.075, "fire_cooldown": 0.65, "reload_time": 1.5},
	"unarmed": {"label": "Fists", "damage": 20.0, "range": 2.6, "ammo_max": 0, "pellets": 1, "spread": 0.0, "fire_cooldown": 0.45, "reload_time": 0.0}
}

const COMPASS_DIRS := {0.0: "N", 45.0: "NE", 90.0: "E", 135.0: "SE", 180.0: "S", 225.0: "SW", 270.0: "W", 315.0: "NW"}
const RADAR_WORLD_RADIUS := 180.0
const PARACHUTE_DEPLOY_ALTITUDE := 42.0
const PARACHUTE_FORCE_LAND_TIMEOUT := 14.0

@export var character_id: String = "nawab_e_bhopal"
@export var walk_speed: float = 5.2
@export var sprint_multiplier: float = 1.6
@export var jump_velocity: float = 4.8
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
var armor: float = 0.0
var armor_capacity: float = 0.0
var kills: int = 0
var display_name: String = "Player"
var last_attacker: Node = null

var move_state: int = MoveState.GROUND
var is_crouching: bool = false
var is_scoped: bool = false
var camera_default_fov: float = 75.0

var weapon_slots: Array = ["unarmed", "unarmed", "unarmed"]
var active_slot: int = 0
var current_weapon: String = "unarmed"
var ammo: Dictionary = {"assault_rifle": 0, "sniper": 0, "shotgun": 0}
var _fire_timer: float = 0.0
var _reload_timer: float = 0.0
var _fire_held: bool = false
var _footstep_timer: float = 0.0
var _anim_phase: float = 0.0
var rig_parts: Dictionary = {}
var _weapon_nodes: Dictionary = {}
var _parachute_mesh: Node3D = null
var _freefall_time: float = 0.0
var _parachute_time: float = 0.0
var _parachute_stalled_time: float = 0.0
var _max_fall_speed_seen: float = 0.0

var current_vehicle: Node3D = null
var _nearby_interactable: Node = null
var _touch_hud: TouchHUD = null

var _touch_move: Vector2 = Vector2.ZERO
var _auto_sprint_touch: bool = false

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

var _hud_root: Control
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
var _vignette: ColorRect
var _vignette_alpha: float = 0.0
var _zone_vignette: ColorRect
var _pause_layer: CanvasLayer = null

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
		if game_manager.plane:
			_enter_plane_state()
		elif not game_manager.match_started:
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
	if _is_touch_device():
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
	spring_arm.spring_length = 11.0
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
	return global_position + Vector3(0, 1.4, 0) + (-global_transform.basis.z * 0.5)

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
	var bottom_center := VBoxContainer.new()
	bottom_center.anchor_left = 0.5
	bottom_center.anchor_top = 1.0
	bottom_center.anchor_right = 0.5
	bottom_center.anchor_bottom = 1.0
	bottom_center.offset_left = -160.0
	bottom_center.offset_top = -156.0
	bottom_center.offset_right = 160.0
	bottom_center.offset_bottom = -20.0
	bottom_center.alignment = BoxContainer.ALIGNMENT_END
	bottom_center.add_theme_constant_override("separation", 4)
	bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bottom_center)

	_prompt_label = Label.new()
	_prompt_label.text = ""
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt_label.add_theme_constant_override("outline_size", 3)
	bottom_center.add_child(_prompt_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_bar.custom_minimum_size = Vector2(320, 18)
	_hp_bar.modulate = Color(0.25, 0.95, 0.4)
	bottom_center.add_child(_hp_bar)

	_armor_bar = ProgressBar.new()
	_armor_bar.max_value = 100.0
	_armor_bar.value = armor
	_armor_bar.custom_minimum_size = Vector2(320, 12)
	_armor_bar.modulate = Color(0.3, 0.75, 1.0)
	bottom_center.add_child(_armor_bar)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.max_value = max_stamina
	_stamina_bar.value = stamina
	_stamina_bar.custom_minimum_size = Vector2(320, 8)
	_stamina_bar.modulate = Color(1.0, 0.85, 0.25)
	bottom_center.add_child(_stamina_bar)

	_weapon_label = Label.new()
	_weapon_label.text = "Fists | Medkits: 1 | Armor: 0"
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_weapon_label.add_theme_constant_override("outline_size", 2)
	bottom_center.add_child(_weapon_label)

	_slots_label = Label.new()
	_slots_label.text = "[1] Fists   [2] Empty   [3] Empty"
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_label.add_theme_font_size_override("font_size", 13)
	_slots_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))
	_slots_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_slots_label.add_theme_constant_override("outline_size", 2)
	bottom_center.add_child(_slots_label)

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
	_crosshair.offset_left = -16.0
	_crosshair.offset_top = -16.0
	_crosshair.offset_right = 16.0
	_crosshair.offset_bottom = 16.0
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
	var c := Vector2(16, 16)
	var gap := 2.0 if is_scoped else 6.0
	var col := Color(0.2, 1.0, 0.4, 0.95) if _nearby_interactable else Color(1, 1, 1, 0.88)
	_crosshair.draw_line(c + Vector2(-gap - 6, 0), c + Vector2(-gap, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(gap, 0), c + Vector2(gap + 6, 0), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, -gap - 6), c + Vector2(0, -gap), col, 2.0)
	_crosshair.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + 6), col, 2.0)

func _draw_scope_overlay() -> void:
	var sz := _scope_overlay.size
	var center := sz * 0.5
	var rad: float = min(sz.x, sz.y) * 0.38
	_scope_overlay.draw_arc(center, rad, 0, TAU, 64, Color(0, 0, 0, 0.9), 4.0)
	_scope_overlay.draw_line(Vector2(center.x - rad, center.y), Vector2(center.x + rad, center.y), Color(0, 0, 0, 0.7), 1.5)
	_scope_overlay.draw_line(Vector2(center.x, center.y - rad), Vector2(center.x, center.y + rad), Color(0, 0, 0, 0.7), 1.5)

func _draw_hitmarker() -> void:
	var c := Vector2(16, 16)
	var col := Color(1, 0.15, 0.15, 0.95)
	_hitmarker.draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), col, 3.0)
	_hitmarker.draw_line(c + Vector2(9, -9), c + Vector2(-9, 9), col, 3.0)

func _show_hitmarker() -> void:
	if _hitmarker:
		_hitmarker.visible = true
		_hitmarker_timer = 0.16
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
	_hp_bar.value = hp
	_armor_bar.max_value = max(armor_capacity, 1.0)
	_armor_bar.value = armor
	_stamina_bar.value = stamina

	var w_info: Dictionary = WEAPON_TABLE[current_weapon]
	var reload_str := " [RELOADING %.1fs]" % _reload_timer if _reload_timer > 0.0 else ""
	var ammo_str := "%d/%d" % [ammo.get(current_weapon, 0), int(w_info["ammo_max"])] if current_weapon != "unarmed" else "--"
	_weapon_label.text = "%s (%s)%s | Medkits: %d | Armor: %d" % [current_weapon.replace("_", " ").capitalize(), ammo_str, reload_str, medkits, int(armor)]

	var s_parts: Array = []
	for i in range(weapon_slots.size()):
		var wname: String = weapon_slots[i]
		var lbl: String = WEAPON_TABLE[wname]["label"] if wname != "unarmed" else ("Fists" if i == 0 else "Empty")
		if i == active_slot:
			s_parts.append(">%d:%s<" % [i + 1, lbl])
		else:
			s_parts.append("[%d:%s]" % [i + 1, lbl])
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
			_prompt_label.text = "DROP PLANE — Press SPACE / F / JUMP to Skydive!"
		MoveState.FREEFALL:
			var alt := _height_above_ground()
			if _freefall_time >= 0.5:
				_prompt_label.text = "ALT: %.0fm — Press SPACE / F to Open Parachute" % alt
			else:
				_prompt_label.text = "FREEFALL — ALT: %.0fm" % alt
		MoveState.PARACHUTE:
			_prompt_label.text = "PARACHUTE — ALT: %.0fm (Steer with WASD / Stick)" % _height_above_ground()
		MoveState.DRIVING:
			var vname: String = current_vehicle.get_display_name() if current_vehicle and is_instance_valid(current_vehicle) and current_vehicle.has_method("get_display_name") else "Vehicle"
			_prompt_label.text = "DRIVING %s — [E] Exit | [SPACE] Brake | [H] Horn" % vname.to_upper()
		MoveState.GROUND:
			_update_nearby_interactable()
			if _nearby_interactable:
				if _nearby_interactable.is_in_group("loot_crate"):
					var lt: String = _nearby_interactable.get("loot_type")
					_prompt_label.text = "[E] Pick up %s" % lt.replace("_", " ").capitalize()
				elif _nearby_interactable.is_in_group("vehicle"):
					var vname: String = _nearby_interactable.get_display_name() if _nearby_interactable.has_method("get_display_name") else "Auto-Rickshaw"
					_prompt_label.text = "[E] Drive %s" % vname
			else:
				_prompt_label.text = ""

	var fwd := -global_transform.basis.z
	_heading_deg = wrapf(rad_to_deg(atan2(fwd.x, -fwd.z)), 0.0, 360.0)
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
	rotate_y(-delta.x * sens)
	spring_arm.rotation.x = clamp(spring_arm.rotation.x - delta.y * sens, -1.2, 1.2)

func set_touch_move(v: Vector2) -> void:
	_touch_move = v
	_auto_sprint_touch = v.y < -0.9

func set_fire_held(held: bool) -> void:
	_fire_held = held

func request_jump() -> void:
	match move_state:
		MoveState.PLANE:
			_try_skydive()
		MoveState.FREEFALL:
			if _freefall_time >= 0.45:
				_deploy_parachute()
		MoveState.GROUND:
			if is_on_floor() and not is_crouching:
				velocity.y = jump_velocity

func request_crouch_toggle() -> void:
	if move_state == MoveState.GROUND:
		is_crouching = not is_crouching

func request_reload() -> void:
	if current_weapon == "unarmed" or _reload_timer > 0.0:
		return
	var max_a: int = int(WEAPON_TABLE[current_weapon]["ammo_max"])
	if ammo.get(current_weapon, 0) >= max_a:
		return
	_reload_timer = float(WEAPON_TABLE[current_weapon]["reload_time"])
	_footstep_audio.burst(240.0, 0.08, 0.25, false)

func request_interact() -> void:
	_interact()

func request_medkit() -> void:
	_use_medkit()

func request_scope_toggle() -> void:
	if move_state != MoveState.GROUND:
		return
	is_scoped = not is_scoped
	if is_scoped:
		camera.fov = 20.0 if current_weapon == "sniper" else 50.0
	else:
		camera.fov = camera_default_fov
	if _scope_overlay:
		_scope_overlay.visible = is_scoped and current_weapon == "sniper"

func select_slot(n: int) -> void:
	if n < 0 or n >= weapon_slots.size():
		return
	_reload_timer = 0.0
	active_slot = n
	current_weapon = weapon_slots[n]
	if is_scoped:
		request_scope_toggle()
	_update_weapon_visual()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and not _is_touch_device():
			_toggle_pause_menu()
			return
		elif event.keycode == KEY_F2 and _touch_hud:
			_touch_hud.visible = not _touch_hud.visible
			refresh_input_mode()
			return

	if move_state == MoveState.DRIVING:
		if event.is_action_pressed("interact"):
			request_interact()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_look_delta(event.relative)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_touch_device() and event.pressed and not get_tree().paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				_fire_held = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			request_scope_toggle()
	if event.is_action_pressed("interact"):
		request_interact()
	elif event.is_action_pressed("use_medkit"):
		request_medkit()
	elif event.is_action_pressed("skydive"):
		request_jump()
	elif event.is_action_pressed("jump"):
		request_jump()
	elif event.is_action_pressed("crouch"):
		request_crouch_toggle()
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
	panel.custom_minimum_size = Vector2(300, 220)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(lbl)

	var resume_btn := Button.new()
	resume_btn.text = "Resume Match"
	resume_btn.custom_minimum_size = Vector2(220, 40)
	resume_btn.pressed.connect(_toggle_pause_menu)
	vbox.add_child(resume_btn)

	var touch_btn := Button.new()
	touch_btn.text = "Toggle Touch Controls (F2)"
	touch_btn.custom_minimum_size = Vector2(220, 40)
	touch_btn.pressed.connect(func():
		if _touch_hud:
			_touch_hud.visible = not _touch_hud.visible
	)
	vbox.add_child(touch_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart Match"
	restart_btn.custom_minimum_size = Vector2(220, 40)
	restart_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	vbox.add_child(restart_btn)

# ---------- movement states ----------

func _physics_process(delta: float) -> void:
	_fire_timer = max(0.0, _fire_timer - delta)
	if _reload_timer > 0.0:
		_reload_timer -= delta
		if _reload_timer <= 0.0 and current_weapon != "unarmed":
			_reload_timer = 0.0
			ammo[current_weapon] = int(WEAPON_TABLE[current_weapon]["ammo_max"])

	match move_state:
		MoveState.DRIVING:
			pass
		MoveState.PLANE:
			_process_plane(delta)
		MoveState.FREEFALL:
			_process_freefall(delta)
		MoveState.PARACHUTE:
			_process_parachute(delta)
		MoveState.GROUND:
			_process_ground(delta)
	_refresh_hud(delta)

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
	spring_arm.spring_length = 5.5
	_wind_audio.start_continuous(80.0, 0.12, true)

func _try_skydive() -> void:
	if move_state == MoveState.PLANE:
		move_state = MoveState.FREEFALL
		_freefall_time = 0.0
		model_root.visible = true
		set_collision_layer_value(1, true)
		set_collision_mask_value(1, true)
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
	velocity.y = max(velocity.y - gravity * 1.4 * delta, -45.0)
	var steer := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")) + _touch_move
	steer = steer.limit_length(1.0)
	var dir := (transform.basis * Vector3(steer.x, 0, steer.y))
	velocity.x = move_toward(velocity.x, dir.x * 22.0, 28.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * 22.0, 28.0 * delta)
	move_and_slide()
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
	spring_arm.spring_length = 5.5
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
	var horiz_speed := 13.0 if steer.y < -0.2 else 9.0
	velocity.x = move_toward(velocity.x, dir.x * horiz_speed, 22.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * horiz_speed, 22.0 * delta)

	# Dive faster when holding forward, float slower when pulling back
	var target_vy := -8.5
	if steer.y < -0.3:
		target_vy = -11.5
	elif steer.y > 0.3:
		target_vy = -5.5
	velocity.y = move_toward(velocity.y, target_vy, 18.0 * delta)

	move_and_slide()
	Characters.animate(rig_parts, 0.0, 0.0, false, true)

	# Check multiple landing guarantees so player never gets stuck parachuting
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
	spring_arm.position = Vector3(0.55, 1.65, 0.0)
	spring_arm.spring_length = 4.0
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
		_parachute_mesh = null
	_wind_audio.stop_continuous()
	_footstep_audio.burst(100.0, 0.12, 0.35, true)

func _process_ground(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
		_max_fall_speed_seen = min(_max_fall_speed_seen, velocity.y)
	else:
		if _max_fall_speed_seen < -18.0:
			var fall_dmg: float = (abs(_max_fall_speed_seen) - 17.0) * 3.5
			take_damage(fall_dmg, null)
		_max_fall_speed_seen = 0.0
		velocity.y = min(velocity.y, 0.0)

	# Safety floor rescue in case of edge clipping
	if global_position.y < -2.0:
		global_position = game_manager.get_safe_spawn_position(global_position.x, global_position.z, false) if game_manager else Vector3(global_position.x, 0.25, global_position.z)
		velocity.y = 0.0

	var kb := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	var input_dir := (kb + _touch_move).limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var sprinting := (Input.is_action_pressed("sprint") or _auto_sprint_touch) and stamina > 0.0 and not is_crouching and input_dir.length() > 0.1
	var current_speed := walk_speed * speed_mult
	if is_crouching:
		current_speed *= 0.55
	if sprinting:
		current_speed *= sprint_multiplier
		stamina = max(0.0, stamina - 20.0 * delta)
	else:
		stamina = min(max_stamina, stamina + 12.0 * delta)

	if direction != Vector3.ZERO:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed * 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, current_speed * 10.0 * delta)

	move_and_slide()

	if hp_regen > 0.0 and hp < max_hp:
		hp = min(max_hp, hp + hp_regen * delta)

	var moving := Vector2(velocity.x, velocity.z).length() > 0.3
	if moving and is_on_floor():
		_anim_phase += delta * (10.0 if sprinting else 6.5)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_audio.burst(90.0, 0.06, 0.2, true)
			_footstep_timer = 0.25 if sprinting else 0.42
	Characters.animate(rig_parts, _anim_phase, current_speed / max(walk_speed, 0.1), moving, false, current_weapon != "unarmed")

	var target_cam_y := 1.15 if is_crouching else 1.65
	spring_arm.position.y = lerp(spring_arm.position.y, target_cam_y, 10.0 * delta)

	if _fire_held:
		_fire()

# ---------- combat ----------

func _fire() -> void:
	if _fire_timer > 0.0 or _reload_timer > 0.0:
		return

	if current_weapon != "unarmed" and ammo.get(current_weapon, 0) <= 0:
		request_reload()
		return

	var w: Dictionary = WEAPON_TABLE[current_weapon]
	_fire_timer = float(w["fire_cooldown"])
	if current_weapon != "unarmed":
		ammo[current_weapon] -= 1

	var space_state := get_world_3d().direct_space_state
	var scope_mult := 0.25 if is_scoped else 1.0
	var spread: float = (float(w["spread"]) / accuracy_mult) * scope_mult
	var pellets := int(w["pellets"])
	var weapon_range := float(w["range"])

	# Determine aim point from camera crosshair first, then validate from muzzle/chest
	var cam_from := camera.global_position
	var cam_dir := -camera.global_transform.basis.z
	var aim_q := PhysicsRayQueryParameters3D.create(cam_from, cam_from + cam_dir * weapon_range)
	aim_q.exclude = [self]
	var aim_res := space_state.intersect_ray(aim_q)
	var base_target: Vector3 = aim_res.position if aim_res else (cam_from + cam_dir * weapon_range)

	var chest_origin := global_position + Vector3(0, 1.4, 0)
	var base_dir := (base_target - chest_origin).normalized()
	if base_dir.length_squared() < 0.01:
		base_dir = cam_dir

	if current_weapon == "unarmed":
		_gun_audio.burst(110.0, 0.06, 0.25, true)
	else:
		_spawn_muzzle_flash()
		_gun_audio.burst(220.0 if current_weapon == "sniper" else 160.0, 0.07, 0.4, true)

	var hit_any := false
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
				result.collider.take_damage(float(w["damage"]), self)
				hit_any = true
		if current_weapon != "unarmed":
			_spawn_tracer(_muzzle_world_position(), hit_point)

	if hit_any:
		_show_hitmarker()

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

func _apply_loot(loot_type: String) -> void:
	match loot_type:
		"medkit":
			medkits += 1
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
		"assault_rifle", "sniper", "shotgun":
			ammo[loot_type] = int(WEAPON_TABLE[loot_type]["ammo_max"])
			var existing := weapon_slots.find(loot_type)
			if existing != -1:
				active_slot = existing
				current_weapon = loot_type
				_update_weapon_visual()
				return
			# Keep slot 0 usable, prefer filling empty slots 1 or 2 first
			var slot := -1
			for idx in [1, 2, 0]:
				if weapon_slots[idx] == "unarmed":
					slot = idx
					break
			if slot == -1:
				slot = active_slot
			weapon_slots[slot] = loot_type
			active_slot = slot
			current_weapon = loot_type
			_update_weapon_visual()

func _use_medkit() -> void:
	if medkits > 0 and hp < max_hp:
		medkits -= 1
		hp = min(max_hp, hp + 50.0)
		_footstep_audio.burst(520.0, 0.12, 0.25, false)

func enter_vehicle(vehicle: Node3D, _seat: Node3D) -> void:
	move_state = MoveState.DRIVING
	current_vehicle = vehicle
	if is_scoped:
		request_scope_toggle()
	visible = false
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	spring_arm.get_parent().remove_child(spring_arm)
	vehicle.camera_mount.add_child(spring_arm)
	spring_arm.position = Vector3.ZERO
	spring_arm.rotation = Vector3.ZERO
	spring_arm.spring_length = 4.6

func exit_vehicle(drop_pos: Vector3) -> void:
	move_state = MoveState.GROUND
	current_vehicle = null
	global_position = drop_pos
	velocity = Vector3.ZERO
	visible = true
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

func take_damage(amount: float, attacker: Node = null) -> void:
	if hp <= 0.0:
		return
	if attacker:
		last_attacker = attacker
	var dmg := amount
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

	# Preserve an active camera in the scene before freeing Player
	var scene_root := _get_scene_root()
	if scene_root and is_instance_valid(camera):
		var cam_tf := camera.global_transform
		camera.get_parent().remove_child(camera)
		scene_root.add_child(camera)
		camera.global_transform = cam_tf
		camera.current = true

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
