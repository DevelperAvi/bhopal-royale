extends VehicleBody3D
class_name BhopalVehicle

@export var vehicle_variant: String = "auto_rickshaw" # physics class: bhopal_jeep / motorcycle / auto_rickshaw / boat
@export var model_id: String = "" # look + stats (VehicleModels.MODELS); "" = the class default
@export var engine_power: float = 780.0
@export var max_steer: float = 0.56
@export var brake_power: float = 26.0
@export var max_hp: float = 600.0
@export var max_speed_mps: float = 20.0
var showcase := false # set before adding to the tree: lobby display only

var hp: float = 600.0
var boost_energy: float = 100.0
var headlights_on: bool = false
var driver: Node3D = null
var driver_seat: Node3D
var camera_mount: Node3D
var exit_point: Node3D
var body_root: Node3D

const WATER_LEVEL := 0.0
const BOAT_MAX_SPEED := 14.5

var _wheel_visuals: Array = []
var _wheels: Array = []
var _steer_pivots: Array = []
var _headlights: Array = []
var _brake_mats: Array = []
var _boat_propeller: Node3D
var _engine_audio: VehicleAudio
var _horn_audio: VehicleAudio
var _fx_audio: VehicleAudio
var _impact_cooldowns: Dictionary = {}
var _splash_timer: float = 0.0
var _skid_timer: float = 0.0
var _wave_time: float = 0.0
var _last_water_pos: Vector3 = Vector3.ZERO
var _damage_smoke: MeshInstance3D = null
var _grip_damaged: bool = false
var _idle_sleep_timer: float = 0.0

func _ready() -> void:
	add_to_group("vehicle")
	can_sleep = true
	body_root = Node3D.new()
	body_root.name = "BodyRoot"
	add_child(body_root)

	driver_seat = Node3D.new()
	driver_seat.name = "DriverSeat"
	add_child(driver_seat)

	_damage_smoke = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 0.9
	_damage_smoke.mesh = sm
	_damage_smoke.position = Vector3(0, 1.35, 0.6 if vehicle_variant == "bhopal_jeep" else 0.0)
	_damage_smoke.material_override = _mat(Color(0.15, 0.15, 0.16, 0.52), 0.0, 0.95)
	_damage_smoke.visible = false
	body_root.add_child(_damage_smoke)

	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	match vehicle_variant:
		"bhopal_jeep":
			mass = 380.0
			center_of_mass = Vector3(0.0, -0.50, 0.0) # was -0.32: rolled over at full lock
			engine_power = 1650.0
			brake_power = 48.0
			max_steer = 0.48
			max_hp = 950.0
			max_speed_mps = 26.5
		"motorcycle":
			mass = 115.0
			center_of_mass = Vector3(0.0, -0.28, -0.05)
			engine_power = 860.0
			brake_power = 13.0 # was 26: 20 -> 0 m/s in 0.8 s
			max_steer = 0.36 # was 0.52: snapped 90 deg in 0.8 s at 72 km/h (~4 g)
			max_hp = 420.0
			max_speed_mps = 29.0
			axis_lock_angular_z = true
			angular_damp = 2.5
		"boat":
			mass = 260.0
			gravity_scale = 0.0
			axis_lock_angular_x = true
			axis_lock_angular_z = true
			linear_damp = 1.2
			angular_damp = 2.5
			max_hp = 750.0
			max_speed_mps = BOAT_MAX_SPEED
			_build_boat_body()
			_build_boat_lights()
			driver_seat.position = Vector3(0.0, 0.56, -1.05) # helm seat top 0.98
		_:
			mass = 180.0
			center_of_mass = Vector3(0.0, -0.40, -0.18) # lower: rolled 31 deg in turns
			engine_power = 760.0
			brake_power = 26.0
			max_steer = 0.56
			max_hp = 550.0
			max_speed_mps = 19.5
	if vehicle_variant != "boat":
		# Body, wheels, lights, seat (cushion top - 0.42: the driving pose puts
		# the hips 0.42 m above the seat marker) and per-model speed / armour.
		_build_model()

	hp = max_hp
	if showcase:
		# Lobby garage display: just the model, lights on — no physics, no sound.
		freeze = true
		remove_from_group("vehicle")
		set_physics_process(false)
		for light in _headlights:
			light.visible = false # beams would paint a hot spot on the glossy lobby floor
		return
	if OS.is_debug_build() and vehicle_variant != "boat" and FileAccess.file_exists("user://bench_vehicle"):
		_debug_seat_showcase()
	if vehicle_variant != "boat":
		_snap_to_ground()
	else:
		_last_water_pos = global_position
		global_position.y = WATER_LEVEL

	var audio_key: String = model_id if (model_id != "" and vehicle_variant != "boat") else vehicle_variant
	_engine_audio = VehicleAudio.spawn(self, audio_key) # model-specific engine loop + one-shots
	_horn_audio = _engine_audio
	_fx_audio = _engine_audio
	for light in _headlights:
		if light is SpotLight3D:
			light.shadow_enabled = false

func get_display_name() -> String:
	if vehicle_variant == "boat":
		return "Lake Ferry Boat"
	var spec: Dictionary = VehicleModels.MODELS.get(model_id, {})
	return String(spec.get("title", "Vehicle")).capitalize()

func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func _mat(color: Color, metallic: float = 0.15, roughness: float = 0.45, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_energy
	return m

func _add_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if body_root:
		body_root.add_child(mi)
	else:
		add_child(mi)
	return mi

func _add_cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if body_root:
		body_root.add_child(mi)
	else:
		add_child(mi)
	return mi

# ---------- LAND VEHICLES: procedural models (scripts/vehicle_models.gd) ----------

# Suspension per physics class (tuned earlier for each class; see git history).
const WHEEL_TUNE := {
	"bhopal_jeep": {"rest": 0.18, "stiff": 62.0, "travel": 0.25, "comp": 1.8, "relax": 2.2, "slip_f": 2.3, "slip_r": 2.3},
	"motorcycle": {"rest": 0.15, "stiff": 58.0, "travel": 0.22, "comp": 1.6, "relax": 2.0, "slip_f": 3.8, "slip_r": 4.2},
	"auto_rickshaw": {"rest": 0.16, "stiff": 62.0, "travel": 0.22, "comp": 1.6, "relax": 2.0, "slip_f": 3.2, "slip_r": 3.6},
}
var _ram_half := Vector2(0.75, 1.6)

func _build_model() -> void:
	if model_id == "" or not VehicleModels.MODELS.has(model_id):
		model_id = VehicleModels.model_for_class(vehicle_variant)
	var info: Dictionary = VehicleModels.build(model_id)
	var spec: Dictionary = VehicleModels.MODELS[model_id]
	max_speed_mps = float(spec["speed"])
	max_hp = float(spec["armor"])
	engine_power = float(spec["power"])

	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = info["col_size"]
	collision.shape = box
	collision.position = info["col_pos"]
	add_child(collision)

	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = info["mesh"]
	var pal: Array = spec.get("paints", [])
	var paint: Color = pal[0] if pal.size() > 0 else Color(0.5, 0.5, 0.5)
	if not showcase and pal.size() > 1:
		paint = pal[absi(hash(String(name))) % pal.size()]
	VehicleModels.apply_paint(body, model_id, paint)
	var surf: Dictionary = (body.mesh as ArrayMesh).get_meta("surf", {})
	if surf.has("tail"): # own tail-lamp material so the brake glow is per vehicle
		var tm: StandardMaterial3D = (VehicleModels.mat("tail") as StandardMaterial3D).duplicate()
		body.set_surface_override_material(int(surf["tail"]), tm)
		_brake_mats.append(tm)
	body_root.add_child(body)

	var tune: Dictionary = WHEEL_TUNE.get(vehicle_variant, WHEEL_TUNE["bhopal_jeep"])
	for w in info["wheels"]:
		var p: Vector3 = w["pos"]
		var r: float = w["r"]
		var wheel := VehicleWheel3D.new()
		wheel.wheel_radius = r
		wheel.wheel_rest_length = tune["rest"]
		wheel.position = Vector3(p.x, r + float(tune["rest"]) * 0.4, p.z)
		wheel.use_as_steering = w["steer"]
		wheel.use_as_traction = w["drive"]
		wheel.suspension_stiffness = tune["stiff"]
		wheel.suspension_travel = tune["travel"]
		wheel.damping_compression = tune["comp"]
		wheel.damping_relaxation = tune["relax"]
		wheel.wheel_friction_slip = tune["slip_f"] if p.z > 0.0 else tune["slip_r"]
		wheel.wheel_roll_influence = 0.04
		add_child(wheel)
		_wheels.append(wheel)
		_build_wheel_visual(wheel, bool(w["steer"]), r, float(w["w"]), String(w["style"]))

	driver_seat.position = info["seat"]
	camera_mount = Node3D.new()
	camera_mount.name = "CameraMount"
	camera_mount.position = info["cam"]
	camera_mount.rotation_degrees = Vector3(0, 180, 0)
	add_child(camera_mount)
	exit_point = Node3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = info["exit"]
	add_child(exit_point)
	_damage_smoke.position = info["smoke"]
	_ram_half = info["half"]

	for lp in info["lamps"]:
		var light := SpotLight3D.new()
		light.position = lp
		light.rotation_degrees = Vector3(0, 180, 0)
		light.spot_range = 30.0 if vehicle_variant == "bhopal_jeep" else 26.0
		light.light_energy = 0.0
		light.light_color = Color(1.0, 0.95, 0.8)
		add_child(light)
		_headlights.append(light)

# ---------- LAKE FERRY BOAT ----------

func _build_boat_body() -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.8, 4.2)
	collision.shape = box
	collision.position = Vector3(0, 0.3, 0)
	add_child(collision)

	var hull_col := _mat(Color(0.12, 0.45, 0.42), 0.2, 0.4)
	var deck_col := _mat(Color(0.75, 0.68, 0.5), 0.1, 0.6)
	var dark := _mat(Color(0.08, 0.08, 0.09), 0.3, 0.6)
	var glass := _mat(Color(0.55, 0.78, 0.88, 0.4), 0.2, 0.1)
	var orange := _mat(Color(0.95, 0.45, 0.1), 0.1, 0.4)

	_add_box(Vector3(1.5, 0.6, 4.0), Vector3(0, 0.25, 0), hull_col)
	_add_box(Vector3(1.0, 0.65, 0.9), Vector3(0, 0.1, 1.6), hull_col, Vector3(-20, 0, 0))
	_add_box(Vector3(1.4, 0.08, 3.8), Vector3(0, 0.56, 0), deck_col)
	_add_box(Vector3(0.9, 0.45, 0.85), Vector3(0, 0.82, -0.25), deck_col)
	# Helm seat behind the console (pedestal + cushion, top at 0.98).
	var bseat := _mat(Color(0.20, 0.17, 0.14), 0.05, 0.8)
	_add_box(Vector3(0.45, 0.28, 0.40), Vector3(0, 0.74, -1.05), deck_col)
	_add_box(Vector3(0.60, 0.10, 0.50), Vector3(0, 0.93, -1.05), bseat)
	_add_box(Vector3(0.7, 0.3, 0.05), Vector3(0, 0.96, 0.15), glass)
	_add_box(Vector3(1.54, 0.09, 3.85), Vector3(0, 0.52, 0), orange) # Life stripe

	# Outboard engine + spinning propeller at stern (-Z)
	_add_box(Vector3(0.32, 0.42, 0.32), Vector3(0, 0.62, -2.02), dark)
	_add_cyl(0.06, 0.06, 0.45, Vector3(0, 0.30, -2.02), dark, Vector3.ZERO, 8)
	_boat_propeller = Node3D.new()
	_boat_propeller.position = Vector3(0, 0.15, -2.14)
	body_root.add_child(_boat_propeller)
	for blade_ang in [0.0, 120.0, 240.0]:
		var blade := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.07, 0.24, 0.03)
		blade.mesh = bmesh
		blade.rotation_degrees = Vector3(0, 0, blade_ang)
		blade.material_override = _mat(Color(0.85, 0.72, 0.25), 0.85, 0.2)
		_boat_propeller.add_child(blade)

	camera_mount = Node3D.new()
	camera_mount.name = "CameraMount"
	camera_mount.position = Vector3(0, 1.65, -0.6)
	camera_mount.rotation_degrees = Vector3(0, 180, 0)
	add_child(camera_mount)

	exit_point = Node3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = Vector3(1.1, 0.7, 0)
	add_child(exit_point)

func _build_boat_lights() -> void:
	_add_cyl(0.06, 0.06, 0.3, Vector3(0, 1.1, -0.25), _mat(Color(1.0, 1.0, 1.0), 0, 0.3, 1.0), Vector3.ZERO, 8)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0.6, 1.9)
	spot.rotation_degrees = Vector3(0, 180, 0)
	spot.spot_range = 26.0
	spot.light_energy = 0.0
	spot.light_color = Color(1.0, 0.95, 0.85)
	add_child(spot)
	_headlights.append(spot)

# ---------- SHARED WHEEL VISUAL & PHYSICS ----------

func _build_wheel_visual(wheel: VehicleWheel3D, is_steer: bool, radius: float, width: float = 0.24, style: String = "car5") -> void:
	var steer_pivot := Node3D.new()
	steer_pivot.position = wheel.position - Vector3(0, wheel.wheel_rest_length * 0.4, 0)
	add_child(steer_pivot)
	if is_steer:
		_steer_pivots.append(steer_pivot)
	var wheel_spin := Node3D.new()
	steer_pivot.add_child(wheel_spin)
	# One cached mesh per wheel type: tyre, rim, spokes, disc (4-6 surfaces).
	var mi := MeshInstance3D.new()
	mi.mesh = VehicleModels.wheel_mesh(radius, width, style)
	if wheel.position.x < -0.01:
		mi.rotation.y = PI # rim faces outboard on the right-hand side too
	wheel_spin.add_child(mi)
	# Brake caliper: fixed to the steering pivot, behind the spokes.
	var bike := vehicle_variant == "motorcycle"
	var caliper := MeshInstance3D.new()
	var cal_box := BoxMesh.new()
	cal_box.size = Vector3(0.05 if bike else 0.07, radius * 0.22, radius * 0.16)
	caliper.mesh = cal_box
	var out := 1.0 if wheel.position.x >= -0.01 else -1.0
	caliper.position = Vector3(out * (width * (0.25 if bike else -0.05)), radius * (0.48 if bike else 0.46), -radius * 0.22)
	caliper.material_override = _caliper_mat()
	steer_pivot.add_child(caliper)
	_wheel_visuals.append({
		"wheel": wheel,
		"steer_pivot": steer_pivot,
		"spin": wheel_spin,
		"radius": radius,
		"mount_y": wheel.position.y,
		"rest_len": wheel.wheel_rest_length,
	})

static var _cal_mat: StandardMaterial3D
static func _caliper_mat() -> StandardMaterial3D:
	if _cal_mat == null:
		_cal_mat = StandardMaterial3D.new()
		_cal_mat.albedo_color = Color(0.78, 0.12, 0.10)
		_cal_mat.metallic = 0.3
		_cal_mat.roughness = 0.35
	return _cal_mat

func _snap_to_ground() -> void:
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm:
		await get_tree().physics_frame
		await get_tree().physics_frame
		global_position = gm.get_safe_spawn_position(global_position.x, global_position.z, true) + Vector3(0, 0.22, 0)

func _physics_process(delta: float) -> void:
	if _net_remote:
		_net_follow(delta)
		return
	_physics_process_impl(delta)
	_seat_fire()

# ---------- LAN ----------
# Whoever drives a vehicle simulates it and streams its pose; on every other
# peer it is frozen and follows those snapshots. Parked vehicles belong to the
# host (damage authority).
var net_vid := -1
var net_owner := 0          # peer id of the driver (0 = parked)
var _net_remote := false
var _net_snaps: Array = []  # [time, pos, quat]
var _net_apply_direct := false # a forwarded hit: apply here, don't forward again

func net_driving_elsewhere() -> bool:
	return NetSession.active() and net_owner != 0 and net_owner != NetSession.I.multiplayer.get_unique_id()

func net_set_owner(owner_id: int) -> void:
	net_owner = owner_id
	var remote := net_driving_elsewhere()
	if remote == _net_remote:
		return
	_net_remote = remote
	_net_snaps.clear()
	if not remote and _engine_audio:
		_engine_audio.stop_continuous() # parked again (or we took over)
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = remote
	if not remote:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO

func net_push_pose(pos: Vector3, rot: Quaternion) -> void:
	_net_snaps.append([Time.get_ticks_msec() / 1000.0, pos, rot])
	while _net_snaps.size() > 10:
		_net_snaps.pop_front()

func _net_follow(_delta: float) -> void:
	if _net_snaps.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0 - 0.10
	var a: Array = _net_snaps[0]
	var b: Array = _net_snaps[_net_snaps.size() - 1]
	for i in _net_snaps.size() - 1:
		if _net_snaps[i][0] <= t and _net_snaps[i + 1][0] >= t:
			a = _net_snaps[i]
			b = _net_snaps[i + 1]
			break
	var k: float = clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	global_transform = Transform3D(Basis((a[2] as Quaternion).slerp(b[2], k)), (a[1] as Vector3).lerp(b[1], k))
	# Engine note for a vehicle someone else is driving, from its snapshot speed.
	if _engine_audio and _net_snaps.size() >= 2:
		var s0: Array = _net_snaps[_net_snaps.size() - 2]
		var s1: Array = _net_snaps[_net_snaps.size() - 1]
		var spd: float = (s1[1] as Vector3).distance_to(s0[1]) / maxf(float(s1[0]) - float(s0[0]), 0.02)
		var top: float = BOAT_MAX_SPEED if vehicle_variant == "boat" else max_speed_mps
		var audio_key: String = model_id if (model_id != "" and vehicle_variant != "boat") else vehicle_variant
		var idle: float = VehicleAudio.idle_hz_for(audio_key)
		_engine_audio.start_engine(idle + clampf(spd / maxf(top, 1.0), 0.0, 1.2) * 70.0, 0.16 + minf(spd * 0.008, 0.14))

# Shooting from the seat: while the driver holds the trigger (VehicleCombatHUD
# fire pad / left click), fire their weapon through the normal Player._fire()
# (cooldowns, ammo, recoil, hits all apply). Player._fire() only excludes the
# player from its rays, so drop this vehicle out of collision for that call
# or the shots would hit our own bodywork.
func _seat_fire() -> void:
	if not driver or not is_instance_valid(driver):
		return
	if driver.get("_fire_held") != true or str(driver.get("current_weapon")) == "unarmed":
		return
	if not driver.has_method("_fire"):
		return
	var saved_layer := collision_layer
	collision_layer = 0
	driver.call("_fire")
	collision_layer = saved_layer

func _physics_process_impl(delta: float) -> void:
	# Tick impact cooldowns
	for k in _impact_cooldowns.keys():
		_impact_cooldowns[k] = float(_impact_cooldowns[k]) - delta
		if float(_impact_cooldowns[k]) <= 0.0:
			_impact_cooldowns.erase(k)

	var speed: float = linear_velocity.length()
	if _damage_smoke and _damage_smoke.visible:
		_damage_smoke.scale = Vector3.ONE * (0.9 + 0.25 * sin(Time.get_ticks_msec() * 0.008))

	if not driver and speed < 0.20 and vehicle_variant != "boat":
		_idle_sleep_timer += delta
		if _idle_sleep_timer >= 0.65:
			if not sleeping:
				engine_force = 0.0
				brake = 0.0
				linear_velocity = Vector3.ZERO
				angular_velocity = Vector3.ZERO
				if _engine_audio and _engine_audio.continuous:
					_engine_audio.stop_continuous()
				sleeping = true
			return
		for w in _wheel_visuals:
			var wh_s: VehicleWheel3D = w["wheel"]
			var sp_s: Node3D = w["steer_pivot"]
			sp_s.position.y = lerpf(sp_s.position.y, float(w["mount_y"]) - (float(w["rest_len"]) * 0.35 if wh_s.is_in_contact() else float(w["rest_len"]) * 0.85), minf(1.0, 18.0 * delta))
		engine_force = 0.0
		brake = brake_power * 2.5
		if _engine_audio and _engine_audio.continuous:
			_engine_audio.stop_continuous()
		return
	_idle_sleep_timer = 0.0

	var forward_speed: float = linear_velocity.dot(global_transform.basis.z)

	# Sync every wheel visual cleanly with VehicleWheel3D physics
	var max_skid: float = 0.0
	for w in _wheel_visuals:
		var wh: VehicleWheel3D = w["wheel"]
		var sp_pivot: Node3D = w["steer_pivot"]
		var spin_node: Node3D = w["spin"]
		var rad: float = w["radius"]
		var rest_len: float = w["rest_len"]
		var mount_y: float = w["mount_y"]

		if wh.use_as_steering:
			sp_pivot.rotation.y = wh.steering
		var target_y: float = mount_y - (rest_len * 0.35 if wh.is_in_contact() else rest_len * 0.85)
		sp_pivot.position.y = lerpf(sp_pivot.position.y, target_y, minf(1.0, 18.0 * delta))

		var omega: float = wh.get_rpm() * TAU / 60.0
		if absf(omega) < 0.05 and absf(forward_speed) > 0.15:
			omega = forward_speed / maxf(rad, 0.1)
		spin_node.rotate_x(omega * delta)

		if wh.is_in_contact() and speed > 4.5:
			var skid: float = 1.0 - wh.get_skidinfo()
			max_skid = maxf(max_skid, skid)

	if vehicle_variant == "boat":
		_physics_process_boat(delta)
		return

	if RealMap.is_open_water(global_position.x, global_position.z, 2.5):
		# Land vehicles flooded in Upper Lake / Talabs stall cleanly and eject driver to swim
		linear_velocity.x *= maxf(0.0, 1.0 - 3.5 * delta)
		linear_velocity.z *= maxf(0.0, 1.0 - 3.5 * delta)
		engine_force = 0.0
		brake = brake_power
		if driver and is_instance_valid(driver):
			_exit_vehicle()
		return

	if not driver or not is_instance_valid(driver):
		driver = null
		engine_force = 0.0
		brake = brake_power * 2.5
		if speed >= 0.25:
			# Apply smooth parking brake + rolling drag so unmanned vehicles stop cleanly instead of coasting into walls
			var drag: float = maxf(0.0, 1.0 - 3.8 * delta)
			linear_velocity.x *= drag
			linear_velocity.z *= drag
			linear_velocity.y = minf(linear_velocity.y, 2.5)
		if body_root:
			body_root.rotation.z = lerpf(body_root.rotation.z, 0.0, 5.0 * delta)
		_engine_audio.stop_continuous()
		return

	var touch := Vector2.ZERO
	var tm = driver.get("_touch_move")
	if tm is Vector2:
		touch = tm

	var throttle: float = clampf((Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) - touch.y, -1.0, 1.0)
	var steer_input: float = clampf((Input.get_action_strength("move_left") - Input.get_action_strength("move_right")) - touch.x, -1.0, 1.0)
	var touch_brake: bool = driver.get("brake_held") == true
	var handbrake: bool = Input.is_action_pressed("jump") or touch_brake

	# Turbo boost via Sprint while accelerating
	var boosting: bool = (Input.is_action_pressed("sprint") or (touch.y < -0.92)) and throttle > 0.25 and boost_energy > 2.0
	if boosting:
		boost_energy = maxf(0.0, boost_energy - 24.0 * delta)
	else:
		boost_energy = minf(100.0, boost_energy + 10.0 * delta)

	# Realistic brake-before-reverse behavior
	var desired_engine: float = 0.0
	var desired_brake: float = 0.0
	var braking_lights_on: bool = false
	if handbrake:
		desired_brake = brake_power * 1.4
		desired_engine = 0.0
		braking_lights_on = true
	elif throttle < -0.05 and forward_speed > 2.2:
		desired_brake = brake_power * 1.25
		desired_engine = 0.0
		braking_lights_on = true
	elif absf(throttle) > 0.02:
		var top_spd: float = max_speed_mps * (1.22 if boosting else 1.0)
		var mult: float = (1.42 if boosting else 1.0) if throttle > 0.0 else 0.58
		if throttle > 0.0 and forward_speed >= top_spd:
			desired_engine = 0.0
		elif throttle < 0.0 and forward_speed <= -top_spd * 0.45:
			desired_engine = 0.0
		else:
			var launch_boost: float = 1.45 if (speed < 2.2 and absf(throttle) > 0.45) else 1.0
			desired_engine = throttle * engine_power * mult * launch_boost
	else:
		# Subtle engine braking when coasting
		desired_brake = brake_power * 0.08

	# (Removed the old "cornering assist" that added up to 80% engine force
	# while steering: it kicked the rear out and spun vehicles 360 degrees.)
	# Overspeed limiter: sliding through corners could push total speed well
	# past top speed (forward_speed alone stayed under the cap).
	if not boosting and speed > max_speed_mps * 1.04:
		desired_engine = 0.0
		desired_brake = maxf(desired_brake, brake_power * 0.25)
	engine_force = desired_engine
	brake = desired_brake

	# Speed-sensitive steering prevents high-speed flip-outs
	var speed_norm: float = clampf(speed / maxf(max_speed_mps, 1.0), 0.0, 1.0)
	# Narrower lock at speed: the raycast-vehicle tyres scrub a lot of speed at
	# large slip angles (jeep fell 27 -> 8 m/s in one turn).
	var cur_max_steer: float = lerpf(max_steer, max_steer * 0.28, speed_norm)
	# The tall jeep rolled over at boosted full lock (~3.9 g of cornering):
	# above its normal top speed, shrink the wheel angle with speed squared.
	if vehicle_variant == "bhopal_jeep" and speed > max_speed_mps:
		cur_max_steer *= pow(max_speed_mps / speed, 3.0)
	var steer_rate: float = 5.2 if absf(steer_input) < 0.05 else 3.2
	steering = move_toward(steering, steer_input * cur_max_steer, steer_rate * delta)
	_stability_control(delta, forward_speed, speed, handbrake)

	# Keep upright stability & lean visual Royal Enfield into turns
	if vehicle_variant == "motorcycle" and body_root:
		var lean_target_z: float = -steer_input * 0.40 * clampf(speed / 9.0, 0.0, 1.0)
		body_root.rotation.z = lerpf(body_root.rotation.z, lean_target_z, 8.0 * delta)
		# Gentle pitch stabilization so motorcycle handles hills cleanly without wheelie-flipping
		rotation.x = clampf(rotation.x, -0.55, 0.55)
	elif vehicle_variant == "auto_rickshaw":
		# Anti-tip torque for 3-wheeler stability while leaning playfully into sharp corners
		if absf(rotation.z) > 0.15: # was 0.25: tilted ~25 deg in normal turns
			apply_torque(Vector3(0.0, 0.0, -rotation.z * mass * 20.0))
		if body_root:
			body_root.rotation.z = lerpf(body_root.rotation.z, steer_input * 0.14 * clampf(speed / 10.0, 0.0, 1.0), 6.0 * delta)
	elif absf(rotation.z) > 0.85 or absf(rotation.x) > 0.95:
		# Recover if Jeep ever gets airborne and nearly flips
		rotation.z = lerpf(rotation.z, 0.0, 4.0 * delta)
		rotation.x = lerpf(rotation.x, 0.0, 4.0 * delta)

	# Brake light glow feedback
	for bm in _brake_mats:
		if bm is StandardMaterial3D:
			bm.emission_energy_multiplier = 3.2 if braking_lights_on else 1.2

	# Multi-harmonic / geared engine audio scaling with model, RPM & load
	var audio_key: String = model_id if (model_id != "" and vehicle_variant != "boat") else vehicle_variant
	var idle_hz: float = VehicleAudio.idle_hz_for(audio_key)
	var rpm_hz: float = idle_hz + (speed / maxf(max_speed_mps, 1.0)) * 78.0 + (absf(throttle) * 18.0) + (18.0 if boosting else 0.0)
	var eng_vol: float = 0.14 + minf(speed * 0.008, 0.14) + (0.04 if boosting else 0.0)
	_engine_audio.start_engine(rpm_hz, eng_vol, audio_key)

	# Tire skid audio when sliding/handbraking at speed
	_skid_timer -= delta
	if (max_skid > 0.25 or (handbrake and speed > 6.0)) and _skid_timer <= 0.0:
		_fx_audio.play_skid(clampf(maxf(max_skid, 0.45), 0.2, 0.9))
		_skid_timer = 0.09

	if Input.is_action_just_pressed("use_medkit"):
		honk()
	if Input.is_action_just_pressed("headlight"):
		toggle_headlights()

	# Physics-solver explosion guard: prevent curb/trimesh depenetration spikes from launching cars skyward
	var horiz := Vector2(linear_velocity.x, linear_velocity.z)
	var hard_cap: float = maxf(max_speed_mps * 1.38, 32.0)
	if horiz.length() > hard_cap:
		horiz = horiz.normalized() * hard_cap
		linear_velocity.x = horiz.x
		linear_velocity.z = horiz.y
	if linear_velocity.y > 5.5:
		linear_velocity.y = 5.5
	if angular_velocity.length() > 5.5:
		angular_velocity = angular_velocity.limit_length(5.5)

	_check_ram_damage(speed)

func honk() -> void:
	if _horn_audio:
		_horn_audio.play_horn(vehicle_variant)

func toggle_headlights() -> void:
	headlights_on = not headlights_on
	for light in _headlights:
		light.light_energy = 3.8 if headlights_on else 0.0
	if _fx_audio:
		_fx_audio.burst(620.0, 0.04, 0.18, false)

func _physics_process_boat(delta: float) -> void:
	if not driver or not is_instance_valid(driver):
		driver = null
		var cam := get_viewport().get_camera_3d()
		if cam and linear_velocity.length_squared() < 0.04 and cam.global_position.distance_squared_to(global_position) > 100.0 * 100.0:
			if _engine_audio and _engine_audio.continuous:
				_engine_audio.stop_continuous()
			if not sleeping:
				sleeping = true
			return
		_wave_time += delta
		var wave_y_idle: float = WATER_LEVEL + sin(_wave_time * 2.2) * 0.035
		global_position.y = lerpf(global_position.y, wave_y_idle, minf(1.0, 8.0 * delta))
		linear_velocity.y = 0.0
		linear_velocity.x = move_toward(linear_velocity.x, 0.0, 4.0 * delta)
		linear_velocity.z = move_toward(linear_velocity.z, 0.0, 4.0 * delta)
		angular_velocity.y = move_toward(angular_velocity.y, 0.0, 4.0 * delta)
		if body_root:
			body_root.rotation.z = lerpf(body_root.rotation.z, sin(_wave_time * 1.6) * 0.025, 4.0 * delta)
			body_root.rotation.x = lerpf(body_root.rotation.x, 0.0, 4.0 * delta)
		_engine_audio.stop_continuous()
		return

	_wave_time += delta
	var wave_y: float = WATER_LEVEL + sin(_wave_time * 2.2) * 0.035
	global_position.y = lerpf(global_position.y, wave_y, minf(1.0, 8.0 * delta))
	linear_velocity.y = 0.0

	var touch := Vector2.ZERO
	var tm = driver.get("_touch_move")
	if tm is Vector2:
		touch = tm

	var throttle: float = clampf((Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) - touch.y, -1.0, 1.0)
	var steer_input: float = clampf((Input.get_action_strength("move_left") - Input.get_action_strength("move_right")) - touch.x, -1.0, 1.0)
	var handbrake: bool = Input.is_action_pressed("jump") or (driver.get("brake_held") == true)
	var boosting: bool = (Input.is_action_pressed("sprint") or (touch.y < -0.92)) and throttle > 0.25 and boost_energy > 2.0
	if boosting:
		boost_energy = maxf(0.0, boost_energy - 22.0 * delta)
	else:
		boost_energy = minf(100.0, boost_energy + 10.0 * delta)

	# Boat bow (+Z) matches CameraMount facing +Z!
	var fwd: Vector3 = global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()

	var max_b_spd: float = BOAT_MAX_SPEED * (1.25 if boosting else 1.0)
	var target_speed: float = 0.0 if handbrake else ((throttle if throttle >= 0.0 else throttle * 0.5) * max_b_spd)
	var cur_fwd_speed: float = linear_velocity.dot(fwd)
	var accel: float = 5.5 if handbrake else 2.6
	linear_velocity += fwd * (target_speed - cur_fwd_speed) * accel * delta
	# Trim lateral water drift smoothly so boat carves cleanly
	var side_vec: Vector3 = global_transform.basis.x
	side_vec.y = 0.0
	if side_vec.length_squared() > 0.001:
		side_vec = side_vec.normalized()
		var side_spd: float = linear_velocity.dot(side_vec)
		linear_velocity -= side_vec * side_spd * 3.5 * delta
	linear_velocity = linear_velocity.limit_length(max_b_spd)

	# Keep the boat on real water (Upper Lake / Motia Talab outlines): at the
	# shore, step back to the last water position and bounce off softly.
	var ahead: Vector3 = global_position + linear_velocity.normalized() * 2.5 if linear_velocity.length_squared() > 0.01 else global_position
	if RealMap.is_water(ahead.x, ahead.z):
		_last_water_pos = global_position
	else:
		global_position = Vector3(_last_water_pos.x, global_position.y, _last_water_pos.z)
		linear_velocity = Vector3(-linear_velocity.x * 0.25, linear_velocity.y, -linear_velocity.z * 0.25)

	var speed: float = linear_velocity.length()
	var turn_rate: float = clampf(speed / 3.5, 0.35, 1.0)
	var turn_sign: float = -1.0 if cur_fwd_speed < -0.6 else 1.0
	angular_velocity.y = move_toward(angular_velocity.y, steer_input * turn_sign * 1.9 * turn_rate, 6.5 * delta)

	if body_root:
		body_root.rotation.z = lerpf(body_root.rotation.z, -steer_input * 0.16 * turn_rate + sin(_wave_time * 1.8) * 0.025, 6.0 * delta)
		body_root.rotation.x = lerpf(body_root.rotation.x, -clampf(cur_fwd_speed / max_b_spd, -0.3, 1.0) * 0.07, 5.0 * delta)
	if _boat_propeller:
		_boat_propeller.rotate_z((throttle * 26.0 + 4.0) * delta)

	var rpm_hz: float = 30.0 + (speed / maxf(BOAT_MAX_SPEED, 1.0)) * 68.0 + (15.0 if boosting else 0.0)
	_engine_audio.start_engine(rpm_hz, 0.15 + minf(speed * 0.01, 0.15), "boat")

	_splash_timer -= delta
	if speed > 4.0 and _splash_timer <= 0.0:
		_fx_audio.play_splash(clampf(speed / BOAT_MAX_SPEED, 0.2, 0.9))
		_splash_timer = 0.22

	if Input.is_action_just_pressed("use_medkit"):
		honk()
	if Input.is_action_just_pressed("headlight"):
		toggle_headlights()

	_check_ram_damage(speed)

# Half-extents (x = width, z = length) of each vehicle's body footprint.
const RAM_HALF := {
	"bhopal_jeep": Vector2(0.92, 1.80),
	"auto_rickshaw": Vector2(0.70, 1.55),
	"motorcycle": Vector2(0.35, 1.10),
	"boat": Vector2(0.78, 2.10),
}
const RAM_TARGET_RADIUS := 0.45
const RAM_MIN_SPEED := 4.0

# Run-over damage. The old check measured from the vehicle CENTRE (1.55 m /
# 2.1 m), but the bumper alone is ~1.6-1.8 m out, so physics shoved enemies
# aside before they ever counted as hit. Test against the body footprint in
# the vehicle's own frame instead, and only for targets we are moving into.
func _check_ram_damage(speed: float) -> void:
	if speed < RAM_MIN_SPEED or not driver or not is_instance_valid(driver):
		return
	var half: Vector2 = RAM_HALF["boat"] if vehicle_variant == "boat" else _ram_half
	var inv := global_transform.affine_inverse()
	var targets := get_tree().get_nodes_in_group("bot") + get_tree().get_nodes_in_group("player")
	for t in targets:
		if t == driver or not is_instance_valid(t) or not (t is Node3D):
			continue
		var tid: int = t.get_instance_id()
		if _impact_cooldowns.has(tid):
			continue
		var tp: Vector3 = (t as Node3D).global_position
		var lp: Vector3 = inv * (tp + Vector3(0, 0.9, 0))
		if absf(lp.y) > 2.2:
			continue # above/below (e.g. on a roof, or we are airborne over them)
		if absf(lp.x) > half.x + RAM_TARGET_RADIUS or absf(lp.z) > half.y + RAM_TARGET_RADIUS:
			continue
		# Must be driving INTO them (not them walking into a parked/slow side).
		var to_t := tp - global_position
		to_t.y = 0.0
		var closing: float = linear_velocity.dot(to_t.normalized()) if to_t.length() > 0.01 else speed
		if closing < RAM_MIN_SPEED * 0.6:
			continue
		var dmg: float = clampf((speed - 3.5) * 12.0, 18.0, 140.0)
		if vehicle_variant == "bhopal_jeep":
			dmg *= 1.2 # heavier
		if t.has_method("take_damage"):
			t.take_damage(dmg, driver, false)
		# Knock the target away from the vehicle and up a little.
		if "velocity" in t:
			var push := to_t.normalized() * clampf(speed * 0.55, 3.0, 12.0) + Vector3(0, clampf(speed * 0.25, 2.0, 6.0), 0)
			t.velocity = push
		_impact_cooldowns[tid] = 0.9
		# Hitting someone costs a little speed and vehicle HP, like PUBG.
		linear_velocity *= 0.9
		hp = maxf(1.0, hp - dmg * 0.08)
		if _fx_audio:
			_fx_audio.play_impact(clampf(speed / 22.0, 0.3, 1.0))

func take_damage(amount: float, _attacker: Node = null, _is_headshot: bool = false) -> void:
	if hp <= 0.0:
		return
	if NetSession.active() and NetSession.I.in_match and net_vid >= 0 and not _net_apply_direct and not NetSession.I.vehicle_damage_is_mine(self):
		NetSession.I.forward_vehicle_hit(self, amount) # the driver (or host, if parked) applies it
		return
	hp = maxf(0.0, hp - amount)
	if _fx_audio:
		_fx_audio.play_impact(0.45)
	if hp < max_hp * 0.35 and _damage_smoke:
		_damage_smoke.visible = true
	if hp < max_hp * 0.30 and not _grip_damaged:
		_grip_damaged = true
		for wh in _wheels:
			if wh is VehicleWheel3D:
				wh.wheel_friction_slip *= 0.55
	if hp <= 0.0:
		if _fx_audio:
			_fx_audio.play_impact(1.0)
		var d: Node3D = driver
		_exit_vehicle()
		if d and is_instance_valid(d) and d.has_method("take_damage"):
			d.take_damage(35.0, _attacker, false)
		if NetSession.active() and net_vid >= 0:
			NetSession.I.vehicle_destroyed(net_vid)
		queue_free()

func enter(player: Node3D) -> void:
	if driver:
		return
	if net_driving_elsewhere():
		return # someone else is driving it
	driver = player
	_idle_sleep_timer = 0.0
	can_sleep = false
	sleeping = false
	if NetSession.active() and NetSession.I.in_match and net_vid >= 0 and player.is_in_group("player"):
		NetSession.I.vehicle_claim(self)
	VehicleCombatHUD.ensure(get_tree())
	headlights_on = true
	for light in _headlights:
		light.light_energy = 3.8
	player.enter_vehicle(self, driver_seat if driver_seat else camera_mount)

func request_exit() -> void:
	_exit_vehicle()

func _safe_exit_pos() -> Vector3:
	var fallback: Vector3 = exit_point.global_position if exit_point else (global_position + Vector3(1.6, 0.4, 0.0))
	var local_exit: Vector3 = exit_point.position if exit_point else Vector3(1.6, 0.3, 0.0)
	var cands: Array = [
		global_transform * local_exit,
		global_transform * Vector3(-local_exit.x, local_exit.y, local_exit.z),
		global_transform * Vector3(0.0, 0.3, -2.5),
		global_transform * Vector3(0.0, 0.3, 2.5),
		global_position + Vector3(0.0, 2.1, 0.0),
	]
	var space := get_world_3d().direct_space_state
	var origin_mid := global_position + Vector3(0.0, 0.9, 0.0)
	for c in cands:
		var cp: Vector3 = c
		var q := PhysicsRayQueryParameters3D.create(origin_mid, cp + Vector3(0.0, 0.7, 0.0))
		q.exclude = [self]
		var res := space.intersect_ray(q)
		if res.is_empty():
			if vehicle_variant == "boat" or not RealMap.is_water(cp.x, cp.z):
				return Vector3(cp.x, maxf(cp.y, global_position.y + 0.15), cp.z)
	return fallback

func _exit_vehicle() -> void:
	if not driver or not is_instance_valid(driver):
		driver = null
		return
	var p := driver
	driver = null
	can_sleep = true
	headlights_on = false
	for light in _headlights:
		light.light_energy = 0.0
	p.exit_vehicle(_safe_exit_pos())
	if NetSession.active() and NetSession.I.in_match and net_vid >= 0 and p.is_in_group("player"):
		NetSession.I.vehicle_release(self)

# Debug only (user://bench_vehicle): each land vehicle type in turn parks next
# to the player and the player gets in, so screenshots can verify seating.
static var _showcase_claimed: Dictionary = {}
static var _showcase_order: int = 0

func _debug_seat_showcase() -> void:
	if _showcase_claimed.has(vehicle_variant):
		return
	_showcase_claimed[vehicle_variant] = true
	var slot: int = _showcase_order
	_showcase_order += 1
	await get_tree().create_timer(12.0 + slot * 8.0).timeout
	var p: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	if p.get("current_vehicle") != null and p.get("current_vehicle") is BhopalVehicle:
		(p.get("current_vehicle") as BhopalVehicle).request_exit()
		await get_tree().create_timer(0.5).timeout
	var fwd: Vector3 = -p.global_transform.basis.z
	fwd.y = 0.0
	global_transform = Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), p.global_position + Vector3(0, 0.6, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	await get_tree().create_timer(1.0).timeout
	enter(p)
	var f := FileAccess.open("user://showcase.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://showcase.log") else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line("VSHOW seated %s" % vehicle_variant)
		f.close()

# ---------------- arcade stability control ----------------
# The raycast vehicles (high centre of mass, stiff slip curve) spun out at
# speed. Like most arcade racers, yaw is steered toward what the wheel
# geometry asks for (bicycle model), capped by a max cornering g, and most
# sideways sliding is removed each tick. The handbrake relaxes both so a
# deliberate slide still works.
const MAX_CORNER_G := 8.0       # m/s^2 of lateral acceleration
var _wb_cache := -1.0

func _wheelbase() -> float:
	if _wb_cache > 0.0:
		return _wb_cache
	var zmin := INF
	var zmax := -INF
	for w in _wheels:
		if w is VehicleWheel3D:
			zmin = minf(zmin, (w as VehicleWheel3D).position.z)
			zmax = maxf(zmax, (w as VehicleWheel3D).position.z)
	_wb_cache = clampf(zmax - zmin, 0.9, 3.5) if zmax > zmin else 1.8
	return _wb_cache

func _stability_control(delta: float, forward_speed: float, speed: float, handbrake: bool) -> void:
	if speed < 0.5:
		return
	var grounded := false
	for w in _wheels:
		if w is VehicleWheel3D and (w as VehicleWheel3D).is_in_contact():
			grounded = true
			break
	if not grounded:
		return
	# Target yaw rate from steering geometry, limited by cornering grip.
	var ideal: float = forward_speed * tan(steering) / _wheelbase()
	var corner_g: float = {"auto_rickshaw": 5.5, "bhopal_jeep": 7.0, "motorcycle": 14.0}.get(vehicle_variant, MAX_CORNER_G)
	var cap: float = corner_g / maxf(speed, 1.0)
	ideal = clampf(ideal, -cap, cap)
	# Applied as torque / force (writing velocities directly fought the
	# wheel simulation and stalled the vehicles).
	var yaw_k: float = 1.5 if handbrake else {"auto_rickshaw": 13.0, "motorcycle": 22.0}.get(vehicle_variant, 8.0)
	var inertia_y: float = mass * 0.9 # rough yaw inertia (kg m^2 per kg)
	apply_torque(Vector3(0.0, (ideal - angular_velocity.y) * inertia_y * yaw_k, 0.0))
	# Lateral grip: bleed off sideways velocity (keeps vertical untouched).
	var side: Vector3 = global_transform.basis.x
	side.y = 0.0
	if side.length_squared() > 0.001:
		side = side.normalized()
		var lat: float = linear_velocity.dot(side)
		var grip_k: float = 1.0 if handbrake else 5.0
		apply_central_force(-side * lat * mass * grip_k)
	# Anti-roll: resist body roll on 3- and 4-wheelers (the jeep rolled over).
	if vehicle_variant != "motorcycle":
		var roll: float = asin(clampf(global_transform.basis.x.y, -1.0, 1.0))
		if absf(roll) > 0.05:
			apply_torque(-global_transform.basis.z * roll * mass * (36.0 if vehicle_variant == "bhopal_jeep" else 16.0))
