extends CharacterBody3D
class_name BotAI

enum MoveState { PLANE, FREEFALL, PARACHUTE, GROUND }
enum TacState { ROAM_TO_ZONE, ATTACK, TAKE_COVER, HEAL }

const PARACHUTE_DEPLOY_ALTITUDE := 42.0
const PARACHUTE_FORCE_LAND_TIMEOUT := 14.0

@export var move_speed: float = 4.2
@export var detect_range: float = 65.0
@export var fire_range: float = 48.0
@export var fire_damage: float = 9.0
@export var max_hp: float = 100.0
@export var fire_cooldown: float = 0.85
@export var repath_interval: float = 2.0

var gravity: float = 9.8
var hp: float
var armor: float = 0.0
var helmet: float = 0.0
var character_id: String
var display_name: String = "Bot"
var kills: int = 0
var medkits: int = 1
var last_attacker: Node = null
var net_id := 0     # LAN: negative id shared with every peer (0 = solo bot)
var net_team := -1  # LAN: team 0 / 1 (-1 = solo, fights everyone)

var move_state: int = MoveState.GROUND
var tac_state: int = TacState.ROAM_TO_ZONE
var target_enemy: Node3D = null
var game_manager: Node = null
var safe_zone_center: Vector3 = Vector3.ZERO
var safe_zone_radius: float = 500.0
var _fire_timer: float = 0.0
var _repath_timer: float = 0.0
var _step_t: float = 0.0
var last_step_msec: int = -100000 # read by Player radar (footprints)
var _ai_tick_timer: float = 0.0
const AI_TICK_INTERVAL := 0.15
var _heal_timer: float = 0.0
var _strafe_dir: float = 1.0
var _strafe_timer: float = 0.0
var _anim_phase: float = 0.0
var _anim_skip: int = 0
var _hag_timer: float = 0.0
var _hag_cache: float = 999.0
var _steer_timer: float = 0.0
var _steer_cache_dir: Vector3 = Vector3.ZERO
var _steer_cache_out: Vector3 = Vector3.ZERO
var _bot_lod_offset: int = randi() % 4
var _skydive_delay: float = 0.0
var _parachute_time: float = 0.0
var _parachute_stalled_time: float = 0.0
var _glide_target: Vector3 = Vector3.ZERO
var _roam_goal: Vector3 = Vector3.ZERO
var _grenade_cooldown: float = 0.0
var _motion: CharacterMotion = CharacterMotion.new()
var _idle_time: float = randf_range(0.0, 10.0)

const LOOT_CHECK_RANGE := 28.0
const MAX_TRACER_POOL := 16
static var _tracer_pool: Array = []
static var _tracer_pool_index: int = 0
static var _tracer_root: Node = null

var rig_parts: Dictionary = {}
var _weapon_nodes: Dictionary = {}
var current_weapon: String = "assault_rifle"
var _parachute_mesh: Node3D = null
var _gun_audio: AudioSynth

@onready var model_root: Node3D = $Model
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D

func _ready() -> void:
	add_to_group("bot")
	add_to_group("enemy")
	_ai_tick_timer = randf_range(0.0, AI_TICK_INTERVAL)
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.25
	hp = max_hp
	character_id = Avatar.bot_id()
	display_name = Avatar.bot_name() + " (Bot)"
	model_root.rotation.y = PI # Rig faces +Z while look_at aligns -Z
	rig_parts = Characters.build_character_rig(character_id, model_root)
	_weapon_nodes = Characters.build_weapon_set(rig_parts["weapon_mount"])
	_update_weapon_visual()
	# (gunshots now use the pooled baked SFX; no per-bot synth voice)

	game_manager = get_tree().get_first_node_in_group("game_manager")
	if game_manager:
		game_manager.register_combatant(self)
		game_manager.safe_zone_updated.connect(_on_safe_zone_updated)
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

	nav_agent.path_desired_distance = 1.5
	nav_agent.target_desired_distance = 3.0
	_set_roam_target()

func _on_plane_spawned(_p: Node3D) -> void:
	_enter_plane_state()

func on_match_started() -> void:
	if game_manager and game_manager.plane:
		_enter_plane_state()

func _enter_plane_state() -> void:
	move_state = MoveState.PLANE
	velocity = Vector3.ZERO
	_skydive_delay = randf_range(1.5, 19.0)
	model_root.visible = false
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)

func is_airborne_immune() -> bool:
	return move_state == MoveState.PLANE or move_state == MoveState.FREEFALL or move_state == MoveState.PARACHUTE

func force_eject_from_plane() -> void:
	if move_state == MoveState.PLANE:
		_jump_from_plane()

func _update_weapon_visual() -> void:
	for key in _weapon_nodes:
		if is_instance_valid(_weapon_nodes[key]):
			_weapon_nodes[key].visible = (key == current_weapon)

func _on_safe_zone_updated(center: Vector3, radius: float) -> void:
	safe_zone_center = center
	safe_zone_radius = radius

func _set_roam_target() -> void:
	for _try in 6: # skip goals in the Upper Lake / ponds
		var angle := randf_range(0, TAU)
		var dist := randf_range(0, safe_zone_radius * 0.75)
		_roam_goal = safe_zone_center + Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		if not RealMap.is_water(_roam_goal.x, _roam_goal.z):
			break
	# Snap to the navmesh: random points inside the lake/buildings made the
	# path query fail ("most reachable polygons" errors) every repath.
	var nav_map := nav_agent.get_navigation_map()
	if nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
		var snapped := NavigationServer3D.map_get_closest_point(nav_map, _roam_goal)
		if snapped != Vector3.ZERO:
			_roam_goal = snapped
	nav_agent.target_position = _roam_goal

var _far_scale: float = 1.0
const HALF_RATE_DIST := 75.0
const QUARTER_RATE_DIST := 135.0

func _physics_process(delta: float) -> void:
	# Distance-tiered ground bot ticking: staggered cleanly by Engine physics frame + bot offset.
	_far_scale = 1.0
	if move_state == MoveState.GROUND:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d2: float = cam.global_position.distance_squared_to(global_position)
			var tick_idx: int = Engine.get_physics_frames() + _bot_lod_offset
			if d2 > QUARTER_RATE_DIST * QUARTER_RATE_DIST or cam.global_position.y > 75.0:
				if tick_idx % 4 != 0:
					return
				_far_scale = 4.0
				delta *= 4.0
			elif d2 > HALF_RATE_DIST * HALF_RATE_DIST:
				if tick_idx % 2 != 0:
					return
				_far_scale = 2.0
				delta *= 2.0
	_physics_process_impl(delta)

func _physics_process_impl(delta: float) -> void:
	_fire_timer = max(0.0, _fire_timer - delta)
	_repath_timer -= delta
	_idle_time += delta

	match move_state:
		MoveState.PLANE:
			_process_plane(delta)
			return
		MoveState.FREEFALL:
			_process_freefall(delta)
			return
		MoveState.PARACHUTE:
			_process_parachute(delta)
			return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = min(velocity.y, 0.0)

	if global_position.y < -2.0:
		global_position = game_manager.get_safe_spawn_position(global_position.x, global_position.z, false) if game_manager else Vector3(global_position.x, 0.25, global_position.z)
		velocity.y = 0.0

	# Throttle the expensive raycast-heavy scan/decision pass; movement below
	# still runs every physics frame against the last known target for smoothness.
	_ai_tick_timer -= delta
	if _ai_tick_timer <= 0.0:
		_ai_tick_timer = AI_TICK_INTERVAL
		_check_nearby_loot()
		_scan_for_enemy()
		_decide_state()

	match tac_state:
		TacState.ROAM_TO_ZONE:
			_do_roam(delta)
		TacState.ATTACK:
			_do_attack(delta)
		TacState.TAKE_COVER:
			_do_take_cover(delta)
		TacState.HEAL:
			_do_heal(delta)

	if _far_scale > 1.01:
		# move_and_slide() integrates with the engine's fixed step; scale velocity
		# for this step so half/quarter-rate distant bots still cover full distance.
		velocity *= _far_scale
		move_and_slide()
		velocity /= _far_scale
	else:
		move_and_slide()

	var flat_speed: float = Vector2(velocity.x, velocity.z).length()
	var moving := flat_speed > 0.3
	# Audible footsteps (positional) + timestamp for the player's radar footprints.
	if moving and is_on_floor():
		_step_t -= delta
		if _step_t <= 0.0:
			var running := flat_speed > 4.5
			_step_t = 0.30 if running else 0.46
			last_step_msec = Time.get_ticks_msec()
			var bot_step: String = "foot_water" if RealMap.is_water(global_position.x, global_position.z) else ("foot_wood" if global_position.y > 1.35 else ("foot_run" if running else "foot_walk"))
			Sfx.play_at(Sfx.pick(bot_step), global_position, -1.0 if running else -5.0, 45.0, 0.1)
	if moving:
		_anim_phase += delta * clampf(flat_speed * 1.6, 5.0, 11.5)
	var taking_cover: bool = (tac_state == TacState.TAKE_COVER)

	# Shared PUBG locomotion & head tracking for all AI players
	var look_yaw: float = rotation.y
	var look_pitch: float = 0.0
	var combat_locked: bool = (tac_state == TacState.ATTACK and is_instance_valid(target_enemy))
	if is_instance_valid(target_enemy) and (tac_state == TacState.ATTACK or tac_state == TacState.TAKE_COVER):
		var to_t := (target_enemy.global_position + Vector3(0, 1.2, 0)) - (global_position + Vector3(0, 1.4, 0))
		var h_dist := maxf(Vector2(to_t.x, to_t.z).length(), 0.01)
		look_yaw = atan2(-to_t.x, -to_t.z)
		look_pitch = atan2(to_t.y, h_dist)
	elif not moving:
		look_yaw = rotation.y + sin(_idle_time * 0.9 + float(_bot_lod_offset)) * 0.45
	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
	var move_dir := flat_vel.normalized() if moving else Vector3.ZERO
	var local_vel := global_transform.basis.inverse() * flat_vel
	var strafe_x := clampf(local_vel.x / maxf(move_speed, 0.1), -1.0, 1.0)
	var strafe_y := clampf(local_vel.z / maxf(move_speed, 0.1), -1.0, 1.0)
	var m_res: Dictionary = _motion.update_ground(
		delta, rotation.y, look_yaw, look_pitch,
		move_dir, Vector2(strafe_x, strafe_y),
		moving, combat_locked, false, false, false
	)

	if _anim_lod_due():
		Characters.animate(
			rig_parts, _anim_phase, flat_speed / 4.2, moving, false, true, taking_cover,
			false, combat_locked, 0.0, false, false, 0.0,
			m_res["aim_yaw_rel"], look_pitch, strafe_x, m_res["body_turn_rate"], 0.0, _idle_time,
			false, false, m_res["head_yaw_rel"], m_res["head_pitch"], m_res["head_impulse_x"], 0.0,
			m_res["body_turn_vel"], not is_on_floor(), velocity.y
		)

# ---------- plane / skydive ----------

func _process_plane(delta: float) -> void:
	_skydive_delay -= delta
	if game_manager and game_manager.plane and is_instance_valid(game_manager.plane):
		global_position = game_manager.plane.global_position
		rotation.y = game_manager.plane.rotation.y
		if _skydive_delay <= 0.0:
			_jump_from_plane()
	elif game_manager and game_manager.match_started:
		_jump_from_plane()

func _jump_from_plane() -> void:
	move_state = MoveState.FREEFALL
	model_root.visible = true
	set_collision_layer_value(1, true)
	set_collision_mask_value(1, true)
	global_position += Vector3(randf_range(-2.0, 2.0), -3.0, randf_range(-2.0, 2.0))
	velocity = game_manager.plane_velocity * 0.4 if game_manager else Vector3.ZERO
	velocity.y = -4.0
	var ang := randf_range(0, TAU)
	var dist := randf_range(20.0, safe_zone_radius * 0.7)
	_glide_target = safe_zone_center + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)

func _height_above_ground() -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -400.0, 0))
	q.exclude = [self]
	var res := space.intersect_ray(q)
	if res:
		return max(0.0, global_position.y - res.position.y)
	return max(0.0, global_position.y)

func _process_freefall(delta: float) -> void:
	velocity.y = max(velocity.y - gravity * 1.4 * delta, -45.0)
	var to_t := _glide_target - global_position
	to_t.y = 0
	var dir := to_t.normalized() if to_t.length() > 5.0 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, dir.x * 16.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * 16.0, 20.0 * delta)
	move_and_slide()
	if _anim_lod_due():
		Characters.animate(rig_parts, 0.0, 0.55, false, true, false, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, Time.get_ticks_msec() * 0.001, false, false, NAN, NAN, 0.0, 0.0, 0.0, false, 0.0, false)
	if is_on_floor():
		_land()
		return
	# Altitude ray (400 m down) only 10x per second per bot, not every tick.
	_hag_timer -= delta
	if _hag_timer <= 0.0:
		_hag_timer = 0.1
		_hag_cache = _height_above_ground()
	if _hag_cache <= PARACHUTE_DEPLOY_ALTITUDE or global_position.y <= PARACHUTE_DEPLOY_ALTITUDE:
		move_state = MoveState.PARACHUTE
		_parachute_time = 0.0
		_parachute_stalled_time = 0.0
		_build_parachute_mesh()

func _build_parachute_mesh() -> void:
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
	_parachute_mesh = Characters.build_parachute_rig(character_id)
	if _parachute_mesh and _parachute_mesh.has_meta("canopy"):
		var c: Node3D = _parachute_mesh.get_meta("canopy") as Node3D
		if c:
			c.scale = Vector3(0.24, 0.40, 0.20)
	add_child(_parachute_mesh)

func _process_parachute(delta: float) -> void:
	_parachute_time += delta
	var prev_y := global_position.y
	var to_zone := _glide_target - global_position
	to_zone.y = 0
	var dir := to_zone.normalized() if to_zone.length() > 5.0 else Vector3.ZERO
	velocity.x = dir.x * 9.0
	velocity.z = dir.z * 9.0
	velocity.y = move_toward(velocity.y, -8.5, (56.0 if _parachute_time < 0.6 else 18.0) * delta)
	move_and_slide()
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		var canopy: Node3D = _parachute_mesh.get_meta("canopy", _parachute_mesh) as Node3D
		if canopy and is_instance_valid(canopy):
			var unfurl_t := clampf(_parachute_time / 0.55, 0.0, 1.0)
			var bloom := 1.0 - pow(1.0 - unfurl_t, 3.0) + sin(unfurl_t * PI) * 0.06
			canopy.scale = Vector3(lerpf(0.24, 1.0, bloom), lerpf(0.40, 1.0, bloom), lerpf(0.20, 1.0, bloom))
			canopy.rotation.z = sin(_parachute_time * 2.8) * deg_to_rad(3.2)
	if _anim_lod_due():
		Characters.animate(rig_parts, 0.0, 0.0, false, true, false, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, _parachute_time, false, false, NAN, NAN, 0.0, 0.0, 0.0, false, 0.0, true)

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
	_motion.reset(rotation.y)
	if _parachute_mesh and is_instance_valid(_parachute_mesh):
		_parachute_mesh.queue_free()
		_parachute_mesh = null
	_set_roam_target()

# ---------- tactical ai ----------

func _check_nearby_loot() -> void:
	if not game_manager:
		return
	var crates: Array = game_manager.get_cached_crates() if game_manager.has_method("get_cached_crates") else get_tree().get_nodes_in_group("loot_crate")
	for crate in crates:
		if not is_instance_valid(crate):
			continue
		var d: float = global_position.distance_to(crate.global_position)
		if d > LOOT_CHECK_RANGE:
			continue
		if d < 2.2:
			var lt: String = game_manager.collect_loot(crate)
			match lt:
				"medkit":
					medkits += 1
				"armor1":
					armor = max(armor, 30.0)
					_sync_armor_visuals()
				"armor2":
					armor = max(armor, 60.0)
					_sync_armor_visuals()
				"armor3":
					armor = max(armor, 100.0)
					_sync_armor_visuals()
				"helmet1":
					helmet = max(helmet, 30.0)
					_sync_armor_visuals()
				"helmet2":
					helmet = max(helmet, 60.0)
					_sync_armor_visuals()
				"helmet3":
					helmet = max(helmet, 100.0)
					_sync_armor_visuals()
				"bandage":
					medkits += 1
				"assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg":
					current_weapon = lt
					_update_weapon_visual()
			return

func _has_line_of_sight(target: Node3D) -> bool:
	var space_state := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 1.4, 0)
	var dest := target.global_position + Vector3(0, 1.0, 0)
	var query := PhysicsRayQueryParameters3D.create(origin, dest)
	query.exclude = [self]
	var result := space_state.intersect_ray(query)
	return result and result.collider == target

func _scan_for_enemy() -> void:
	var candidates: Array = game_manager.combatants if game_manager else (get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("bot"))
	if NetSession.active():
		candidates = candidates + get_tree().get_nodes_in_group("remote_hitbox")
	var closest: Node3D = null
	var closest_d2: float = detect_range * detect_range
	for c in candidates:
		if c == self or not is_instance_valid(c):
			continue
		if net_team >= 0 and NetSession.team_of_node(c) == net_team:
			continue # LAN teammate
		if c.has_method("is_airborne_immune") and c.get("move_state") == MoveState.PLANE:
			continue
		var d2: float = global_position.distance_squared_to((c as Node3D).global_position)
		if d2 < closest_d2 and _has_line_of_sight(c):
			closest = c
			closest_d2 = d2
	target_enemy = closest

func _decide_state() -> void:
	if _heal_timer > 0.0:
		tac_state = TacState.HEAL
		return
	if hp < max_hp * 0.4 and medkits > 0:
		tac_state = TacState.HEAL
		_heal_timer = 2.2
	elif target_enemy and hp < max_hp * 0.25:
		tac_state = TacState.TAKE_COVER
	elif target_enemy:
		tac_state = TacState.ATTACK
	else:
		tac_state = TacState.ROAM_TO_ZONE

func _steer_avoiding_obstacles(desired_dir: Vector3) -> Vector3:
	if desired_dir.length_squared() < 0.01:
		return Vector3.ZERO
	# Re-use the last avoidance result for ~0.15s while heading the same way:
	# one ray per bot per physics tick was a measurable chunk of the mobile frame.
	_steer_timer -= get_physics_process_delta_time()
	if _steer_timer > 0.0 and desired_dir.dot(_steer_cache_dir) > 0.97:
		return _steer_cache_out
	_steer_timer = 0.15
	_steer_cache_dir = desired_dir
	_steer_cache_out = _steer_raycast(desired_dir)
	return _steer_cache_out

func _steer_raycast(desired_dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + desired_dir * 2.5)
	q.exclude = [self]
	var res := space.intersect_ray(q)
	if res:
		# Steer around wall normal
		var tangent := desired_dir.cross(Vector3.UP).normalized()
		if tangent.dot(res.normal) < 0:
			tangent = -tangent
		return (desired_dir * 0.25 + tangent * 0.9).normalized()
	return desired_dir

func _do_roam(_delta: float) -> void:
	var dist_outside := Vector2(global_position.x - safe_zone_center.x, global_position.z - safe_zone_center.z).length()
	# Repath on a timer only. Outside the zone it used to repath EVERY physics
	# tick (a full path search on the 34k-polygon real-map navmesh, x10 bots),
	# which grew to ~17 ms/tick on PC as the zone shrank.
	var outside := dist_outside > safe_zone_radius * 0.9
	if _repath_timer <= 0.0:
		_set_roam_target()
		_repath_timer = 0.6 if outside else repath_interval

	var target_pos := _roam_goal
	if not nav_agent.is_navigation_finished():
		var nav_next := nav_agent.get_next_path_position()
		if Vector2(nav_next.x - global_position.x, nav_next.z - global_position.z).length() > 0.6:
			target_pos = nav_next

	var dir := target_pos - global_position
	dir.y = 0
	if dir.length() < 2.5:
		if _repath_timer < repath_interval - 0.5: # not again within 0.5 s
			_set_roam_target()
			_repath_timer = repath_interval
		velocity.x = 0
		velocity.z = 0
		return

	dir = _steer_avoiding_obstacles(dir.normalized())
	velocity.x = dir.x * move_speed
	velocity.z = dir.z * move_speed
	_face_direction(dir)

func _do_attack(delta: float) -> void:
	if not is_instance_valid(target_enemy):
		tac_state = TacState.ROAM_TO_ZONE
		return
	var to_enemy := target_enemy.global_position - global_position
	var flat_dist: float = Vector2(to_enemy.x, to_enemy.z).length()
	to_enemy.y = 0
	var dir := to_enemy.normalized()
	_face_direction(dir)

	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_dir *= -1.0
		_strafe_timer = randf_range(0.8, 1.6)
	var right := dir.cross(Vector3.UP)

	var move_dir := dir if flat_dist > fire_range * 0.7 else (right * _strafe_dir)
	move_dir = _steer_avoiding_obstacles(move_dir)
	velocity.x = move_dir.x * move_speed * (1.0 if flat_dist > fire_range * 0.7 else 0.7)
	velocity.z = move_dir.z * move_speed * (1.0 if flat_dist > fire_range * 0.7 else 0.7)

	if flat_dist <= fire_range and _fire_timer <= 0.0:
		_fire_at(target_enemy)
		_fire_timer = fire_cooldown

	_grenade_cooldown = max(0.0, _grenade_cooldown - delta)
	if flat_dist >= 14.0 and flat_dist <= 32.0 and _grenade_cooldown <= 0.0 and randf() < 0.02:
		_toss_grenade(target_enemy.global_position)
		_grenade_cooldown = randf_range(8.0, 14.0)

func _toss_grenade(target_pos: Vector3) -> void:
	var scene_root: Node = get_tree().current_scene if get_tree().current_scene else (game_manager.get_parent() if game_manager and game_manager.get_parent() else get_parent())
	if not scene_root:
		return
	var g_type: String = "smoke" if randf() < 0.35 else "frag"
	var from_pos: Vector3 = global_position + Vector3(0, 1.4, 0) + (-global_transform.basis.z) * 0.5
	var to_target: Vector3 = target_pos - from_pos
	var dist_f: float = Vector2(to_target.x, to_target.z).length()
	var dir_v: Vector3 = to_target.normalized()
	var vel: Vector3 = dir_v * clampf(dist_f * 0.9, 10.0, 18.0) + Vector3(0, 5.0, 0)
	Grenade.spawn(scene_root, g_type, from_pos, vel, self)

func _do_take_cover(_delta: float) -> void:
	if not is_instance_valid(target_enemy):
		tac_state = TacState.ROAM_TO_ZONE
		return
	var away := (global_position - target_enemy.global_position)
	away.y = 0
	away = _steer_avoiding_obstacles(away.normalized())
	velocity.x = away.x * move_speed
	velocity.z = away.z * move_speed
	_face_direction(away)

func _do_heal(delta: float) -> void:
	velocity.x = 0
	velocity.z = 0
	_heal_timer -= delta
	if _heal_timer <= 0.0:
		_heal_timer = 0.0
		if medkits > 0:
			medkits -= 1
			hp = min(max_hp, hp + 50.0)
		tac_state = TacState.ROAM_TO_ZONE

func _face_direction(dir: Vector3) -> void:
	if dir.length() > 0.01:
		var target_yaw: float = atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, 9.0 * get_physics_process_delta_time()))

func _fire_at(target: Node3D) -> void:
	_motion.on_fire(0.05)
	var space_state := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0, 1.4, 0)
	var dest := target.global_position + Vector3(0, 1.0, 0)
	var dir := (dest - origin).normalized()
	dir = (dir + Vector3(randf_range(-0.045, 0.045), randf_range(-0.03, 0.03), randf_range(-0.045, 0.045))).normalized()
	var to := origin + dir * fire_range
	var query := PhysicsRayQueryParameters3D.create(origin, to)
	query.collision_mask = 1
	query.exclude = [self]
	var result := space_state.intersect_ray(query)
	Sfx.play_at(Sfx.gun_name(current_weapon, false), global_position + Vector3(0, 1.4, 0), 0.0, 260.0, 0.05)
	if game_manager and game_manager.has_method("report_shot"):
		game_manager.report_shot(global_position)
	var hit_pt := to
	if result:
		hit_pt = result.position
		if result.collider and result.collider.has_method("take_damage") and not (net_team >= 0 and NetSession.team_of_node(result.collider) == net_team):
			var dmg: float = fire_damage
			var is_hs: bool = result.position.y >= (result.collider.global_position.y + 1.50)
			if is_hs:
				dmg *= 1.8
			var target_hp_before: float = float(result.collider.get("hp")) if result.collider.get("hp") != null else 999.0
			result.collider.take_damage(dmg, self, is_hs)
			if result.collider.is_in_group("player") or result.collider.is_in_group("bot"):
				var sr: Node = get_tree().current_scene if get_tree().current_scene else (game_manager.get_parent() if game_manager and game_manager.get_parent() else get_parent())
				Characters.spawn_blood(sr, result.position, result.normal, is_hs)
			if dmg >= target_hp_before and game_manager and game_manager.has_method("report_kill_stats"):
				var kill_dist: float = global_position.distance_to(result.collider.global_position)
				game_manager.report_kill_stats(is_hs, kill_dist)
	_spawn_tracer(origin + dir * 0.6, hit_pt)
	if net_id != 0 and NetSession.hosting():
		NetSession.I.bot_shot(net_id, origin + dir * 0.6, hit_pt, current_weapon)

static func _ensure_tracer_pool(scene_root: Node) -> void:
	if _tracer_root and is_instance_valid(_tracer_root):
		return
	_tracer_pool.clear()
	_tracer_root = Node3D.new()
	_tracer_root.name = "SharedBotTracerPool"
	scene_root.add_child(_tracer_root)
	for i in range(MAX_TRACER_POOL):
		var tracer := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.03, 0.03, 1.0)
		tracer.mesh = box
		tracer.material_override = Characters._mat(Color(1.0, 0.75, 0.3))
		tracer.visible = false
		_tracer_root.add_child(tracer)
		_tracer_pool.append(tracer)

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var scene_root: Node = get_tree().current_scene if get_tree().current_scene else (game_manager.get_parent() if game_manager and game_manager.get_parent() else get_parent())
	if not scene_root:
		return
	var length: float = from.distance_to(to)
	if length < 0.05:
		return
	_ensure_tracer_pool(scene_root)
	var tracer: MeshInstance3D = _tracer_pool[_tracer_pool_index]
	_tracer_pool_index = (_tracer_pool_index + 1) % MAX_TRACER_POOL
	var box: BoxMesh = tracer.mesh
	box.size = Vector3(0.03, 0.03, length)
	tracer.global_position = (from + to) * 0.5
	var dir: Vector3 = (to - from).normalized()
	var up_vec: Vector3 = Vector3.UP if abs(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	tracer.look_at(to, up_vec)
	tracer.visible = true
	var captured_tracer: MeshInstance3D = tracer
	var t := get_tree().create_timer(0.04)
	t.timeout.connect(func():
		if is_instance_valid(captured_tracer):
			captured_tracer.visible = false
	)

# ---------- damage ----------

func add_kill() -> void:
	kills += 1

func _sync_armor_visuals() -> void:
	Characters.update_armor_visuals(rig_parts, Characters.armor_tier(armor), Characters.armor_tier(helmet))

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
	_sync_armor_visuals()
	hp = max(0.0, hp - dmg)
	_motion.on_hit(clampf(dmg * 0.008, 0.08, 0.25))
	if hp <= 0.0:
		_die()

func _die() -> void:
	set_physics_process(false)
	if game_manager:
		var killer_name := "The Safe Zone"
		if last_attacker and is_instance_valid(last_attacker):
			var dn = last_attacker.get("display_name")
			killer_name = dn if dn != null else "Unknown"
			if last_attacker != self and last_attacker.has_method("add_kill"):
				last_attacker.add_kill()
		game_manager.kill_feed.emit("%s eliminated %s" % [killer_name, display_name])
		if net_id != 0 and OS.is_debug_build():
			print("NET bot %d killed by %s" % [net_id, killer_name])
		game_manager.report_death(self)
	queue_free()

# Animation LOD shared by ground, freefall and parachute poses: full rate up
# close, every 2nd tick mid-range, every 4th far, none past 220 m or when
# off-screen. (Airborne bots used to animate every tick: all 12 are in the air
# during the drop, which pulled the plane phase well below 60 FPS on device.)
func _anim_lod_due() -> bool:
	var cam := get_viewport().get_camera_3d()
	var step := 1
	if cam:
		var d2: float = cam.global_position.distance_squared_to(global_position)
		if d2 > 220.0 * 220.0 or not cam.is_position_in_frustum(global_position + Vector3(0, 1.0, 0)):
			step = 0
		elif d2 > 90.0 * 90.0:
			step = 4
		elif d2 > 35.0 * 35.0:
			step = 2
	_anim_skip += 1
	return step > 0 and (_anim_skip + _bot_lod_offset) % step == 0
