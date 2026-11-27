extends RigidBody3D
class_name Grenade

const FUSE_TIME := 2.4
const FRAG_RADIUS := 6.0
const FRAG_DAMAGE := 85.0
const SMOKE_RADIUS := 5.0
const SMOKE_DURATION := 9.0
const FLASH_RADIUS := 9.0
const SMOKE_COLLISION_LAYER := 1 << 9

@export var grenade_type: String = "frag"
var thrower: Node = null

var _fuse: float = FUSE_TIME
var _mesh: MeshInstance3D
var _bounce_cd: float = 0.0

static func spawn(parent: Node, g_type: String, from_pos: Vector3, vel: Vector3, thrower_node: Node, fuse_sec: float = FUSE_TIME) -> Grenade:
	var g := Grenade.new()
	g.grenade_type = g_type
	g.thrower = thrower_node
	g._fuse = clampf(fuse_sec, 0.08, FUSE_TIME)
	parent.add_child(g)
	g.global_position = from_pos
	g.linear_velocity = vel
	return g

func _ready() -> void:
	add_to_group("grenade")
	gravity_scale = 1.0
	collision_layer = 1
	collision_mask = 1
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.12
	shape.shape = sphere
	add_child(shape)

	_mesh = MeshInstance3D.new()
	var smesh := SphereMesh.new()
	smesh.radius = 0.12
	smesh.height = 0.24
	_mesh.mesh = smesh
	var mat := StandardMaterial3D.new()
	match grenade_type:
		"smoke":
			mat.albedo_color = Color(0.8, 0.8, 0.8)
		"flashbang":
			mat.albedo_color = Color(0.9, 0.85, 0.2)
		_:
			mat.albedo_color = Color(0.15, 0.4, 0.1)
	_mesh.material_override = mat
	add_child(_mesh)

func _on_body_entered(_body: Node) -> void:
	if _bounce_cd > 0.0 or linear_velocity.length() < 2.2:
		return
	_bounce_cd = 0.14
	var scene_root := _get_scene_root()
	if scene_root:
		var sfx := AudioSynth.spawn(scene_root)
		sfx.global_position = global_position
		sfx.play_clink()
		var t := get_tree().create_timer(0.18)
		t.timeout.connect(func():
			if is_instance_valid(sfx):
				sfx.queue_free()
		)

func _physics_process(delta: float) -> void:
	_bounce_cd = maxf(0.0, _bounce_cd - delta)
	_fuse -= delta
	if _mesh:
		_mesh.rotate_x(delta * 6.0)
	if _fuse <= 0.0:
		_detonate()

func _get_scene_root() -> Node:
	if get_tree().current_scene:
		return get_tree().current_scene
	if get_parent():
		return get_parent()
	return null

func _detonate() -> void:
	match grenade_type:
		"smoke":
			_spawn_smoke()
		"flashbang":
			_flash_nearby()
		_:
			_explode_frag()
	queue_free()

func _explode_frag() -> void:
	var scene_root := _get_scene_root()
	if scene_root:
		var sfx := AudioSynth.spawn(scene_root)
		sfx.global_position = global_position
		sfx.play_impact(1.0)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.5, 0.1)
		light.light_energy = 8.0
		light.omni_range = FRAG_RADIUS * 1.8
		scene_root.add_child(light)
		light.global_position = global_position
		var flash_vis := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = FRAG_RADIUS * 0.55
		sph.height = FRAG_RADIUS * 1.1
		flash_vis.mesh = sph
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.45, 0.1, 0.45)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.35, 0.05)
		fmat.emission_energy_multiplier = 2.0
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		flash_vis.material_override = fmat
		scene_root.add_child(flash_vis)
		flash_vis.global_position = global_position
		var t := get_tree().create_timer(0.25)
		t.timeout.connect(func():
			if is_instance_valid(light):
				light.queue_free()
			if is_instance_valid(flash_vis):
				flash_vis.queue_free()
			if is_instance_valid(sfx):
				sfx.queue_free()
		)

	var combatants := get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("bot")
	for c in combatants:
		if not is_instance_valid(c):
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d <= FRAG_RADIUS and c.has_method("take_damage"):
			var falloff: float = clamp(1.0 - d / FRAG_RADIUS, 0.0, 1.0)
			c.take_damage(FRAG_DAMAGE * falloff, thrower)

func _spawn_smoke() -> void:
	var scene_root := _get_scene_root()
	if not scene_root:
		return

	var vis := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = SMOKE_RADIUS
	sph.height = SMOKE_RADIUS * 2.0
	vis.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.85, 0.85, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vis.material_override = mat
	scene_root.add_child(vis)
	vis.global_position = global_position

	# Blocks line-of-sight raycasts without obstructing character movement:
	# collision_layer 10 is excluded from Player/BotAI collision_mask.
	var blocker := StaticBody3D.new()
	blocker.collision_layer = SMOKE_COLLISION_LAYER
	blocker.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = SMOKE_RADIUS
	shape.shape = sphere
	blocker.add_child(shape)
	scene_root.add_child(blocker)
	blocker.global_position = global_position

	var t := get_tree().create_timer(SMOKE_DURATION)
	t.timeout.connect(func():
		if is_instance_valid(vis):
			vis.queue_free()
		if is_instance_valid(blocker):
			blocker.queue_free()
	)

func _flash_nearby() -> void:
	for c in get_tree().get_nodes_in_group("player"):
		if not is_instance_valid(c):
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d <= FLASH_RADIUS and c.has_method("apply_flashbang"):
			var intensity: float = clamp(1.0 - d / FLASH_RADIUS, 0.0, 1.0)
			c.apply_flashbang(intensity)
