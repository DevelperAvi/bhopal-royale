extends Node3D
class_name BhopalMap

@export var map_size: float = 1000.0

var _pal: Dictionary = {}

static var _palette_cache: Dictionary = {}

# Cached: generating the procedural textures is slow and was repeated for
# every caller (ground, map enhancement, enterable buildings).
static func create_architecture_palette() -> Dictionary:
	if not _palette_cache.is_empty():
		return _palette_cache
	var facade_mats: Array = []
	var roof_mats: Array = []
	var prop_mats: Dictionary = {}

	# 4 distinct Bhopal architectural palettes with procedural triplanar window grids
	var specs := [
		# 0: Old Bhopal Heritage Sandstone & Arched Windows
		{"wall": Color(0.91, 0.83, 0.69), "trim": Color(0.76, 0.56, 0.40), "win": Color(0.16, 0.22, 0.28), "lit": Color(0.95, 0.80, 0.45), "rough": 0.78, "metal": 0.05},
		# 1: Warm Terracotta & Ochre Residential
		{"wall": Color(0.84, 0.55, 0.39), "trim": Color(0.93, 0.88, 0.78), "win": Color(0.18, 0.24, 0.30), "lit": Color(0.96, 0.84, 0.52), "rough": 0.75, "metal": 0.05},
		# 2: MP Nagar Modern Commercial Concrete & Teal Glass
		{"wall": Color(0.78, 0.81, 0.84), "trim": Color(0.45, 0.50, 0.56), "win": Color(0.14, 0.36, 0.48), "lit": Color(0.55, 0.85, 0.96), "rough": 0.48, "metal": 0.20},
		# 3: Lakeside Lime-Cream Villa & Shutter Accents
		{"wall": Color(0.92, 0.91, 0.86), "trim": Color(0.28, 0.52, 0.44), "win": Color(0.16, 0.25, 0.27), "lit": Color(0.95, 0.82, 0.48), "rough": 0.72, "metal": 0.06}
	]

	# Old Bhopal facades baked by tools/make_facades.gd (arched windows,
	# shutters, balconies, cornices, weathering). 256 px = 12.5 m = 4 storeys.
	# Shader: facade on walls (storeys aligned to the ground), concrete roofs.
	var facade_shader: Shader = load("res://assets/shaders/facade.gdshader") if ResourceLoader.exists("res://assets/shaders/facade.gdshader") else null
	for idx in range(4):
		var fpath := "res://assets/textures/facade_oldcity_%d.png" % idx
		if not ResourceLoader.exists(fpath) or facade_shader == null:
			break
		var fmat := ShaderMaterial.new()
		fmat.shader = facade_shader
		fmat.set_shader_parameter("facade", load(fpath) as Texture2D)
		fmat.set_shader_parameter("roof_color", [Color(0.58, 0.56, 0.52), Color(0.62, 0.55, 0.48), Color(0.55, 0.55, 0.53), Color(0.60, 0.52, 0.44)][idx])
		facade_mats.append(fmat)

	for idx in range(specs.size() if facade_mats.is_empty() else 0):
		var s: Dictionary = specs[idx]
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var grain: float = sin(float(x) * 0.7) * cos(float(y) * 0.7) * 0.025
				var col: Color = s["wall"]
				col = Color(clamp(col.r + grain, 0, 1), clamp(col.g + grain, 0, 1), clamp(col.b + grain, 0, 1))
				var fy := y % 32
				var fx := x % 32
				if fy < 4:
					col = s["trim"]
				elif fx >= 7 and fx <= 24 and fy >= 8 and fy <= 24:
					if fx == 7 or fx == 24 or fy == 8 or fy == 24 or fx == 15:
						col = s["trim"].darkened(0.22)
					else:
						var cell_hash := ((x / 32) * 7 + (y / 32) * 13 + idx * 5) % 5
						col = s["lit"] if cell_hash == 0 else s["win"]
				img.set_pixel(x, y, col)
		img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = float(s["rough"])
		mat.metallic = float(s["metal"])
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
		facade_mats.append(mat)

	var roof_cols := [Color(0.56, 0.54, 0.50), Color(0.64, 0.40, 0.30), Color(0.42, 0.44, 0.46)]
	for rcol in roof_cols:
		var rimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			for x in range(64):
				var n: float = sin(float(x) * 0.9 + float(y) * 0.5) * 0.03
				var c: Color = rcol
				if x % 16 == 0 or y % 16 == 0:
					c = rcol.darkened(0.10)
				rimg.set_pixel(x, y, Color(clamp(c.r + n, 0, 1), clamp(c.g + n, 0, 1), clamp(c.b + n, 0, 1)))
		rimg.generate_mipmaps()
		var rtex := ImageTexture.create_from_image(rimg)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = rtex
		rmat.roughness = 0.88
		rmat.uv1_triplanar = true
		rmat.uv1_world_triplanar = true
		rmat.uv1_scale = Vector3(0.12, 0.12, 0.12)
		roof_mats.append(rmat)

	# Park/vegetation patches: lush seamless noise (the old sin*cos pattern
	# read as a bright checkerboard from a distance).
	var vnoise := FastNoiseLite.new()
	vnoise.seed = 1203
	vnoise.frequency = 0.05
	vnoise.fractal_octaves = 3
	var vimg := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var veg_dark := Color(0.17, 0.33, 0.13)
	var veg_light := Color(0.30, 0.46, 0.18)
	for y in range(128):
		for x in range(128):
			var vx := float(x) / 128.0 * TAU
			var vy := float(y) / 128.0 * TAU
			var vn := vnoise.get_noise_3d(cos(vx) * 18.0, sin(vx) * 18.0, cos(vy) * 18.0 + sin(vy) * 6.0) * 0.5 + 0.5
			vimg.set_pixel(x, y, veg_dark.lerp(veg_light, clampf(vn * 1.5 - 0.2, 0.0, 1.0)))
	vimg.generate_mipmaps()
	var veg_mat := StandardMaterial3D.new()
	veg_mat.albedo_texture = ImageTexture.create_from_image(vimg)
	veg_mat.roughness = 0.95
	veg_mat.uv1_triplanar = true
	veg_mat.uv1_world_triplanar = true
	veg_mat.uv1_scale = Vector3(0.05, 0.05, 0.05)

	# Old Bhopal ground: dusty murram earth and worn paving with patches of dry
	# grass (real parks are separate green OSM layers), plus fine grain.
	var gnoise := FastNoiseLite.new()
	gnoise.seed = 4471
	gnoise.frequency = 0.035
	gnoise.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.seed = 991
	fine.frequency = 0.35
	var gimg := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var grass_a := Color(0.55, 0.49, 0.39) # dust
	var grass_b := Color(0.49, 0.44, 0.36) # worn paving
	var earth := Color(0.40, 0.44, 0.26)   # dry grass patches
	for y in range(128):
		for x in range(128):
			# 4D-torus sampling makes the 128px tile seamless.
			var ax := float(x) / 128.0 * TAU
			var ay := float(y) / 128.0 * TAU
			var n := gnoise.get_noise_3d(cos(ax) * 20.0, sin(ax) * 20.0, cos(ay) * 20.0 + sin(ay) * 7.0) * 0.5 + 0.5
			var f := fine.get_noise_2d(float(x), float(y)) * 0.06
			var c: Color = grass_a.lerp(grass_b, clampf(n * 1.6, 0.0, 1.0))
			c = c.lerp(earth, smoothstep(0.55, 0.78, n))
			gimg.set_pixel(x, y, Color(clampf(c.r + f, 0, 1), clampf(c.g + f, 0, 1), clampf(c.b + f * 0.6, 0, 1)))
	gimg.generate_mipmaps()
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_texture = ImageTexture.create_from_image(gimg)
	ground_mat.roughness = 0.96
	ground_mat.uv1_triplanar = true
	ground_mat.uv1_world_triplanar = true
	ground_mat.uv1_scale = Vector3(0.04, 0.04, 0.04)

	var tank := StandardMaterial3D.new()
	tank.albedo_color = Color(0.10, 0.11, 0.13)
	tank.roughness = 0.4
	prop_mats["tank"] = tank

	var hvac := StandardMaterial3D.new()
	hvac.albedo_color = Color(0.68, 0.70, 0.72)
	hvac.metallic = 0.35
	hvac.roughness = 0.5
	prop_mats["hvac"] = hvac

	var dome := StandardMaterial3D.new()
	dome.albedo_color = Color(0.95, 0.91, 0.82)
	dome.roughness = 0.65
	prop_mats["dome"] = dome

	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.90, 0.74, 0.22)
	gold.metallic = 0.85
	gold.roughness = 0.25
	prop_mats["gold"] = gold

	_palette_cache = {
		"facade": facade_mats,
		"roof": roof_mats,
		"veg": veg_mat,
		"ground": ground_mat,
		"props": prop_mats
	}
	return _palette_cache

static func create_ground_material() -> Material:
	if ResourceLoader.exists("res://assets/shaders/ground_bhopal.gdshader"):
		var sh: Shader = load("res://assets/shaders/ground_bhopal.gdshader")
		if sh:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			return sm
	return create_architecture_palette()["ground"]

static func enhance_real_map(map_root: Node3D, space_state: PhysicsDirectSpaceState3D, max_props: int = 120, max_hero: int = 8) -> void:
	var pal := create_architecture_palette()
	var facade_mats: Array = pal["facade"]
	var roof_mats: Array = pal["roof"]
	var veg_mat: Material = pal["veg"]
	var prop_mats: Dictionary = pal["props"]

	var hero_rng := RandomNumberGenerator.new()
	hero_rng.seed = 909112
	var hero_count := 0
	var prop_count := 0

	var building_meshes: Array = []
	var queue: Array = [map_root]
	while not queue.is_empty():
		var n: Node = queue.pop_front()
		if n is MeshInstance3D and n.mesh:
			var is_building := false
			for s in range(n.mesh.get_surface_count()):
				var mat: Material = n.mesh.surface_get_material(s)
				var mname: String = mat.resource_name if mat else ""
				if mname == "wall":
					var idx: int = abs(hash(n.name)) % facade_mats.size()
					n.set_surface_override_material(s, facade_mats[idx])
					is_building = true
				elif mname == "roof":
					var ridx: int = abs(hash(n.name + "_r")) % roof_mats.size()
					n.set_surface_override_material(s, roof_mats[ridx])
				elif mname == "vegetation":
					n.set_surface_override_material(s, veg_mat)
			if is_building:
				building_meshes.append(n)
		for child in n.get_children():
			queue.append(child)

	# Add raycast-verified rooftop details (water tanks, HVAC units, heritage chhatri domes)
	var props_root := Node3D.new()
	props_root.name = "RooftopProps"
	map_root.add_child(props_root)

	for b in building_meshes:
		var aabb: AABB = b.mesh.get_aabb()
		if aabb.size.y < 3.2 or aabb.size.x < 4.5 or aabb.size.z < 4.5:
			continue
		var local_top := aabb.position + Vector3(aabb.size.x * 0.5, aabb.size.y, aabb.size.z * 0.5)
		var world_top: Vector3 = b.global_transform * local_top
		var q := PhysicsRayQueryParameters3D.create(world_top + Vector3(0, 2.0, 0), world_top - Vector3(0, 1.0, 0))
		var res := space_state.intersect_ray(q)
		if res.is_empty() or res.position.y < world_top.y - 0.6:
			continue

		var roof_pt: Vector3 = res.position
		var bhash: int = abs(hash(b.name))
		if prop_count < max_props:
			if aabb.size.y >= 13.0 and (bhash % 3 == 0):
				_add_chhatri_dome(props_root, roof_pt, min(aabb.size.x, aabb.size.z) * 0.16, prop_mats)
			elif bhash % 2 == 0:
				_add_water_tank_prop(props_root, roof_pt, prop_mats)
			else:
				_add_hvac_prop(props_root, roof_pt, prop_mats)
			prop_count += 1

		if hero_count < max_hero and bhash % 3 == 0:
			var local_center := aabb.position + Vector3(aabb.size.x * 0.5, 0.0, aabb.size.z * 0.5)
			var world_center: Vector3 = b.global_transform * local_center
			var away := Vector3(hero_rng.randf_range(-1.0, 1.0), 0, hero_rng.randf_range(-1.0, 1.0)).normalized()
			var side_xz: Vector3 = world_center + away * (max(aabb.size.x, aabb.size.z) * 0.5 + 5.0)
			var gq := PhysicsRayQueryParameters3D.create(Vector3(side_xz.x, 250.0, side_xz.z), Vector3(side_xz.x, -20.0, side_xz.z))
			var gres := space_state.intersect_ray(gq)
			if gres:
				_add_hero_interior(props_root, gres.position, Vector2(aabb.size.x, aabb.size.z), hero_rng)
				hero_count += 1

	_scatter_real_map_scenery(props_root, space_state, max_props)

static func _build_room_wall(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	parent.add_child(mesh)
	mesh.position = pos

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cshape := BoxShape3D.new()
	cshape.size = size
	shape.shape = cshape
	body.add_child(shape)
	parent.add_child(body)
	body.position = pos

static func _add_hero_interior(parent: Node3D, ground_pos: Vector3, footprint: Vector2, rng: RandomNumberGenerator) -> void:
	# Adds a freestanding, fully enterable one-room loot structure near a large
	# real-map building (the imported OSM mesh itself cannot be hollowed out).
	var room := Node3D.new()
	room.name = "HeroInterior_%d" % rng.randi()
	parent.add_child(room)
	room.position = ground_pos

	var w: float = clamp(footprint.x * 0.6, 6.0, 11.0)
	var d: float = clamp(footprint.y * 0.6, 6.0, 11.0)
	var h := 3.0

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.70, 0.66, 0.58)
	wall_mat.roughness = 0.85
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.3, 0.28, 0.25)

	var floor_mesh := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(w, 0.2, d)
	floor_mesh.mesh = fbox
	floor_mesh.material_override = floor_mat
	room.add_child(floor_mesh)
	floor_mesh.position = Vector3(0, 0.1, 0)
	var ffoot := StaticBody3D.new()
	var fshape := CollisionShape3D.new()
	var fcol := BoxShape3D.new()
	fcol.size = fbox.size
	fshape.shape = fcol
	ffoot.add_child(fshape)
	room.add_child(ffoot)
	ffoot.position = floor_mesh.position

	_build_room_wall(room, Vector3(w, h, 0.25), Vector3(0, h * 0.5, -d * 0.5), wall_mat)
	_build_room_wall(room, Vector3(0.25, h, d), Vector3(-w * 0.5, h * 0.5, 0), wall_mat)
	_build_room_wall(room, Vector3(0.25, h, d), Vector3(w * 0.5, h * 0.5, 0), wall_mat)

	var door_w := 1.6
	var seg_w: float = (w - door_w) * 0.5
	if seg_w > 0.3:
		_build_room_wall(room, Vector3(seg_w, h, 0.25), Vector3(-(door_w * 0.5 + seg_w * 0.5), h * 0.5, d * 0.5), wall_mat)
		_build_room_wall(room, Vector3(seg_w, h, 0.25), Vector3(door_w * 0.5 + seg_w * 0.5, h * 0.5, d * 0.5), wall_mat)
	_build_room_wall(room, Vector3(door_w, h * 0.22, 0.25), Vector3(0, h - h * 0.11, d * 0.5), wall_mat)

	var roof_mesh := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(w + 0.4, 0.25, d + 0.4)
	roof_mesh.mesh = rbox
	roof_mesh.material_override = wall_mat
	room.add_child(roof_mesh)
	roof_mesh.position = Vector3(0, h + 0.12, 0)

	var crate_script: Script = load("res://scripts/loot_crate.gd")
	for _i in range(rng.randi_range(2, 4)):
		var crate := StaticBody3D.new()
		crate.set_script(crate_script)
		room.add_child(crate)
		crate.position = Vector3(rng.randf_range(-w * 0.3, w * 0.3), 0.2, rng.randf_range(-d * 0.3, d * 0.3))
		crate.setup(GameManager.LOOT_TABLE[rng.randi() % GameManager.LOOT_TABLE.size()])

const PROP_LOD_RANGE := 260.0

static func _add_water_tank_prop(parent: Node3D, pos: Vector3, prop_mats: Dictionary) -> void:
	var stand := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(1.1, 0.35, 1.1)
	stand.mesh = sbox
	stand.position = pos + Vector3(0, 0.175, 0)
	stand.material_override = prop_mats["hvac"]
	stand.visibility_range_end = PROP_LOD_RANGE
	parent.add_child(stand)

	var tank := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.55
	tcyl.bottom_radius = 0.58
	tcyl.height = 1.25
	tcyl.radial_segments = 10
	tank.mesh = tcyl
	tank.position = pos + Vector3(0, 0.95, 0)
	tank.material_override = prop_mats["tank"]
	tank.visibility_range_end = PROP_LOD_RANGE
	parent.add_child(tank)

static func _add_hvac_prop(parent: Node3D, pos: Vector3, prop_mats: Dictionary) -> void:
	var hvac := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(1.6, 0.9, 1.1)
	hvac.mesh = hbox
	hvac.position = pos + Vector3(0, 0.45, 0)
	hvac.material_override = prop_mats["hvac"]
	hvac.visibility_range_end = PROP_LOD_RANGE
	parent.add_child(hvac)

static func _add_chhatri_dome(parent: Node3D, pos: Vector3, rad: float, prop_mats: Dictionary) -> void:
	var r: float = clamp(rad, 1.2, 2.8)
	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = r
	bcyl.bottom_radius = r * 1.05
	bcyl.height = r * 0.9
	bcyl.radial_segments = 12
	base.mesh = bcyl
	base.position = pos + Vector3(0, r * 0.45, 0)
	base.material_override = prop_mats["dome"]
	base.visibility_range_end = PROP_LOD_RANGE + 60.0
	parent.add_child(base)

	var dome := MeshInstance3D.new()
	var dsph := SphereMesh.new()
	dsph.radius = r
	dsph.height = r * 1.8
	dsph.radial_segments = 14
	dsph.rings = 8
	dome.mesh = dsph
	dome.position = pos + Vector3(0, r * 0.9, 0)
	dome.material_override = prop_mats["dome"]
	dome.visibility_range_end = PROP_LOD_RANGE + 60.0
	parent.add_child(dome)

	var finial := MeshInstance3D.new()
	var fcyl := CylinderMesh.new()
	fcyl.top_radius = 0.04
	fcyl.bottom_radius = 0.14
	fcyl.height = r * 0.65
	fcyl.radial_segments = 8
	finial.mesh = fcyl
	finial.position = pos + Vector3(0, r * 1.95, 0)
	finial.material_override = prop_mats["gold"]
	finial.visibility_range_end = PROP_LOD_RANGE
	parent.add_child(finial)

static func _scatter_real_map_scenery(parent: Node3D, space_state: PhysicsDirectSpaceState3D, max_trees: int = 48) -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.24, 0.14)
	trunk_mat.roughness = 0.9
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.13, 0.46, 0.17)
	leaf_mat.roughness = 0.82

	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	var placed := 0
	for _i in range(110):
		if placed >= max_trees:
			break
		var x := rng.randf_range(-420.0, 260.0)
		var z := rng.randf_range(-480.0, 380.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -5.0, z))
		var res := space_state.intersect_ray(q)
		if res.is_empty() or res.position.y > 0.35:
			continue
		_spawn_stylized_tree(parent, res.position, trunk_mat, leaf_mat, rng.randf_range(0.85, 1.35))
		placed += 1

static func _spawn_stylized_tree(parent: Node3D, pos: Vector3, trunk_mat: Material, leaf_mat: Material, scl: float) -> void:
	var trunk := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.22 * scl
	tcyl.bottom_radius = 0.36 * scl
	tcyl.height = 3.2 * scl
	tcyl.radial_segments = 8
	trunk.mesh = tcyl
	trunk.position = pos + Vector3(0, 1.6 * scl, 0)
	trunk.material_override = trunk_mat
	parent.add_child(trunk)

	for offset in [Vector3(0, 3.6, 0), Vector3(0.7, 3.1, 0.4), Vector3(-0.6, 3.2, -0.5)]:
		var crown := MeshInstance3D.new()
		var csph := SphereMesh.new()
		csph.radius = 1.45 * scl
		csph.height = 2.4 * scl
		csph.radial_segments = 10
		csph.rings = 6
		crown.mesh = csph
		crown.position = pos + offset * scl
		crown.material_override = leaf_mat
		parent.add_child(crown)

# ---------- PROCEDURAL FALLBACK MAP ----------
# MeshInstance3D + a separate StaticBody3D/CollisionShape3D instead of
# CSGBox3D/CSGCylinder3D/CSGSphere3D: CSG nodes run boolean mesh rebuilds at
# runtime, which is fine for a handful of shapes but far too costly for the
# hundreds spawned across this fallback map (only used when the real .glb is
# missing, but should still run cleanly on mobile when it is the active path).

var _shared_lamp_mat: StandardMaterial3D
var _shared_pillar_mat: StandardMaterial3D
var _shared_dash_mat: StandardMaterial3D

func _add_mesh_box(parent: Node, size: Vector3, pos: Vector3, mat: Material, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = size
		shape.shape = bshape
		body.add_child(shape)
		parent.add_child(body)
		body.position = pos
	return mi

func _add_mesh_cyl(parent: Node, radius: float, height: float, pos: Vector3, mat: Material, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mi.mesh = cyl
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cshape := CylinderShape3D.new()
		cshape.radius = radius
		cshape.height = height
		shape.shape = cshape
		body.add_child(shape)
		parent.add_child(body)
		body.position = pos
	return mi

func _add_mesh_sphere(parent: Node, radius: float, pos: Vector3, mat: Material, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mi.mesh = sph
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var sshape := SphereShape3D.new()
		sshape.radius = radius
		shape.shape = sshape
		body.add_child(shape)
		parent.add_child(body)
		body.position = pos
	return mi

func _ready() -> void:
	randomize()
	_pal = create_architecture_palette()

	_shared_pillar_mat = StandardMaterial3D.new()
	_shared_pillar_mat.albedo_color = Color(0.2, 0.22, 0.24)
	_shared_pillar_mat.metallic = 0.5

	_shared_lamp_mat = StandardMaterial3D.new()
	_shared_lamp_mat.albedo_color = Color(1.0, 0.9, 0.5)
	_shared_lamp_mat.emission_enabled = true
	_shared_lamp_mat.emission = Color(1.0, 0.9, 0.5)
	_shared_lamp_mat.emission_energy_multiplier = 2.0

	_shared_dash_mat = StandardMaterial3D.new()
	_shared_dash_mat.albedo_color = Color(0.95, 0.9, 0.3)

	_build_ground()
	_build_water_and_vip_road()
	_build_old_bhopal()
	_build_van_vihar()

func _build_ground() -> void:
	_add_mesh_box(self, Vector3(map_size * 1.4, 2.0, map_size * 1.4), Vector3(0, -1.0, 0), _pal["ground"])

func _build_water_and_vip_road() -> void:
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.10, 0.42, 0.76, 0.84)
	wmat.roughness = 0.2
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add_mesh_box(self, Vector3(map_size * 0.35, 0.2, map_size), Vector3(-map_size * 0.3, 0.05, 0), wmat)

	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.16, 0.16, 0.18)
	_add_mesh_box(self, Vector3(20.0, 0.3, map_size), Vector3(-map_size * 0.12, 0.05, 0), rmat)

	var lamp_count := 20
	for i in range(lamp_count):
		var z := -map_size * 0.5 + i * (map_size / float(lamp_count))
		_spawn_streetlamp(Vector3(-map_size * 0.12 - 11.0, 0.0, z))
		_spawn_streetlamp(Vector3(-map_size * 0.12 + 11.0, 0.0, z))

	var dash_count := int(map_size / 8.0)
	for i in range(dash_count):
		var dash_mi := _add_mesh_box(self, Vector3(0.3, 0.05, 2.5), Vector3(-map_size * 0.12, 0.21, -map_size * 0.5 + i * 8.0), _shared_dash_mat, false)
		dash_mi.visibility_range_end = PROP_LOD_RANGE

func _spawn_streetlamp(pos: Vector3) -> void:
	var pillar := _add_mesh_cyl(self, 0.18, 6.0, pos + Vector3(0, 3.0, 0), _shared_pillar_mat)
	pillar.visibility_range_end = PROP_LOD_RANGE
	var lamp := _add_mesh_sphere(self, 0.38, pos + Vector3(0, 6.2, 0), _shared_lamp_mat, false)
	lamp.visibility_range_end = PROP_LOD_RANGE

func _build_old_bhopal() -> void:
	var cluster_origin := Vector3(map_size * 0.3, 0, -map_size * 0.3)
	var building_count := 25
	for i in range(building_count):
		var offset := Vector3(randf_range(-120, 120), 0, randf_range(-120, 120))
		var pos := cluster_origin + offset
		_spawn_building(pos, i)

	_spawn_dome(cluster_origin + Vector3(0, 0, 0))
	_spawn_dome(cluster_origin + Vector3(15, 0, 10))
	_spawn_dome(cluster_origin + Vector3(-15, 0, 10))

func _spawn_building(pos: Vector3, idx: int) -> void:
	var facade_mats: Array = _pal["facade"]
	var roof_mats: Array = _pal["roof"]
	var prop_mats: Dictionary = _pal["props"]
	var height := randf_range(8.0, 24.0)
	var width := randf_range(7.0, 14.0)
	_add_mesh_box(self, Vector3(width, height, width), pos + Vector3(0, height * 0.5, 0), facade_mats[idx % facade_mats.size()])

	var top := pos + Vector3(0, height, 0)
	_add_mesh_box(self, Vector3(width + 0.5, 0.45, width + 0.5), top + Vector3(0, 0.22, 0), roof_mats[idx % roof_mats.size()])

	if idx % 3 == 0:
		_add_chhatri_dome(self, top + Vector3(0, 0.45, 0), width * 0.22, prop_mats)
	elif idx % 2 == 0:
		_add_water_tank_prop(self, top + Vector3(0, 0.45, 0), prop_mats)
	else:
		_add_hvac_prop(self, top + Vector3(0, 0.45, 0), prop_mats)

func _spawn_dome(pos: Vector3) -> void:
	var prop_mats: Dictionary = _pal["props"]
	_add_mesh_cyl(self, 6.0, 10.0, pos + Vector3(0, 5.0, 0), prop_mats["dome"])
	_add_mesh_sphere(self, 6.0, pos + Vector3(0, 10.0, 0), prop_mats["dome"])
	_add_mesh_cyl(self, 0.25, 3.0, pos + Vector3(0, 17.0, 0), prop_mats["gold"], false)
	_add_mesh_cyl(self, 1.0, 20.0, pos + Vector3(8.0, 10.0, 0), prop_mats["dome"])

func _build_van_vihar() -> void:
	var hill_origin := Vector3(-map_size * 0.3, 0, map_size * 0.3)
	_add_mesh_cyl(self, 150.0, 15.0, hill_origin + Vector3(0, 6.0, 0), _pal["veg"])

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.24, 0.14)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.13, 0.46, 0.17)

	for i in range(60):
		var offset := Vector3(randf_range(-135, 135), 0, randf_range(-135, 135))
		_spawn_stylized_tree(self, hill_origin + offset + Vector3(0, 13.5, 0), trunk_mat, leaf_mat, randf_range(0.9, 1.4))
