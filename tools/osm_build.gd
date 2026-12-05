extends SceneTree
# Builds the Old Bhopal battleground from real OpenStreetMap data.
#
#   godot --headless --path . --script res://tools/osm_build.gd -- core.osm upper_lake.osm
#
# core.osm       = https://api.openstreetmap.org/api/0.6/map?bbox=77.3830,23.2540,77.4050,23.2700
# upper_lake.osm = https://api.openstreetmap.org/api/0.6/relation/5414768/full
#
# Writes:
#   res://assets/map/old_bhopal.scn          buildings, roads, water, parks (meshes)
#   res://assets/map/old_bhopal_minimap.png  top-down map image (world -HALF..HALF)
#   res://scripts/map_data.gd                water outlines + landmarks for gameplay
#
# World axes: +X = east, -Z = north, 1 unit = 1 metre, origin = LAT0/LON0.

const LAT0 := 23.2605
const LON0 := 77.3965
const HALF := 650.0              # play square half-size (perimeter walls)
const CELL := 260.0              # merged-building chunk size
const MAX_INDIVIDUAL := 650      # per-building nodes (enterable candidates)
const MINIMAP_PX := 2560

const Y_GREEN := 0.03
const Y_ROAD := 0.08
const Y_ROAD_MAJOR := 0.11
const Y_WATER := -0.02

const ROAD_W := {
	"motorway": 16.0, "trunk": 15.0, "primary": 13.0, "secondary": 11.0, "tertiary": 9.0,
	"motorway_link": 8.0, "trunk_link": 8.0, "primary_link": 8.0, "secondary_link": 7.0, "tertiary_link": 7.0,
	"residential": 6.5, "unclassified": 6.5, "living_street": 5.0, "service": 4.0, "pedestrian": 5.0, "road": 6.0,
}
const MAJOR := ["motorway", "trunk", "primary", "secondary", "motorway_link", "trunk_link", "primary_link", "secondary_link"]

# Named landmark features (OSM name -> kind). Ways give a real footprint;
# nodes get a default size. OSM buildings inside are replaced by the model.
const LANDMARKS := {
	"Taj-ul-Masajid": "taj",
	"Moti Masjid": "moti_masjid",
	"Jama Masjid": "jama_masjid",
	"Sadar Manzil": "sadar_manzil",
	"Gauhar Mahal": "gauhar_mahal",
	"Statue of Raja Bhoj": "raja_bhoj",
	"Iqbal Maidan": "iqbal_maidan",
	"Sheesh Mahal": "sheesh_mahal",
}
# Landmarks missing from OSM, placed from research (world metres; angle in radians).
# Shaukat Mahal: the white Indo-French palace of the royal quadrangle round
# Iqbal Maidan, at the Chowk entrance with Gauhar Mahal just behind it.
# Its exact footprint is not in OSM, so this position is approximate.
# Open ground kept free of buildings (world rects): forecourts real
# landmarks have that OSM building footprints or infill would otherwise fill.
const CLEAR_RECTS := [
	Rect2(-318.0, -296.0, 40.0, 46.0), # Taj-ul-Masajid east gateway steps -> road
]

func _in_clear_rect(p: Vector2) -> bool:
	for r in CLEAR_RECTS:
		if (r as Rect2).has_point(p):
			return true
	return false

const MANUAL_LANDMARKS := [
	# Peer Gate: one of the old walled city's gates (with Imami, Jumerati, Itwara,
	# Budhwara). No description of it survives in our sources, so it is drawn as
	# a typical old-Bhopal darwaza. Placed by the four-way junction inside OSM's
	# "Peer Gate" area (by Nakkar Khana), on its west road; position approximate.
	{"name": "Peer Gate", "kind": "peer_gate", "pos": Vector2(93.2, 289.9), "size": Vector2(9.0, 28.0), "angle": -0.3086},
	# Bhopal Talkies: the old cinema by Bhopal Talkies Square on Hamidia Road
	# (OSM node at 469,-584). Its look is undocumented in our sources, so it is
	# a typical single-screen picture house fronting the road; footprint approximate.
	{"name": "Bhopal Talkies", "kind": "bhopal_talkies", "pos": Vector2(470.0, -596.0), "size": Vector2(34.0, 30.0), "angle": -0.3075},
	{"name": "Shaukat Mahal", "kind": "shaukat_mahal", "pos": Vector2(90.0, 524.0), "size": Vector2(38.0, 20.0), "angle": 2.6329},
	{"name": "Hamidia Hospital", "kind": "hamidia_hospital", "pos": Vector2(-430.0, 210.0), "size": Vector2(56.0, 36.0), "angle": 0.0},
]
const NODE_LANDMARK_SIZE := {"sadar_manzil": Vector2(46, 30), "gauhar_mahal": Vector2(40, 34), "raja_bhoj": Vector2(10, 10)}
const AREA_LABELS := ["Jumerati", "Ibrahimpura", "Azad Market", "Peetal Nagri", "Aliganj", "Peer Gate Area",
	"Chowki Talaiya", "Ghora Nakkas", "Badabagh", "Idgah hills", "Kali Mandir", "Nakkar Khana", "Budhwara",
	"Shahjahanabad Gate", "Kamla Park", "Bhopal Talkies Square", "Ibrahimganj", "Nandra Bus Stand",
	"Muslim market", "Bharat Talkies Chauraha"]

var nodes: Dictionary = {}       # id -> Vector2 (world x, z)
var node_tags: Dictionary = {}   # id -> tags (only tagged nodes)
var ways: Array = []             # {id, nd:[ids], tags}
var ways_by_id: Dictionary = {}
var rels: Array = []             # {id, members:[{type, ref, role}], tags}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	_parse(args[0])
	if args.size() > 1:
		_parse(args[1])
	print("OSM nodes=%d ways=%d rels=%d (%.1fs)" % [nodes.size(), ways.size(), rels.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	_build()
	quit()

func _proj(lat: float, lon: float) -> Vector2:
	return Vector2((lon - LON0) * 111320.0 * cos(deg_to_rad(LAT0)), -(lat - LAT0) * 110574.0)

func _parse(path: String) -> void:
	var p := XMLParser.new()
	if p.open(path) != OK:
		push_error("cannot open " + path)
		return
	var cur: Dictionary = {}
	var cur_kind := ""
	var cur_node_id := ""
	var cur_node_tags: Dictionary = {}
	while p.read() == OK:
		var nt := p.get_node_type()
		if nt == XMLParser.NODE_ELEMENT:
			var n := p.get_node_name()
			if n == "node":
				var id := p.get_named_attribute_value("id")
				nodes[id] = _proj(float(p.get_named_attribute_value("lat")), float(p.get_named_attribute_value("lon")))
				if not p.is_empty():
					cur_node_id = id
					cur_node_tags = {}
			elif n == "way":
				cur = {"id": p.get_named_attribute_value("id"), "nd": [], "tags": {}}
				cur_kind = "way"
			elif n == "relation":
				cur = {"id": p.get_named_attribute_value("id"), "members": [], "tags": {}}
				cur_kind = "rel"
			elif n == "nd" and cur_kind == "way":
				(cur["nd"] as Array).append(p.get_named_attribute_value("ref"))
			elif n == "member" and cur_kind == "rel":
				(cur["members"] as Array).append({"type": p.get_named_attribute_value("type"), "ref": p.get_named_attribute_value("ref"), "role": p.get_named_attribute_value("role")})
			elif n == "tag":
				var k := p.get_named_attribute_value("k")
				var v := p.get_named_attribute_value("v")
				if cur_kind != "":
					(cur["tags"] as Dictionary)[k] = v
				elif cur_node_id != "":
					cur_node_tags[k] = v
		elif nt == XMLParser.NODE_ELEMENT_END:
			var n2 := p.get_node_name()
			if n2 == "node":
				if not cur_node_tags.is_empty():
					node_tags[cur_node_id] = cur_node_tags
				cur_node_id = ""
			elif n2 == "way":
				if not ways_by_id.has(cur["id"]):
					ways.append(cur)
					ways_by_id[cur["id"]] = cur
				cur_kind = ""
			elif n2 == "relation":
				rels.append(cur)
				cur_kind = ""

func _way_pts(w: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for r in w["nd"]:
		if nodes.has(r):
			pts.append(nodes[r])
	return pts

func _closed_poly(w: Dictionary) -> PackedVector2Array:
	var nd: Array = w["nd"]
	if nd.size() < 4 or nd[0] != nd[nd.size() - 1]:
		return PackedVector2Array()
	var pts := _way_pts(w)
	if pts.size() != nd.size():
		return PackedVector2Array()
	pts.remove_at(pts.size() - 1)
	return pts

static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var j := (i + 1) % poly.size()
		a += poly[i].x * poly[j].y - poly[j].x * poly[i].y
	return absf(a) * 0.5

static func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	return c / maxf(1.0, float(poly.size()))

# Minimum-area oriented rectangle: {center, size, angle}
static func _min_rect(poly: PackedVector2Array) -> Dictionary:
	var hull := Geometry2D.convex_hull(poly)
	var best := INF
	var out := {}
	for i in hull.size() - 1:
		var e: Vector2 = (hull[i + 1] - hull[i]).normalized()
		var nrm := Vector2(-e.y, e.x)
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for p in hull:
			var q := Vector2(p.dot(e), p.dot(nrm))
			mn = mn.min(q)
			mx = mx.max(q)
		var a := (mx.x - mn.x) * (mx.y - mn.y)
		if a < best:
			best = a
			var cq := (mn + mx) * 0.5
			out = {"center": e * cq.x + nrm * cq.y, "size": mx - mn, "angle": -atan2(e.y, e.x)}
	return out

static func _in_square(p: Vector2, margin: float = 0.0) -> bool:
	return absf(p.x) < HALF - margin and absf(p.y) < HALF - margin

static func _square() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-HALF, -HALF), Vector2(HALF, -HALF), Vector2(HALF, HALF), Vector2(-HALF, HALF)])

# Triangle with its front face toward n (Godot: clockwise = front).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(v)

# Triangle with its front face toward n (Godot: clockwise = front) plus UVs & per-vertex colors.
static func _tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ca: Color, cb: Color, cc: Color, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tb := b
		b = c
		c = tb
		var tub := ub
		ub = uc
		uc = tub
		var tcb := cb
		cb = cc
		cc = tcb
	st.set_normal(n)
	st.set_uv(ua)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(ub)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uc)
	st.set_color(cc)
	st.add_vertex(c)

static func _triangulate(poly: PackedVector2Array) -> Array:
	# Returns an array of [Vector2, Vector2, Vector2] triangles.
	var out: Array = []
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.size() >= 3:
		for i in range(0, idx.size(), 3):
			out.append([poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]]])
		return out
	for part in Geometry2D.decompose_polygon_in_convex(poly):
		var pp: PackedVector2Array = part
		for i in range(1, pp.size() - 1):
			out.append([pp[0], pp[i], pp[i + 1]])
	if out.is_empty():
		var hull := Geometry2D.convex_hull(poly)
		for i in range(1, hull.size() - 2):
			out.append([hull[0], hull[i], hull[i + 1]])
	return out

static func _flat_poly(st: SurfaceTool, poly: PackedVector2Array, y: float, col: Color, tris_out: Array = []) -> void:
	for t in _triangulate(poly):
		_tri(st, Vector3(t[0].x, y, t[0].y), Vector3(t[1].x, y, t[1].y), Vector3(t[2].x, y, t[2].y), Vector3.UP, col)
		tris_out.append(t)

func _height(w: Dictionary, area: float) -> float:
	var t: Dictionary = w["tags"]
	if t.has("height"):
		var h := String(t["height"]).to_float()
		if h > 2.0:
			return clampf(h, 3.4, 60.0)
	if t.has("building:levels"):
		var lv := String(t["building:levels"]).to_float()
		if lv >= 1.0:
			return clampf(lv * 3.2 + 0.4, 3.4, 60.0)
	var hv: int = abs(hash(String(w["id"])))
	# Old Bhopal: mostly 1-3 storeys, a few 4; bigger footprints a bit taller.
	var levels: int = [1, 2, 2, 2, 3, 3, 3, 4][hv % 8]
	if area > 400.0 and levels < 3:
		levels += 1
	return float(levels) * 3.2 + 0.4

func _build() -> void:
	var sq := _square()
	# ---------------- landmarks ----------------
	var landmarks: Array = []
	for w in ways:
		var nm: String = (w["tags"] as Dictionary).get("name", "")
		if LANDMARKS.has(nm) and not (w["tags"] as Dictionary).has("highway"):
			var poly := _closed_poly(w)
			if poly.size() >= 3 and _in_square(_centroid(poly)):
				var r := _min_rect(poly)
				landmarks.append({"name": nm, "kind": LANDMARKS[nm], "pos": r["center"], "size": r["size"], "angle": r["angle"]})
	for id in node_tags:
		var nm2: String = (node_tags[id] as Dictionary).get("name", "")
		if LANDMARKS.has(nm2):
			var kind: String = LANDMARKS[nm2]
			var dup := false
			for l in landmarks:
				if l["kind"] == kind:
					dup = true
			if not dup and _in_square(nodes[id]):
				landmarks.append({"name": nm2, "kind": kind, "pos": nodes[id], "size": NODE_LANDMARK_SIZE.get(kind, Vector2(30, 30)), "angle": 0.0})
	for ml in MANUAL_LANDMARKS:
		landmarks.append((ml as Dictionary).duplicate())
	var areas: Array = []
	var seen_areas: Dictionary = {}
	var add_area := func(nm_raw: String, p_pos: Vector2, kind_str: String = "area") -> void:
		if not _in_square(p_pos, 26.0):
			return
		var nm_clean := nm_raw
		if nm_clean == "Nandra Bus Stand":
			nm_clean = "Nadra Bus Stand"
		elif nm_clean == "Muslim market":
			nm_clean = "Chowk Bazaar"
		if seen_areas.has(nm_clean):
			return
		for prev in areas:
			if (prev["pos"] as Vector2).distance_to(p_pos) < 55.0:
				return
		seen_areas[nm_clean] = true
		areas.append({"name": nm_clean, "pos": p_pos, "kind": kind_str})

	for id in node_tags:
		var tags_n: Dictionary = node_tags[id]
		var nm3: String = tags_n.get("name", "")
		if nm3 in AREA_LABELS:
			var knd := "transit" if ("Bus Stand" in nm3 or "Chauraha" in nm3 or "Square" in nm3) else ("market" if ("Market" in nm3 or "market" in nm3 or "Nagri" in nm3) else "area")
			add_area.call(nm3, nodes[id], knd)
	for w in ways:
		var tags_w: Dictionary = w["tags"]
		var nmw: String = tags_w.get("name", "")
		if nmw in AREA_LABELS:
			var poly_a := _closed_poly(w)
			if poly_a.size() >= 3:
				add_area.call(nmw, _centroid(poly_a), "park" if tags_w.get("leisure", "") == "park" else "area")
	# Add major named Old Bhopal hospitals (excluding Hamidia Hospital which is already a 3D Landmark)
	var hosp_pts: Array[Vector2] = [Vector2(-430.0, 210.0)]
	for id in node_tags:
		var th: Dictionary = node_tags[id]
		if th.get("amenity", "") == "hospital" and th.has("name"):
			var hnm: String = String(th["name"]).split(",")[0].strip_edges()
			if "Hamidia" in hnm:
				continue
			var hp: Vector2 = nodes[id]
			if not _in_square(hp, 30.0):
				continue
			var too_close := false
			for prev_hp in hosp_pts:
				if prev_hp.distance_to(hp) < 160.0:
					too_close = true
					break
			if not too_close:
				hosp_pts.append(hp)
				add_area.call(hnm, hp, "hospital")
				if hosp_pts.size() >= 5:
					break
	for w in ways:
		var nm4: String = (w["tags"] as Dictionary).get("name", "")
		if nm4 in AREA_LABELS and not (w["tags"] as Dictionary).has("highway"):
			var seen := false
			for a in areas:
				if a["name"] == nm4:
					seen = true
			var pts := _way_pts(w)
			if not seen and pts.size() > 0 and _in_square(_centroid(pts), 30.0):
				areas.append({"name": nm4, "pos": _centroid(pts)})
	for l in landmarks:
		print("LANDMARK %-22s %-13s pos=(%.0f, %.0f) size=(%.0f x %.0f)" % [l["name"], l["kind"], l["pos"].x, l["pos"].y, l["size"].x, l["size"].y])

	# ---------------- water ----------------
	var water: Array = [] # PackedVector2Array, clipped to the square
	for r in rels:
		var t: Dictionary = r["tags"]
		if t.get("natural", "") != "water":
			continue
		var outers: Array = []
		for m in r["members"]:
			if m["type"] == "way" and m["role"] == "outer" and ways_by_id.has(m["ref"]):
				outers.append(ways_by_id[m["ref"]])
		for ow in _join_rings(outers):
			for piece in Geometry2D.intersect_polygons(ow, sq):
				if not Geometry2D.is_polygon_clockwise(piece) and _area(piece) > 50.0:
					water.append(piece)
				elif _area(piece) > 50.0:
					water.append(piece)
	for w in ways:
		var t2: Dictionary = w["tags"]
		if t2.get("natural", "") == "water" or t2.has("water") or t2.get("landuse", "") == "reservoir":
			var poly2 := _closed_poly(w)
			if poly2.size() >= 3:
				for piece in Geometry2D.intersect_polygons(poly2, sq):
					if _area(piece) > 30.0:
						water.append(piece)
	water = _dedupe_water(water)
	var water_area := 0.0
	for wp in water:
		water_area += _area(wp)
	print("WATER polygons=%d area=%.0f m2 (%.0f%% of map)" % [water.size(), water_area, 100.0 * water_area / (4.0 * HALF * HALF)])

	# ---------------- green ----------------
	var greens: Array = []
	for w in ways:
		var t3: Dictionary = w["tags"]
		if t3.get("leisure", "") in ["park", "garden", "pitch", "playground"] or t3.get("landuse", "") in ["grass", "forest", "recreation_ground", "meadow", "cemetery"] or t3.get("amenity", "") == "grave_yard":
			var poly3 := _closed_poly(w)
			if poly3.size() >= 3:
				for piece in Geometry2D.intersect_polygons(poly3, sq):
					if _area(piece) > 40.0:
						greens.append(piece)

	# ---------------- roads ----------------
	var roads: Array = [] # {pts, w, major, name}
	for w in ways:
		var t4: Dictionary = w["tags"]
		var hw: String = t4.get("highway", "")
		if not ROAD_W.has(hw) or t4.get("area", "") == "yes":
			continue
		var pts2 := _way_pts(w)
		if pts2.size() < 2:
			continue
		var inside := false
		for p in pts2:
			if _in_square(p, -20.0):
				inside = true
				break
		if inside:
			var wd: float = ROAD_W[hw]
			if t4.has("lanes"):
				wd = maxf(wd, String(t4["lanes"]).to_float() * 3.2)
			roads.append({"pts": pts2, "w": wd, "major": hw in MAJOR, "name": String(t4.get("name", ""))})

	# ---------------- buildings ----------------
	var blds: Array = []
	var skipped_landmark := 0
	var skipped_water := 0
	for w in ways:
		var t5: Dictionary = w["tags"]
		if not t5.has("building") or t5.has("highway"):
			continue
		if LANDMARKS.has(t5.get("name", "")):
			skipped_landmark += 1
			continue
		var poly4 := _closed_poly(w)
		if poly4.size() < 3:
			continue
		var c := _centroid(poly4)
		if not _in_square(c, 6.0):
			continue
		var area := _area(poly4)
		if area < 12.0:
			continue
		if _in_clear_rect(c):
			skipped_landmark += 1
			continue
		var in_lm := false
		for l in landmarks:
			var lc: Vector2 = (c - l["pos"]).rotated(l["angle"])
			if absf(lc.x) < l["size"].x * 0.5 + 2.0 and absf(lc.y) < l["size"].y * 0.5 + 2.0 and l["kind"] != "iqbal_maidan":
				in_lm = true
		if in_lm:
			skipped_landmark += 1
			continue
		var wet := false
		for wp2 in water:
			if Geometry2D.is_point_in_polygon(c, wp2):
				wet = true
		if wet:
			skipped_water += 1
			continue
		var h := _height(w, area)
		var r2 := _min_rect(poly4)
		var fill: float = area / maxf(1.0, r2["size"].x * r2["size"].y)
		var cand: bool = area >= 40.0 and area <= 900.0 and fill >= 0.72 and minf(r2["size"].x, r2["size"].y) >= 5.0 and h <= 26.0
		blds.append({"id": w["id"], "poly": poly4, "c": c, "h": h, "cand": cand, "area": area})
	var osm_count := blds.size()
	var infill := _infill(blds, roads, water, greens, landmarks)
	blds.append_array(infill)
	# Spread the per-building (enterable-candidate) nodes evenly over the map:
	# bucket candidates into 60 m cells and pick round-robin across cells.
	# (Sorting by hash(id) clustered them: consecutive OSM ids hash alike.)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261128
	var buckets: Dictionary = {}
	for b in blds:
		if b["cand"]:
			var key := Vector2i(floori(b["c"].x / 60.0), floori(b["c"].y / 60.0))
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(b)
	var keys: Array = buckets.keys()
	keys.sort()
	for k in keys:
		var arr: Array = buckets[k]
		for i in range(arr.size() - 1, 0, -1): # deterministic shuffle
			var j := rng.randi_range(0, i)
			var tmp = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
	var individual := {}
	var round_i := 0
	var cand_total := 0
	for k in keys:
		cand_total += (buckets[k] as Array).size()
	while individual.size() < mini(MAX_INDIVIDUAL, cand_total):
		for k in keys:
			var arr2: Array = buckets[k]
			if round_i < arr2.size() and individual.size() < MAX_INDIVIDUAL:
				individual[arr2[round_i]["id"]] = true
		round_i += 1
	print("BUILDINGS osm=%d infill=%d candidates=%d individual=%d merged=%d (skipped: %d landmark, %d water)" % [osm_count, infill.size(), cand_total, individual.size(), blds.size() - individual.size(), skipped_landmark, skipped_water])

	# ---------------- scene ----------------
	var root := Node3D.new()
	root.name = "OldBhopal"
	var bnode := Node3D.new()
	bnode.name = "map_osm_buildings"
	root.add_child(bnode)
	bnode.owner = root

	var wall_m := _mat("wall", Color(0.85, 0.78, 0.66))
	var roof_m := _mat("roof", Color(0.55, 0.47, 0.40))
	var chunk_walls: Array = []
	for i in 4:
		chunk_walls.append(_mat("chunk_wall_%d" % i, Color(0.85, 0.78, 0.66), true))
	var chunk_roof := _mat("chunk_roof", Color(0.60, 0.52, 0.44), true)

	var chunk_st: Dictionary = {} # Vector2i -> [wall0..3, roof]
	for b in blds:
		var hv: int = abs(hash(String(b["id"])))
		var tint := 0.86 + float(hv % 17) / 17.0 * 0.2
		var col := Color(tint, tint, tint)
		if individual.has(b["id"]):
			var c2: Vector2 = b["c"]
			var local := PackedVector2Array()
			for p in b["poly"]:
				local.append(p - c2)
			var sw := SurfaceTool.new()
			sw.begin(Mesh.PRIMITIVE_TRIANGLES)
			var sr := SurfaceTool.new()
			sr.begin(Mesh.PRIMITIVE_TRIANGLES)
			_extrude(sw, sr, local, b["h"], col)
			var mesh := sw.commit()
			mesh.surface_set_material(0, wall_m)
			sr.commit(mesh)
			mesh.surface_set_material(1, roof_m)
			var mi := MeshInstance3D.new()
			mi.name = "b_%s" % b["id"]
			mi.mesh = mesh
			mi.position = Vector3(c2.x, 0.0, c2.y)
			bnode.add_child(mi)
			mi.owner = root
		else:
			var cell := Vector2i(floori((b["c"].x + HALF) / CELL), floori((b["c"].y + HALF) / CELL))
			if not chunk_st.has(cell):
				var arr: Array = []
				for i in 5:
					var s := SurfaceTool.new()
					s.begin(Mesh.PRIMITIVE_TRIANGLES)
					arr.append(s)
				chunk_st[cell] = arr
			var sts: Array = chunk_st[cell]
			_extrude(sts[hv % 4], sts[4], b["poly"], b["h"], col)
	var chunks := Node3D.new()
	chunks.name = "BuildingChunks"
	root.add_child(chunks)
	chunks.owner = root
	for cell in chunk_st:
		var sts2: Array = chunk_st[cell]
		var cm := ArrayMesh.new()
		var si := 0
		for i in 5:
			var s2: SurfaceTool = sts2[i]
			var arrs := s2.commit_to_arrays()
			if arrs.is_empty() or arrs[Mesh.ARRAY_VERTEX] == null or (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			cm.surface_set_material(si, chunk_walls[i] if i < 4 else chunk_roof)
			si += 1
		var cmi := MeshInstance3D.new()
		cmi.name = "chunk_%d_%d" % [cell.x, cell.y]
		cmi.mesh = cm
		chunks.add_child(cmi)
		cmi.owner = root

	# Ground layers (visual only: meta no_col keeps them out of trimesh collision)
	var ground := Node3D.new()
	ground.name = "GroundLayers"
	ground.set_meta("no_col", true)
	root.add_child(ground)
	ground.owner = root
	var g_st := SurfaceTool.new()
	g_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gp in greens:
		_flat_poly(g_st, gp, Y_GREEN, Color.WHITE)
	_add_layer(ground, root, "Parks", g_st, _plain_mat("park", Color(0.30, 0.45, 0.22), 0.95))
	var rmin := SurfaceTool.new()
	rmin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rmaj := SurfaceTool.new()
	rmaj.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_tris: Array = []
	for rd in roads:
		_ribbon(rmaj if rd["major"] else rmin, rd["pts"], rd["w"], Y_ROAD_MAJOR if rd["major"] else Y_ROAD, road_tris, bool(rd["major"]))
	_add_layer(ground, root, "Roads", rmin, _plain_mat("road", Color(0.24, 0.24, 0.25), 0.92))
	_add_layer(ground, root, "MainRoads", rmaj, _plain_mat("road_major", Color(0.18, 0.18, 0.20), 0.85))
	var w_st := SurfaceTool.new()
	w_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water_tris: Array = []
	for wp3 in water:
		_flat_poly(w_st, wp3, Y_WATER, Color.WHITE, water_tris)
	var wmat := _plain_mat("water", Color(0.08, 0.30, 0.44), 0.10)
	wmat.metallic = 0.12
	wmat.metallic_specular = 0.85
	var wmi := _add_layer(ground, root, "Water", w_st, wmat)
	if wmi:
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add_roof_props(root, blds)
	_add_street_props(root, blds, roads, water)

	var scene := PackedScene.new()
	scene.pack(root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/map"))
	var err := ResourceSaver.save(scene, "res://assets/map/old_bhopal.scn", ResourceSaver.FLAG_COMPRESS)
	print("SCENE saved err=%d" % err)

	_write_minimap(blds, greens, water, water_tris, road_tris, roads, landmarks)
	var road_labels := _collect_road_labels(roads)
	var water_labels := _collect_water_labels(water)
	var road_spawns := _collect_road_spawns(roads, blds, water)
	_write_data(water, landmarks, areas, water_labels, road_labels, road_spawns)

# Joins open outer ways of a multipolygon into closed rings.
func _join_rings(ws: Array) -> Array:
	var segs: Array = []
	for w in ws:
		var pts := _way_pts(w)
		if pts.size() >= 2:
			segs.append(pts)
	var rings: Array = []
	while not segs.is_empty():
		var ring: PackedVector2Array = segs.pop_back()
		var grew := true
		while grew and ring[0].distance_to(ring[ring.size() - 1]) > 0.01:
			grew = false
			for i in segs.size():
				var s: PackedVector2Array = segs[i]
				var tail: Vector2 = ring[ring.size() - 1]
				if s[0].distance_to(tail) < 0.01:
					ring.append_array(s.slice(1))
				elif s[s.size() - 1].distance_to(tail) < 0.01:
					var rs := s.duplicate()
					rs.reverse()
					ring.append_array(rs.slice(1))
				else:
					continue
				segs.remove_at(i)
				grew = true
				break
		if ring.size() >= 4:
			ring.remove_at(ring.size() - 1)
			rings.append(ring)
	return rings

static func _dedupe_water(polys: Array) -> Array:
	# Drop pieces fully inside a bigger water polygon (pond mapped inside the lake).
	polys.sort_custom(func(a, b): return _area(a) > _area(b))
	var out: Array = []
	for p in polys:
		var c := _centroid(p)
		var inside := false
		for q in out:
			if Geometry2D.is_point_in_polygon(c, q):
				inside = true
		if not inside:
			out.append(p)
	return out

static func _extrude(sw: SurfaceTool, sr: SurfaceTool, poly: PackedVector2Array, h: float, col: Color) -> void:
	var n := poly.size()
	# Outward side: test a point just to the right of the first edge.
	var e0 := (poly[1] - poly[0]).normalized()
	var probe := (poly[0] + poly[1]) * 0.5 + Vector2(e0.y, -e0.x) * 0.05
	var flip := Geometry2D.is_point_in_polygon(probe, poly)
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var e := (b - a)
		if e.length() < 0.01:
			continue
		var nn := Vector2(e.y, -e.x).normalized()
		if flip:
			nn = -nn
		var nrm := Vector3(nn.x, 0.0, nn.y)
		var a0 := Vector3(a.x, 0.0, a.y)
		var b0 := Vector3(b.x, 0.0, b.y)
		var a1 := Vector3(a.x, h, a.y)
		var b1 := Vector3(b.x, h, b.y)
		_tri(sw, a0, b0, b1, nrm, col)
		_tri(sw, a0, b1, a1, nrm, col)
	_flat_poly(sr, poly, h, col)

static func _ribbon(st: SurfaceTool, pts: PackedVector2Array, w: float, y: float, tris_out: Array, is_major: bool = false) -> void:
	if pts.size() < 2:
		return
	var hw: float = w * 0.5
	var curb_w: float = 0.48
	var y_skirt: float = -0.10 # anchors curb skirts below BaseGround (-0.08) so zero gaps or sky/blue bleed ever show
	var col_deck := Color(1.0 if is_major else 0.0, 1.0, 0.0, 1.0)
	var col_skirt := Color(1.0 if is_major else 0.0, 0.0, 0.0, 1.0)

	# Precompute clean deduplicated polyline vertices & mitered left/right edges
	var clean_pts: Array[Vector2] = [pts[0]]
	for i in range(1, pts.size()):
		if pts[i].distance_to(clean_pts[clean_pts.size() - 1]) >= 0.15:
			clean_pts.append(pts[i])
	if clean_pts.size() < 2:
		return

	var l_pts: Array[Vector2] = []
	var r_pts: Array[Vector2] = []
	var l_curb: Array[Vector2] = []
	var r_curb: Array[Vector2] = []
	var v_coords: Array[float] = []
	var cum_v: float = 0.0
	var count: int = clean_pts.size()
	for i in count:
		if i > 0:
			cum_v += clean_pts[i].distance_to(clean_pts[i - 1])
		v_coords.append(cum_v)
		var dir: Vector2
		if i == 0:
			dir = (clean_pts[1] - clean_pts[0]).normalized()
		elif i == count - 1:
			dir = (clean_pts[i] - clean_pts[i - 1]).normalized()
		else:
			var d1: Vector2 = (clean_pts[i] - clean_pts[i - 1]).normalized()
			var d2: Vector2 = (clean_pts[i + 1] - clean_pts[i]).normalized()
			var n1 := Vector2(-d1.y, d1.x)
			var n2 := Vector2(-d2.y, d2.x)
			var miter := (n1 + n2)
			if miter.length_squared() < 0.01:
				miter = n1
			else:
				miter = miter.normalized()
			var denom: float = maxf(absf(miter.dot(n1)), 0.45)
			var m_len: float = minf(hw / denom, hw * 1.75)
			l_pts.append(clean_pts[i] + miter * m_len)
			r_pts.append(clean_pts[i] - miter * m_len)
			l_curb.append(clean_pts[i] + miter * (m_len + curb_w))
			r_curb.append(clean_pts[i] - miter * (m_len + curb_w))
			continue
		var nn := Vector2(-dir.y, dir.x)
		l_pts.append(clean_pts[i] + nn * hw)
		r_pts.append(clean_pts[i] - nn * hw)
		l_curb.append(clean_pts[i] + nn * (hw + curb_w))
		r_curb.append(clean_pts[i] - nn * (hw + curb_w))

	for i in range(count - 1):
		var a := clean_pts[i]
		var b := clean_pts[i + 1]
		if (absf(a.x) > HALF + 40.0 and absf(b.x) > HALF + 40.0) or (absf(a.y) > HALF + 40.0 and absf(b.y) > HALF + 40.0):
			continue
		var v0: float = v_coords[i]
		var v1: float = v_coords[i + 1]
		var la := Vector3(l_pts[i].x, y, l_pts[i].y)
		var lb := Vector3(l_pts[i + 1].x, y, l_pts[i + 1].y)
		var rb := Vector3(r_pts[i + 1].x, y, r_pts[i + 1].y)
		var ra := Vector3(r_pts[i].x, y, r_pts[i].y)
		# Main road deck quad (seamless miter join -> zero coplanar overlap at bends!)
		_tri_uv(st, la, lb, rb, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), col_deck, col_deck, col_deck, Vector3.UP)
		_tri_uv(st, la, rb, ra, Vector2(0.0, v0), Vector2(1.0, v1), Vector2(1.0, v0), col_deck, col_deck, col_deck, Vector3.UP)
		tris_out.append([l_pts[i], l_pts[i + 1], r_pts[i + 1], hw])
		tris_out.append([l_pts[i], r_pts[i + 1], r_pts[i], hw])

		# Solid sloped concrete curb skirts along left and right edges (eliminates horizon/ground slivers)
		var lca := Vector3(l_curb[i].x, y_skirt, l_curb[i].y)
		var lcb := Vector3(l_curb[i + 1].x, y_skirt, l_curb[i + 1].y)
		var n_l := (lb - la).cross(lca - la)
		var nl_n: Vector3 = (Vector3.UP + Vector3(-n_l.x, 0.0, -n_l.z)).normalized() if n_l.length_squared() > 0.0001 else Vector3.UP
		_tri_uv(st, lca, lcb, lb, Vector2(-0.12, v0), Vector2(-0.12, v1), Vector2(0.0, v1), col_skirt, col_skirt, col_deck, nl_n)
		_tri_uv(st, lca, lb, la, Vector2(-0.12, v0), Vector2(0.0, v1), Vector2(0.0, v0), col_skirt, col_deck, col_deck, nl_n)

		var rca := Vector3(r_curb[i].x, y_skirt, r_curb[i].y)
		var rcb := Vector3(r_curb[i + 1].x, y_skirt, r_curb[i + 1].y)
		_tri_uv(st, ra, rb, rcb, Vector2(1.0, v0), Vector2(1.0, v1), Vector2(1.12, v1), col_deck, col_deck, col_skirt, Vector3.UP)
		_tri_uv(st, ra, rcb, rca, Vector2(1.0, v0), Vector2(1.12, v1), Vector2(1.12, v0), col_deck, col_skirt, col_skirt, Vector3.UP)

static func _mat(nm: String, col: Color, vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = nm
	m.albedo_color = col
	m.roughness = 0.85
	m.vertex_color_use_as_albedo = vcol
	return m

static func _plain_mat(nm: String, col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = nm
	m.albedo_color = col
	m.roughness = rough
	return m

static func _add_layer(parent: Node3D, owner_n: Node, nm: String, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var arrs := st.commit_to_arrays()
	if arrs.is_empty() or arrs[Mesh.ARRAY_VERTEX] == null or (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.set_meta("no_col", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.owner = owner_n
	return mi

# ---------------- minimap image ----------------
# Indian flat-roof life: black plastic water tanks on most roofs and a stair
# cabin ("mumty") on many. Saved as plain data — one node per kind per 260 m
# cell, meta "xf" = PackedFloat32Array [x, y, z, yaw, scale, ...] relative to
# the node — because headless builds use a dummy renderer that drops
# MultiMesh instance data. RealMap.build_roof_props() turns them into
# MultiMeshes at load (one draw call each, culled past ~220 m).
func _add_roof_props(root: Node3D, blds: Array) -> void:
	var props := Node3D.new()
	props.name = "RoofProps"
	props.set_meta("no_col", true)
	root.add_child(props)
	props.owner = root
	var tanks: Dictionary = {}   # Vector2i -> PackedFloat32Array (world)
	var cabins: Dictionary = {}
	for b in blds:
		var poly: PackedVector2Array = b["poly"]
		var h: float = b["h"]
		if b["area"] < 30.0 or h < 4.0 or poly.size() < 3:
			continue
		var hv: int = abs(hash(String(b["id"]) + "roof"))
		var c: Vector2 = b["c"]
		var cell := Vector2i(floori((c.x + HALF) / CELL), floori((c.y + HALF) / CELL))
		var n := poly.size()
		var edge := poly[1] - poly[0]
		var yaw := -atan2(edge.y, edge.x)
		if hv % 10 < 7:
			var p := c + (poly[hv % n] - c) * 0.45
			if not Geometry2D.is_point_in_polygon(p, poly):
				p = c
			var ta: PackedFloat32Array = tanks.get(cell, PackedFloat32Array())
			ta.append_array([p.x, h, p.y, float(hv % 628) / 100.0, 0.85 + float(hv % 5) * 0.08])
			tanks[cell] = ta # packed arrays are copied out of a Dictionary
		if (hv / 10) % 3 == 0 and b["area"] > 60.0:
			var q := c + (poly[(hv / 7 + n / 2) % n] - c) * 0.35
			if Geometry2D.is_point_in_polygon(q, poly):
				var ca: PackedFloat32Array = cabins.get(cell, PackedFloat32Array())
				ca.append_array([q.x, h, q.y, yaw, 1.0])
				cabins[cell] = ca
	var total := [0, 0]
	for pair in [[tanks, "tank"], [cabins, "cabin"]]:
		var d: Dictionary = pair[0]
		for cell in d:
			var centre := Vector3(-HALF + (float(cell.x) + 0.5) * CELL, 0.0, -HALF + (float(cell.y) + 0.5) * CELL)
			var xs: PackedFloat32Array = d[cell]
			for i in range(0, xs.size(), 5):
				xs[i] -= centre.x
				xs[i + 2] -= centre.z
			var node := Node3D.new()
			node.name = "%s_%d_%d" % [pair[1], cell.x, cell.y]
			node.position = centre
			node.set_meta("kind", pair[1])
			node.set_meta("xf", xs)
			props.add_child(node)
			node.owner = root
			total[0 if pair[1] == "tank" else 1] += xs.size() / 5
	print("ROOF props tanks=%d cabins=%d" % total)

# ---------------- street life (zone by zone) ----------------
# Areas that have had their street-detail pass (world x, z rects).
# Zone 6 = royal quadrangle round Iqbal Maidan.
const STREET_DETAIL_RECTS := [
	Rect2(-160.0, 290.0, 570.0, 370.0),  # zone 6: royal quadrangle
	Rect2(-650.0, -650.0, 500.0, 500.0), # zone 1: Taj-ul-Masajid + talabs
	Rect2(410.0, -60.0, 240.0, 460.0),  # zone 5: Chowk bazaar (Jama Masjid, Azad Market, Ibrahimpura)
	Rect2(-650.0, 150.0, 490.0, 500.0), # zone 7: Upper Lake shore (VIP Road, Raja Bhoj statue)
	Rect2(150.0, -80.0, 260.0, 370.0),  # zone 4: Peer Gate + Peetal Nagri (city centre)
	Rect2(-150.0, -650.0, 800.0, 590.0), # zone 2: Aliganj + Jumerati (north, Hamidia Road)
	Rect2(-650.0, -150.0, 800.0, 440.0), # zone 3: Hamidia Hospital campus (west)
]
# Bazaar cores: cloth canopies over the lanes, kerbside stalls, more handcarts.
const BAZAAR_RECTS := [
	Rect2(440.0, -40.0, 210.0, 360.0),  # Chowk round Jama Masjid + Azad Market
	Rect2(240.0, 50.0, 130.0, 130.0),   # Peetal Nagri brassware market
]
const STREET_CELL := 65.0 # small groups so street props cull tightly (~120 m)
const SHOP_COLS := [Color(0.20, 0.42, 0.75), Color(0.15, 0.55, 0.35), Color(0.85, 0.42, 0.12), Color(0.72, 0.16, 0.14), Color(0.90, 0.75, 0.20), Color(0.55, 0.25, 0.55)]
const SIGN_COLS := [Color(0.95, 0.85, 0.20), Color(0.85, 0.15, 0.12), Color(0.15, 0.35, 0.80), Color(0.10, 0.55, 0.30), Color(0.95, 0.95, 0.92), Color(0.95, 0.50, 0.10)]
const BIKE_COLS := [Color(0.08, 0.08, 0.09), Color(0.70, 0.10, 0.10), Color(0.15, 0.25, 0.60), Color(0.62, 0.62, 0.64)]
const RAIL_COL := Color(0.88, 0.88, 0.85)
# Zone 3: the medical-college campus (OSM amenity=hospital area).
const CAMPUS_NAME := "Gandhi Medical College and Hamidia Hospital"
const HOSPITAL_C := Vector2(-430.0, 210.0) # main hospital block (largest footprint on campus)
const TREE_COLS := [Color(0.20, 0.38, 0.15), Color(0.26, 0.42, 0.17), Color(0.17, 0.33, 0.14), Color(0.30, 0.44, 0.20)]
# Peetal Nagri ("brass town"): stalls piled with brass and copper vessels.
const BRASS_RECT := Rect2(240.0, 50.0, 130.0, 130.0)
const BRASS_COLS := [Color(0.80, 0.62, 0.22), Color(0.72, 0.42, 0.20), Color(0.86, 0.70, 0.30), Color(0.62, 0.36, 0.18)]

const CANOPY_COLS := [Color(0.80, 0.16, 0.14), Color(0.95, 0.55, 0.12), Color(0.92, 0.80, 0.25), Color(0.18, 0.40, 0.72), Color(0.86, 0.84, 0.78), Color(0.16, 0.52, 0.34), Color(0.70, 0.20, 0.50)]

func _in_bazaar(p: Vector2) -> bool:
	for r in BAZAAR_RECTS:
		if (r as Rect2).has_point(p):
			return true
	return false

# Kerbside stall: wooden counter piled with goods, two poles and a sloping
# cloth canopy. `out` = unit direction from the road towards the kerb.
func _put_stall(put: Callable, p: Vector2, out: Vector2, rng: RandomNumberGenerator) -> void:
	var yaw := atan2(out.x, out.y)      # local +Z = away from the road
	var along := Vector2(out.y, -out.x)
	put.call("box", Vector3(p.x, 0.45, p.y), yaw, 0.0, Vector3(1.9, 0.9, 1.0), Color(0.40, 0.27, 0.16))
	var goods: Color = BRASS_COLS[rng.randi() % BRASS_COLS.size()] if BRASS_RECT.has_point(p) else [Color(0.85, 0.30, 0.15), Color(0.90, 0.75, 0.25), Color(0.35, 0.60, 0.25), Color(0.80, 0.78, 0.70), Color(0.55, 0.25, 0.45)][rng.randi() % 5]
	put.call("box", Vector3(p.x, 1.02, p.y), yaw, 0.0, Vector3(1.7, 0.24, 0.8), goods)
	for s in [-1.0, 1.0]:
		var q: Vector2 = p + along * (s * 0.9) - out * 0.45
		put.call("box", Vector3(q.x, 1.15, q.y), yaw, 0.0, Vector3(0.06, 2.3, 0.06), Color(0.30, 0.22, 0.14))
	put.call("box", Vector3(p.x, 2.35, p.y), yaw, -0.2, Vector3(2.3, 0.05, 1.7), CANOPY_COLS[rng.randi() % CANOPY_COLS.size()])

func _in_detail_zone(p: Vector2) -> bool:
	for r in STREET_DETAIL_RECTS:
		if (r as Rect2).has_point(p):
			return true
	return false

# Per instance: [x, y, z, yaw, pitch, sx, sy, sz, r, g, b] (11 floats),
# stored per 260 m cell and kind as node meta; RealMap.build_street_props()
# turns them into MultiMeshes at load (headless builds can't keep them).
func _add_street_props(root: Node3D, blds: Array, roads: Array, water: Array) -> void:
	var props := Node3D.new()
	props.name = "StreetProps"
	props.set_meta("no_col", true)
	root.add_child(props)
	props.owner = root
	var data: Dictionary = {}  # "kind|cx|cy" -> PackedFloat32Array
	var put := func(kind: String, p: Vector3, yaw: float, pitch: float, sc: Vector3, col: Color) -> void:
		var cell := Vector2i(floori((p.x + HALF) / STREET_CELL), floori((p.z + HALF) / STREET_CELL))
		var key := "%s|%d|%d" % [kind, cell.x, cell.y]
		var arr: PackedFloat32Array = data.get(key, PackedFloat32Array())
		arr.append_array([p.x, p.y, p.z, yaw, pitch, sc.x, sc.y, sc.z, col.r, col.g, col.b])
		data[key] = arr
	# Road segments in the detail zones (with half widths).
	var segs: Array = []
	for rd in roads:
		var pts: PackedVector2Array = rd["pts"]
		for i in pts.size() - 1:
			if _in_detail_zone(pts[i]) or _in_detail_zone(pts[i + 1]):
				segs.append([pts[i], pts[i + 1], float(rd["w"]) * 0.5, rd["major"]])
	var zone_blds: Array = []
	for b in blds:
		if _in_detail_zone(b["c"]):
			zone_blds.append(b)
	var inside_bld := func(p: Vector2) -> bool: # (or in a lake)
		for b in zone_blds:
			if (b["c"] as Vector2).distance_to(p) < 40.0 and Geometry2D.is_point_in_polygon(p, b["poly"]):
				return true
		for wp in water:
			if Geometry2D.is_point_in_polygon(p, wp):
				return true
		return false
	# --- Stone embankments + lakeside walk round the talabs ---
	var shore := 0
	var shore_run := 0.0 # metres of walk laid so far (spaces posts + lamps)
	var lamps := 0
	for wp in water:
		var wpoly: PackedVector2Array = wp
		for i in wpoly.size():
			var a: Vector2 = wpoly[i]
			var c: Vector2 = wpoly[(i + 1) % wpoly.size()]
			var L := a.distance_to(c)
			if L < 0.5 or not (_in_detail_zone(a) and _in_detail_zone(c)):
				continue
			if absf(a.x) > HALF - 2.0 or absf(a.y) > HALF - 2.0 or absf(c.x) > HALF - 2.0 or absf(c.y) > HALF - 2.0:
				continue # clipped map edge, not a real shore
			var dvec := (c - a) / L
			var nrm := Vector2(-dvec.y, dvec.x)
			var mid := (a + c) * 0.5
			if Geometry2D.is_point_in_polygon(mid + nrm * 0.6, wpoly):
				nrm = -nrm # nrm now points inland
			var yaw := atan2(-dvec.y, dvec.x) # local X along the shore
			put.call("box", Vector3(mid.x, 0.22, mid.y), yaw, 0.0, Vector3(L + 0.35, 0.44, 0.45), Color(0.66, 0.60, 0.52))
			var wk := mid + nrm * 1.45
			put.call("box", Vector3(wk.x, 0.04, wk.y), yaw, 0.0, Vector3(L + 0.35, 0.08, 2.5), Color(0.74, 0.70, 0.63))
			# White railing on the embankment, ornamental lamps along the walk.
			var rl := mid + nrm * 0.05
			for ry in [0.78, 1.12]:
				put.call("box", Vector3(rl.x, ry, rl.y), yaw, 0.0, Vector3(L, 0.07, 0.07), RAIL_COL)
			var t := fmod(shore_run, 2.5)
			while t < L:
				var pp := a + dvec * t + nrm * 0.05
				put.call("box", Vector3(pp.x, 0.8, pp.y), yaw, 0.0, Vector3(0.09, 0.72, 0.09), RAIL_COL)
				t += 2.5
			var lt := 22.0 - fmod(shore_run, 22.0)
			while lt < L:
				var lp := a + dvec * lt + nrm * 2.55
				if not inside_bld.call(lp):
					put.call("lamp", Vector3(lp.x, 0.0, lp.y), yaw, 0.0, Vector3.ONE, Color.WHITE)
					lamps += 1
				lt += 22.0
			shore_run += L
			shore += 1
	var road_gap := func(p: Vector2) -> float: # distance past the kerb of the nearest road
		var best := 999.0
		for s in segs:
			var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
			best = minf(best, p.distance_to(q) - float(s[2]))
		return best
	# --- Gandhi Medical College + Hamidia Hospital campus: shade trees ---
	var campus := PackedVector2Array()
	for w in ways:
		if String((w["tags"] as Dictionary).get("name", "")) == CAMPUS_NAME:
			campus = _closed_poly(w)
	var trees := 0
	if campus.size() >= 3:
		var crng := RandomNumberGenerator.new()
		crng.seed = 4242
		var bb := Rect2(campus[0], Vector2.ZERO)
		for cp in campus:
			bb = bb.expand(cp)
		var tx := bb.position.x
		while tx < bb.end.x:
			var tz := bb.position.y
			while tz < bb.end.y:
				var tp := Vector2(tx + crng.randf_range(-4.5, 4.5), tz + crng.randf_range(-4.5, 4.5))
				tz += 13.0
				if not Geometry2D.is_point_in_polygon(tp, campus) or road_gap.call(tp) < 2.5:
					continue
				var clear := true
				for o in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
					if inside_bld.call(tp + o):
						clear = false
						break
				if clear:
					var ts := crng.randf_range(0.85, 1.35)
					put.call("tree", Vector3(tp.x, 0.0, tp.y), crng.randf() * TAU, 0.0, Vector3(ts, ts, ts), TREE_COLS[crng.randi() % TREE_COLS.size()])
					trees += 1
			tx += 13.0
	# --- Shop fronts on walls facing a road ---
	var shops := 0
	for b in zone_blds:
		var poly: PackedVector2Array = b["poly"]
		if float(b["h"]) < 3.5 or float(b["area"]) < 25.0:
			continue
		var n := poly.size()
		var e0 := (poly[1] - poly[0]).normalized()
		var probe := (poly[0] + poly[1]) * 0.5 + Vector2(e0.y, -e0.x) * 0.05
		var flip := Geometry2D.is_point_in_polygon(probe, poly)
		for i in n:
			var a: Vector2 = poly[i]
			var c: Vector2 = poly[(i + 1) % n]
			var len := a.distance_to(c)
			if len < 3.5:
				continue
			var e := (c - a) / len
			var nn := Vector2(e.y, -e.x)
			if flip:
				nn = -nn
			var mid := (a + c) * 0.5
			if road_gap.call(mid + nn * 1.5) > 3.0:
				continue
			var hv: int = abs(hash(String(b["id"]) + str(i)))
			if hv % 10 < 2:
				continue
			var yaw := atan2(nn.x, nn.y)
			var w := minf(len * 0.8, 6.5)
			var open := hv % 5 < 2
			var shutter_col: Color = Color(0.07, 0.065, 0.06) if open else [Color(0.50, 0.50, 0.52), Color(0.30, 0.45, 0.55), Color(0.35, 0.50, 0.35)][hv % 3]
			put.call("box", Vector3(mid.x + nn.x * 0.06, 1.35, mid.y + nn.y * 0.06), yaw, 0.0, Vector3(w, 2.7, 0.1), shutter_col)
			put.call("box", Vector3(mid.x + nn.x * 0.7, 3.0, mid.y + nn.y * 0.7), yaw, 0.26, Vector3(w + 0.4, 0.06, 1.4), SHOP_COLS[(hv / 5) % SHOP_COLS.size()])
			var sign_idx: int = (hv / 31) % 16
			if mid.x < -140.0 and mid.y > 40.0:
				sign_idx = [0, 7, 1, 15, 0, 12, 7, 10][hv % 8] # Hamidia Medical / Sultania Clinic / Kamla Park Cafe near campus
			elif BRASS_RECT.has_point(mid):
				sign_idx = [14, 14, 4, 3, 5, 14][(hv / 7) % 6] # Peetal Nagri Brassware & hardware
			elif mid.x > 360.0:
				sign_idx = [2, 9, 11, 5, 13, 3, 6, 8][(hv / 11) % 8] # Chowk Bazaar / Saraf / Taj Cloth / Bismillah Bakery
			put.call("sign", Vector3(mid.x + nn.x * 0.14, 3.75, mid.y + nn.y * 0.14), yaw, 0.0, Vector3(w * 0.85, 0.92, 0.10), Color(float(sign_idx) / 15.0, 1.0, 1.0))
			shops += 1
	# --- Poles + wires, bikes and handcarts along the roads ---
	var poles := 0
	var bikes := 0
	var carts := 0
	var canopies := 0
	var stalls := 0
	var ambulances := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	for rd in roads:
		var pts2: PackedVector2Array = rd["pts"]
		var hw: float = float(rd["w"]) * 0.5
		var since_pole := 14.0
		var since_bike := 0.0
		var since_canopy := 0.0
		var last_pole := Vector3.INF
		for i in pts2.size() - 1:
			var a2: Vector2 = pts2[i]
			var c2: Vector2 = pts2[i + 1]
			var L := a2.distance_to(c2)
			if L < 0.5:
				continue
			var dir := (c2 - a2) / L
			var side := Vector2(-dir.y, dir.x)
			var yaw2 := atan2(dir.x, dir.y)
			var t := 0.0
			while t < L:
				var step := minf(2.0, L - t)
				t += step
				since_pole += step
				since_bike += step
				var p2 := a2 + dir * t
				if not _in_detail_zone(p2):
					last_pole = Vector3.INF
					continue
				if since_pole >= 28.0:
					var pp := p2 + side * (hw + 0.9)
					if not inside_bld.call(pp):
						var pole := Vector3(pp.x, 0.0, pp.y)
						put.call("pole", pole, yaw2, 0.0, Vector3.ONE, Color.WHITE)
						if last_pole != Vector3.INF and last_pole.distance_to(pole) < 40.0:
							var midw := (last_pole + pole) * 0.5
							var d3 := pole - last_pole
							var wyaw := atan2(d3.x, d3.z) - PI * 0.5
							for k in 2:
								var o := Vector3(cos(-wyaw + PI * 0.5), 0, sin(-wyaw + PI * 0.5)) * (0.35 * (float(k) * 2.0 - 1.0))
								put.call("box", midw + o + Vector3(0, 7.35 - 0.25 * float(k), 0), wyaw, 0.0, Vector3(d3.length(), 0.05, 0.05), Color(0.05, 0.05, 0.05))
						last_pole = pole
						poles += 1
					since_pole = 0.0
				var baz := _in_bazaar(p2)
				if baz and hw <= 3.5:
					since_canopy += step
					if since_canopy >= 6.0:
						since_canopy = 0.0
						if rng.randf() < 0.5: # cloth canopy strung across the lane
							var cc: Color = CANOPY_COLS[rng.randi() % CANOPY_COLS.size()]
							put.call("box", Vector3(p2.x, 4.3 + rng.randf_range(0.0, 0.5), p2.y), yaw2 + rng.randf_range(-0.12, 0.12), rng.randf_range(-0.08, 0.08), Vector3(hw * 2.0 + 1.4, 0.05, rng.randf_range(2.6, 3.6)), cc)
							canopies += 1
				if since_bike >= (6.0 if baz else 9.0):
					since_bike = 0.0
					var r := rng.randf()
					var sgn := 1.0 if rng.randf() < 0.5 else -1.0
					var bp := p2 + side * sgn * (hw + 0.7)
					if baz and hw >= 3.0 and r < 0.3:
						var spos := p2 + side * sgn * (hw + 1.0)
						if not inside_bld.call(spos) and not inside_bld.call(p2 + side * sgn * (hw + 1.9)):
							_put_stall(put, spos, side * sgn, rng)
							stalls += 1
						continue
					if baz:
						r = r * 0.62
					if r < 0.22 and not inside_bld.call(bp):
						put.call("cart", Vector3(bp.x, 0.0, bp.y), yaw2 + rng.randf_range(-0.2, 0.2), 0.0, Vector3.ONE, Color.WHITE)
						carts += 1
	for key in data:
		var parts := String(key).split("|")
		var cell := Vector2i(int(parts[1]), int(parts[2]))
		var centre := Vector3(-HALF + (float(cell.x) + 0.5) * STREET_CELL, 0.0, -HALF + (float(cell.y) + 0.5) * STREET_CELL)
		var xs: PackedFloat32Array = data[key]
		for i in range(0, xs.size(), 11):
			xs[i] -= centre.x
			xs[i + 2] -= centre.z
		var node := Node3D.new()
		node.name = "%s_%d_%d" % [parts[0], cell.x, cell.y]
		node.position = centre
		node.set_meta("kind", parts[0])
		node.set_meta("xf", xs)
		props.add_child(node)
		node.owner = root
	print("STREET props shops=%d poles=%d bikes=%d carts=%d shore=%d canopies=%d stalls=%d lamps=%d trees=%d ambulances=%d" % [shops, poles, bikes, carts, shore, canopies, stalls, lamps, trees, ambulances])

func _write_minimap(blds: Array, greens: Array, water: Array, water_tris: Array, road_tris: Array, roads: Array, landmarks: Array) -> void:
	var img := Image.create(MINIMAP_PX, MINIMAP_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.83, 0.80, 0.72))
	var sc := float(MINIMAP_PX) / (HALF * 2.0)
	var to_px := func(p: Vector2) -> Vector2:
		return (p + Vector2(HALF, HALF)) * sc

	# 1. Lush Old Bhopal parks, Kamla Park lawns, Hamidia campus greenery
	for gp in greens:
		for t in _triangulate(gp):
			_fill_tri(img, to_px.call(t[0]), to_px.call(t[1]), to_px.call(t[2]), Color(0.56, 0.72, 0.44))
		for i in (gp as PackedVector2Array).size():
			_fill_seg(img, to_px.call(gp[i]), to_px.call(gp[(i + 1) % gp.size()]), 1.6, Color(0.40, 0.56, 0.31))

	# 2. Cased two-tone road hierarchy (dark asphalt outline + warm road fill + arterial divider)
	for rd in roads:
		var pts: PackedVector2Array = rd["pts"]
		var col_case := Color(0.24, 0.22, 0.20) if rd["major"] else Color(0.46, 0.43, 0.38)
		var r_case := float(rd["w"]) * 0.5 * sc + (2.4 if rd["major"] else 1.5)
		for i in pts.size() - 1:
			_fill_seg(img, to_px.call(pts[i]), to_px.call(pts[i + 1]), r_case, col_case)
	for t in road_tris:
		var is_maj: bool = t[3] >= 5.0
		_fill_tri(img, to_px.call(t[0]), to_px.call(t[1]), to_px.call(t[2]), Color(0.98, 0.86, 0.52) if is_maj else Color(0.95, 0.93, 0.88))
	for rd in roads:
		var pts2: PackedVector2Array = rd["pts"]
		var is_maj2: bool = rd["major"]
		var col_in := Color(0.98, 0.86, 0.52) if is_maj2 else Color(0.95, 0.93, 0.88)
		var r_in := float(rd["w"]) * 0.5 * sc
		for p in pts2:
			_fill_disc(img, to_px.call(p), r_in, col_in)
		if is_maj2:
			for i in pts2.size() - 1:
				_fill_seg(img, to_px.call(pts2[i]), to_px.call(pts2[i + 1]), 0.9, Color(0.84, 0.64, 0.22))

	# 3. Lakes & Talabs: VIP stone embankment + shallow turquoise halo + deep Bhojtal cerulean
	for wp in water:
		var wpoly: PackedVector2Array = wp
		for i in wpoly.size():
			var a: Vector2 = wpoly[i]
			var b: Vector2 = wpoly[(i + 1) % wpoly.size()]
			if absf(a.x) > HALF - 2.0 and absf(b.x) > HALF - 2.0:
				continue
			if absf(a.y) > HALF - 2.0 and absf(b.y) > HALF - 2.0:
				continue
			_fill_seg(img, to_px.call(a), to_px.call(b), 5.0 * sc, Color(0.56, 0.52, 0.45))
			_fill_seg(img, to_px.call(a), to_px.call(b), 2.8 * sc, Color(0.24, 0.55, 0.74))
	for t in water_tris:
		_fill_tri(img, to_px.call(t[0]), to_px.call(t[1]), to_px.call(t[2]), Color(0.11, 0.36, 0.56))
	for wp in water:
		var wpoly2: PackedVector2Array = wp
		for i in wpoly2.size():
			var a2: Vector2 = wpoly2[i]
			var b2: Vector2 = wpoly2[(i + 1) % wpoly2.size()]
			if (absf(a2.x) > HALF - 2.0 and absf(b2.x) > HALF - 2.0) or (absf(a2.y) > HALF - 2.0 and absf(b2.y) > HALF - 2.0):
				continue
			_fill_seg(img, to_px.call(a2), to_px.call(b2), 2.2, Color(0.32, 0.67, 0.84))

	# 4. Old Bhopal building footprints with subtle SE cast shadow + varied sandstone/terracotta roofs
	var off_sh := Vector2(2.8, 2.8)
	for b in blds:
		var tris := _triangulate(b["poly"])
		for t in tris:
			_fill_tri(img, to_px.call(t[0]) + off_sh, to_px.call(t[1]) + off_sh, to_px.call(t[2]) + off_sh, Color(0.56, 0.52, 0.44))
	for b in blds:
		var hv: int = abs(hash(String(b["id"])))
		var roof_col: Color = [Color(0.75, 0.61, 0.49), Color(0.71, 0.56, 0.45), Color(0.66, 0.53, 0.44), Color(0.78, 0.67, 0.54)][hv % 4]
		for t in _triangulate(b["poly"]):
			_fill_tri(img, to_px.call(t[0]), to_px.call(t[1]), to_px.call(t[2]), roof_col)

	# 5. Architectural Landmark Courtyard Silhouettes (heritage stone plinth / hospital campus + marker)
	for l in landmarks:
		if l["kind"] == "iqbal_maidan":
			continue
		var c: Vector2 = l["pos"]
		var hs: Vector2 = l["size"] * 0.5
		var cs: Array = []
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			cs.append(to_px.call(c + (hs * s).rotated(-l["angle"])))
		var is_hosp: bool = String(l["kind"]) == "hamidia_hospital"
		var fill_c := Color(0.92, 0.96, 0.99) if is_hosp else Color(0.89, 0.82, 0.66)
		var border_c := Color(0.16, 0.48, 0.78) if is_hosp else Color(0.74, 0.54, 0.16)
		_fill_tri(img, cs[0], cs[1], cs[2], fill_c)
		_fill_tri(img, cs[0], cs[2], cs[3], fill_c)
		for ei in 4:
			_fill_seg(img, cs[ei], cs[(ei + 1) % 4], 2.0, border_c)
		var cp: Vector2 = to_px.call(c)
		if is_hosp:
			_fill_disc(img, cp, 8.0, Color(0.98, 0.98, 0.98))
			_fill_seg(img, cp + Vector2(-4.5, 0.0), cp + Vector2(4.5, 0.0), 1.8, Color(0.85, 0.14, 0.14))
			_fill_seg(img, cp + Vector2(0.0, -4.5), cp + Vector2(0.0, 4.5), 1.8, Color(0.85, 0.14, 0.14))
		else:
			_fill_disc(img, cp, maxf(4.5, minf(hs.x, hs.y) * 0.25 * sc), Color(0.82, 0.62, 0.20))
			_fill_disc(img, cp, maxf(2.2, minf(hs.x, hs.y) * 0.12 * sc), Color(0.98, 0.92, 0.72))

	img.save_png(ProjectSettings.globalize_path("res://assets/map/old_bhopal_minimap.png"))
	print("MINIMAP saved (%dx%d)" % [MINIMAP_PX, MINIMAP_PX])

static func _fill_seg(img: Image, a: Vector2, b: Vector2, r: float, col: Color) -> void:
	var ab := b - a
	var len_sq := ab.length_squared()
	var mn := a.min(b) - Vector2(r + 1.0, r + 1.0)
	var mx := a.max(b) + Vector2(r + 1.0, r + 1.0)
	var x0 := maxi(0, int(floorf(mn.x)))
	var y0 := maxi(0, int(floorf(mn.y)))
	var x1 := mini(img.get_width() - 1, int(ceilf(mx.x)))
	var y1 := mini(img.get_height() - 1, int(ceilf(mx.y)))
	var r2 := r * r
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0) if len_sq > 0.0001 else 0.0
			if p.distance_squared_to(a + ab * t) <= r2:
				img.set_pixel(x, y, col)

static func _fill_tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var mn := a.min(b).min(c).floor()
	var mx := a.max(b).max(c).ceil()
	var x0 := maxi(0, int(mn.x))
	var y0 := maxi(0, int(mn.y))
	var x1 := mini(img.get_width() - 1, int(mx.x))
	var y1 := mini(img.get_height() - 1, int(mx.y))
	var area := (b - a).cross(c - a)
	if absf(area) < 0.0001:
		return
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var w0 := (b - a).cross(p - a) / area
			var w1 := (c - b).cross(p - b) / area
			var w2 := (a - c).cross(p - c) / area
			if w0 >= -0.02 and w1 >= -0.02 and w2 >= -0.02:
				img.set_pixel(x, y, col)

static func _fill_disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	var rr := maxf(r, 0.6)
	for y in range(maxi(0, int(c.y - rr)), mini(img.get_height() - 1, int(c.y + rr)) + 1):
		for x in range(maxi(0, int(c.x - rr)), mini(img.get_width() - 1, int(c.x + rr)) + 1):
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= rr:
				img.set_pixel(x, y, col)

# ---------------- generated gameplay data ----------------
func _collect_road_labels(roads: Array) -> Array:
	var out: Array = []
	for rd in roads:
		var nm: String = String(rd.get("name", "")).strip_edges()
		if nm == "":
			continue
		var pts: PackedVector2Array = rd["pts"]
		if pts.size() < 2:
			continue
		var mid_i := pts.size() / 2
		var p: Vector2 = pts[mid_i]
		if not _in_square(p, 45.0):
			continue
		var d: Vector2 = pts[mini(pts.size() - 1, mid_i + 1)] - pts[maxi(0, mid_i - 1)]
		var ang := atan2(d.y, d.x) if d.length() > 0.1 else 0.0
		if ang > PI * 0.5: ang -= PI
		elif ang < -PI * 0.5: ang += PI
		var too_close := false
		for ex in out:
			if ex["name"].to_lower() == nm.to_lower() and (ex["pos"] as Vector2).distance_to(p) < 190.0:
				too_close = true
				break
			elif (ex["pos"] as Vector2).distance_to(p) < 85.0:
				too_close = true
				break
		if not too_close:
			out.append({"name": nm, "pos": p, "angle": ang, "major": bool(rd["major"])})
	return out

func _collect_water_labels(water: Array) -> Array:
	var out: Array = []
	for wp in water:
		var area := _area(wp)
		if area < 4000.0:
			continue
		var bb := Rect2((wp as PackedVector2Array)[0], Vector2.ZERO)
		for p in wp:
			bb = bb.expand(p)
		var c := bb.get_center()
		var nm := "Upper Lake"
		if area > 100000.0:
			nm = "Bhojtal (Upper Lake)"
			c = Vector2(-430.0, 520.0)
		elif c.x < -300.0 and c.y < -300.0:
			nm = "Lendiya Talab"
		elif c.x < -105.0 and c.y < -300.0:
			nm = "Motia Talab"
		elif c.x >= -105.0 and c.y < -300.0:
			nm = "Siddique Hasan Talab"
		out.append({"name": nm, "pos": c})
	return out

func _collect_road_spawns(roads: Array, blds: Array, water: Array) -> Array:
	var bgrid: Dictionary = {}
	for b in blds:
		var c: Vector2 = b["c"]
		var k := Vector2i(floori(c.x / GRID), floori(c.y / GRID))
		if not bgrid.has(k):
			bgrid[k] = []
		(bgrid[k] as Array).append(b["poly"])
	var out: Array = []
	var check_clear := func(p: Vector2, rad: float) -> bool:
		if not _in_square(p, 28.0):
			return false
		for wp in water:
			if Geometry2D.is_point_in_polygon(p, wp):
				return false
		var k := Vector2i(floori(p.x / GRID), floori(p.y / GRID))
		for gx in range(k.x - 1, k.x + 2):
			for gy in range(k.y - 1, k.y + 2):
				for poly in bgrid.get(Vector2i(gx, gy), []):
					if Geometry2D.is_point_in_polygon(p, poly):
						return false
					var pn := (poly as PackedVector2Array).size()
					for pi in pn:
						var q := Geometry2D.get_closest_point_to_segment(p, poly[pi], poly[(pi + 1) % pn])
						if q.distance_to(p) < rad:
							return false
		return true

	# Prefer major & wide roads first, then local streets
	var sorted_roads := roads.duplicate()
	sorted_roads.sort_custom(func(a, b): return float(a["w"]) > float(b["w"]))
	for rd in sorted_roads:
		var w: float = float(rd["w"])
		if w < 6.0:
			continue
		var pts: PackedVector2Array = rd["pts"]
		var nm: String = String(rd.get("name", ""))
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg := b - a
			var L := seg.length()
			if L < 14.0:
				continue
			var p := (a + b) * 0.5
			if not check_clear.call(p, 2.4):
				continue
			var min_gap := 68.0
			var near := false
			for s in out:
				if (s["pos"] as Vector2).distance_to(p) < min_gap:
					near = true
					break
			if near:
				continue
			var yaw := atan2(seg.x, seg.y)
			out.append({"pos": p, "yaw": yaw, "wide": w >= 9.0, "street": nm})
			if out.size() >= 48:
				return out
	return out

func _write_data(water: Array, landmarks: Array, areas: Array, water_labels: Array = [], road_labels: Array = [], road_spawns: Array = []) -> void:
	var s := "extends RefCounted\nclass_name MapData\n# GENERATED by tools/osm_build.gd from OpenStreetMap data (c) OpenStreetMap contributors, ODbL.\n# Do not edit by hand; re-run the tool instead.\n\n"
	s += "const LAT0 := %.5f\nconst LON0 := %.5f\nconst HALF := %.1f\nconst WATER_Y := %.2f\n\n" % [LAT0, LON0, HALF, Y_WATER]
	s += "static var WATER: Array = [\n"
	for wp in water:
		var pts: Array = []
		for p in wp:
			pts.append("Vector2(%.1f, %.1f)" % [p.x, p.y])
		s += "\tPackedVector2Array([%s]),\n" % ", ".join(pts)
	s += "]\n\nstatic var LANDMARKS: Array = [\n"
	for l in landmarks:
		s += "\t{\"name\": \"%s\", \"kind\": \"%s\", \"pos\": Vector2(%.1f, %.1f), \"size\": Vector2(%.1f, %.1f), \"angle\": %.4f},\n" % [l["name"], l["kind"], l["pos"].x, l["pos"].y, l["size"].x, l["size"].y, l["angle"]]
	s += "]\n\nstatic var AREAS: Array = [\n"
	for a in areas:
		s += "\t{\"name\": \"%s\", \"pos\": Vector2(%.1f, %.1f), \"kind\": \"%s\"},\n" % [String(a["name"]).replace("\"", "'"), a["pos"].x, a["pos"].y, String(a.get("kind", "area"))]
	s += "]\n\nstatic var WATER_LABELS: Array = [\n"
	for wl in water_labels:
		s += "\t{\"name\": \"%s\", \"pos\": Vector2(%.1f, %.1f)},\n" % [wl["name"], wl["pos"].x, wl["pos"].y]
	s += "]\n\nstatic var ROAD_LABELS: Array = [\n"
	for rl in road_labels:
		s += "\t{\"name\": \"%s\", \"pos\": Vector2(%.1f, %.1f), \"angle\": %.4f, \"major\": %s},\n" % [String(rl["name"]).replace("\"", "'"), rl["pos"].x, rl["pos"].y, rl["angle"], "true" if rl["major"] else "false"]
	s += "]\n\nstatic var ROAD_SPAWNS: Array = [\n"
	for rs in road_spawns:
		s += "\t{\"pos\": Vector2(%.1f, %.1f), \"yaw\": %.4f, \"wide\": %s, \"street\": \"%s\"},\n" % [rs["pos"].x, rs["pos"].y, rs["yaw"], "true" if rs["wide"] else "false", String(rs["street"]).replace("\"", "'")]
	s += "]\n"
	var f := FileAccess.open("res://scripts/map_data.gd", FileAccess.WRITE)
	f.store_string(s)
	f.close()
	print("DATA saved water=%d landmarks=%d areas=%d roads=%d road_spawns=%d" % [water.size(), landmarks.size(), areas.size(), road_labels.size(), road_spawns.size()])

# ---------------- procedural infill ----------------
# OSM maps only part of Old Bhopal's buildings; the real old city is lined
# wall-to-wall with 1-3 storey row houses. Fill the gaps along real streets
# with row houses that avoid mapped buildings, roads, water, parks and
# landmarks. Infill ids start with "f" (deterministic).
const INFILL_MAX := 2600
const GRID := 24.0

func _infill(blds: Array, roads: Array, water: Array, greens: Array, landmarks: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77396
	var bgrid: Dictionary = {} # Vector2i -> Array[PackedVector2Array]
	var add_poly := func(poly: PackedVector2Array) -> void:
		var r := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			r = r.expand(p)
		for gx in range(floori(r.position.x / GRID), floori(r.end.x / GRID) + 1):
			for gy in range(floori(r.position.y / GRID), floori(r.end.y / GRID) + 1):
				var k := Vector2i(gx, gy)
				if not bgrid.has(k):
					bgrid[k] = []
				(bgrid[k] as Array).append(poly)
	for b in blds:
		add_poly.call(b["poly"])
	var rgrid: Dictionary = {} # Vector2i -> Array[[a, b, half_width]]
	for rd in roads:
		var pts: PackedVector2Array = rd["pts"]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var bb: Vector2 = pts[i + 1]
			var r2 := Rect2(a, Vector2.ZERO).expand(bb).grow(rd["w"] * 0.5 + 1.0)
			for gx in range(floori(r2.position.x / GRID), floori(r2.end.x / GRID) + 1):
				for gy in range(floori(r2.position.y / GRID), floori(r2.end.y / GRID) + 1):
					var k2 := Vector2i(gx, gy)
					if not rgrid.has(k2):
						rgrid[k2] = []
					(rgrid[k2] as Array).append([a, bb, rd["w"] * 0.5])
	var out: Array = []
	var order: Array = range(roads.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	for ri in order:
		var rd2: Dictionary = roads[ri]
		var pts2: PackedVector2Array = rd2["pts"]
		var hw: float = rd2["w"] * 0.5
		for i in pts2.size() - 1:
			var a2: Vector2 = pts2[i]
			var b2: Vector2 = pts2[i + 1]
			var seg := b2 - a2
			var L := seg.length()
			if L < 10.0:
				continue
			var d := seg / L
			var n := Vector2(-d.y, d.x)
			for side in [-1.0, 1.0]:
				var t2 := 3.0
				while t2 < L - 3.0 and out.size() < INFILL_MAX:
					var front := rng.randf_range(5.5, 9.5)
					var depth := rng.randf_range(8.0, 13.0)
					if t2 + front > L - 3.0:
						break
					var setback := hw + rng.randf_range(0.8, 2.2)
					var c: Vector2 = a2 + d * (t2 + front * 0.5) + n * side * (setback + depth * 0.5)
					var hf := front * 0.5 - 0.25
					var hd := depth * 0.5
					var poly := PackedVector2Array([
						c - d * hf - n * hd, c + d * hf - n * hd, c + d * hf + n * hd, c - d * hf + n * hd])
					t2 += front
					if not _infill_ok(poly, c, bgrid, rgrid, water, greens, landmarks):
						continue
					add_poly.call(poly)
					var levels: int = [1, 2, 2, 2, 3, 3][rng.randi_range(0, 5)]
					var h := float(levels) * 3.2 + 0.4
					out.append({"id": "f%d" % out.size(), "poly": poly, "c": c, "h": h,
						"cand": front >= 5.5 and depth >= 8.0, "area": front * depth})
	return out

func _infill_ok(poly: PackedVector2Array, c: Vector2, bgrid: Dictionary, rgrid: Dictionary, water: Array, greens: Array, landmarks: Array) -> bool:
	for p in poly:
		if not _in_square(p, 8.0):
			return false
	var probe := PackedVector2Array(poly)
	probe.append(c)
	for p in probe:
		if _in_clear_rect(p):
			return false
	for p in probe:
		for wp in water:
			if Geometry2D.is_point_in_polygon(p, wp):
				return false
		for gp in greens:
			if Geometry2D.is_point_in_polygon(p, gp):
				return false
	for l in landmarks:
		var lc: Vector2 = (c - l["pos"]).rotated(l["angle"])
		var pad := 14.0 if l["kind"] != "raja_bhoj" else 4.0
		if absf(lc.x) < l["size"].x * 0.5 + pad and absf(lc.y) < l["size"].y * 0.5 + pad:
			return false
	var k := Vector2i(floori(c.x / GRID), floori(c.y / GRID))
	# Keep clear of every road ribbon (corners, centre and edge midpoints).
	var tests := PackedVector2Array(probe)
	for i in poly.size():
		tests.append((poly[i] + poly[(i + 1) % poly.size()]) * 0.5)
	for gx in range(k.x - 1, k.x + 2):
		for gy in range(k.y - 1, k.y + 2):
			for s in rgrid.get(Vector2i(gx, gy), []):
				for p in tests:
					var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
					if p.distance_to(q) < s[2] + 0.6:
						return false
			for other in bgrid.get(Vector2i(gx, gy), []):
				if not Geometry2D.intersect_polygons(poly, other).is_empty():
					return false
	return true
