extends Node
class_name GameManager

signal alive_count_changed(count: int)
signal safe_zone_updated(center: Vector3, radius: float)
signal match_ended(won: bool)
signal kill_feed(text: String)
signal plane_spawned(plane: Node3D)

const REAL_MAP_PATH := "res://assets/map/old_bhopal.scn" # real Old Bhopal (tools/osm_build.gd)
const LOOT_CRATE_SCENE_COUNT := 85
const EXTRA_VEHICLE_COUNT := 16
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
@export var shrink_amount: float = 115.0
@export var min_radius: float = 45.0
@export var zone_damage_per_sec: float = 5.0
@export var map_size: float = 1300.0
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
	"grenade_frag", "grenade_smoke", "grenade_flash",
	"ammo_556", "ammo_556", "ammo_762", "ammo_9mm", "ammo_9mm", "ammo_12g", "ammo_300"
]

func _ready() -> void:
	add_to_group("game_manager")
	SettingsManager.ensure_loaded()
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	if is_mobile:
		Engine.physics_ticks_per_second = 50
		Engine.max_physics_steps_per_frame = 2
		effective_max_players = 12
		effective_loot_count = 75
		effective_vehicle_count = 12
		effective_max_props = 40
		effective_max_hero_interiors = 10
		_reduce_shadow_cost()
		if SettingsManager.quality_preset == "balanced":
			SettingsManager.set_quality_preset("low")

	if ResourceLoader.exists(REAL_MAP_PATH):
		map_size = RealMap.half() * 2.0
	safe_zone_radius = map_size * 0.5
	zone_countdown = shrink_interval + 20.0
	var bench_mode: bool = OS.is_debug_build() and FileAccess.file_exists("user://bench")

	# Show the animated splash FIRST and load the world in stages behind it,
	# with a frame between stages and the navmesh baked on a worker thread.
	# (Before, ~20-25 s of loading ran before any UI existed, so phones sat on
	# a frozen boot logo.) The splash only moves on once loading is finished.
	if not bench_mode:
		_show_app_flow()
		_app_flow.begin_external_loading()
		if return_to_lobby:
			# Back from a match: go straight to the lobby; START MATCH unlocks
			# when the world below has finished loading.
			return_to_lobby = false
			_app_flow.open_lobby_early()
	await get_tree().process_frame

	_loading_progress(0.06, "LOADING BHOPAL 3D TERRAIN...")
	await get_tree().process_frame
	_load_map()
	_loading_progress(0.30, "MAPPING STREETS & ROUTES FOR FIGHTERS...", 0.72)
	var __bake_t0 := Time.get_ticks_msec()
	await get_tree().process_frame
	await _bake_navigation_async()
	if OS.is_debug_build():
		print("NAVBAKE took %.1f s" % ((Time.get_ticks_msec() - __bake_t0) / 1000.0))
	# Doors + breakable glass go in after the navmesh bake.
	_loading_progress(0.74, "FITTING DOORS & GLASS WINDOWS...")
	await get_tree().process_frame
	EnterableBuildings.add_fixtures(_get_scene_root())
	await get_tree().physics_frame
	_loading_progress(0.82, "DRESSING ROOFTOPS & STREETS...")
	await get_tree().process_frame
	if ResourceLoader.exists(REAL_MAP_PATH) and map_root:
		BhopalMap.enhance_real_map(map_root, get_viewport().world_3d.direct_space_state, effective_max_props, effective_max_hero_interiors)
	_loading_progress(0.88, "DEPLOYING FIGHTERS, VEHICLES & LOOT...")
	await get_tree().process_frame
	_ensure_bot_population()
	_spawn_extra_vehicles()
	_spawn_loot_crates()
	_setup_zone_visual()
	match_ended.connect(_on_match_ended)
	_loading_progress(0.95, "TUNING GRAPHICS FOR YOUR DEVICE...")
	await get_tree().process_frame
	SettingsManager.apply_graphics(_get_scene_root())
	_refresh_caches()
	if not (OS.is_debug_build() and FileAccess.file_exists("user://bench_nolod")):
		_apply_visibility_lod(_get_scene_root())
	_loading_progress(1.0, "READY TO DROP")
	world_ready = true
	world_loaded.emit()
	if OS.is_debug_build():
		print("LOADING_DONE at %.1f s after engine start" % (Time.get_ticks_msec() / 1000.0))
	if bench_mode:
		_run_benchmark()
	elif _app_flow and is_instance_valid(_app_flow):
		_app_flow.finish_external_loading()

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
	_app_flow = flow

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
	if NetSession.active():
		NetSession.I.on_local_match_started()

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
	var pl: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	var pos := pl.global_position if pl else Vector3.INF
	var line := "PERF nav=%.1fms fps=%d proc=%.1fms phys=%.1fms draws=%d prims=%d objs=%d nodes=%d vp=%s scale=%.2f pos=%.0f,%.0f,%.0f" % [
		Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		str(get_viewport().get_visible_rect().size),
		get_viewport().scaling_3d_scale, pos.x, pos.y, pos.z]
	print(line)
	# Play-test trace: also kept in a file (logcat on the shared phone can be
	# cleared or roll over). Only while a player is in the world.
	if pl:
		var path := "user://perf_trace.log"
		var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line("%d %s" % [Time.get_unix_time_from_system(), line])
			f.close()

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
		RealMap.style_chunks(map_root)
		# Hollow out suitable OSM blocks into enterable buildings first, so
		# they get box collisions (not trimesh) and doorways in the navmesh.
		# (The converter already dropped buildings standing in water.)
		building_loot_points = EnterableBuildings.convert(map_root, 200 if is_mobile else 400)
		RealMap.build_landmarks(map_root)
		RealMap.build_roof_props(map_root)
		RealMap.build_street_props(map_root)
		RealMap.add_water_nav_obstacles(map_root)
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
		# Only the play square (perimeter walls at +-HALF); the ground box is
		# larger, and baking it all cost seconds on the phone.
		var nh: float = RealMap.half() + 10.0
		nav_mesh.filter_baking_aabb = AABB(Vector3(-nh, -5.0, -nh), Vector3(nh * 2.0, 80.0, nh * 2.0))
		nav_region.navigation_mesh = nav_mesh
		_nav_region = nav_region

# Navmesh bake on a worker thread so the loading splash keeps animating.
# The real Old Bhopal map has ~3,400 solid (non-enterable) buildings. Parsed
# as collision meshes, every one added a walkable roof island plus a sealed
# interior island: the poly mesh overflowed Recast (rcBuildPolyMesh failed,
# bots got an empty navmesh), and stitching tiles cost 10 s per map sync.
# Solid buildings are therefore left out of the parsed geometry and added as
# projected footprint obstructions (no roof, no interior); the ground,
# enterable buildings (rooms, doors, stairs), landmarks and walls are parsed
# as before.
func _bake_navigation_async() -> void:
	if _nav_region == null or not is_instance_valid(_nav_region):
		return
	var base: NavigationMesh = _nav_region.navigation_mesh
	var __t0 := Time.get_ticks_msec()
	var solids: Array = [] # [MeshInstance3D, roof surface index]
	for mi in _nav_region.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for si in m.get_surface_count():
			var mat: Material = m.surface_get_material(si)
			var nm: String = mat.resource_name if mat else ""
			if nm == "chunk_roof" or (nm == "roof" and String(mi.name).begins_with("b_")):
				solids.append([mi, si])
				break
	# Detach their collision bodies while parsing.
	var detached: Array = []
	for s in solids:
		for c in (s[0] as Node).get_children():
			if c is StaticBody3D:
				detached.append([s[0], c])
	for d in detached:
		(d[0] as Node).remove_child(d[1])
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(base, src, _nav_region)
	for d in detached:
		(d[0] as Node).add_child(d[1])
	var obstructions := 0
	for s in solids:
		var mi2: MeshInstance3D = s[0]
		var arrs: Array = mi2.mesh.surface_get_arrays(s[1])
		var v: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var xf := mi2.global_transform
		for i in range(0, v.size() - 2, 3):
			var a: Vector3 = xf * v[i]
			var tri := PackedVector3Array([a, xf * v[i + 1], xf * v[i + 2]])
			src.add_projected_obstruction(tri, -1.0, a.y + 2.0, false)
			obstructions += 1
	if OS.is_debug_build():
		print("NAVSYNC parse %d ms (%d solid buildings as %d footprint obstructions)" % [Time.get_ticks_msec() - __t0, solids.size(), obstructions])
	await get_tree().process_frame
	var done: Array = [false]
	NavigationServer3D.bake_from_source_geometry_data_async(base, src, func(): done[0] = true)
	while not done[0]:
		await get_tree().process_frame
	_nav_region.navigation_mesh = base
	# One region: no cross-region stitching needed (that pass is O(n^2) over
	# all free edges).
	var nav_map: RID = _nav_region.get_navigation_map()
	NavigationServer3D.map_set_use_edge_connections(nav_map, false)
	if OS.is_debug_build():
		print("NAVSYNC bake done: %d polygons, %d vertices" % [base.get_polygon_count(), base.get_vertices().size()])

var _nav_region: NavigationRegion3D = null
# True once the staged world load (map, navmesh, fixtures, bots, loot) is done.
var world_ready := false
signal world_loaded
var _app_flow: AppFlow = null

func _loading_progress(frac: float, text: String, creep_to: float = -1.0) -> void:
	if _app_flow and is_instance_valid(_app_flow):
		_app_flow.set_load_progress(frac, text, creep_to)

func _build_real_map_ground_and_lake(parent: Node3D) -> void:
	# bhopal_real_map.glb only contains OSM buildings and a vegetation patch;
	# add a continuous walkable surface at y = -0.05 (5 cm below y = 0 to avoid z-fighting)
	# plus perimeter walls and a Bhojtal (Upper Lake) accent patch.
	var extent := map_size * 1.8

	var ground_body := StaticBody3D.new()
	ground_body.name = "BaseGround"
	ground_body.position = Vector3(0.0, -1.08, 0.0) # top surface at y = -0.08 (below Water=-0.02, Parks=0.03, Roads=0.08/0.11)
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

	# Perimeter walls exactly at playable Old Bhopal square (+-HALF)
	var half: float = RealMap.half() if ResourceLoader.exists(REAL_MAP_PATH) else map_size * 0.65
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
	if node.has_meta("no_col"):
		return # roads, water, parks, landmark visuals (own collision)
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
		if RealMap.is_water(x, z):
			continue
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

func _spawn_extra_vehicles(boat_count: int = -1) -> void:
	var spawns_parent := _get_scene_root().get_node_or_null("VehicleSpawns")
	if not spawns_parent:
		spawns_parent = self
	var v_script: Script = load("res://scripts/bhopal_vehicle.gd")
	var order: Array = VehicleModels.SPAWN_ORDER
	var off := randi() % order.size()

	# Shuffle real OpenStreetMap road spawn anchors deterministically with the match RNG
	var road_pool: Array = MapData.ROAD_SPAWNS.duplicate()
	for i in range(road_pool.size() - 1, 0, -1):
		var j := randi() % (i + 1)
		var tmp: Variant = road_pool[i]
		road_pool[i] = road_pool[j]
		road_pool[j] = tmp

	var wide_spawns: Array = []
	var narrow_spawns: Array = []
	for rs in road_pool:
		if bool(rs.get("wide", false)):
			wide_spawns.append(rs)
		else:
			narrow_spawns.append(rs)

	var space_state := get_viewport().world_3d.direct_space_state
	var _ground_ok := func(wx: float, wz: float) -> Dictionary:
		if RealMap.is_water(wx, wz):
			return {"ok": false}
		var q := PhysicsRayQueryParameters3D.create(Vector3(wx, 60.0, wz), Vector3(wx, -10.0, wz))
		var res := space_state.intersect_ray(q)
		if res and res.position.y > 0.75:
			return {"ok": false}
		var gy: float = res.position.y if res else 0.0
		return {"ok": true, "pos": Vector3(wx, gy + 0.35, wz)}

	for i in range(effective_vehicle_count):
		var model: String = order[(i + off) % order.size()]
		var variant: String = VehicleModels.MODELS[model]["class"]
		var spawn_pos := Vector3.ZERO
		var spawn_yaw := randf_range(0.0, TAU)
		var placed := false

		var primary_list := wide_spawns if variant == "bhopal_jeep" else (narrow_spawns + wide_spawns)
		while not primary_list.is_empty():
			var cand: Dictionary = primary_list.pop_back()
			if variant == "bhopal_jeep" and narrow_spawns.has(cand):
				narrow_spawns.erase(cand)
			var p2: Vector2 = cand["pos"]
			var chk: Dictionary = _ground_ok.call(p2.x, p2.y)
			if bool(chk.get("ok", false)):
				spawn_pos = chk["pos"]
				spawn_yaw = float(cand.get("yaw", 0.0)) + (0.0 if randi() % 2 == 0 else PI)
				placed = true
				break
		if not placed:
			spawn_pos = get_random_safe_spawn(true) + Vector3(0, 0.45, 0)

		var veh := VehicleBody3D.new()
		veh.name = "%s_%d" % [model, i + 1]
		veh.position = spawn_pos
		veh.rotation.y = spawn_yaw
		veh.set_script(v_script)
		veh.set("vehicle_variant", variant)
		veh.set("model_id", model)
		veh.set("net_vid", net_vehicles.size())
		net_vehicles.append(veh)
		spawns_parent.add_child(veh)
	_spawn_boats(spawns_parent, v_script, boat_count)

# Every spawned vehicle in spawn order; in a LAN match the index is the
# vehicle's shared id (all peers spawn the same set from the match seed).
var net_vehicles: Array = []
const LAN_LAND_VEHICLES := 14
const LAN_BOATS := 4

func _spawn_boats(spawns_parent: Node, v_script: Script, count: int = -1) -> void:
	if count < 0:
		count = 3 if is_mobile else 4
	var placed_pts: Array = []
	for i in range(count):
		var wp := Vector3.ZERO
		if i == 0 and RealMap.is_open_water(-365.0, 490.0, 7.0):
			# Reliable Boat Dock spawn near Kamla Park / Raja Bhoj promenade
			wp = Vector3(-365.0, MapData.WATER_Y, 490.0)
		else:
			for _t in range(25):
				var cand := RealMap.random_shore_water_point()
				var ok := true
				for prev in placed_pts:
					if (prev as Vector3).distance_to(cand) < 85.0:
						ok = false
						break
				if ok:
					wp = cand
					break
			if wp == Vector3.ZERO:
				wp = RealMap.random_shore_water_point()
		placed_pts.append(wp)
		var veh := VehicleBody3D.new()
		veh.name = "Boat_%d" % (i + 1)
		veh.position = Vector3(wp.x, 0.3, wp.z)
		veh.rotation.y = randf_range(0.0, TAU)
		veh.set_script(v_script)
		veh.set("vehicle_variant", "boat")
		veh.set("net_vid", net_vehicles.size())
		net_vehicles.append(veh)
		spawns_parent.add_child(veh)

func vehicle_by_net_id(vid: int) -> Node:
	if vid >= 0 and vid < net_vehicles.size() and is_instance_valid(net_vehicles[vid]):
		return net_vehicles[vid]
	return null

func _spawn_plane() -> void:
	plane = Node3D.new()
	plane.name = "DropPlane"
	var half_span: float = RealMap.half() if ResourceLoader.exists(REAL_MAP_PATH) else map_size * 0.5
	_plane_start = Vector3(-half_span * 0.86, plane_altitude, half_span * 0.44)
	_plane_end = Vector3(half_span * 0.86, plane_altitude, -half_span * 0.44)
	_plane_total_dist = _plane_start.distance_to(_plane_end)
	add_child(plane)
	plane.global_position = _plane_start
	plane.look_at(_plane_end, Vector3.UP)
	plane_velocity = (_plane_end - _plane_start).normalized() * plane_speed
	_build_plane_mesh(plane)
	plane_spawned.emit(plane)

func _build_plane_mesh(p: Node3D) -> void:
	var vis := Node3D.new()
	vis.name = "PlaneVisual"
	p.add_child(vis)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.24, 0.27, 0.26)
	body_mat.metallic = 0.28
	body_mat.roughness = 0.52

	var belly_mat := StandardMaterial3D.new()
	belly_mat.albedo_color = Color(0.15, 0.17, 0.19)
	belly_mat.metallic = 0.30
	belly_mat.roughness = 0.58

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.92, 0.52, 0.12)
	accent_mat.metallic = 0.15
	accent_mat.roughness = 0.42

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.06, 0.11, 0.16)
	glass_mat.metallic = 0.72
	glass_mat.roughness = 0.12
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.12, 0.32, 0.42)
	glass_mat.emission_energy_multiplier = 0.28

	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.80, 0.45)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.72, 0.35)
	win_mat.emission_energy_multiplier = 1.1

	var dark_metal := StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.11, 0.12, 0.14)
	dark_metal.metallic = 0.65
	dark_metal.roughness = 0.35

	var prop_disc_mat := StandardMaterial3D.new()
	prop_disc_mat.albedo_color = Color(0.75, 0.80, 0.85, 0.22)
	prop_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	prop_disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var trail_mat := StandardMaterial3D.new()
	trail_mat.albedo_color = Color(0.95, 0.97, 1.0, 0.24)
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Main cylindrical cargo fuselage (oriented along -Z forward)
	var fuselage := MeshInstance3D.new()
	var fus_m := CylinderMesh.new()
	fus_m.top_radius = 1.58
	fus_m.bottom_radius = 1.64
	fus_m.height = 13.5
	fus_m.radial_segments = 16
	fuselage.mesh = fus_m
	fuselage.rotation.x = PI * 0.5
	fuselage.material_override = body_mat
	vis.add_child(fuselage)

	# Upper dorsal fairing & antenna blades
	var dorsal := MeshInstance3D.new()
	var dor_m := BoxMesh.new()
	dor_m.size = Vector3(0.88, 0.42, 11.4)
	dorsal.mesh = dor_m
	dorsal.position = Vector3(0.0, 1.56, 0.3)
	dorsal.material_override = belly_mat
	vis.add_child(dorsal)

	for ant_z in [-3.4, 2.8]:
		var ant := MeshInstance3D.new()
		var ant_m := BoxMesh.new()
		ant_m.size = Vector3(0.06, 0.42, 0.35)
		ant.mesh = ant_m
		ant.position = Vector3(0.0, 1.92, ant_z)
		ant.rotation.x = deg_to_rad(18.0)
		ant.material_override = accent_mat
		vis.add_child(ant)

	# Lower landing-gear sponson pods along fuselage flanks
	for sx in [-1.0, 1.0]:
		var sponson := MeshInstance3D.new()
		var sp_m := BoxMesh.new()
		sp_m.size = Vector3(0.75, 0.82, 5.4)
		sponson.mesh = sp_m
		sponson.position = Vector3(sx * 1.48, -0.92, 0.85)
		sponson.material_override = belly_mat
		vis.add_child(sponson)

		var stripe := MeshInstance3D.new()
		var st_m := BoxMesh.new()
		st_m.size = Vector3(0.10, 0.28, 12.8)
		stripe.mesh = st_m
		stripe.position = Vector3(sx * 1.60, 0.12, -0.1)
		stripe.material_override = accent_mat
		vis.add_child(stripe)

		# 6 glowing cabin porthole windows per flank
		for wi in range(6):
			var win := MeshInstance3D.new()
			var w_m := BoxMesh.new()
			w_m.size = Vector3(0.08, 0.24, 0.36)
			win.mesh = w_m
			win.position = Vector3(sx * 1.61, 0.56, -4.4 + wi * 1.75)
			win.material_override = win_mat
			vis.add_child(win)

	# Tapered aerodynamic nose + radome tip + sloped cockpit canopy
	var nose := MeshInstance3D.new()
	var nose_m := CylinderMesh.new()
	nose_m.top_radius = 0.52
	nose_m.bottom_radius = 1.58
	nose_m.height = 4.2
	nose_m.radial_segments = 16
	nose.mesh = nose_m
	nose.position = Vector3(0.0, -0.10, -8.85)
	nose.rotation.x = -PI * 0.5
	nose.material_override = body_mat
	vis.add_child(nose)

	var nose_cap := MeshInstance3D.new()
	var ncap_m := SphereMesh.new()
	ncap_m.radius = 0.54
	ncap_m.height = 1.08
	nose_cap.mesh = ncap_m
	nose_cap.position = Vector3(0.0, -0.10, -10.95)
	nose_cap.scale = Vector3(1.0, 0.95, 1.35)
	nose_cap.material_override = dark_metal
	vis.add_child(nose_cap)

	var windshield := MeshInstance3D.new()
	var ws_m := BoxMesh.new()
	ws_m.size = Vector3(1.92, 0.62, 1.45)
	windshield.mesh = ws_m
	windshield.position = Vector3(0.0, 0.82, -7.85)
	windshield.rotation.x = deg_to_rad(28.0)
	windshield.material_override = glass_mat
	vis.add_child(windshield)

	# Tapered tailcone + open rear cargo drop bay & lowered ramp
	var tailcone := MeshInstance3D.new()
	var tc_m := CylinderMesh.new()
	tc_m.top_radius = 0.68
	tc_m.bottom_radius = 1.62
	tc_m.height = 5.4
	tc_m.radial_segments = 16
	tailcone.mesh = tc_m
	tailcone.position = Vector3(0.0, 0.35, 9.4)
	tailcone.rotation.x = PI * 0.5
	tailcone.rotation.x += deg_to_rad(6.0)
	tailcone.material_override = body_mat
	vis.add_child(tailcone)

	var ramp := MeshInstance3D.new()
	var ramp_m := BoxMesh.new()
	ramp_m.size = Vector3(2.15, 0.22, 3.3)
	ramp.mesh = ramp_m
	ramp.position = Vector3(0.0, -1.05, 8.9)
	ramp.rotation.x = deg_to_rad(-22.0)
	ramp.material_override = belly_mat
	vis.add_child(ramp)

	var bay_glow := MeshInstance3D.new()
	var bg_m := BoxMesh.new()
	bg_m.size = Vector3(1.85, 0.95, 2.2)
	bay_glow.mesh = bg_m
	bay_glow.position = Vector3(0.0, -0.35, 7.6)
	var bay_mat := StandardMaterial3D.new()
	bay_mat.albedo_color = Color(1.0, 0.38, 0.14)
	bay_mat.emission_enabled = true
	bay_mat.emission = Color(1.0, 0.34, 0.10)
	bay_mat.emission_energy_multiplier = 1.6
	bay_glow.material_override = bay_mat
	vis.add_child(bay_glow)

	# High-mounted swept wings (24.8m span) + flap fairings + orange wingtips
	var wing_center := MeshInstance3D.new()
	var wc_m := BoxMesh.new()
	wc_m.size = Vector3(4.8, 0.48, 3.5)
	wing_center.mesh = wc_m
	wing_center.position = Vector3(0.0, 1.44, -0.35)
	wing_center.material_override = body_mat
	vis.add_child(wing_center)

	for sx in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var w_mesh := BoxMesh.new()
		w_mesh.size = Vector3(10.6, 0.34, 2.9)
		wing.mesh = w_mesh
		wing.position = Vector3(sx * 7.4, 1.32, 0.35)
		wing.rotation.y = deg_to_rad(-sx * 8.5)
		wing.rotation.z = deg_to_rad(-sx * 2.2)
		wing.material_override = body_mat
		vis.add_child(wing)

		var tip := MeshInstance3D.new()
		var tip_m := BoxMesh.new()
		tip_m.size = Vector3(0.95, 0.28, 1.9)
		tip.mesh = tip_m
		tip.position = Vector3(sx * 12.6, 1.12, 1.05)
		tip.rotation.y = deg_to_rad(-sx * 10.0)
		tip.material_override = accent_mat
		vis.add_child(tip)

		# Flap track fairings underneath wing
		for fx in [3.2, 6.0, 9.2]:
			var flap := MeshInstance3D.new()
			var fl_m := BoxMesh.new()
			fl_m.size = Vector3(0.24, 0.28, 1.55)
			flap.mesh = fl_m
			flap.position = Vector3(sx * fx, 1.02, 1.15 + fx * 0.12)
			flap.material_override = belly_mat
			vis.add_child(flap)

		# Wingtip contrail ribbon
		var trail := MeshInstance3D.new()
		var tr_m := CylinderMesh.new()
		tr_m.top_radius = 0.02
		tr_m.bottom_radius = 0.22
		tr_m.height = 14.0
		trail.mesh = tr_m
		trail.position = Vector3(sx * 12.7, 1.10, 8.8)
		trail.rotation.x = PI * 0.5
		trail.material_override = trail_mat
		vis.add_child(trail)

	# 4 Wing-mounted turboprop engines + spinning 4-blade propellers + blur discs
	var props: Array = []
	for eng_x in [-7.6, -4.0, 4.0, 7.6]:
		var eng_z: float = -1.15 if absf(eng_x) < 5.0 else -0.52
		var eng_y: float = 0.94 if absf(eng_x) < 5.0 else 0.86
		var nac := MeshInstance3D.new()
		var nac_m := CylinderMesh.new()
		nac_m.top_radius = 0.42
		nac_m.bottom_radius = 0.48
		nac_m.height = 3.2
		nac_m.radial_segments = 12
		nac.mesh = nac_m
		nac.position = Vector3(eng_x, eng_y, eng_z)
		nac.rotation.x = PI * 0.5
		nac.material_override = belly_mat
		vis.add_child(nac)

		var intake := MeshInstance3D.new()
		var in_m := BoxMesh.new()
		in_m.size = Vector3(0.46, 0.34, 0.85)
		intake.mesh = in_m
		intake.position = Vector3(eng_x, eng_y - 0.38, eng_z - 0.9)
		intake.material_override = dark_metal
		vis.add_child(intake)

		var prop_hub := Node3D.new()
		prop_hub.position = Vector3(eng_x, eng_y, eng_z - 1.72)
		vis.add_child(prop_hub)

		var spinner := MeshInstance3D.new()
		var spn_m := CylinderMesh.new()
		spn_m.top_radius = 0.04
		spn_m.bottom_radius = 0.25
		spn_m.height = 0.56
		spn_m.radial_segments = 10
		spinner.mesh = spn_m
		spinner.rotation.x = -PI * 0.5
		spinner.position = Vector3(0.0, 0.0, -0.22)
		spinner.material_override = dark_metal
		prop_hub.add_child(spinner)

		var blade_m := BoxMesh.new()
		blade_m.size = Vector3(0.16, 1.38, 0.04)
		for bi in range(4):
			var b_piv := Node3D.new()
			b_piv.rotation.z = bi * (PI * 0.5)
			prop_hub.add_child(b_piv)
			var blade := MeshInstance3D.new()
			blade.mesh = blade_m
			blade.position = Vector3(0.0, 0.72, 0.0)
			blade.rotation.y = deg_to_rad(18.0)
			blade.material_override = dark_metal
			b_piv.add_child(blade)

		var disc := MeshInstance3D.new()
		var disc_m := CylinderMesh.new()
		disc_m.top_radius = 1.42
		disc_m.bottom_radius = 1.42
		disc_m.height = 0.02
		disc_m.radial_segments = 20
		disc.mesh = disc_m
		disc.rotation.x = PI * 0.5
		disc.material_override = prop_disc_mat
		prop_hub.add_child(disc)

		props.append(prop_hub)
	p.set_meta("props", props)

	# Swept vertical stabilizer tail fin + horizontal tailplanes
	var v_tail := MeshInstance3D.new()
	var vt_m := BoxMesh.new()
	vt_m.size = Vector3(0.32, 4.6, 3.2)
	v_tail.mesh = vt_m
	v_tail.position = Vector3(0.0, 3.2, 10.4)
	v_tail.rotation.x = deg_to_rad(20.0)
	v_tail.material_override = body_mat
	vis.add_child(v_tail)

	var v_tip := MeshInstance3D.new()
	var vtip_m := BoxMesh.new()
	vtip_m.size = Vector3(0.34, 0.9, 2.3)
	v_tip.mesh = vtip_m
	v_tip.position = Vector3(0.0, 5.2, 11.15)
	v_tip.rotation.x = deg_to_rad(18.0)
	v_tip.material_override = accent_mat
	vis.add_child(v_tip)

	for sx in [-1.0, 1.0]:
		var h_tail := MeshInstance3D.new()
		var ht_m := BoxMesh.new()
		ht_m.size = Vector3(4.8, 0.24, 1.9)
		h_tail.mesh = ht_m
		h_tail.position = Vector3(sx * 2.4, 1.18, 11.1)
		h_tail.rotation.y = deg_to_rad(-sx * 16.0)
		h_tail.material_override = body_mat
		vis.add_child(h_tail)

	# Wingtip navigation lights (Red left, Green right) + pulsing tail strobe
	var nav_l_mat := StandardMaterial3D.new()
	nav_l_mat.albedo_color = Color(1.0, 0.15, 0.15)
	nav_l_mat.emission_enabled = true
	nav_l_mat.emission = Color(1.0, 0.12, 0.12)
	nav_l_mat.emission_energy_multiplier = 3.2
	var nav_l := MeshInstance3D.new()
	nav_l.mesh = ncap_m
	nav_l.scale = Vector3(0.32, 0.32, 0.32)
	nav_l.position = Vector3(-13.05, 1.12, 1.25)
	nav_l.material_override = nav_l_mat
	vis.add_child(nav_l)

	var nav_r_mat := StandardMaterial3D.new()
	nav_r_mat.albedo_color = Color(0.15, 1.0, 0.35)
	nav_r_mat.emission_enabled = true
	nav_r_mat.emission = Color(0.15, 1.0, 0.35)
	nav_r_mat.emission_energy_multiplier = 3.2
	var nav_r := MeshInstance3D.new()
	nav_r.mesh = ncap_m
	nav_r.scale = Vector3(0.32, 0.32, 0.32)
	nav_r.position = Vector3(13.05, 1.12, 1.25)
	nav_r.material_override = nav_r_mat
	vis.add_child(nav_r)

	var strobe_mat := StandardMaterial3D.new()
	strobe_mat.albedo_color = Color(1.0, 0.95, 0.90)
	strobe_mat.emission_enabled = true
	strobe_mat.emission = Color(1.0, 0.35, 0.25)
	strobe_mat.emission_energy_multiplier = 0.0
	var strobe := MeshInstance3D.new()
	strobe.mesh = ncap_m
	strobe.scale = Vector3(0.38, 0.38, 0.38)
	strobe.position = Vector3(0.0, 5.75, 11.45)
	strobe.material_override = strobe_mat
	vis.add_child(strobe)

	p.set_meta("visual", vis)
	p.set_meta("strobe_mat", strobe_mat)
	p.set_meta("flight_t", 0.0)

func get_plane_progress() -> float:
	if not plane:
		return 1.0
	return clamp(_plane_start.distance_to(plane.global_position) / max(_plane_total_dist, 1.0), 0.0, 1.0)

func _update_plane(delta: float) -> void:
	if not plane:
		return
	plane.global_position += plane_velocity * delta
	var ft: float = float(plane.get_meta("flight_t", 0.0)) + delta
	plane.set_meta("flight_t", ft)

	var props: Array = plane.get_meta("props", [])
	for pr in props:
		if pr and is_instance_valid(pr):
			(pr as Node3D).rotation.z += 28.0 * delta

	var vis: Node3D = plane.get_meta("visual", null) as Node3D
	if vis and is_instance_valid(vis):
		vis.rotation.z = deg_to_rad(sin(ft * 0.85) * 1.8)
		vis.rotation.x = deg_to_rad(cos(ft * 0.60) * 0.7)

	var strobe_mat: StandardMaterial3D = plane.get_meta("strobe_mat", null) as StandardMaterial3D
	if strobe_mat:
		var pulse := fmod(ft, 1.15)
		strobe_mat.emission_energy_multiplier = 5.5 if pulse < 0.14 else 0.15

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
	if NetSession.active() and NetSession.I.in_match:
		# LAN: NetSession owns the roster (players + synced bots) and the win check.
		if node.is_in_group("player"):
			NetSession.I.local_died(node)
		elif node is BotAI:
			NetSession.I.host_bot_died(node)
		alive_count = NetSession.I.alive_count()
		alive_count_changed.emit(alive_count)
		if match_active and node.is_in_group("player") and not _end_screen_shown:
			# Keep the world running (the host runs the bots): watch until
			# one team is left, then everyone gets results together.
			kill_feed.emit("ELIMINATED")
			add_child(SpectateUI.new(self))
		return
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
	if OS.is_debug_build() and NetSession.active():
		print("NET match over: won=%s alive=%d team_place=%d/%d" % [str(won), alive_count, net_team_placement, net_team_total])
	_end_screen_shown = true
	match_active = false
	survival_bonus = int(match_elapsed * 0.5) + (100 if won else 0)
	match_ended.emit(won)

func _on_match_ended(won: bool) -> void:
	var placement: int = 1 if won else int(clamp(alive_count + 1, 2, max(total_combatants, 2)))
	var player := get_tree().get_first_node_in_group("player")
	var player_kills := kills
	if player and is_instance_valid(player):
		player_kills = int(player.get("kills"))
	var p_dmg: float = float(player.get("damage_dealt")) if player and is_instance_valid(player) and player.get("damage_dealt") != null else 0.0
	var total: int = max(total_combatants, alive_count)
	if NetSession.active() and net_team_total >= 2:
		# LAN: rank teams, not fighters (e.g. #4 of 10 duos).
		total = net_team_total
		placement = 1 if won else (net_team_placement if net_team_placement > 0 else 2)

	# XP before/after so the results screen can animate the level bar.
	var d := {
		"won": won, "placement": placement, "total": total,
		"kills": player_kills, "damage": p_dmg, "time": match_elapsed,
		"headshots": headshots, "longest": longest_kill_m, "bonus": survival_bonus,
		"map_name": "BHOPAL ROYALE",
	}
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if profile != null:
		var lvl0: int = int(profile.get("level"))
		var xp0: int = int(profile.get("xp"))
		profile.call("record_match", player_kills, placement, won)
		var lvl1: int = int(profile.get("level"))
		var xp1: int = int(profile.get("xp"))
		var need1: int = int(profile.call("xp_for_next_level"))
		d["xp_gain"] = int(profile.get("last_xp_gain"))
		d["leveled_up"] = bool(profile.get("last_leveled_up"))
		d["level"] = lvl1
		d["xp_now"] = xp1
		d["xp_need"] = need1
		d["xp_from"] = 0.0 if lvl1 > lvl0 else float(xp0) / float(max(lvl0 * 500, 1))
		d["xp_to"] = float(xp1) / float(max(need1, 1))
	if won:
		d["tagline"] = "Last fighter standing in the Lake City."
	else:
		var outlasted: int = max(total - placement, 0)
		if outlasted == 0:
			d["tagline"] = "Tough drop. Loot up faster and climb the ranks next match."
		else:
			d["tagline"] = "You outlasted %d fighter%s. Drop again and climb the ranks." % [outlasted, "" if outlasted == 1 else "s"]

	var res := MatchResults.new()
	res.show_results(d, self)
	add_child(res)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

# Survives reload_current_scene(): the next load opens straight into the
# lobby (world keeps loading behind it) instead of splash -> lobby.
static var return_to_lobby := false

func return_to_lobby_now() -> void:
	return_to_lobby = true
	get_tree().paused = false
	get_tree().reload_current_scene()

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
	chute.position = Vector3(0, -0.45, 0)
	chute.scale = Vector3(1.18, 1.18, 1.18)
	crate.add_child(chute)
	kill_feed.emit("SUPPLY DROP INBOUND — Follow the Red Flare!")

	var tw := create_tween()
	tw.tween_property(crate, "position", land_pos, 7.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chute, "rotation:z", deg_to_rad(7.0), 1.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(chute, "rotation:z", deg_to_rad(-6.0), 2.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(chute, "rotation:z", 0.0, 1.6).set_trans(Tween.TRANS_SINE)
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
	var lod_per_m: float = 32.0 if is_mobile else LOD_RANGE_PER_METER
	var lod_min: float = 24.0 if is_mobile else LOD_MIN_RANGE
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
			mi.visibility_range_end = maxf(lod_min, sz * lod_per_m)
			count += 1
	if OS.is_debug_build():
		print("LOD: visibility ranges applied to %d meshes" % count)

# ---------------- debug benchmark (repeatable perf measurement) ----------------
# Enabled only in debug builds when user://bench exists, e.g.
#   adb shell run-as com.example.bhopalroyale touch files/bench
# Skips menus, drops the player on the ground at the densest part of the city
# with a fixed view, then logs per-2s PERF lines plus a BENCH average.
const BENCH_SPOT := Vector3(330.0, 0.0, 60.0) # dense Old City (Jumerati / Peer Gate)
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
	# Stand on open ground (a street) nearest BENCH_SPOT, not inside a block.
	# user://bench_spot ("x z yaw") benches another area, e.g. a map zone.
	var bench_spot := BENCH_SPOT
	var bench_yaw := BENCH_YAW
	if FileAccess.file_exists("user://bench_spot"):
		var parts := FileAccess.get_file_as_string("user://bench_spot").strip_edges().split(" ", false)
		if parts.size() >= 3:
			bench_spot = Vector3(float(parts[0]), 0.0, float(parts[1]))
			bench_yaw = float(parts[2])
	var spot := get_safe_spawn_position(bench_spot.x, bench_spot.z, true)
	var ss := get_viewport().world_3d.direct_space_state
	for r in range(0, 60, 3):
		var found := false
		for k in 12:
			var a := TAU * float(k) / 12.0
			var q := Vector3(bench_spot.x + cos(a) * r, 0, bench_spot.z + sin(a) * r)
			var hit := ss.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 60, 0), q - Vector3(0, 2, 0)))
			if not hit.is_empty() and (hit["position"] as Vector3).y < 0.3:
				spot = (hit["position"] as Vector3) + Vector3(0, 0.25, 0)
				found = true
				break
		if found:
			break
	p.global_position = spot + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	p.rotation.y = bench_yaw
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

# ---------------- LAN multiplayer (phase 1) ----------------
# Same world on every peer: no bots / vehicles yet (not synced until phase
# 2) and loot re-spawned from the host's seed with a fixed count, so items
# lie in the same places on every device.
func net_prepare_world(seed_v: int) -> void:
	# The host keeps the bots picked to fill team slots; everything else goes
	# (other peers show those bots as puppets).
	var keep: Array = NetSession.I.bot_nodes.values() if NetSession.I else []
	for b in get_tree().get_nodes_in_group("bot"):
		if keep.has(b):
			continue
		combatants.erase(b)
		b.queue_free()
	for v in get_tree().get_nodes_in_group("vehicle"):
		v.queue_free()
	net_vehicles.clear()
	for c in loot_crates.duplicate():
		if is_instance_valid(c):
			c.queue_free()
	loot_crates.clear()
	alive_count = combatants.size()
	effective_loot_count = 70
	seed(seed_v ^ 0x51ED)
	_spawn_loot_crates()
	# Same vehicles + boats on every peer (keep mobile caps when playing Solo).
	seed(seed_v ^ 0x7E11)
	var solo_mobile: bool = is_mobile and (not NetSession.I or NetSession.I.peer_count() <= 1)
	effective_vehicle_count = 12 if solo_mobile else LAN_LAND_VEHICLES
	_spawn_extra_vehicles(3 if solo_mobile else LAN_BOATS)
	_refresh_caches()
	if OS.is_debug_build():
		var vs: Array = []
		for v in net_vehicles:
			vs.append("%s@%s" % [str(v.get("vehicle_variant")).left(4), str(Vector2((v as Node3D).position.x, (v as Node3D).position.z).snapped(Vector2.ONE))])
		print("NET world prepared: seed=%d loot=%d vehicles=%s" % [seed_v, loot_crates.size(), ", ".join(vs)])

# LAN: the alive count is the number of players still standing.
# reset = match start (sets the roster size used for placement).
var _net_two_teams := false
var net_team_placement := 0   # LAN: our team's finishing place once it is out
var net_team_total := 0

# Host, before a LAN start: make sure the lobby world has `n` bots.
func net_ensure_bots(n: int) -> void:
	effective_max_players = maxi(effective_max_players, n + 1)
	_ensure_bot_population()

# The match ends for everyone when one team (or none) is left; that team wins,
# including its members who already fell. A team knocked out earlier gets its
# placement then (the host keeps watching: it runs the bots for everyone).
func net_alive_changed(n: int, reset: bool = false, enemies: int = 0, teams_left: Array = [], my_team: int = -1) -> void:
	alive_count = n
	if reset:
		total_combatants = n
		net_team_total = teams_left.size()
		net_team_placement = 0
		_net_two_teams = teams_left.size() >= 2
	alive_count_changed.emit(n)
	if OS.is_debug_build():
		print("NET alive=%d of %d enemies=%d teams_left=%d" % [n, total_combatants, enemies, teams_left.size()])
	if not match_active or not _net_two_teams:
		return # nobody to beat (e.g. host alone) -> never an instant win
	if teams_left.size() <= 1:
		_end_match(teams_left.has(my_team))
		return
	if not teams_left.has(my_team) and net_team_placement == 0:
		net_team_placement = teams_left.size() + 1
		if NetSession.hosting():
			kill_feed.emit("YOUR TEAM IS OUT — #%d of %d. Stay: you're hosting the match" % [net_team_placement, net_team_total])
		else:
			_end_match(false)
