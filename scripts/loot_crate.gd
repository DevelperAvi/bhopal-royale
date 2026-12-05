extends StaticBody3D
class_name LootCrate

var loot_type: String = "medkit"
var extra_loot: Array = []
var _spin_speed: float = 1.2
var _bob_phase: float = 0.0
var _base_y: float = 0.0
var _smoke_col: MeshInstance3D = null
var _static_item := false

const COLOR_BY_TYPE := {
	"assault_rifle": Color(0.9, 0.7, 0.1),
	"sniper": Color(0.9, 0.2, 0.2),
	"shotgun": Color(0.6, 0.3, 0.9),
	"smg": Color(0.9, 0.55, 0.15),
	"dmr": Color(0.85, 0.35, 0.2),
	"lmg": Color(0.95, 0.65, 0.1),
	"medkit": Color(0.1, 0.9, 0.3),
	"bandage": Color(0.25, 0.95, 0.55),
	"energy_drink": Color(0.15, 0.85, 1.0),
	"painkiller": Color(1.0, 0.55, 0.15),
	"armor1": Color(0.6, 0.6, 0.6),
	"armor2": Color(0.3, 0.6, 0.9),
	"armor3": Color(0.9, 0.8, 0.1),
	"suppressor": Color(0.22, 0.22, 0.26),
	"red_dot": Color(0.95, 0.15, 0.15),
	"quickdraw_mag": Color(0.35, 0.78, 0.35),
	"airdrop": Color(0.85, 0.14, 0.12),
	"death_crate": Color(0.42, 0.34, 0.20)
}

func setup(type: String, extras: Array = []) -> void:
	loot_type = type
	extra_loot = extras.duplicate()
	add_to_group("loot_crate")
	_base_y = position.y
	_bob_phase = randf_range(0, TAU)

	var col: Color = COLOR_BY_TYPE.get(type, Color(0.8, 0.6, 0.1))

	if type == "airdrop":
		add_to_group("airdrop")
		_spin_speed = 0.0
		var body := MeshInstance3D.new()
		var bbox := BoxMesh.new()
		bbox.size = Vector3(1.25, 1.05, 1.25)
		body.mesh = bbox
		body.position = Vector3(0, 0.52, 0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.80, 0.14, 0.12)
		bmat.metallic = 0.35
		bmat.roughness = 0.45
		body.material_override = bmat
		add_child(body)

		var tarp := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(1.30, 0.26, 1.30)
		tarp.mesh = tbox
		tarp.position = Vector3(0, 1.06, 0)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.12, 0.28, 0.72)
		tmat.roughness = 0.7
		tarp.material_override = tmat
		add_child(tarp)

		# Tall PUBG red flare smoke beacon visible across the map
		_smoke_col = MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.65
		scyl.bottom_radius = 0.25
		scyl.height = 42.0
		scyl.radial_segments = 10
		_smoke_col.mesh = scyl
		_smoke_col.position = Vector3(0, 22.0, 0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(1.0, 0.22, 0.14, 0.32)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.2, 0.1)
		smat.emission_energy_multiplier = 0.9
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_smoke_col.material_override = smat
		add_child(_smoke_col)
	elif type == "death_crate":
		_spin_speed = 0.0
		set_process(false)
		var box_mi := MeshInstance3D.new()
		var dbox := BoxMesh.new()
		dbox.size = Vector3(0.90, 0.48, 0.58)
		box_mi.mesh = dbox
		box_mi.position = Vector3(0, 0.24, 0)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.42, 0.32, 0.18)
		dmat.roughness = 0.8
		box_mi.material_override = dmat
		add_child(box_mi)

		var trim := MeshInstance3D.new()
		var tmesh := BoxMesh.new()
		tmesh.size = Vector3(0.94, 0.08, 0.62)
		trim.mesh = tmesh
		trim.position = Vector3(0, 0.44, 0)
		var tr_mat := StandardMaterial3D.new()
		tr_mat.albedo_color = Color(0.9, 0.72, 0.2)
		tr_mat.emission_enabled = true
		tr_mat.emission = Color(0.9, 0.7, 0.15)
		tr_mat.emission_energy_multiplier = 0.8
		trim.material_override = tr_mat
		add_child(trim)
	else:
		# Real item model lying on the ground (no float / spin), with a soft
		# tier-coloured ring so it still reads from a distance.
		_static_item = true
		var model := LootModels.build(type)
		model.rotation.y = randf_range(0.0, TAU)
		# Readable size: small items (cans, pills, attachments) were 10-15 cm
		# dots on big floors; guns and vests a touch larger too.
		var big: bool = type in ["assault_rifle", "sniper", "shotgun", "smg", "dmr", "lmg", "armor1", "armor2", "armor3"]
		model.scale = Vector3.ONE * (1.15 if big else 1.7)
		add_child(model)
		# Mobile draw-call budget: small items cast no shadow and are not drawn
		# beyond 60 m (80 pickups x several surfaces added ~300 draws).
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).visibility_range_end = 80.0
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.50
		tm.rings = 24
		tm.ring_segments = 4
		ring.mesh = tm
		ring.scale = Vector3(1, 0.05, 1)
		ring.position = Vector3(0, 0.01, 0)
		var rmat := StandardMaterial3D.new()
		var tc: Color = LootModels.tier_color(type)
		rmat.albedo_color = Color(tc.r, tc.g, tc.b, 0.85)
		rmat.emission_enabled = true
		rmat.emission = tc
		rmat.emission_energy_multiplier = 1.2
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visibility_range_end = 80.0
		add_child(ring)
		# Soft light column so loot can be spotted from across a street.
		var beam := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.02
		bc.bottom_radius = 0.16
		bc.height = 1.6
		bc.radial_segments = 8
		bc.rings = 1
		bc.cap_top = false
		bc.cap_bottom = false
		beam.mesh = bc
		beam.position = Vector3(0, 0.8, 0)
		var bmat2 := StandardMaterial3D.new()
		bmat2.albedo_color = Color(tc.r, tc.g, tc.b, 0.22)
		bmat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat2.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bmat2
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visibility_range_end = 80.0
		add_child(beam)
		set_process(false)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.25, 1.05, 1.25) if type == "airdrop" else (Vector3(0.90, 0.50, 0.60) if type == "death_crate" else Vector3(0.7, 0.25, 0.7))
	shape.shape = box_shape
	shape.position = Vector3(0, box_shape.size.y * 0.5, 0)
	add_child(shape)

func _process(delta: float) -> void:
	_process_impl(delta)

func _process_impl(delta: float) -> void:
	if _static_item:
		return
	if loot_type == "airdrop" or loot_type == "death_crate":
		if _smoke_col:
			_bob_phase += delta * 2.0
			_smoke_col.rotation.y += delta * 0.4
		return
	_bob_phase += delta * 2.0
	position.y = _base_y + 0.4 + sin(_bob_phase) * 0.1
	rotate_y(_spin_speed * delta)
