extends Node
class_name GameManager

signal alive_count_changed(count: int)
signal safe_zone_updated(center: Vector3, radius: float)
signal match_ended(won: bool)
signal kill_feed(text: String)
signal plane_spawned(plane: Node3D)

const REAL_MAP_PATH := "res://assets/bhopal_real_map.glb"
const LOOT_CRATE_SCENE_COUNT := 75
const EXTRA_VEHICLE_COUNT := 4
const MAX_PLAYERS := 20

# Mobile performance tier: mid-range Android GPUs/CPUs choke on 19 fully-simulated
# bots and hundreds of rooftop props. Crates themselves are now cheap (plain
# MeshInstance3D, no per-crate light), so loot count stays generous even on mobile.
var is_mobile: bool = false
var effective_max_players: int = MAX_PLAYERS
var effective_loot_count: int = LOOT_CRATE_SCENE_COUNT
var effective_vehicle_count: int = EXTRA_VEHICLE_COUNT
var effective_max_props: int = 120
var effective_max_hero_interiors: int = 20

@export var shrink_interval: float = 45.0
@export var shrink_amount: float = 85.0
@export var min_radius: float = 45.0
@export var zone_damage_per_sec: float = 5.0
@export var map_size: float = 1000.0
@export var plane_altitude: float = 210.0
@export var plane_speed: float = 42.0

var alive_count: int = 0
var total_combatants: int = 0
var kills: int = 0
var safe_zone_center: Vector3 = Vector3.ZERO
var safe_zone_radius: float
var next_zone_center: Vector3 = Vector3.ZERO
var next_zone_radius: float = 400.0
var map_root: Node3D
var loot_crates: Array = []
var building_loot_points: Array = [] # interior floor points of enterable buildings
var combatants: Array = []
var match_active: bool = false
var match_started: bool = false
var match_elapsed: float = 0.0
var zone_countdown: float = 45.0
var zone_phase: int = 0
var active_redzones: Array = []
var shot_pings: Array = []
var _airdrop_timer: Timer = null

# ---- cached group queries so HUD/AI don't call get_nodes_in_group() every frame ----
var _cached_crates: Array = []
var _cached_vehicles: Array = []
var _cache_refresh_timer: float = 0.0
const CACHE_REFRESH_INTERVAL := 1.0

# ---- match stats ----
var headshots: int = 0
var longest_kill_m: float = 0.0
var survival_bonus: int = 0
var _zone_warning_sent: bool = false

var plane: Node3D = null
var plane_velocity: Vector3 = Vector3.ZERO
var _plane_start: Vector3 = Vector3.ZERO
var _plane_end: Vector3 = Vector3.ZERO
var _plane_total_dist: float = 1.0
var _shrink_timer: Timer = null
var _redzone_timer: Timer = null
var _end_screen_shown: bool = false

const REDZONE_INTERVAL := 28.0
const REDZONE_WARNING := 3.5
const REDZONE_RADIUS := 14.0
const REDZONE_DAMAGE := 45.0

@onready var zone_mesh: MeshInstance3D = MeshInstance3D.new()

const LOOT_TABLE := [
	# Weapons weighted 2x so guns/ammo come up roughly every other crate.
	"assault_rifle", "assault_rifle", "sniper", "sniper", "shotgun", "shotgun",
	"smg", "smg", "dmr", "dmr", "pistol", "pistol", "lmg", "lmg",
	"medkit", "medkit", "bandage", "bandage", "energy_drink", "energy_drink", "painkiller",
	"armor1", "armor2", "armor3", "helmet1", "helmet2", "helmet3",
	"scope_2x", "scope_4x", "scope_8x", "extended_mag",
	"suppressor", "red_dot", "quickdraw_mag",
	"grenade_frag", "grenade_smoke", "grenade_flash"
]

func _ready() -> void:
	add_to_group("game_manager")
	SettingsManager.ensure_loaded()
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	if is_mobile:
		effective_max_players = 12
		effective_loot_count = 45
		effective_vehicle_count = 3
		effective_max_props = 40
		effective_max_hero_interiors = 10
		_reduce_shadow_cost()
		if SettingsManager.quality_preset == "balanced":
			SettingsManager.set_quality_preset("low")

	safe_zone_radius = map_size * 0.5
	zone_countdown = shrink_interval + 20.0
	_load_map()
	# Doors + breakable glass go in after the navmesh bake inside _load_map().
	EnterableBuildings.add_fixtures(_get_scene_root())
	await get_tree().physics_frame
	if ResourceLoader.exists(REAL_MAP_PATH) and map_root:
		BhopalMap.enhance_real_map(map_root, get_viewport().world_3d.direct_space_state, effective_max_props, effective_max_hero_interiors)
	_ensure_bot_population()
	_spawn_extra_vehicles()
	_spawn_loot_crates()
	_setup_zone_visual()
	match_ended.connect(_on_match_ended)
	SettingsManager.apply_graphics(_get_scene_root())
	_refresh_caches()
	if not (OS.is_debug_build() and FileAccess.file_exists("user://bench_nolod")):
		_apply_visibility_lod(_get_scene_root())
	if OS.is_debug_build() and FileAccess.file_exists("user://bench"):
		_run_benchmark()
	else:
		_show_app_flow()

func set_graphics_preset(preset: String) -> void:
	SettingsManager.set_quality_preset(preset)
	SettingsManager.apply_graphics(_get_scene_root())

func get_cached_crates() -> Array:
	return _cached_crates

func get_cached_vehicles() -> Array:
	return _cached_vehicles

func _refresh_caches() -> void:
	_cached_crates = get_tree().get_nodes_in_group("loot_crate")
	_cached_vehicles = get_tree().get_nodes_in_group("vehicle")

func report_kill_stats(is_headshot: bool, distance_m: float) -> void:
	if is_headshot:
		headshots += 1
	longest_kill_m = max(longest_kill_m, distance_m)

func _show_app_flow() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var flow := AppFlow.new()
	flow.process_mode = Node.PROCESS_MODE_ALWAYS
	flow.game_manager = self
	add_child(flow)

func begin_match(char_id: String, weapon_id: String = "", map_id: String = "bhopal_royale") -> void:
	_apply_map_biome(map_id)
	var player := get_tree().get_first_node_in_group("player")
	if player and weapon_id != "" and player.has_method("set_starting_loadout"):
		player.set_starting_loadout(weapon_id)
	_on_character_selected(char_id)

func _apply_map_biome(map_id: String) -> void:
	var scene_root := _get_scene_root()
	var world_env: WorldEnvironment = scene_root.get_node_or_null("WorldEnvironment") if scene_root else null
	if not world_env or not world_env.environment:
		return
	var env: Environment = world_env.environment
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
	env.fog_enabled = true
	if map_id == "van_vihar":
		# Dense jungle: exponential fog, green-tinted sky and ambient.
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = Color(0.45, 0.55, 0.35)
		env.fog_density = 0.012
		env.ambient_light_color = Color(0.5, 0.65, 0.45)
		if sky_mat:
			sky_mat.sky_top_color = Color(0.30, 0.42, 0.34)
			sky_mat.sky_horizon_color = Color(0.45, 0.55, 0.35)
			sky_mat.ground_horizon_color = Color(0.45, 0.55, 0.35)
	else:
		# Clear Bhopal day: light distance haze that matches the sky horizon.
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color(0.72, 0.80, 0.88)
		env.ambient_light_color = Color(1, 1, 1)
		if sky_mat:
			sky_mat.sky_top_color = Color(0.26, 0.48, 0.82)
			sky_mat.sky_horizon_color = Color(0.72, 0.80, 0.88)
			sky_mat.ground_horizon_color = Color(0.72, 0.80, 0.88)

func _show_character_select() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ui := Characters.CharacterSelectUI.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.character_chosen.connect(_on_character_selected)
	add_child(ui)

func _on_character_selected(char_id: String) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("set_character"):
		player.set_character(char_id)
	get_tree().paused = false
	_start_match()

func _start_match() -> void:
	if match_started:
		return
	match_started = true
	match_active = true
	_compute_next_zone()
	_spawn_plane()
	for c in combatants:
		if is_instance_valid(c) and c.has_method("on_match_started"):
			c.on_match_started()
	_start_shrink_timer()
	_start_redzone_timer()
	_start_airdrop_timer()
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("refresh_input_mode"):
		player.refresh_input_mode()
	alive_count_changed.emit(alive_count)

var _perf_log_timer: float = 2.0
static var _prof: Dictionary = {}
static var _prof_ticks: int = 0

static func prof_add(key: String, usec: int) -> void:
	_prof[key] = int(_prof.get(key, 0)) + usec

func _physics_process(_delta: float) -> void:
	_prof_ticks += 1

func _log_perf(delta: float) -> void:
	_perf_log_timer -= delta
	if _perf_log_timer > 0.0:
		return
	_perf_log_timer = 2.0
	print("PERF nav=%.1fms fps=%d proc=%.1fms phys=%.1fms draws=%d prims=%d objs=%d nodes=%d vp=%s scale=%.2f" % [
		Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		str(get_viewport().get_visible_rect().size),
		get_viewport().scaling_3d_scale])

func _process(delta: float) -> void:
	if OS.is_debug_build():
		_log_perf(delta)
	_process_match(delta)

func _process_match(delta: float) -> void:
	if not match_active:
		return
	match_elapsed += delta
	zone_countdown = max(0.0, zone_countdown - delta)
	if zone_countdown <= 10.0 and not _zone_warning_sent:
		_zone_warning_sent = true
		kill_feed.emit("Blue Zone shrinking in 10s — move to safety!")
	_apply_zone_damage(delta)
	_update_plane(delta)

	_cache_refresh_timer -= delta
	if _cache_refresh_timer <= 0.0:
		_cache_refresh_timer = CACHE_REFRESH_INTERVAL
		_refresh_caches()

	for i in range(shot_pings.size() - 1, -1, -1):
		shot_pings[i]["timer"] = float(shot_pings[i]["timer"]) - delta
		if float(shot_pings[i]["timer"]) <= 0.0:
			shot_pings.remove_at(i)
	for i in range(active_redzones.size() - 1, -1, -1):
		active_redzones[i]["timer"] = float(active_redzones[i]["timer"]) - delta
		if float(active_redzones[i]["timer"]) <= 0.0:
			active_redzones.remove_at(i)

func report_shot(pos: Vector3) -> void:
	shot_pings.append({"pos": pos, "timer": 2.2})
	if shot_pings.size() > 24:
		shot_pings.remove_at(0)

func _reduce_shadow_cost() -> void:
	var scene_root := _get_scene_root()
	if not scene_root:
		return
	var sun: DirectionalLight3D = scene_root.get_node_or_null("DirectionalLight3D")
	if sun:
		sun.shadow_enabled = false

func _get_scene_root() -> Node:
	if get_parent() and get_parent() != get_tree().root:
		return get_parent()
	if get_tree().current_scene:
		return get_tree().current_scene
	return self

func _load_map() -> void:
	var scene_root := _get_scene_root()
	var nav_region := scene_root.get_node_or_null("NavigationRegion3D")
	var map_parent: Node = nav_region if nav_region else self

	if ResourceLoader.exists(REAL_MAP_PATH):
		var packed: PackedScene = load(REAL_MAP_PATH)
		map_root = packed.instantiate()
		map_parent.add_child(map_root)
		# Hollow out suitable OSM blocks into enterable buildings first, so
		# they get box collisions (not trimesh) and doorways in the navmesh.
		# Same rectangle as Player._is_in_deep_water() (swimming zone).
		var lake := Rect2(-map_size * 0.48 - 148.0, 120.0 - 415.0, 296.0, 830.0)
		building_loot_points = EnterableBuildings.convert(map_root, 400, lake)
		_generate_trimesh_collisions(map_root)
		_build_real_map_ground_and_lake(map_root)
	else:
		map_root = Node3D.new()
		map_root.set_script(load("res://scripts/bhopal_map.gd"))
		map_parent.add_child(map_root)

	if nav_region and nav_region is NavigationRegion3D:
		var nav_mesh := NavigationMesh.new()
		nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nav_mesh.cell_size = 0.5
		nav_mesh.cell_height = 0.25
		nav_mesh.agent_radius = 0.5 # bot capsule is 0.4; 1.0 closed every 2.2m doorway
		nav_mesh.agent_height = 2.0
		nav_mesh.agent_max_climb = 0.5
		nav_region.navigation_mesh = nav_mesh
		nav_region.bake_navigation_mesh(false)

func _build_real_map_ground_and_lake(parent: Node3D) -> void:
	# bhopal_real_map.glb only contains OSM buildings and a vegetation patch;
	# add a continuous walkable surface at y = -0.05 (5 cm below y = 0 to avoid z-fighting)
	# plus perimeter walls and a Bhojtal (Upper Lake) accent patch.
	var extent := map_size * 1.8

	var ground_body := StaticBody3D.new()
	ground_body.name = "BaseGround"
	ground_body.position = Vector3(0.0, -1.05, 0.0)
	parent.add_child(ground_body)

	var ground_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(extent, 2.0, extent)
	ground_shape.shape = box
	ground_body.add_child(ground_shape)

	var ground_mesh := MeshInstance3D.new()
	var plane_m := PlaneMesh.new()
	plane_m.size = Vector2(extent, extent)
	ground_mesh.mesh = plane_m
	ground_mesh.position = Vector3(0.0, 1.0, 0.0) # top surface at world y = -0.05
	ground_mesh.material_override = BhopalMap.create_ground_material()
	ground_body.add_child(ground_mesh)

	# Upper Lake (Bhojtal) shallow walkable water visual on the western side
	var lake_mesh := MeshInstance3D.new()
	var lplane := PlaneMesh.new()
	lplane.size = Vector2(360.0, 900.0)
	lake_mesh.mesh = lplane
	# Surface sits at boat WATER_LEVEL (0.16) so it is clearly above the ground
	# and the OSM vegetation patch that used to hide it (was at -0.02).
	lake_mesh.position = Vector3(-map_size * 0.48, 0.15, 120.0)
	lake_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.09, 0.33, 0.47, 0.9)
	lmat.roughness = 0.06
	lmat.metallic = 0.15
	lmat.metallic_specular = 0.8
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lake_mesh.material_override = lmat
	parent.add_child(lake_mesh)

	# Perimeter invisible walls at outer map bounds so players/vehicles can't exit the world
	var half := map_size * 0.65
	var walls := [
		[Vector3(half, 30.0, 0.0), Vector3(4.0, 80.0, extent)],
		[Vector3(-half, 30.0, 0.0), Vector3(4.0, 80.0, extent)],
		[Vector3(0.0, 30.0, half), Vector3(extent, 80.0, 4.0)],
		[Vector3(0.0, 30.0, -half), Vector3(extent, 80.0, 4.0)]
	]
	for w in walls:
		var wb := StaticBody3D.new()
		wb.position = w[0]
		var ws := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = w[1]
		ws.shape = wbox
		wb.add_child(ws)
		parent.add_child(wb)

func _generate_trimesh_collisions(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		var has_collision := false
		for child in node.get_children():
			if child is StaticBody3D:
				has_collision = true
				break
		if not has_collision:
			node.create_trimesh_collision()
	for child in node.get_children():
		_generate_trimesh_collisions(child)

func get_safe_spawn_position(x: float, z: float, ground_only: bool = false) -> Vector3:
	var space_state := get_viewport().world_3d.direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 200.0, z), Vector3(x, -20.0, z))
	var result := space_state.intersect_ray(query)
	if result:
		if ground_only and result.position.y > 0.8:
			# Hit a building roof; clamp cleanly near ground or caller can retry
			return Vector3(x, 0.2, z)
		return result.position + Vector3(0, 0.25, 0)
	return Vector3(x, 0.25, z)

func get_random_safe_spawn(ground_only: bool = true) -> Vector3:
	var space_state := get_viewport().world_3d.direct_space_state
	for _attempt in range(12):
		var x := randf_range(-map_size * 0.42, map_size * 0.42)
		var z := randf_range(-map_size * 0.42, map_size * 0.42)
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, 200.0, z), Vector3(x, -20.0, z))
		var result := space_state.intersect_ray(query)
		if result:
			if not ground_only or result.position.y <= 0.8:
				return result.position + Vector3(0, 0.25, 0)
	return Vector3(randf_range(-80.0, 80.0), 0.25, randf_range(-80.0, 80.0))

func _ensure_bot_population() -> void:
	var existing_bots := get_tree().get_nodes_in_group("bot").size()
	var needed: int = max(0, (effective_max_players - 1) - existing_bots)
	var bots_parent := _get_scene_root().get_node_or_null("Bots")
	if not bots_parent:
		bots_parent = self
	var bot_script: Script = load("res://scripts/bot_ai.gd")
	for i in range(needed):
		var bot := CharacterBody3D.new()
		bot.name = "BotSpawn_%d" % (existing_bots + i + 1)
		bot.position = Vector3(randf_range(-30.0, 30.0), 2.0, randf_range(-30.0, 30.0))

		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		col.shape = cap
		col.position = Vector3(0, 0.9, 0)
		bot.add_child(col)

		var model := Node3D.new()
		model.name = "Model"
		bot.add_child(model)

		var nav := NavigationAgent3D.new()
		nav.name = "NavigationAgent3D"
		bot.add_child(nav)

		bot.set_script(bot_script)
		bots_parent.add_child(bot)

func _spawn_extra_vehicles() -> void:
	var spawns_parent := _get_scene_root().get_node_or_null("VehicleSpawns")
	if not spawns_parent:
		spawns_parent = self
	var v_script: Script = load("res://scripts/bhopal_vehicle.gd")
	var variants := ["auto_rickshaw", "bhopal_jeep", "motorcycle"]
	for i in range(effective_vehicle_count):
		var pos := get_random_safe_spawn(true)
		var veh := VehicleBody3D.new()
		var variant: String = variants[i % variants.size()]
		veh.name = "%s_%d" % [variant, i + 1]
		veh.position = pos + Vector3(0, 0.5, 0)
		veh.rotation.y = randf_range(0.0, TAU)
		veh.set_script(v_script)
		veh.set("vehicle_variant", variant)
		spawns_parent.add_child(veh)
	_spawn_boats(spawns_parent, v_script)

func _spawn_boats(spawns_parent: Node, v_script: Script) -> void:
	for i in range(1 if is_mobile else 2):
		var x := -map_size * 0.48 + randf_range(-130.0, 130.0)
		var z := 120.0 + randf_range(-380.0, 380.0)
		var veh := VehicleBody3D.new()
		veh.name = "Boat_%d" % (i + 1)
		veh.position = Vector3(x, 0.3, z)
		veh.rotation.y = randf_range(0.0, TAU)
		veh.set_script(v_script)
		veh.set("vehicle_variant", "boat")
		spawns_parent.add_child(veh)

func _spawn_plane() -> void:
	plane = Node3D.new()
	plane.name = "DropPlane"
	_plane_start = Vector3(-map_size * 0.48, plane_altitude, map_size * 0.25)
	_plane_end = Vector3(map_size * 0.48, plane_altitude, -map_size * 0.25)
	_plane_total_dist = _plane_start.distance_to(_plane_end)
	add_child(plane)
	plane.global_position = _plane_start
	plane.look_at(_plane_end, Vector3.UP)
	plane_velocity = (_plane_end - _plane_start).normalized() * plane_speed
	_build_plane_mesh(plane)
	plane_spawned.emit(plane)

func _build_plane_mesh(p: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.27, 0.34)
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(0.9, 0.55, 0.15)

	var fuselage := MeshInstance3D.new()
	var fuselage_mesh := BoxMesh.new()
	fuselage_mesh.size = Vector3(2.4, 2.2, 12.0)
	fuselage.mesh = fuselage_mesh
	fuselage.material_override = mat
	p.add_child(fuselage)

	var stripe := MeshInstance3D.new()
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(2.5, 0.4, 11.5)
	stripe.mesh = stripe_mesh
	stripe.material_override = accent
	p.add_child(stripe)

	var wing := MeshInstance3D.new()
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(16.0, 0.35, 2.6)
	wing.mesh = wing_mesh
	wing.material_override = mat
	p.add_child(wing)

	var tail := MeshInstance3D.new()
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.3, 2.4, 2.0)
	tail.mesh = tail_mesh
	tail.position = Vector3(0, 1.4, 5.2)
	tail.material_override = accent
	p.add_child(tail)

func get_plane_progress() -> float:
	if not plane:
		return 1.0
	return clamp(_plane_start.distance_to(plane.global_position) / max(_plane_total_dist, 1.0), 0.0, 1.0)

func _update_plane(delta: float) -> void:
	if not plane:
		return
	plane.global_position += plane_velocity * delta
	var progress := get_plane_progress()
	if progress >= 0.88:
		for c in combatants:
			if is_instance_valid(c) and c.has_method("force_eject_from_plane"):
				c.force_eject_from_plane()
	if progress >= 1.05:
		plane.queue_free()
		plane = null

func register_combatant(node: Node3D) -> void:
	if not combatants.has(node):
		combatants.append(node)
		alive_count = combatants.size()
		total_combatants = max(total_combatants, alive_count)
		alive_count_changed.emit(alive_count)

func report_death(node: Node3D) -> void:
	if not node.is_in_group("player") and match_active and is_instance_valid(node):
		var weap_var: Variant = node.get("current_weapon")
		var weap_str: String = str(weap_var) if weap_var != null else ""
		var armor_var: Variant = node.get("armor")
		var armor_f: float = float(armor_var) if armor_var != null else 0.0
		var helmet_var: Variant = node.get("helmet")
		var helmet_f: float = float(helmet_var) if helmet_var != null else 0.0
		spawn_death_crate(node.global_position, weap_str, armor_f, helmet_f)

	if combatants.has(node):
		combatants.erase(node)
	alive_count = combatants.size()
	alive_count_changed.emit(alive_count)

	if not match_active:
		return

	if node.is_in_group("player"):
		_end_match(false)
		return

	var player := get_tree().get_first_node_in_group("player")
	if alive_count <= 1 and player and is_instance_valid(player) and combatants.has(player):
		_end_match(true)

func report_kill() -> void:
	kills += 1

func _end_match(won: bool) -> void:
	if _end_screen_shown:
		return
	_end_screen_shown = true
	match_active = false
	survival_bonus = int(match_elapsed * 0.5) + (100 if won else 0)
	match_ended.emit(won)

func _on_match_ended(won: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 260)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "VICTORY ROYALE!\nBHOPAL CHAMPION" if won else "ELIMINATED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2) if won else Color(1.0, 0.35, 0.35))
	vbox.add_child(title)

	var placement: int = 1 if won else int(clamp(alive_count + 1, 2, max(total_combatants, 2)))
	var player := get_tree().get_first_node_in_group("player")
	var player_kills := kills
	if player and is_instance_valid(player):
		player_kills = int(player.get("kills"))

	var stats := Label.new()
	var p_dmg: float = float(player.get("damage_dealt")) if player and is_instance_valid(player) and player.get("damage_dealt") != null else 0.0
	stats.text = "Rank: #%d / %d   |   Elims: %d   |   Dmg: %.0f   |   Time: %ds" % [placement, max(total_combatants, alive_count), player_kills, p_dmg, int(match_elapsed)]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 18)
	vbox.add_child(stats)

	var highlights := Label.new()
	highlights.text = "Match Headshots: %d   |   Longest Kill: %.0fm   |   Survival Bonus: +%d" % [headshots, longest_kill_m, survival_bonus]
	highlights.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	highlights.add_theme_font_size_override("font_size", 13)
	highlights.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	vbox.add_child(highlights)

	var xp_lbl := Label.new()
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if profile != null:
		profile.call("record_match", player_kills, placement, won)
		var xp_gain: int = int(profile.get("last_xp_gain"))
		var lvl: int = int(profile.get("level"))
		var leveled: bool = bool(profile.get("last_leveled_up"))
		xp_lbl.text = "+%d XP  —  Level %d%s" % [xp_gain, lvl, "  (LEVEL UP!)" if leveled else ""]
	else:
		xp_lbl.text = "Match Complete"
	xp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_lbl.add_theme_font_size_override("font_size", 15)
	xp_lbl.add_theme_color_override("font_color", Color(0.4, 0.95, 0.5))
	vbox.add_child(xp_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var btn := Button.new()
	btn.text = "PLAY AGAIN"
	btn.custom_minimum_size = Vector2(200, 48)
	btn.pressed.connect(_restart_match)
	btn_row.add_child(btn)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT GAME"
	quit_btn.custom_minimum_size = Vector2(160, 48)
	quit_btn.pressed.connect(func(): get_tree().quit())
	btn_row.add_child(quit_btn)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

func _restart_match() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _setup_zone_visual() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = safe_zone_radius
	cyl.bottom_radius = safe_zone_radius
	cyl.height = 350.0
	cyl.radial_segments = 48
	zone_mesh.mesh = cyl
	zone_mesh.position = safe_zone_center + Vector3(0, 175.0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.85, 1.0, 0.08)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.85, 1.0)
	mat.emission_energy_multiplier = 0.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	zone_mesh.material_override = mat
	add_child(zone_mesh)

func _start_shrink_timer() -> void:
	if _shrink_timer:
		return
	_shrink_timer = Timer.new()
	_shrink_timer.wait_time = shrink_interval
	_shrink_timer.timeout.connect(_shrink_safe_zone)
	add_child(_shrink_timer)
	# Give 20s initial landing grace before first shrink
	var grace := get_tree().create_timer(20.0)
	grace.timeout.connect(func():
		if is_instance_valid(_shrink_timer) and match_active:
			_shrink_timer.start()
	)

func _compute_next_zone() -> void:
	next_zone_radius = max(min_radius, safe_zone_radius - shrink_amount)
	var max_shift: float = max(0.0, (safe_zone_radius - next_zone_radius) * 0.45)
	next_zone_center = safe_zone_center
	if max_shift > 0.5:
		var ang := randf_range(0.0, TAU)
		next_zone_center += Vector3(cos(ang), 0.0, sin(ang)) * randf_range(0.0, max_shift)
		var clamp_lim := map_size * 0.35
		next_zone_center.x = clamp(next_zone_center.x, -clamp_lim, clamp_lim)
		next_zone_center.z = clamp(next_zone_center.z, -clamp_lim, clamp_lim)

func _shrink_safe_zone() -> void:
	if not match_active:
		return
	zone_phase += 1
	safe_zone_radius = next_zone_radius
	safe_zone_center = next_zone_center
	_compute_next_zone()

	var cyl: CylinderMesh = zone_mesh.mesh
	cyl.top_radius = safe_zone_radius
	cyl.bottom_radius = safe_zone_radius
	zone_mesh.position = safe_zone_center + Vector3(0, 175.0, 0)
	zone_countdown = shrink_interval
	_zone_warning_sent = false
	safe_zone_updated.emit(safe_zone_center, safe_zone_radius)

func _start_airdrop_timer() -> void:
	if _airdrop_timer:
		return
	_airdrop_timer = Timer.new()
	_airdrop_timer.wait_time = 36.0
	_airdrop_timer.timeout.connect(_spawn_supply_airdrop)
	add_child(_airdrop_timer)
	# Drop the first Care Package 18s after match starts
	var first := get_tree().create_timer(18.0)
	first.timeout.connect(func():
		if match_active:
			_spawn_supply_airdrop()
		if is_instance_valid(_airdrop_timer) and match_active:
			_airdrop_timer.start()
	)

func _spawn_supply_airdrop() -> void:
	if not match_active:
		return
	var ang := randf_range(0.0, TAU)
	var dist := randf_range(0.0, safe_zone_radius * 0.6)
	var raw_pos := safe_zone_center + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	var land_pos := get_safe_spawn_position(raw_pos.x, raw_pos.z, true)

	var crate := StaticBody3D.new()
	crate.set_script(load("res://scripts/loot_crate.gd"))
	crate.position = land_pos + Vector3(0.0, 110.0, 0.0)
	add_child(crate)
	var rare_gun: String = "sniper" if randf() < 0.55 else "lmg"
	var rare_attachment: String = "suppressor" if randf() < 0.5 else "quickdraw_mag"
	crate.setup("airdrop", [rare_gun, "armor3", "helmet3", "scope_8x", rare_attachment, "painkiller", "grenade_frag"])
	loot_crates.append(crate)

	# Visual parachute canopy gliding down with the supply crate
	var chute := Characters.build_parachute_rig("bpl_scout")
	chute.position = Vector3(0, 2.2, 0)
	crate.add_child(chute)
	kill_feed.emit("SUPPLY DROP INBOUND — Follow the Red Flare!")

	var tw := create_tween()
	tw.tween_property(crate, "position", land_pos, 7.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func():
		if is_instance_valid(chute):
			chute.queue_free()
		if is_instance_valid(crate):
			crate.set("_base_y", land_pos.y)
			kill_feed.emit("CARE PACKAGE LANDED (Check Map)")
	)

func _start_redzone_timer() -> void:
	if _redzone_timer:
		return
	_redzone_timer = Timer.new()
	_redzone_timer.wait_time = REDZONE_INTERVAL
	_redzone_timer.timeout.connect(_trigger_redzone_strike)
	add_child(_redzone_timer)
	_redzone_timer.start()

func _trigger_redzone_strike() -> void:
	if not match_active:
		return
	var ang := randf_range(0.0, TAU)
	var dist := randf_range(0.0, safe_zone_radius * 0.85)
	var raw_pos := safe_zone_center + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	var strike_pos := get_safe_spawn_position(raw_pos.x, raw_pos.z, true)
	active_redzones.append({"pos": strike_pos, "radius": REDZONE_RADIUS, "timer": REDZONE_WARNING})
	_show_redzone_warning(strike_pos)
	var t := get_tree().create_timer(REDZONE_WARNING)
	t.timeout.connect(func(): _detonate_redzone(strike_pos))

func _show_redzone_warning(pos: Vector3) -> void:
	var marker := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = REDZONE_RADIUS
	cyl.bottom_radius = REDZONE_RADIUS
	cyl.height = 0.3
	marker.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.1, 0.05, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.1, 0.05)
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.material_override = mat
	add_child(marker)
	marker.global_position = pos + Vector3(0, 0.2, 0)

	var t := get_tree().create_timer(REDZONE_WARNING)
	t.timeout.connect(func():
		if is_instance_valid(marker):
			marker.queue_free()
	)

func _detonate_redzone(pos: Vector3) -> void:
	if not match_active:
		return
	var sfx_parent: Node = _get_scene_root() if _get_scene_root() else self
	var sfx := AudioSynth.spawn(sfx_parent)
	sfx.global_position = pos + Vector3(0, 1.5, 0)
	sfx.play_impact(1.0)
	for c in combatants:
		if not is_instance_valid(c):
			continue
		var d: float = c.global_position.distance_to(pos)
		if d <= REDZONE_RADIUS and c.has_method("take_damage"):
			var falloff: float = clamp(1.0 - d / REDZONE_RADIUS, 0.0, 1.0)
			c.take_damage(REDZONE_DAMAGE * falloff)

	var boom := OmniLight3D.new()
	boom.light_color = Color(1.0, 0.4, 0.1)
	boom.light_energy = 6.0
	boom.omni_range = REDZONE_RADIUS * 1.5
	add_child(boom)
	boom.global_position = pos + Vector3(0, 2.0, 0)
	var t := get_tree().create_timer(0.3)
	t.timeout.connect(func():
		if is_instance_valid(boom):
			boom.queue_free()
		if is_instance_valid(sfx):
			sfx.queue_free()
	)

func _apply_zone_damage(delta: float) -> void:
	var dmg := (zone_damage_per_sec + zone_phase * 2.0) * delta
	for c in combatants:
		if not is_instance_valid(c):
			continue
		if c.has_method("is_airborne_immune") and c.is_airborne_immune():
			continue
		var dist := Vector2(c.global_position.x - safe_zone_center.x, c.global_position.z - safe_zone_center.z).length()
		if dist > safe_zone_radius and c.has_method("take_damage"):
			c.take_damage(dmg)

func _spawn_loot_crates() -> void:
	# PUBG-style: about half the loot is indoors, in enterable buildings.
	var indoor: Array = building_loot_points.duplicate()
	indoor.shuffle()
	var indoor_count: int = mini(indoor.size(), effective_loot_count / 2)
	for i in range(indoor_count):
		_spawn_crate(indoor[i])
	for i in range(effective_loot_count - indoor_count):
		var pos := get_random_safe_spawn(true)
		_spawn_crate(pos)

func _spawn_crate(pos: Vector3) -> void:
	var crate := StaticBody3D.new()
	crate.set_script(load("res://scripts/loot_crate.gd"))
	crate.position = pos
	add_child(crate)
	crate.setup(LOOT_TABLE[randi() % LOOT_TABLE.size()])
	loot_crates.append(crate)

func spawn_death_crate(pos: Vector3, weapon_id: String = "", armor_amt: float = 0.0, helmet_amt: float = 0.0) -> void:
	var crate := StaticBody3D.new()
	crate.set_script(load("res://scripts/loot_crate.gd"))
	crate.position = get_safe_spawn_position(pos.x, pos.z, true)
	add_child(crate)
	var extras: Array = ["bandage", "energy_drink"]
	if weapon_id != "" and weapon_id != "unarmed":
		extras.insert(0, weapon_id)
	if armor_amt >= 90.0:
		extras.append("armor3")
	elif armor_amt >= 50.0:
		extras.append("armor2")
	elif armor_amt > 0.0:
		extras.append("armor1")
	elif randf() < 0.45:
		extras.append("armor2")
	if helmet_amt >= 90.0:
		extras.append("helmet3")
	elif helmet_amt >= 50.0:
		extras.append("helmet2")
	elif helmet_amt > 0.0:
		extras.append("helmet1")
	crate.setup("death_crate", extras)
	loot_crates.append(crate)

func collect_loot(crate: Node) -> String:
	if not is_instance_valid(crate):
		return ""
	var loot_type: String = crate.loot_type
	loot_crates.erase(crate)
	crate.queue_free()
	return loot_type

func collect_loot_bundle(crate: Node) -> Array:
	if not is_instance_valid(crate):
		return []
	var bundle: Array = []
	var main_type: String = str(crate.get("loot_type"))
	var extras = crate.get("extra_loot")
	if extras is Array and extras.size() > 0:
		for item in extras:
			bundle.append(item)
	elif main_type != "" and main_type != "airdrop" and main_type != "death_crate":
		bundle.append(main_type)
	loot_crates.erase(crate)
	crate.queue_free()
	return bundle

func get_safe_zone_info() -> Dictionary:
	return {
		"center": safe_zone_center,
		"radius": safe_zone_radius,
		"next_center": next_zone_center,
		"next_radius": next_zone_radius
	}

# ---------------- size-based draw distance (HLOD-lite) ----------------
# The scene has ~2.6k MeshInstance3Ds (each vehicle ~120 parts, each character
# ~20). Small parts become sub-pixel long before the camera's far plane, so
# give every mesh a visibility range proportional to its world size. Godot's
# range check is far cheaper than submitting the draw call.
const LOD_RANGE_PER_METER := 60.0
const LOD_MIN_RANGE := 40.0

func _apply_visibility_lod(root_node: Node) -> void:
	if not root_node:
		return
	var count := 0
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		# Never cull combatants: a 0.4m head must stay visible at sniper range.
		if n.is_in_group("bot") or n.is_in_group("player"):
			continue
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.mesh and n.visible:
			var mi: MeshInstance3D = n
			if mi.visibility_range_end > 0.0:
				continue
			var world_aabb: AABB = mi.global_transform * mi.get_aabb()
			var sz: float = world_aabb.size.length()
			if sz >= 40.0:
				continue # ground, lake, big buildings: leave to camera far + haze
			mi.visibility_range_end = maxf(LOD_MIN_RANGE, sz * LOD_RANGE_PER_METER)
			count += 1
	if OS.is_debug_build():
		print("LOD: visibility ranges applied to %d meshes" % count)

# ---------------- debug benchmark (repeatable perf measurement) ----------------
# Enabled only in debug builds when user://bench exists, e.g.
#   adb shell run-as com.example.bhopalroyale touch files/bench
# Skips menus, drops the player on the ground at the densest part of the city
# with a fixed view, then logs per-2s PERF lines plus a BENCH average.
const BENCH_SPOT := Vector3(-556.5, 0.0, -486.9)
const BENCH_YAW := 0.6

func _run_benchmark() -> void:
	seed(12345) # repeatable bot decisions between runs
	begin_match("nawab_e_bhopal", "assault_rifle", "bhopal_royale")
	await get_tree().create_timer(1.0).timeout
	var p: Node = get_tree().get_first_node_in_group("player")
	if not p:
		return
	if p.has_method("force_eject_from_plane"):
		p.force_eject_from_plane()
	var spot := get_safe_spawn_position(BENCH_SPOT.x, BENCH_SPOT.z, true)
	p.global_position = spot + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	p.rotation.y = BENCH_YAW
	# Keep the run steady: no zone damage, bots hold their current behaviour.
	shrink_interval = 9999.0
	safe_zone_radius = 99999.0
	safe_zone_updated.emit(safe_zone_center, safe_zone_radius)
	zone_countdown = 9999.0
	await get_tree().create_timer(6.0).timeout
	var samples: Array = []
	for i in 10:
		await get_tree().create_timer(1.0).timeout
		samples.append(Engine.get_frames_per_second())
	var sum := 0.0
	for s in samples:
		sum += float(s)
	var bench_line := "BENCH avg_fps=%.1f min=%d max=%d draws=%d objs=%d" % [sum / samples.size(), samples.min(), samples.max(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)]
	print(bench_line)
	# Also to a file: logcat on the shared test phone can be cleared by others.
	var bf := FileAccess.open("user://bench.log", FileAccess.WRITE)
	if bf:
		bf.store_line(bench_line)
		bf.close()
