extends VehicleBody3D
class_name BhopalVehicle

@export var vehicle_variant: String = "auto_rickshaw"
@export var engine_power: float = 260.0
@export var max_steer: float = 0.5
@export var brake_power: float = 6.0

var driver: Node3D = null
var camera_mount: Node3D
var exit_point: Node3D

const WATER_LEVEL := 0.15
const BOAT_MAX_SPEED := 11.0

var _wheel_visuals: Array = []
var _steer_pivots: Array = []
var _headlights: Array = []
var _engine_audio: AudioSynth
var _horn_audio: AudioSynth

func _ready() -> void:
	add_to_group("vehicle")
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.35, 0.0)
	match vehicle_variant:
		"bhopal_jeep":
			engine_power = 360.0
			_build_jeep_body()
			_build_jeep_wheels()
			_build_jeep_lights()
		"motorcycle":
			engine_power = 220.0
			axis_lock_angular_x = true
			axis_lock_angular_z = true
			_build_motorcycle_body()
			_build_motorcycle_wheels()
			_build_motorcycle_lights()
		"boat":
			gravity_scale = 0.0
			_build_boat_body()
			_build_boat_lights()
		_:
			_build_rickshaw_body()
			_build_rickshaw_wheels()
			_build_rickshaw_lights()
	_snap_to_ground()

	_engine_audio = AudioSynth.spawn(self)
	_horn_audio = AudioSynth.spawn(self)

func get_display_name() -> String:
	match vehicle_variant:
		"bhopal_jeep":
			return "Bhopal 4x4 Jeep"
		"motorcycle":
			return "Bhopal Royal Enfield"
		"boat":
			return "Lake Ferry Boat"
		_:
			return "Auto-Rickshaw"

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
	add_child(mi)
	return mi

# ---------- AUTO-RICKSHAW ----------

func _build_rickshaw_body() -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.36, 1.75, 2.5)
	collision.shape = box
	collision.position = Vector3(0, 0.88, 0)
	add_child(collision)

	var green := _mat(Color(0.07, 0.45, 0.16), 0.25, 0.30)
	var yellow := _mat(Color(0.96, 0.78, 0.08), 0.15, 0.35)
	var canopy_mat := _mat(Color(0.95, 0.82, 0.12), 0.05, 0.75)
	var dark_trim := _mat(Color(0.10, 0.10, 0.12), 0.2, 0.6)
	var chrome := _mat(Color(0.85, 0.88, 0.90), 0.9, 0.18)
	var seat_mat := _mat(Color(0.18, 0.15, 0.13), 0.05, 0.8)
	var glass := _mat(Color(0.55, 0.78, 0.88, 0.35), 0.2, 0.1)

	# Floorboard chassis & lower tub
	_add_box(Vector3(1.28, 0.16, 2.35), Vector3(0, 0.34, -0.05), dark_trim)
	_add_box(Vector3(1.30, 0.48, 1.35), Vector3(0, 0.64, -0.45), green)
	_add_box(Vector3(1.33, 0.10, 1.36), Vector3(0, 0.86, -0.45), yellow)
	# Side safety rails
	for side in [-1.0, 1.0]:
		_add_cyl(0.024, 0.024, 0.72, Vector3(side * 0.64, 0.92, -0.05), chrome, Vector3(90, 0, 0), 8)
		_add_box(Vector3(0.06, 0.38, 0.60), Vector3(side * 0.62, 0.56, 0.22), green)

	# Sloped front cowl shield + front wheel mudguard
	_add_box(Vector3(0.92, 0.66, 0.55), Vector3(0, 0.66, 0.78), green, Vector3(-16, 0, 0))
	_add_box(Vector3(0.95, 0.12, 0.56), Vector3(0, 0.96, 0.72), yellow, Vector3(-16, 0, 0))
	_add_cyl(0.38, 0.38, 0.26, Vector3(0, 0.40, 0.98), yellow, Vector3(0, 0, 90), 12)
	# Windshield frame + tinted glass + wiper
	_add_box(Vector3(0.86, 0.54, 0.04), Vector3(0, 1.24, 0.58), glass, Vector3(-18, 0, 0))
	_add_box(Vector3(0.92, 0.05, 0.06), Vector3(0, 1.49, 0.50), dark_trim, Vector3(-18, 0, 0))
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.05, 0.54, 0.06), Vector3(side * 0.44, 1.24, 0.58), dark_trim, Vector3(-18, 0, 0))
	_add_box(Vector3(0.32, 0.025, 0.02), Vector3(0.08, 1.10, 0.65), dark_trim, Vector3(-18, 0, 22))

	# Interior: Driver seat, handlebar & fare meter + Rear passenger bench
	_add_box(Vector3(0.46, 0.14, 0.38), Vector3(0, 0.52, 0.16), seat_mat)
	_add_box(Vector3(0.44, 0.34, 0.10), Vector3(0, 0.70, -0.02), seat_mat, Vector3(-10, 0, 0))
	_add_cyl(0.022, 0.022, 0.64, Vector3(0, 0.96, 0.50), chrome, Vector3(0, 0, 90), 8)
	_add_box(Vector3(0.14, 0.14, 0.10), Vector3(-0.28, 0.96, 0.56), dark_trim) # Fare meter
	_add_box(Vector3(0.10, 0.06, 0.02), Vector3(-0.28, 0.98, 0.50), _mat(Color(0.2, 0.95, 0.3), 0, 0.3, 1.2))
	_add_box(Vector3(1.18, 0.16, 0.44), Vector3(0, 0.54, -0.78), seat_mat)
	_add_box(Vector3(1.18, 0.44, 0.12), Vector3(0, 0.80, -1.00), seat_mat)

	# Contoured rexine canopy roof & 4 support pillars
	_add_box(Vector3(1.36, 0.12, 1.65), Vector3(0, 1.68, -0.26), canopy_mat)
	_add_box(Vector3(1.22, 0.08, 1.48), Vector3(0, 1.76, -0.26), dark_trim)
	_add_box(Vector3(1.30, 0.58, 0.08), Vector3(0, 1.38, -1.08), canopy_mat) # Rear flap
	_add_box(Vector3(0.68, 0.24, 0.10), Vector3(0, 1.38, -1.08), glass) # Rear window
	for side in [-1.0, 1.0]:
		_add_cyl(0.028, 0.028, 0.84, Vector3(side * 0.62, 1.26, -1.04), dark_trim, Vector3(0, 0, 0), 8)
		_add_cyl(0.028, 0.028, 0.78, Vector3(side * 0.50, 1.32, 0.46), dark_trim, Vector3(-16, 0, 0), 8)

	# Rear license plate & tail lights
	_add_box(Vector3(0.36, 0.16, 0.04), Vector3(0, 0.52, -1.14), yellow)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.14, 0.08, 0.05), Vector3(side * 0.52, 0.62, -1.13), _mat(Color(0.95, 0.1, 0.1), 0.1, 0.2, 1.4))

	camera_mount = Node3D.new()
	camera_mount.name = "CameraMount"
	camera_mount.position = Vector3(0, 1.95, 0.0)
	camera_mount.rotation_degrees = Vector3(0, 180, 0)
	add_child(camera_mount)

	exit_point = Node3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = Vector3(1.6, 0.5, 0)
	add_child(exit_point)

func _build_rickshaw_wheels() -> void:
	var front := VehicleWheel3D.new()
	front.position = Vector3(0, 0.35, 0.98)
	front.wheel_radius = 0.35
	front.use_as_steering = true
	front.suspension_stiffness = 42.0
	front.suspension_travel = 0.22
	add_child(front)
	_build_wheel_visual(front.position, true, 0.35, Color(0.95, 0.78, 0.10))

	for side in [-1.0, 1.0]:
		var wheel := VehicleWheel3D.new()
		wheel.position = Vector3(side * 0.66, 0.35, -0.72)
		wheel.wheel_radius = 0.35
		wheel.use_as_traction = true
		wheel.suspension_stiffness = 42.0
		wheel.suspension_travel = 0.22
		add_child(wheel)
		_build_wheel_visual(wheel.position, false, 0.35, Color(0.95, 0.78, 0.10))

func _build_rickshaw_lights() -> void:
	# Central round chrome headlight + side amber turn indicators
	_add_cyl(0.13, 0.14, 0.10, Vector3(0, 0.80, 1.04), _mat(Color(0.85, 0.88, 0.90), 0.9, 0.15), Vector3(90, 0, 0), 14)
	_add_cyl(0.10, 0.10, 0.04, Vector3(0, 0.80, 1.09), _mat(Color(1.0, 0.98, 0.85), 0.0, 0.1, 2.0), Vector3(90, 0, 0), 14)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.08, 0.06, 0.06), Vector3(side * 0.38, 0.76, 0.98), _mat(Color(1.0, 0.6, 0.05), 0.1, 0.2, 1.0))

	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0.82, 1.15)
	spot.rotation_degrees = Vector3(0, 180, 0)
	spot.spot_range = 28.0
	spot.light_energy = 0.0
	spot.light_color = Color(1.0, 0.95, 0.8)
	add_child(spot)
	_headlights.append(spot)

# ---------- BHOPAL 4x4 SAFARI / PATROL JEEP ----------

func _build_jeep_body() -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, 1.70, 3.4)
	collision.shape = box
	collision.position = Vector3(0, 0.95, 0)
	add_child(collision)

	var body_col := _mat(Color(0.18, 0.28, 0.18), 0.22, 0.45)
	var stripe_col := _mat(Color(0.88, 0.72, 0.20), 0.3, 0.4)
	var dark := _mat(Color(0.09, 0.09, 0.11), 0.25, 0.6)
	var chrome := _mat(Color(0.82, 0.85, 0.88), 0.9, 0.2)
	var glass := _mat(Color(0.55, 0.78, 0.88, 0.38), 0.2, 0.1)

	# Lower tub, hood & grille
	_add_box(Vector3(1.72, 0.55, 3.25), Vector3(0, 0.72, 0), body_col)
	_add_box(Vector3(1.76, 0.10, 3.28), Vector3(0, 0.82, 0), stripe_col)
	_add_box(Vector3(1.48, 0.44, 1.15), Vector3(0, 1.02, 0.98), body_col)
	_add_box(Vector3(1.84, 0.18, 0.22), Vector3(0, 0.56, 1.68), dark) # Front bullbar bumper
	_add_box(Vector3(1.84, 0.18, 0.20), Vector3(0, 0.56, -1.66), dark)
	# Vertical front grille slats
	for gx in [-0.36, -0.18, 0.0, 0.18, 0.36]:
		_add_box(Vector3(0.06, 0.34, 0.04), Vector3(gx, 0.98, 1.58), chrome)
	# Fender flares
	for sz in [-1.05, 1.05]:
		for sx in [-0.88, 0.88]:
			_add_box(Vector3(0.22, 0.12, 0.72), Vector3(sx, 0.82, sz), dark)

	# Windshield + Roll cage + Roof rack
	_add_box(Vector3(1.50, 0.52, 0.05), Vector3(0, 1.44, 0.38), glass, Vector3(-16, 0, 0))
	_add_box(Vector3(1.60, 0.06, 0.08), Vector3(0, 1.70, 0.30), dark, Vector3(-16, 0, 0))
	for side in [-1.0, 1.0]:
		_add_cyl(0.04, 0.04, 0.75, Vector3(side * 0.76, 1.36, 0.38), dark, Vector3(-16, 0, 0), 8)
		_add_cyl(0.04, 0.04, 0.75, Vector3(side * 0.76, 1.36, -1.42), dark, Vector3(0, 0, 0), 8)
		_add_cyl(0.04, 0.04, 1.80, Vector3(side * 0.76, 1.72, -0.52), dark, Vector3(90, 0, 0), 8)
	_add_box(Vector3(1.56, 0.09, 1.75), Vector3(0, 1.75, -0.54), dark)
	# Roof beacon bar
	_add_box(Vector3(0.85, 0.08, 0.18), Vector3(0, 1.83, 0.10), _mat(Color(1.0, 0.65, 0.1), 0.1, 0.2, 1.2))
	# Rear spare wheel
	_add_cyl(0.36, 0.36, 0.24, Vector3(0, 0.96, -1.72), dark, Vector3(90, 0, 0), 14)
	_add_cyl(0.20, 0.20, 0.26, Vector3(0, 0.96, -1.72), chrome, Vector3(90, 0, 0), 10)

	camera_mount = Node3D.new()
	camera_mount.name = "CameraMount"
	camera_mount.position = Vector3(0, 2.25, 0.0)
	camera_mount.rotation_degrees = Vector3(0, 180, 0)
	add_child(camera_mount)

	exit_point = Node3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = Vector3(1.85, 0.6, 0)
	add_child(exit_point)

func _build_jeep_wheels() -> void:
	for sz in [1.05, -1.05]:
		var is_front: bool = sz > 0.0
		for side in [-1.0, 1.0]:
			var wheel := VehicleWheel3D.new()
			wheel.position = Vector3(side * 0.88, 0.42, sz)
			wheel.wheel_radius = 0.42
			wheel.use_as_steering = is_front
			wheel.use_as_traction = true
			wheel.suspension_stiffness = 48.0
			wheel.suspension_travel = 0.25
			add_child(wheel)
			_build_wheel_visual(wheel.position, is_front, 0.42, Color(0.75, 0.78, 0.80))

func _build_jeep_lights() -> void:
	for side in [-1.0, 1.0]:
		_add_cyl(0.11, 0.11, 0.06, Vector3(side * 0.56, 0.96, 1.60), _mat(Color(1.0, 0.98, 0.85), 0.0, 0.1, 2.0), Vector3(90, 0, 0), 12)
		_add_box(Vector3(0.18, 0.09, 0.05), Vector3(side * 0.66, 0.84, -1.64), _mat(Color(0.95, 0.1, 0.1), 0.1, 0.2, 1.4))
		var light := SpotLight3D.new()
		light.position = Vector3(side * 0.56, 0.96, 1.65)
		light.rotation_degrees = Vector3(0, 180, 0)
		light.spot_range = 32.0
		light.light_energy = 0.0
		light.light_color = Color(1.0, 0.95, 0.8)
		add_child(light)
		_headlights.append(light)

# ---------- MOTORCYCLE ----------

func _build_motorcycle_body() -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.1, 1.9)
	collision.shape = box
	collision.position = Vector3(0, 0.6, 0)
	add_child(collision)

	var body_col := _mat(Color(0.75, 0.08, 0.08), 0.35, 0.3)
	var dark := _mat(Color(0.08, 0.08, 0.09), 0.3, 0.6)
	var chrome := _mat(Color(0.85, 0.87, 0.9), 0.9, 0.15)

	_add_box(Vector3(0.28, 0.22, 1.35), Vector3(0, 0.62, -0.05), body_col)
	_add_box(Vector3(0.22, 0.30, 0.34), Vector3(0, 0.46, 0.55), dark)
	_add_box(Vector3(0.30, 0.10, 0.46), Vector3(0, 0.80, -0.58), dark)
	_add_cyl(0.02, 0.02, 0.5, Vector3(0, 0.95, 0.55), chrome, Vector3(70, 0, 0), 8)
	_add_box(Vector3(0.42, 0.04, 0.05), Vector3(0, 1.12, 0.62), dark)
	_add_cyl(0.05, 0.05, 0.6, Vector3(0, 0.45, -0.85), dark, Vector3(90, 0, 0), 8)

	camera_mount = Node3D.new()
	camera_mount.name = "CameraMount"
	camera_mount.position = Vector3(0, 1.55, -0.15)
	camera_mount.rotation_degrees = Vector3(0, 180, 0)
	add_child(camera_mount)

	exit_point = Node3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = Vector3(0.9, 0.4, 0)
	add_child(exit_point)

func _build_motorcycle_wheels() -> void:
	var front := VehicleWheel3D.new()
	front.position = Vector3(0, 0.33, 0.78)
	front.wheel_radius = 0.33
	front.use_as_steering = true
	front.suspension_stiffness = 36.0
	front.suspension_travel = 0.2
	add_child(front)
	_build_wheel_visual(front.position, true, 0.33, Color(0.8, 0.1, 0.1))

	var rear := VehicleWheel3D.new()
	rear.position = Vector3(0, 0.33, -0.68)
	rear.wheel_radius = 0.33
	rear.use_as_traction = true
	rear.suspension_stiffness = 36.0
	rear.suspension_travel = 0.2
	add_child(rear)
	_build_wheel_visual(rear.position, false, 0.33, Color(0.8, 0.1, 0.1))

func _build_motorcycle_lights() -> void:
	_add_cyl(0.09, 0.09, 0.06, Vector3(0, 0.78, 0.92), _mat(Color(1.0, 0.98, 0.85), 0.0, 0.1, 2.0), Vector3(90, 0, 0), 12)
	_add_box(Vector3(0.1, 0.06, 0.04), Vector3(0, 0.80, -0.92), _mat(Color(0.95, 0.1, 0.1), 0.1, 0.2, 1.4))
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0.80, 1.0)
	spot.rotation_degrees = Vector3(0, 180, 0)
	spot.spot_range = 24.0
	spot.light_energy = 0.0
	spot.light_color = Color(1.0, 0.95, 0.8)
	add_child(spot)
	_headlights.append(spot)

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

	_add_box(Vector3(1.5, 0.6, 4.0), Vector3(0, 0.25, 0), hull_col)
	_add_box(Vector3(1.0, 0.65, 0.9), Vector3(0, 0.1, 1.6), hull_col, Vector3(-20, 0, 0))
	_add_box(Vector3(1.4, 0.08, 3.8), Vector3(0, 0.56, 0), deck_col)
	_add_box(Vector3(0.9, 0.5, 0.9), Vector3(0, 0.85, -0.6), deck_col)
	_add_box(Vector3(0.7, 0.3, 0.05), Vector3(0, 0.95, -0.15), glass)
	_add_cyl(0.18, 0.22, 0.4, Vector3(0, 0.25, -2.0), dark, Vector3(90, 0, 0), 10)

	camera_mount = Node3D.new()
	camera_mount.name = "CameraMount"
	camera_mount.position = Vector3(0, 1.5, -0.6)
	camera_mount.rotation_degrees = Vector3(0, 180, 0)
	add_child(camera_mount)

	exit_point = Node3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = Vector3(1.0, 0.6, 0)
	add_child(exit_point)

func _build_boat_lights() -> void:
	_add_cyl(0.06, 0.06, 0.3, Vector3(0, 1.1, -0.6), _mat(Color(1.0, 1.0, 1.0), 0, 0.3, 1.0), Vector3.ZERO, 8)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 0.6, 1.9)
	spot.rotation_degrees = Vector3(0, 180, 0)
	spot.spot_range = 26.0
	spot.light_energy = 0.0
	spot.light_color = Color(1.0, 0.95, 0.85)
	add_child(spot)
	_headlights.append(spot)

# ---------- SHARED WHEEL VISUAL & PHYSICS ----------

func _build_wheel_visual(pos: Vector3, is_steer: bool, radius: float, rim_color: Color) -> void:
	var steer_pivot := Node3D.new()
	steer_pivot.position = pos
	add_child(steer_pivot)
	if is_steer:
		_steer_pivots.append(steer_pivot)

	var wheel_spin := Node3D.new()
	steer_pivot.add_child(wheel_spin)
	_wheel_visuals.append({"node": wheel_spin, "radius": radius})

	var tire := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = radius
	tcyl.bottom_radius = radius
	tcyl.height = 0.24
	tcyl.radial_segments = 16
	tire.mesh = tcyl
	tire.rotation_degrees = Vector3(0, 0, 90)
	tire.material_override = _mat(Color(0.06, 0.06, 0.07), 0.05, 0.85)
	wheel_spin.add_child(tire)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = radius * 0.58
	rcyl.bottom_radius = radius * 0.58
	rcyl.height = 0.26
	rcyl.radial_segments = 12
	rim.mesh = rcyl
	rim.rotation_degrees = Vector3(0, 0, 90)
	rim.material_override = _mat(rim_color, 0.65, 0.28)
	wheel_spin.add_child(rim)

	var hub := MeshInstance3D.new()
	var hcyl := CylinderMesh.new()
	hcyl.top_radius = radius * 0.24
	hcyl.bottom_radius = radius * 0.24
	hcyl.height = 0.28
	hcyl.radial_segments = 8
	hub.mesh = hcyl
	hub.rotation_degrees = Vector3(0, 0, 90)
	hub.material_override = _mat(Color(0.2, 0.2, 0.22), 0.8, 0.25)
	wheel_spin.add_child(hub)

func _snap_to_ground() -> void:
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm:
		await get_tree().physics_frame
		await get_tree().physics_frame
		global_position = gm.get_safe_spawn_position(global_position.x, global_position.z, true) + Vector3(0, 0.35, 0)

func _physics_process(delta: float) -> void:
	var forward_speed := linear_velocity.dot(global_transform.basis.z)
	for w in _wheel_visuals:
		var node: Node3D = w["node"]
		var rad: float = w["radius"]
		node.rotate_x(forward_speed * delta / max(rad, 0.1))

	for sp in _steer_pivots:
		sp.rotation.y = steering

	if vehicle_variant == "boat":
		_physics_process_boat(delta)
		return

	if not driver or not is_instance_valid(driver):
		driver = null
		engine_force = 0.0
		brake = brake_power
		_engine_audio.stop_continuous()
		return

	var touch := Vector2.ZERO
	var tm = driver.get("_touch_move")
	if tm is Vector2:
		touch = tm

	var throttle := (Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) - touch.y
	var steer_input := (Input.get_action_strength("move_left") - Input.get_action_strength("move_right")) - touch.x

	var touch_brake: bool = driver.get("brake_held") == true

	engine_force = clamp(throttle, -1.0, 1.0) * engine_power
	steering = clamp(steer_input * max_steer, -max_steer, max_steer)
	brake = brake_power if (Input.is_action_pressed("jump") or touch_brake) else 0.0

	var speed := linear_velocity.length()
	_engine_audio.start_continuous(60.0 + speed * 4.0, 0.1 + min(speed * 0.008, 0.12), true)

	if Input.is_action_just_pressed("use_medkit"):
		honk()

func honk() -> void:
	_horn_audio.burst(500.0, 0.25, 0.4, false)

func _physics_process_boat(delta: float) -> void:
	global_position.y = move_toward(global_position.y, WATER_LEVEL, 2.0 * delta)
	linear_velocity.y = 0.0

	if not driver or not is_instance_valid(driver):
		driver = null
		linear_velocity.x = move_toward(linear_velocity.x, 0.0, 4.0 * delta)
		linear_velocity.z = move_toward(linear_velocity.z, 0.0, 4.0 * delta)
		angular_velocity.y = move_toward(angular_velocity.y, 0.0, 4.0 * delta)
		_engine_audio.stop_continuous()
		return

	var touch := Vector2.ZERO
	var tm = driver.get("_touch_move")
	if tm is Vector2:
		touch = tm

	var throttle := (Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) - touch.y
	var steer_input := (Input.get_action_strength("move_left") - Input.get_action_strength("move_right")) - touch.x

	var fwd := -global_transform.basis.z
	var target_speed := throttle * BOAT_MAX_SPEED
	var cur_fwd_speed: float = linear_velocity.dot(fwd)
	linear_velocity += fwd * (target_speed - cur_fwd_speed) * 2.0 * delta
	linear_velocity = linear_velocity.limit_length(BOAT_MAX_SPEED)

	var turn_rate: float = clamp(linear_velocity.length() / 4.0, 0.2, 1.0)
	angular_velocity.y = -steer_input * 1.6 * turn_rate

	var speed := linear_velocity.length()
	_engine_audio.start_continuous(50.0 + speed * 6.0, 0.12 + min(speed * 0.01, 0.15), true)

func enter(player: Node3D) -> void:
	if driver:
		return
	driver = player
	for light in _headlights:
		light.light_energy = 3.5
	player.enter_vehicle(self, camera_mount)

func request_exit() -> void:
	_exit_vehicle()

func _exit_vehicle() -> void:
	if not driver or not is_instance_valid(driver):
		driver = null
		return
	var p := driver
	driver = null
	for light in _headlights:
		light.light_energy = 0.0
	p.exit_vehicle(exit_point.global_position)
