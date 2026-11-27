extends StaticBody3D
class_name LootCrate

var loot_type: String = "medkit"
var _spin_speed: float = 1.2
var _bob_phase: float = 0.0
var _base_y: float = 0.0

const COLOR_BY_TYPE := {
	"assault_rifle": Color(0.9, 0.7, 0.1),
	"sniper": Color(0.9, 0.2, 0.2),
	"shotgun": Color(0.6, 0.3, 0.9),
	"medkit": Color(0.1, 0.9, 0.3),
	"armor1": Color(0.6, 0.6, 0.6),
	"armor2": Color(0.3, 0.6, 0.9),
	"armor3": Color(0.9, 0.8, 0.1)
}

func setup(type: String) -> void:
	loot_type = type
	add_to_group("loot_crate")
	_base_y = position.y
	_bob_phase = randf_range(0, TAU)

	var col: Color = COLOR_BY_TYPE.get(type, Color(0.8, 0.6, 0.1))

	# Plain MeshInstance3D + emissive material instead of CSGBox3D/OmniLight3D:
	# with 50+ crates on screen, per-crate CSG rebuilds and real-time point lights
	# are a major mobile GPU/CPU cost for a purely cosmetic glow effect.
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.8, 0.8, 0.8)
	mesh.mesh = box_mesh
	mesh.position = Vector3(0, 0.4, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	mesh.material_override = mat
	add_child(mesh)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(0.8, 0.8, 0.8)
	shape.shape = box_shape
	shape.position = Vector3(0, 0.4, 0)
	add_child(shape)

func _process(delta: float) -> void:
	_bob_phase += delta * 2.0
	position.y = _base_y + 0.4 + sin(_bob_phase) * 0.1
	rotate_y(_spin_speed * delta)
