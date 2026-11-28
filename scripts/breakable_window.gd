extends StaticBody3D
class_name BreakableWindow

# Glass pane in an EnterableBuildings window opening. Blocks movement until
# broken. Breaks when shot (bullets call take_damage on what they hit) or
# when a player vaults through it; plays a shatter sound and throws shards.

const THICKNESS := 0.06
const VAULT_TIME := 0.45

static var _glass_mat: StandardMaterial3D = null
static var _shard_mat: StandardMaterial3D = null

var size: Vector2 = Vector2(1.4, 1.2)
var normal_local: Vector3 = Vector3(0, 0, 1) # outward, in the building frame
var broken: bool = false
var _mesh: MeshInstance3D = null
var _shape: CollisionShape3D = null

func setup(pane_size: Vector2, outward: Vector3) -> void:
	size = pane_size
	normal_local = outward

func _ready() -> void:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.albedo_color = Color(0.62, 0.80, 0.90, 0.32)
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.roughness = 0.04
		_glass_mat.metallic_specular = 0.9
		_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shard_mat = _glass_mat.duplicate()
		_shard_mat.albedo_color = Color(0.75, 0.88, 0.95, 0.7)
	# Panes in side walls face ±X: turn the box so its thin axis follows the normal.
	if absf(normal_local.x) > 0.5:
		rotation.y = PI * 0.5
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, THICKNESS)
	_shape.shape = box
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	_mesh.mesh = qm
	_mesh.material_override = _glass_mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.visibility_range_end = 55.0 # transparent draws are costly on mobile
	add_child(_mesh)

# World-space outward normal of the window.
func outward_world() -> Vector3:
	var p: Node3D = get_parent()
	return (p.global_transform.basis * normal_local).normalized() if p else Vector3.FORWARD

# Bullets/explosions call this on whatever they hit.
func take_damage(_amount: float, _attacker: Node = null, _is_headshot: bool = false) -> void:
	shatter()

func shatter() -> void:
	if broken:
		return
	broken = true
	_shape.set_deferred("disabled", true)
	_mesh.visible = false
	_spawn_shards()
	var s := AudioSynth.spawn(self)
	# Bright noise crack followed by a high tinkle.
	s.burst(3200.0, 0.28, 0.42, true)
	get_tree().create_timer(0.12).timeout.connect(func():
		if is_instance_valid(s):
			s.burst(5200.0, 0.22, 0.22, false)
	)
	get_tree().create_timer(1.2).timeout.connect(s.queue_free)

func _spawn_shards() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 26
	p.lifetime = 1.1
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(size.x * 0.5, size.y * 0.5, 0.02)
	p.direction = Vector3(0, 0.3, 1)
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.8, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var shard := BoxMesh.new()
	shard.size = Vector3(0.09, 0.07, 0.01)
	shard.material = _shard_mat
	p.mesh = shard
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

# Breaks the glass if needed and carries the player over the sill to the
# other side in a short hop (PUBG-style vault). Returns false if blocked.
func vault(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	shatter()
	var n := outward_world()
	var centre: Vector3 = global_position
	var side: float = signf((player.global_position - centre).dot(n))
	if side == 0.0:
		side = 1.0
	# Pane centre sits 1.6 m above the shell base; interior floor top is +0.01.
	var floor_y: float = centre.y - 1.6 + 0.01
	var start: Vector3 = player.global_position
	var end_pos: Vector3 = Vector3(centre.x, floor_y + 0.1, centre.z) - n * side * 1.0
	var peak_y: float = centre.y - size.y * 0.5 + 0.45 # just over the sill
	# Freeze the controller during the hop so move_and_slide doesn't fight it.
	player.set_physics_process(false)
	if "velocity" in player:
		player.velocity = Vector3.ZERO
	var tw := player.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(player):
			return
		var p := start.lerp(end_pos, t)
		var arc := sin(t * PI)
		p.y = lerpf(start.y, end_pos.y, t) + maxf(0.0, peak_y - lerpf(start.y, end_pos.y, t)) * arc + arc * 0.25
		player.global_position = p
	, 0.0, 1.0, VAULT_TIME).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		if is_instance_valid(player):
			player.set_physics_process(true)
	)
	return true
