extends RefCounted
class_name LootModels

# Real-looking loot pickups (replacing glowing cubes): guns lying on their
# side, medkit case, bandage roll, energy drink can, pill bottle, vests,
# helmets, scopes, attachments, grenades and calibre-specific ammo boxes.
# Built with the WeaponModels kit so each item is one merged mesh.

# Ammo calibre -> weapons it feeds (also used by Player._apply_loot).
const AMMO_FOR := {
	"ammo_556": ["assault_rifle", "lmg"],
	"ammo_762": ["dmr", "lmg"],
	"ammo_9mm": ["smg", "pistol"],
	"ammo_12g": ["shotgun"],
	"ammo_300": ["sniper"],
}
const AMMO_NAMES := {
	"ammo_556": "5.56mm Ammo", "ammo_762": "7.62mm Ammo", "ammo_9mm": "9mm Ammo",
	"ammo_12g": "12 Gauge Shells", "ammo_300": ".300 Magnum Ammo",
}

static var _extra: Dictionary = {}

static func _mat(key: String) -> StandardMaterial3D:
	if _extra.is_empty():
		_extra["white"] = _m(Color(0.88, 0.88, 0.86), 0.0, 0.55)
		_extra["red"] = _m(Color(0.78, 0.10, 0.10), 0.0, 0.5)
		_extra["cloth"] = _m(Color(0.92, 0.90, 0.84), 0.0, 0.95)
		_extra["can_blue"] = _m(Color(0.10, 0.35, 0.85), 0.7, 0.3)
		_extra["silver"] = _m(Color(0.75, 0.76, 0.78), 0.9, 0.25)
		_extra["orange"] = _m(Color(0.95, 0.50, 0.10), 0.0, 0.35)
		_extra["olive"] = _m(Color(0.30, 0.34, 0.20), 0.0, 0.85)
		_extra["grey_vest"] = _m(Color(0.42, 0.43, 0.42), 0.0, 0.85)
		_extra["black_vest"] = _m(Color(0.10, 0.11, 0.12), 0.0, 0.8)
		_extra["helm1"] = _m(Color(0.36, 0.38, 0.30), 0.3, 0.6)
		_extra["helm2"] = _m(Color(0.22, 0.26, 0.18), 0.3, 0.55)
		_extra["helm3"] = _m(Color(0.12, 0.13, 0.14), 0.5, 0.45)
		_extra["ammo_green"] = _m(Color(0.22, 0.30, 0.17), 0.3, 0.6)
		_extra["ammo_brown"] = _m(Color(0.36, 0.25, 0.14), 0.3, 0.6)
		_extra["ammo_yellow"] = _m(Color(0.80, 0.62, 0.12), 0.2, 0.55)
		_extra["ammo_red"] = _m(Color(0.62, 0.12, 0.10), 0.2, 0.55)
		_extra["ammo_black"] = _m(Color(0.10, 0.10, 0.11), 0.3, 0.55)
		_extra["stencil"] = _m(Color(0.95, 0.85, 0.35), 0.0, 0.6)
		_extra["smoke_green"] = _m(Color(0.28, 0.40, 0.22), 0.3, 0.6)
	return _extra[key]

static func _m(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

# Gun kit whose extra material keys resolve here.
class Item extends WeaponModels.Gun:
	func build(nm: String) -> Node3D:
		var root := Node3D.new()
		root.name = nm
		var mesh := ArrayMesh.new()
		var wm := WeaponModels.mats()
		var si := 0
		for key in st:
			var arrs := (st[key] as SurfaceTool).commit_to_arrays()
			if arrs.is_empty() or arrs[Mesh.ARRAY_VERTEX] == null:
				continue
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			var base := String(key).get_slice("#", 0)
			mesh.surface_set_material(si, wm[base] if wm.has(base) else LootModels._mat(base))
			si += 1
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
		return root

	func cyl_up(r0: float, r1: float, y0: float, y1: float, key: String, sides: int = 14, at: Vector3 = Vector3.ZERO) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r1
		c.bottom_radius = r0
		c.height = y1 - y0
		c.radial_segments = sides
		c.rings = 1
		prim(c, key, Transform3D(Basis(), at + Vector3(0, (y0 + y1) * 0.5, 0)))

	func ball(r: float, pos: Vector3, key: String, hemi: bool = false) -> void:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r if hemi else r * 2.0
		s.is_hemisphere = hemi
		s.radial_segments = 16
		s.rings = 8
		prim(s, key, Transform3D(Basis(), pos))

# Tier colour of the ground ring (common / rare / epic / weapon).
static func tier_color(t: String) -> Color:
	if t.ends_with("3") or t == "scope_8x":
		return Color(0.95, 0.75, 0.20)
	if t.ends_with("2") or t == "scope_4x" or t == "lmg" or t == "sniper":
		return Color(0.55, 0.40, 0.95)
	if t in ["assault_rifle", "shotgun", "smg", "dmr", "pistol"]:
		return Color(0.30, 0.65, 1.0)
	return Color(0.85, 0.88, 0.92)

static func build(t: String) -> Node3D:
	if t in ["assault_rifle", "sniper", "shotgun", "smg", "dmr", "pistol", "lmg"]:
		var gun := WeaponModels.build(t)
		var holder := Node3D.new()
		holder.add_child(gun)
		# Lie on its side on the ground, centred.
		gun.rotation = Vector3(0, PI * 0.5, PI * 0.5)
		gun.position = Vector3(0.0, 0.04, -0.25 if t != "pistol" else -0.05)
		return holder
	var it := Item.new()
	match t:
		"medkit":
			it.box(Vector3(0.40, 0.13, 0.28), Vector3(0, 0.065, 0), "white")
			it.box(Vector3(0.41, 0.02, 0.29), Vector3(0, 0.08, 0), "red")
			it.box(Vector3(0.14, 0.006, 0.045), Vector3(0, 0.133, 0), "red")
			it.box(Vector3(0.045, 0.006, 0.14), Vector3(0, 0.133, 0), "red")
			it.box(Vector3(0.12, 0.03, 0.02), Vector3(0, 0.14, 0.15), "polymer")
			for sx in [-1.0, 1.0]:
				it.box(Vector3(0.025, 0.012, 0.03), Vector3(sx * 0.19, 0.07, 0.15), "metal")
		"bandage":
			var c := CylinderMesh.new()
			c.top_radius = 0.05
			c.bottom_radius = 0.05
			c.height = 0.09
			c.radial_segments = 16
			it.prim(c, "cloth", Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.05, 0)))
			it.box(Vector3(0.09, 0.004, 0.16), Vector3(0, 0.002, 0.11), "cloth")
			it.box(Vector3(0.03, 0.004, 0.03), Vector3(0, 0.1, 0), "red")
		"energy_drink":
			it.cyl_up(0.033, 0.033, 0.0, 0.15, "can_blue")
			it.cyl_up(0.034, 0.034, 0.06, 0.09, "silver")
			it.cyl_up(0.030, 0.026, 0.15, 0.165, "silver")
			it.box(Vector3(0.016, 0.004, 0.02), Vector3(0.0, 0.167, 0.008), "silver")
		"painkiller":
			it.cyl_up(0.035, 0.035, 0.0, 0.11, "orange")
			it.cyl_up(0.037, 0.037, 0.11, 0.14, "white")
			it.cyl_up(0.036, 0.036, 0.035, 0.08, "white")
		"armor1", "armor2", "armor3":
			var key: String = {"armor1": "grey_vest", "armor2": "olive", "armor3": "black_vest"}[t]
			# Vest lying flat: front panel + shoulder straps + pouches.
			it.box(Vector3(0.44, 0.07, 0.52), Vector3(0, 0.035, 0), key)
			it.box(Vector3(0.18, 0.05, 0.16), Vector3(0, 0.035, -0.22), key)
			for sx in [-1.0, 1.0]:
				it.box(Vector3(0.07, 0.06, 0.18), Vector3(sx * 0.15, 0.04, -0.33), key)
			for k in 3:
				it.box(Vector3(0.11, 0.06, 0.14), Vector3(-0.13 + k * 0.13, 0.09, 0.12), key)
				it.box(Vector3(0.11, 0.008, 0.05), Vector3(-0.13 + k * 0.13, 0.124, 0.07), "polymer")
			if t == "armor3":
				it.box(Vector3(0.20, 0.004, 0.03), Vector3(0, 0.075, -0.05), "accent")
		"helmet1", "helmet2", "helmet3":
			var hk: String = {"helmet1": "helm1", "helmet2": "helm2", "helmet3": "helm3"}[t]
			it.ball(0.15, Vector3(0, 0.0, 0), hk, true)
			it.cyl_up(0.165, 0.155, 0.0, 0.02, hk, 18)
			if t != "helmet1":
				it.box(Vector3(0.06, 0.03, 0.04), Vector3(0, 0.12, 0.12), "polymer") # NVG mount
			if t == "helmet3":
				it.box(Vector3(0.22, 0.10, 0.012), Vector3(0, 0.07, 0.15), "polymer") # visor
		"scope_2x", "scope_4x", "scope_8x":
			var L: float = {"scope_2x": 0.12, "scope_4x": 0.20, "scope_8x": 0.30}[t]
			var r: float = {"scope_2x": 0.020, "scope_4x": 0.018, "scope_8x": 0.020}[t]
			it.scope(-L * 0.5, L * 0.5, 0.05, r, 1.3 if t == "scope_2x" else 1.5)
			it.box(Vector3(0.03, 0.012, L * 0.6), Vector3(0, 0.006, 0), "metal")
		"red_dot":
			it.box(Vector3(0.04, 0.010, 0.07), Vector3(0, 0.005, 0), "metal")
			it.box(Vector3(0.036, 0.04, 0.05), Vector3(0, 0.03, 0), "polymer")
			it.box(Vector3(0.026, 0.026, 0.004), Vector3(0, 0.034, 0.026), "lens")
			it.box(Vector3(0.026, 0.026, 0.004), Vector3(0, 0.034, -0.026), "lens")
		"suppressor":
			it.tube(0.022, 0.022, -0.10, 0.10, 0.024, "polymer", 14)
			it.tube(0.016, 0.016, 0.10, 0.12, 0.024, "metal", 12)
			it.tube(0.024, 0.024, -0.10, -0.085, 0.024, "metal", 14)
		"extended_mag", "quickdraw_mag":
			# Two curved mags (quickdraw: taped pair).
			for k in (2 if t == "quickdraw_mag" else 1):
				var off := k * 0.034
				it.profile(WeaponModels._v([[-0.03, 0.0], [0.03, 0.0], [0.06, 0.14], [0.05, 0.22], [-0.01, 0.22], [0.0, 0.14]]), 0.028, "polymer", off)
			if t == "quickdraw_mag":
				it.box(Vector3(0.075, 0.03, 0.08), Vector3(0.017, 0.09, 0.02), "olive")
			else:
				it.box(Vector3(0.03, 0.02, 0.07), Vector3(0, 0.23, 0.02), "metal")
			var holder2 := it.build(t)
			(holder2.get_child(0) as Node3D).rotation = Vector3(0, 0, PI * 0.5) # lie on its side
			(holder2.get_child(0) as Node3D).position = Vector3(0.0, 0.02, -0.03)
			return holder2
		"grenade_frag":
			it.ball(0.04, Vector3(0, 0.04, 0), "olive")
			it.cyl_up(0.014, 0.014, 0.07, 0.10, "metal", 8)
			it.box(Vector3(0.012, 0.006, 0.07), Vector3(0.02, 0.09, 0), "metal")
			it.cyl_up(0.012, 0.012, 0.095, 0.1, "accent", 8, Vector3(-0.018, 0, 0))
		"grenade_smoke":
			it.cyl_up(0.032, 0.032, 0.0, 0.13, "smoke_green")
			it.cyl_up(0.012, 0.012, 0.13, 0.155, "metal", 8)
			it.box(Vector3(0.012, 0.006, 0.07), Vector3(0.02, 0.15, 0), "metal")
			it.cyl_up(0.033, 0.033, 0.10, 0.115, "white")
		"grenade_flash":
			it.cyl_up(0.03, 0.03, 0.0, 0.13, "metal")
			for k in 4:
				it.box(Vector3(0.062, 0.012, 0.012), Vector3(0, 0.03 + k * 0.025, 0), "polymer")
			it.cyl_up(0.012, 0.012, 0.13, 0.155, "metal", 8)
		"ammo_556", "ammo_762", "ammo_9mm", "ammo_12g", "ammo_300":
			var spec: Dictionary = {
				"ammo_556": {"box": Vector3(0.26, 0.12, 0.16), "mat": "ammo_green", "r": 0.0045, "len": 0.057, "n": 5},
				"ammo_762": {"box": Vector3(0.28, 0.13, 0.17), "mat": "ammo_brown", "r": 0.0055, "len": 0.071, "n": 4},
				"ammo_9mm": {"box": Vector3(0.16, 0.08, 0.12), "mat": "ammo_yellow", "r": 0.0048, "len": 0.029, "n": 5},
				"ammo_12g": {"box": Vector3(0.18, 0.08, 0.13), "mat": "ammo_red", "r": 0.0105, "len": 0.07, "n": 4},
				"ammo_300": {"box": Vector3(0.24, 0.10, 0.12), "mat": "ammo_black", "r": 0.0065, "len": 0.09, "n": 3},
			}[t]
			var b: Vector3 = spec["box"]
			it.box(b, Vector3(0, b.y * 0.5, 0), spec["mat"])
			it.box(Vector3(b.x + 0.004, 0.025, b.z + 0.004), Vector3(0, b.y * 0.62, 0), "stencil" if t != "ammo_12g" else "white")
			it.box(Vector3(b.x * 0.4, 0.02, 0.025), Vector3(0, b.y + 0.01, 0), "polymer") # carry handle
			# A few loose cartridges on top.
			var r: float = spec["r"]
			var L: float = spec["len"]
			# A row of cartridges lying on the lid (axis along Z, spaced along X).
			for k in int(spec["n"]):
				var xk: float = -b.x * 0.30 + k * (r * 3.2)
				var z0 := -L * 0.5
				if t == "ammo_12g":
					it.tube(r, r, z0, z0 + L * 0.75, b.y + r, "ammo_red", 10, xk)
					it.tube(r * 1.05, r * 1.05, z0 + L * 0.75, z0 + L, b.y + r, "brass", 10, xk)
				else:
					it.tube(r, r, z0, z0 + L * 0.65, b.y + r, "brass", 8, xk)
					it.tube(r * 0.85, r * 0.2, z0 + L * 0.65, z0 + L, b.y + r, "brass" if t != "ammo_300" else "accent", 8, xk)
		_:
			it.box(Vector3(0.2, 0.2, 0.2), Vector3(0, 0.1, 0), "polymer")
	return it.build(t)
