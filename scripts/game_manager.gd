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
var combatants: Array = []
var match_active: bool = false
var match_started: bool = false
var match_elapsed: float = 0.0
var zone_countdown: float = 45.0
var zone_phase: int = 0
var active_redzones: Array = []
var shot_pings: Array = []
var _airdrop_timer: Timer = null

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
	"grenade_frag", "grenade_smoke", "grenade_flash"
]

func _ready() -> void:
	add_to_group("game_manager")
	is_mobile = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()
	if is_mobile:
		effective_max_players = 12
		effective_loot_count = 45
		effective_vehicle_count = 3
		effective_max_props = 40
		effective_max_hero_interiors = 10
		_reduce_shadow_cost()

	safe_zone_radius = map_size * 0.5
	zone_countdown = shrink_interval + 20.0
	_load_map()
	await get_tree().physics_frame
	if ResourceLoader.exists(REAL_MAP_PATH) and map_root:
		BhopalMap.enhance_real_map(map_root, get_viewport().world_3d.direct_space_state, effective_max_props, effective_max_hero_interiors)
	_ensure_bot_population()
	_spawn_extra_vehicles()
	_spawn_loot_crates()
	_setup_zone_visual()
	match_ended.connect(_on_match_ended)
	_show_app_flow()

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
	if map_id == "van_vihar":
		env.fog_enabled = true
		env.fog_light_color = Color(0.45, 0.55, 0.35)
		env.fog_density = 0.012
		env.ambient_light_color = Color(0.5, 0.65, 0.45)
		env.background_color = Color(0.30, 0.38, 0.28)
	else:
		env.fog_enabled = false
		env.ambient_light_color = Color(1, 1, 1)
		env.background_color = Color(0.55, 0.75, 0.95)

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

func _process(delta: float) -> void:
	if not match_active:
		return
	match_elapsed += delta
	zone_countdown = max(0.0, zone_countdown - delta)
	_apply_zone_damage(delta)
	_update_plane(delta)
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
		nav_mesh.agent_radius = 1.0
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
	lake_mesh.position = Vector3(-map_size * 0.48, -0.02, 120.0)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.10, 0.42, 0.72, 0.85)
	lmat.roughness = 0.2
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

	var fuselage := CSGBox3D.new()
	fuselage.size = Vector3(2.4, 2.2, 12.0)
	fuselage.material = mat
	p.add_child(fuselage)

	var stripe := CSGBox3D.new()
	stripe.size = Vector3(2.5, 0.4, 11.5)
	stripe.material = accent
	p.add_child(stripe)

	var wing := CSGBox3D.new()
	wing.size = Vector3(16.0, 0.35, 2.6)
	wing.material = mat
	p.add_child(wing)

	var tail := CSGBox3D.new()
	tail.size = Vector3(0.3, 2.4, 2.0)
	tail.position = Vector3(0, 1.4, 5.2)
	tail.material = accent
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
	stats.text = "Rank: #%d / %d   |   Eliminations: %d   |   Time: %ds" % [placement, max(total_combatants, alive_count), player_kills, int(match_elapsed)]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 18)
	vbox.add_child(stats)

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

func _shrink_safe_zone() -> void:
	if not match_active:
		return
	zone_phase += 1
	var prev_radius := safe_zone_radius
	safe_zone_radius = max(min_radius, safe_zone_radius - shrink_amount)
	var max_shift: float = max(0.0, (prev_radius - safe_zone_radius) * 0.45)
	if max_shift > 0.5:
		var ang := randf_range(0.0, TAU)
		safe_zone_center += Vector3(cos(ang), 0.0, sin(ang)) * randf_range(0.0, max_shift)
		var clamp_lim := map_size * 0.35
		safe_zone_center.x = clamp(safe_zone_center.x, -clamp_lim, clamp_lim)
		safe_zone_center.z = clamp(safe_zone_center.z, -clamp_lim, clamp_lim)

	var cyl: CylinderMesh = zone_mesh.mesh
	cyl.top_radius = safe_zone_radius
	cyl.bottom_radius = safe_zone_radius
	zone_mesh.position = safe_zone_center + Vector3(0, 175.0, 0)
	zone_countdown = shrink_interval
	safe_zone_updated.emit(safe_zone_center, safe_zone_radius)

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
	for i in range(effective_loot_count):
		var pos := get_random_safe_spawn(true)
		_spawn_crate(pos)

func _spawn_crate(pos: Vector3) -> void:
	var crate := StaticBody3D.new()
	crate.set_script(load("res://scripts/loot_crate.gd"))
	crate.position = pos
	add_child(crate)
	crate.setup(LOOT_TABLE[randi() % LOOT_TABLE.size()])
	loot_crates.append(crate)

func collect_loot(crate: Node) -> String:
	if not is_instance_valid(crate):
		return ""
	var loot_type: String = crate.loot_type
	loot_crates.erase(crate)
	crate.queue_free()
	return loot_type

func get_safe_zone_info() -> Dictionary:
	return {"center": safe_zone_center, "radius": safe_zone_radius}
