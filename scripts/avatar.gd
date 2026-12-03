class_name Avatar
extends RefCounted
# Customisable fighters: male / female base bodies with Asian faces, skin
# tones, hair, beard and layered clothing (inner wear, top, bottoms, shoes,
# glasses, hats).
#
# A look travels everywhere as a plain character id string
# ("look:g=m,sk=3,..."), so profile saves, party sync, multiplayer and bots
# need no extra plumbing: Characters.build_character_rig() hands such ids
# to Avatar.build_rig(), which builds on the same skeleton (same pivots and
# part names), so every existing animation, armour and weapon pose works.
#
# Clothing is painted into each body segment's texture (skin -> underwear
# -> inner -> bottoms -> top) and the segment mesh is "inflated" where cloth
# covers it, so garments have thickness and hems; collars, hoods, skirts,
# shoes, hats and glasses are real meshes.

const PREFIX := "look:"

const SKIN_TONES := [
	Color(0.93, 0.79, 0.68), Color(0.88, 0.71, 0.57), Color(0.81, 0.63, 0.48), Color(0.73, 0.54, 0.39),
	Color(0.65, 0.47, 0.33), Color(0.56, 0.39, 0.27), Color(0.46, 0.31, 0.21), Color(0.36, 0.24, 0.16),
]
const HAIR_COLS := [
	Color(0.035, 0.03, 0.03), Color(0.11, 0.07, 0.05), Color(0.22, 0.14, 0.08),
	Color(0.36, 0.13, 0.07), Color(0.55, 0.40, 0.22), Color(0.62, 0.62, 0.62),
]
const PALETTE := [
	Color(0.93, 0.93, 0.91), Color(0.07, 0.07, 0.08), Color(0.24, 0.25, 0.27), Color(0.09, 0.13, 0.27),
	Color(0.16, 0.30, 0.62), Color(0.47, 0.66, 0.84), Color(0.33, 0.37, 0.20), Color(0.10, 0.29, 0.18),
	Color(0.42, 0.08, 0.12), Color(0.78, 0.15, 0.14), Color(0.86, 0.62, 0.16), Color(0.74, 0.66, 0.50),
	Color(0.86, 0.52, 0.60), Color(0.46, 0.36, 0.62),
]
const UW_MALE := Color(0.94, 0.94, 0.92)      # plain white nikker
const UW_FEMALE := Color(0.08, 0.08, 0.11)    # black bikini set

const HAIR_M := [["short", "Short"], ["fade", "Crew Cut"], ["sidepart", "Side Part"], ["long", "Long"], ["bun", "Man Bun"]]
const HAIR_F := [["long", "Long"], ["ponytail", "Ponytail"], ["bob", "Bob"], ["bun", "Bun"], ["braid", "Braid"]]
const BEARDS := [["clean", "Clean"], ["stubble", "Stubble"], ["mustache", "Mustache"], ["beard", "Beard"]]

const INNERS := {
	"none": {"label": "None"},
	"vest": {"label": "Vest", "label_f": "Camisole", "hem": 0.95, "sleeve": -1.0, "t": 0.003},
	"thermal": {"label": "Thermal Inner", "hem": 0.94, "sleeve": 0.50, "t": 0.003},
}
const TOPS := {
	"none": {"label": "None"},
	"tee": {"label": "T-Shirt", "hem": 0.93, "sleeve": 0.16, "t": 0.006},
	"polo": {"label": "Polo", "hem": 0.92, "sleeve": 0.15, "t": 0.006},
	"halfshirt": {"label": "Half Shirt", "hem": 0.89, "sleeve": 0.17, "t": 0.008},
	"shirt": {"label": "Full Shirt", "hem": 0.89, "sleeve": 0.505, "t": 0.008},
	"hoodie": {"label": "Hoodie", "hem": 0.90, "sleeve": 0.505, "t": 0.016},
	"kurta": {"label": "Kurta", "hem": 0.60, "sleeve": 0.46, "t": 0.008},
	"jacket": {"label": "Jacket", "hem": 0.92, "sleeve": 0.51, "t": 0.015},
}
const BOTTOMS := {
	"none": {"label": "None"},
	"shorts": {"label": "Shorts", "hem": 0.56, "waist": 1.00, "t": 0.010, "min_thigh": 0.074},
	"jeans": {"label": "Jeans", "hem": 0.085, "waist": 0.99, "t": 0.006, "min_shin": 0.050},
	"chinos": {"label": "Chinos", "hem": 0.085, "waist": 0.99, "t": 0.007, "min_shin": 0.053},
	"joggers": {"label": "Joggers", "hem": 0.10, "waist": 1.00, "t": 0.009},
	"cargo": {"label": "Cargo", "hem": 0.085, "waist": 0.99, "t": 0.012, "min_shin": 0.056, "min_thigh": 0.080},
	"skirt": {"label": "Skirt", "hem": 0.80, "waist": 0.99, "t": 0.004},
}
const SHOES := {"none": {"label": "Barefoot"}, "sneakers": {"label": "Sneakers"}, "boots": {"label": "Boots"},
	"sandals": {"label": "Chappal"}, "formal": {"label": "Formal"}}
const EYES := {"none": {"label": "None"}, "glasses": {"label": "Glasses"}, "aviators": {"label": "Aviators"},
	"shades": {"label": "Shades"}, "goggles": {"label": "Goggles"}}
const HATS := {"none": {"label": "None"}, "cap": {"label": "Cap"}, "beanie": {"label": "Beanie"},
	"topi": {"label": "Bhopali Topi"}, "bucket": {"label": "Bucket Hat"}}

const KEYS := ["g", "sk", "hs", "hc", "bd", "in", "inc", "tp", "tpc", "bt", "btc", "sh", "shc", "ey", "ht", "htc"]
const DEFAULTS := {"g": "m", "sk": 3, "hs": 0, "hc": 0, "bd": 0, "in": "none", "inc": 0, "tp": "none", "tpc": 0,
	"bt": "none", "btc": 3, "sh": "none", "shc": 1, "ey": "none", "ht": "none", "htc": 1}
const BOT_NAMES := ["Aarav", "Kabir", "Ishaan", "Rehan", "Vihaan", "Arjun", "Zoya", "Ananya", "Meera", "Sana",
	"Riya", "Kiara", "Farhan", "Aditi", "Imran", "Nisha", "Dev", "Tara", "Yash", "Noor"]

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _img_cache: Dictionary = {}   # painted Images, shared with worker threads
static var _mutex := Mutex.new()

# ------------------------------------------------------------------ ids
static func is_look(id: String) -> bool:
	return id.begins_with(PREFIX)

static func default_id(gender := "m") -> String:
	var l := DEFAULTS.duplicate()
	l["g"] = gender
	return encode(l)

static func encode(look: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in KEYS:
		parts.append("%s=%s" % [k, str(look.get(k, DEFAULTS[k]))])
	return PREFIX + ",".join(parts)

static func decode(id: String) -> Dictionary:
	var l := DEFAULTS.duplicate()
	if not is_look(id):
		return l
	for kv in id.substr(PREFIX.length()).split(",", false):
		var p := kv.split("=")
		if p.size() != 2 or not DEFAULTS.has(p[0]):
			continue
		l[p[0]] = int(p[1]) if DEFAULTS[p[0]] is int else p[1]
	# Sanitise anything a peer could send us.
	l["g"] = "f" if l["g"] == "f" else "m"
	l["sk"] = clampi(l["sk"], 0, SKIN_TONES.size() - 1)
	l["hs"] = clampi(l["hs"], 0, 4)
	l["hc"] = clampi(l["hc"], 0, HAIR_COLS.size() - 1)
	l["bd"] = clampi(l["bd"], 0, BEARDS.size() - 1) if l["g"] == "m" else 0
	for pair in [["in", INNERS], ["tp", TOPS], ["bt", BOTTOMS], ["sh", SHOES], ["ey", EYES], ["ht", HATS]]:
		if not (pair[1] as Dictionary).has(l[pair[0]]):
			l[pair[0]] = "none"
	for ck in ["inc", "tpc", "btc", "shc", "htc"]:
		l[ck] = clampi(l[ck], 0, PALETTE.size() - 1)
	return l

static func hair_opts(g: String) -> Array:
	return HAIR_F if g == "f" else HAIR_M

static func label_of(table: Dictionary, key: String, g: String) -> String:
	var d: Dictionary = table.get(key, {})
	if g == "f" and d.has("label_f"):
		return d["label_f"]
	return d.get("label", key)

# Same stat block for every custom look (no pay-to-win outfits).
static func data_for(id: String) -> Dictionary:
	var l := decode(id)
	var top_c: Color = PALETTE[l["tpc"]] if l["tp"] != "none" else SKIN_TONES[l["sk"]]
	var bot_c: Color = PALETTE[l["btc"]] if l["bt"] != "none" else (UW_FEMALE if l["g"] == "f" else UW_MALE)
	var desc := []
	for pair in [["tp", TOPS], ["in", INNERS], ["bt", BOTTOMS], ["sh", SHOES], ["ey", EYES], ["ht", HATS]]:
		if l[pair[0]] != "none":
			desc.append(label_of(pair[1], l[pair[0]], l["g"]))
	return {
		"display_name": "Fighter",
		"description": ", ".join(desc) if not desc.is_empty() else "Base outfit",
		"color_primary": top_c,
		"color_secondary": bot_c,
		"skin_tone": SKIN_TONES[l["sk"]],
		"hair_tone": HAIR_COLS[l["hc"]],
		"accessory": "",
		"perk": "none",
		"perk_label": "Balanced",
		"perk_value": 0.0,
		"base_speed": 5.5,
		"base_jump": 5.0,
		"base_hp_regen": 0.0,
		"base_accuracy": 1.0,
		"base_stamina": 110.0,
	}

# A fully dressed random look; seeded so bots can share a small cached pool.
static func random_id(seed_v: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 7919 + 17
	var l := DEFAULTS.duplicate()
	l["g"] = "f" if r.randf() < 0.4 else "m"
	l["sk"] = r.randi_range(1, 6)
	l["hs"] = r.randi_range(0, 4)
	l["hc"] = r.randi_range(0, 3)
	l["bd"] = r.randi_range(0, 3) if l["g"] == "m" else 0
	var tops := ["tee", "polo", "halfshirt", "shirt", "hoodie", "kurta", "jacket"]
	l["tp"] = tops[r.randi() % tops.size()]
	l["in"] = "vest" if l["tp"] == "jacket" else "none"
	var bots := ["jeans", "chinos", "joggers", "cargo", "shorts"]
	if l["g"] == "f":
		bots.append("skirt")
	l["bt"] = bots[r.randi() % bots.size()]
	l["sh"] = ["sneakers", "boots", "sandals", "formal", "sneakers"][r.randi() % 5]
	l["ey"] = ["none", "none", "glasses", "aviators", "shades", "goggles"][r.randi() % 6]
	l["ht"] = ["none", "none", "cap", "beanie", "topi", "bucket"][r.randi() % 6]
	for ck in ["inc", "tpc", "btc", "shc", "htc"]:
		l[ck] = r.randi() % PALETTE.size()
	return encode(l)

static func bot_id() -> String:
	return random_id(randi() % 8) # small pool: textures are cached across bots

static func bot_name() -> String:
	return BOT_NAMES[randi() % BOT_NAMES.size()]

# ------------------------------------------------------------------ body shapes
static func _r(y: float, rx: float, rzf: float, rzb: float, zo: float = 0.0, sq: float = 0.10) -> Dictionary:
	return {"y": y, "rx": rx, "rz_f": rzf, "rz_b": rzb, "z_off": zo, "sq": sq}

# Trunk / limb cross-sections. Male: V-taper (deltoid width 0.39 m down to
# a 0.26 m waist), sloping trapezius into the neck. Female: narrow waist,
# fuller hips and thighs, softer shoulders.
static func _torso_rings(g: String) -> Array:
	if g == "f":
		return [_r(-0.30, 0.154, 0.100, 0.114, -0.006, 0.12), _r(-0.22, 0.138, 0.092, 0.102, -0.002, 0.14),
			_r(-0.12, 0.110, 0.080, 0.084, 0.002, 0.14), _r(-0.02, 0.120, 0.087, 0.087, 0.003, 0.16),
			_r(0.06, 0.137, 0.110, 0.092, 0.004, 0.18), _r(0.11, 0.148, 0.131, 0.094, 0.004, 0.20),
			_r(0.17, 0.156, 0.110, 0.094, 0.000, 0.18), _r(0.225, 0.156, 0.088, 0.088, -0.006, 0.12),
			_r(0.265, 0.110, 0.068, 0.072, -0.006, 0.07), _r(0.298, 0.056, 0.048, 0.050, -0.004, 0.05),
			_r(0.325, 0.040, 0.042, 0.044, -0.003, 0.04)]
	return [_r(-0.30, 0.150, 0.096, 0.104, -0.004, 0.12), _r(-0.22, 0.141, 0.094, 0.098, 0.000, 0.14),
		_r(-0.12, 0.129, 0.090, 0.090, 0.004, 0.16), _r(-0.02, 0.143, 0.102, 0.096, 0.005, 0.18),
		_r(0.06, 0.166, 0.117, 0.106, 0.004, 0.20), _r(0.13, 0.184, 0.125, 0.108, 0.002, 0.20),
		_r(0.20, 0.197, 0.110, 0.104, -0.004, 0.18), _r(0.243, 0.178, 0.090, 0.092, -0.008, 0.12),
		_r(0.283, 0.120, 0.074, 0.077, -0.007, 0.07), _r(0.312, 0.064, 0.056, 0.058, -0.005, 0.05),
		_r(0.335, 0.047, 0.050, 0.052, -0.004, 0.04)]

static func _pelvis_rings(g: String) -> Array:
	if g == "f":
		return [_r(-0.075, 0.146, 0.092, 0.108, 0.0, 0.10), _r(-0.03, 0.163, 0.098, 0.120, 0.0, 0.12),
			_r(0.02, 0.164, 0.099, 0.116, 0.0, 0.14), _r(0.085, 0.154, 0.099, 0.112, -0.004, 0.14)]
	return [_r(-0.075, 0.132, 0.086, 0.094, 0.0, 0.10), _r(-0.03, 0.144, 0.094, 0.102, 0.0, 0.12),
		_r(0.02, 0.148, 0.096, 0.102, 0.0, 0.14), _r(0.085, 0.146, 0.095, 0.098, 0.0, 0.14)]

static func _thigh_rings(g: String) -> Array:
	if g == "f":
		return [_r(-0.425, 0.042, 0.043, 0.042, 0.0, 0.08), _r(-0.36, 0.048, 0.052, 0.050, 0.0, 0.08),
			_r(-0.26, 0.062, 0.068, 0.066, 0.0, 0.10), _r(-0.14, 0.078, 0.082, 0.086, 0.0, 0.10),
			_r(-0.04, 0.092, 0.092, 0.102, -0.004, 0.12), _r(0.032, 0.088, 0.088, 0.098, -0.004, 0.08)]
	return [_r(-0.425, 0.046, 0.047, 0.046, 0.0, 0.08), _r(-0.36, 0.052, 0.058, 0.054, 0.0, 0.08),
		_r(-0.26, 0.067, 0.076, 0.068, 0.0, 0.10), _r(-0.14, 0.079, 0.089, 0.082, 0.0, 0.10),
		_r(-0.04, 0.086, 0.091, 0.092, 0.0, 0.12), _r(0.032, 0.080, 0.084, 0.088, 0.0, 0.08)]

static func _shin_rings(g: String) -> Array:
	var k := 0.90 if g == "f" else 1.0
	return [_r(-0.395, 0.040 * k, 0.041 * k, 0.042 * k, 0.0, 0.10), _r(-0.345, 0.037 * k, 0.038 * k, 0.040 * k, 0.0, 0.08),
		_r(-0.25, 0.046 * k, 0.045 * k, 0.056 * k, 0.0, 0.08), _r(-0.13, 0.057 * k, 0.052 * k, 0.073 * k, 0.0, 0.08),
		_r(-0.045, 0.053 * k, 0.050 * k, 0.061 * k, 0.0, 0.08), _r(0.025, 0.045 * k, 0.046 * k, 0.044 * k, 0.0, 0.08)]

static func _uarm_rings(g: String) -> Array:
	var k := 0.84 if g == "f" else 1.0
	var out := []
	# y, rx, rz front (biceps), rz back (triceps), squareness — the top is a
	# low deltoid cap that tucks into the shoulder instead of poking above it.
	for a in [[-0.285, 0.034, 0.034, 0.035, 0.04], [-0.200, 0.043, 0.047, 0.048, 0.06], [-0.120, 0.049, 0.057, 0.054, 0.08],
			[-0.040, 0.054, 0.056, 0.059, 0.08], [0.012, 0.054, 0.056, 0.057, 0.06], [0.034, 0.045, 0.047, 0.047, 0.04],
			[0.048, 0.027, 0.027, 0.027, 0.02], [0.054, 0.005, 0.005, 0.005, 0.0]]:
		out.append(_r(a[0], a[1] * k, a[2] * k, a[3] * k, 0.0, a[4]))
	return out

static func _farm_rings(g: String) -> Array:
	var k := 0.86 if g == "f" else 1.0
	var out := []
	for a in [[-0.258, 0.027, 0.022, 0.022, 0.12], [-0.230, 0.029, 0.024, 0.024, 0.12], [-0.150, 0.035, 0.033, 0.034, 0.08],
			[-0.060, 0.045, 0.046, 0.045, 0.08], [0.000, 0.041, 0.041, 0.042, 0.04], [0.028, 0.031, 0.031, 0.031, 0.02],
			[0.042, 0.010, 0.010, 0.010, 0.0]]:
		out.append(_r(a[0], a[1] * k, a[2] * k, a[3] * k, 0.0, a[4]))
	return out

# World standing height (trunk / legs) or distance down the arm from the
# shoulder (arms) for a point at local y on a segment.
static func _seg_h(seg: String, y: float) -> float:
	match seg:
		"torso": return 1.20 + y
		"pelvis": return 0.91 + y
		"thigh": return 0.89 + y
		"shin": return 0.47 + y
		"uarm": return -y
		"farm": return 0.275 - y
	return 0.0

static func _is_arm(seg: String) -> bool:
	return seg == "uarm" or seg == "farm"

# ------------------------------------------------------------------ garment coverage
static func _top_def(l: Dictionary) -> Dictionary:
	return {} if l["tp"] == "none" else TOPS.get(l["tp"], {})

static func _in_def(l: Dictionary) -> Dictionary:
	return {} if l["in"] == "none" else INNERS.get(l["in"], {})

static func _bot_def(l: Dictionary) -> Dictionary:
	return {} if l["bt"] == "none" else BOTTOMS.get(l["bt"], {})

# Cloth thickness over a segment at height / arm distance h.
static func _thick(l: Dictionary, seg: String, h: float) -> float:
	var t := 0.0
	var td := _top_def(l)
	var idf := _in_def(l)
	var bd := _bot_def(l)
	if _is_arm(seg):
		for d in [td, idf]:
			if not d.is_empty() and h <= float(d["sleeve"]):
				t = maxf(t, float(d["t"]))
		return t
	if seg == "torso" or seg == "pelvis":
		if h > 1.47:
			return 0.0
		for d in [td, idf]:
			if not d.is_empty() and h >= float(d["hem"]):
				t = maxf(t, float(d["t"]))
	if not bd.is_empty() and h >= float(bd["hem"]) and h <= float(bd["waist"]) + 0.01:
		t = maxf(t, float(bd["t"]))
	return t

static func _dressed_rings(l: Dictionary, seg: String, base: Array) -> Array:
	var bd := _bot_def(l)
	var out := []
	for rr in base:
		var r: Dictionary = (rr as Dictionary).duplicate()
		var h := _seg_h(seg, float(r["y"]))
		var t := _thick(l, seg, h)
		if t > 0.0 and float(r["rx"]) > 0.015:
			r["rx"] = float(r["rx"]) + t
			r["rz_f"] = float(r["rz_f"]) + t
			r["rz_b"] = float(r["rz_b"]) + t
			# Trousers hang straight instead of hugging the calf / thigh.
			var mn := 0.0
			if seg == "shin":
				mn = float(bd.get("min_shin", 0.0))
			elif seg == "thigh":
				mn = float(bd.get("min_thigh", 0.0))
			if mn > 0.0 and h >= float(bd.get("hem", 9.0)):
				r["rx"] = maxf(float(r["rx"]), mn)
				r["rz_f"] = maxf(float(r["rz_f"]), mn)
				r["rz_b"] = maxf(float(r["rz_b"]), mn)
		out.append(r)
	return out

static func _radius_at(rings: Array, y: float) -> Vector2:
	for i in rings.size() - 1:
		var a: Dictionary = rings[i]
		var b: Dictionary = rings[i + 1]
		if y >= float(a["y"]) and y <= float(b["y"]):
			var t := inverse_lerp(float(a["y"]), float(b["y"]), y)
			var rx := lerpf(float(a["rx"]), float(b["rx"]), t)
			var rz := lerpf((float(a["rz_f"]) + float(a["rz_b"])) * 0.5, (float(b["rz_f"]) + float(b["rz_b"])) * 0.5, t)
			return Vector2(rx, rz)
	var e: Dictionary = rings[0] if y < float(rings[0]["y"]) else rings[rings.size() - 1]
	return Vector2(float(e["rx"]), float(e["rz_f"]))

# ------------------------------------------------------------------ painting
const CLEAR := Color(0, 0, 0, 0)

static func _band(h: float, a: float, b: float) -> bool:
	return h >= a and h <= b

# Base underwear: white nikker (male) / black bikini (female).
static func _paint_uw(l: Dictionary, seg: String, h: float, adu: float) -> Color:
	if _is_arm(seg) or seg == "shin":
		return CLEAR
	if l["g"] == "m":
		if _band(h, 0.74, 0.99):
			return Color(0.80, 0.81, 0.83) if h > 0.958 else UW_MALE
		return CLEAR
	var legline := 0.80 + 0.09 * exp(-pow((adu - 0.25) / 0.085, 2.0))
	if seg != "torso" and _band(h, legline, 0.935):
		return UW_FEMALE.lightened(0.10) if h > 0.925 else UW_FEMALE
	if seg == "torso":
		if _band(h, 0.90, 0.935):
			return UW_FEMALE
		# Bikini top: two cups, centre gap, back strap and shoulder straps.
		var cup_top := maxf(1.385 - 0.62 * absf(adu - 0.074), 1.318)
		if adu < 0.19 and _band(h, 1.292, cup_top + 0.0025):
			if adu < 0.009 and h > 1.312:
				return CLEAR
			return _edge(UW_FEMALE, h, cup_top)
		if adu >= 0.19 and _band(h, 1.322, 1.348):
			return UW_FEMALE
		if (absf(adu - 0.074) < 0.011 and _band(h, 1.36, 1.53)) or (absf(adu - 0.426) < 0.011 and _band(h, 1.34, 1.53)):
			return UW_FEMALE
	return CLEAR

static func _paint_inner(l: Dictionary, seg: String, h: float, adu: float) -> Color:
	var d := _in_def(l)
	if d.is_empty():
		return CLEAR
	var c: Color = PALETTE[l["inc"]]
	if _is_arm(seg):
		return c if h <= float(d["sleeve"]) else CLEAR
	if seg != "torso" and seg != "pelvis":
		return CLEAR
	if h < float(d["hem"]):
		return CLEAR
	if l["in"] == "vest":
		var neck := 1.50 - 0.09 * exp(-pow(adu / 0.10, 2.0)) if adu < 0.3 else 1.475
		if h > neck - 0.0025:
			return _edge(c, h, neck)
		if h > 1.36 and adu > 0.16 and adu < 0.34:
			return CLEAR # arm holes
		if h > 1.43 and not (absf(adu - 0.085) < 0.035 or absf(adu - 0.415) < 0.035):
			return CLEAR # straps only over the shoulders
		return c
	# thermal: snug crew neck
	var nk3 := 1.495 - 0.02 * exp(-pow(adu / 0.07, 2.0))
	if h > nk3 - 0.0025:
		return _edge(c, h, nk3)
	return c

static func _paint_bottom(l: Dictionary, seg: String, h: float, adu: float) -> Color:
	var d := _bot_def(l)
	if d.is_empty() or _is_arm(seg):
		return CLEAR
	if h < float(d["hem"]) or h > float(d["waist"]):
		return CLEAR
	var c: Color = PALETTE[l["btc"]]
	var kind: String = l["bt"]
	var seam := absf(adu - 0.25) < 0.007
	if h > float(d["waist"]) - 0.03:
		return c.darkened(0.18) # waistband
	match kind:
		"jeans":
			if seam:
				return c.lightened(0.18)
			if adu < 0.12 and _band(h, 0.38, 0.78) and (seg == "thigh" or seg == "shin"):
				c = c.lightened(0.10 * (1.0 - adu / 0.12)) # worn front fade
			if seg == "pelvis" and adu > 0.36 and _band(h, 0.86, 0.94):
				return c.darkened(0.12) # back pockets
			if h < float(d["hem"]) + 0.012:
				return c.darkened(0.12)
		"chinos", "cargo":
			if seam:
				return c.darkened(0.12)
			if adu < 0.005 and seg != "pelvis":
				return c.lightened(0.10) # pressed crease
			if kind == "cargo" and seg == "thigh" and adu > 0.17 and adu < 0.33 and _band(h, 0.56, 0.72):
				var edge: bool = adu < 0.18 or adu > 0.32 or h < 0.57 or h > 0.71 or _band(h, 0.685, 0.695)
				return c.darkened(0.25) if edge else c.darkened(0.06)
		"joggers":
			if h < float(d["hem"]) + 0.04:
				return c.darkened(0.16) # ribbed cuff
			if absf(adu - 0.25) < 0.012:
				return Color(0.92, 0.92, 0.90) # side stripe
		"shorts":
			if seam:
				return c.darkened(0.14)
			if h < float(d["hem"]) + 0.012:
				return c.darkened(0.10)
	return c

static func _paint_top(l: Dictionary, seg: String, h: float, du: float, adu: float) -> Color:
	var d := _top_def(l)
	if d.is_empty():
		return CLEAR
	var c: Color = PALETTE[l["tpc"]]
	var kind: String = l["tp"]
	if _is_arm(seg):
		var sl := float(d["sleeve"])
		if h > sl:
			return CLEAR
		if (kind == "hoodie" or kind == "shirt" or kind == "jacket") and h > sl - 0.035:
			return c.darkened(0.15) # cuff
		if h > sl - 0.012:
			return c.darkened(0.10) # hem
		return c
	if seg == "thigh" or seg == "shin":
		return CLEAR
	if h < float(d["hem"]):
		return CLEAR
	match kind:
		"tee", "polo":
			var nk := 1.495 - 0.028 * exp(-pow(adu / 0.07, 2.0))
			if h > nk - 0.0025:
				return _edge(c.darkened(0.06), h, nk)
			if kind == "polo" and adu < 0.013 and _band(h, 1.39, 1.50):
				return c.darkened(0.14) if adu > 0.009 or fmod(h, 0.04) < 0.008 else c.lightened(0.05)
			if h < float(d["hem"]) + 0.014:
				return c.darkened(0.08)
		"shirt", "halfshirt":
			var nk2 := 1.50 - 0.06 * exp(-pow(adu / 0.045, 2.0))
			if h > nk2 - 0.0025:
				return _edge(c, h, nk2)
			if adu < 0.004:
				return c.darkened(0.16) # placket
			if adu < 0.008 and fmod(h, 0.075) < 0.012:
				return Color(0.90, 0.90, 0.88) # buttons
			if du < -0.06 and du > -0.13 and _band(h, 1.28, 1.36):
				var edge := du > -0.067 or du < -0.123 or h < 1.287 or h > 1.35
				return c.darkened(0.18) if edge else c # chest pocket
		"hoodie":
			if h > 1.50:
				return CLEAR
			if h < float(d["hem"]) + 0.04:
				return c.darkened(0.15) # rib hem
			if adu < 0.10 and _band(h, 0.97, 1.10):
				var edge2 := adu > 0.092 or h > 1.092
				return c.darkened(0.22) if edge2 else c.darkened(0.05) # kangaroo pocket
		"kurta":
			if h > 1.50:
				return CLEAR
			if adu < 0.012 and _band(h, 1.30, 1.50):
				return c.lerp(Color(0.85, 0.68, 0.30), 0.55) # embroidered placket
			if h > 1.47:
				return c.lerp(Color(0.85, 0.68, 0.30), 0.40) # mandarin collar line
		"jacket":
			if h > 1.50:
				return CLEAR
			if adu < 0.05:
				return CLEAR # open front shows what's underneath
			if adu < 0.062:
				return c.darkened(0.25) # zip / lapel edge
			if h < float(d["hem"]) + 0.03:
				return c.darkened(0.15)
	return c

static func _skin_px(l: Dictionary, seg: String, h: float, du: float, adu: float, skin: Color) -> Color:
	var c := skin
	if seg == "torso":
		if l["g"] == "m":
			c = c.darkened(0.06 * exp(-pow((h - 1.30) / 0.012, 2.0)) * smoothstep(0.16, 0.04, adu)) # pec line
			c = c.darkened(0.05 * exp(-pow(adu / 0.006, 2.0)) * float(_band(h, 1.02, 1.28))) # linea alba
		else:
			c = c.darkened(0.08 * exp(-pow((h - 1.292) / 0.010, 2.0)) * smoothstep(0.17, 0.05, adu)) # under-bust
		c = c.darkened(0.25 * exp(-pow((h - 1.075) / 0.006, 2.0) - pow(adu / 0.006, 2.0))) # navel
		c = c.lightened(0.04 * exp(-pow((h - 1.48) / 0.015, 2.0)) * smoothstep(0.14, 0.05, absf(adu - 0.06))) # collarbones
	return c

static func _px(l: Dictionary, seg: String, h: float, du: float, skin: Color) -> Color:
	# Top-most layer first; a layer with 0 < alpha < 1 (soft garment edge)
	# is blended over whatever lies beneath it.
	var adu := absf(du)
	var c0 := _paint_top(l, seg, h, du, adu)
	if c0.a >= 1.0:
		return c0
	var c1 := _paint_bottom(l, seg, h, adu)
	if c1.a >= 1.0:
		return _over(c1, c0)
	var c2 := _paint_inner(l, seg, h, adu)
	if c2.a >= 1.0:
		return _over(_over(c2, c1), c0)
	var c3 := _paint_uw(l, seg, h, adu)
	var base := c3 if c3.a >= 1.0 else _over(_skin_px(l, seg, h, du, adu, skin), c3)
	return _over(_over(_over(base, c2), c1), c0)

static func _over(under: Color, top: Color) -> Color:
	if top.a <= 0.0:
		return under
	return Color(lerpf(under.r, top.r, top.a), lerpf(under.g, top.g, top.a), lerpf(under.b, top.b, top.a), 1.0)

# Colour c with coverage that fades over ~5 mm below the edge height.
static func _edge(c: Color, h: float, edge: float) -> Color:
	var a := clampf((edge - h) / 0.005 + 0.5, 0.0, 1.0)
	return Color(c.r, c.g, c.b, a) if a > 0.0 else CLEAR

# Whether any garment touches this segment (else plain skin, no texture).
static func _seg_dressed(l: Dictionary, seg: String) -> bool:
	if _is_arm(seg):
		return float(_top_def(l).get("sleeve", -1.0)) > -0.07 + (0.0 if seg == "uarm" else 0.275) \
			or float(_in_def(l).get("sleeve", -1.0)) > -0.07 + (0.0 if seg == "uarm" else 0.275)
	return true

# Texture cache key: only the settings that can change this segment.
static func _tex_key(l: Dictionary, seg: String) -> String:
	var k := "%s|%s|%d" % [seg, l["g"], l["sk"]]
	if seg == "thigh" or seg == "shin":
		return k + "|%s|%d" % [l["bt"], l["btc"]]
	if _is_arm(seg):
		return k + "|%s|%d|%s|%d" % [l["tp"], l["tpc"], l["in"], l["inc"]]
	return k + "|%s|%d|%s|%d|%s|%d" % [l["tp"], l["tpc"], l["in"], l["inc"], l["bt"], l["btc"]]

static func _seg_tex(l: Dictionary, seg: String, rings: Array, w: int, hpx: int) -> Texture2D:
	var key := _tex_key(l, seg)
	if _tex_cache.has(key):
		return _tex_cache[key]
	if _tex_cache.size() > 400:
		_tex_cache.clear()
	var tex := ImageTexture.create_from_image(_seg_image(l, seg, rings, w, hpx))
	_tex_cache[key] = tex
	return tex

# Painting only touches Images, so it can run on a worker thread (prewarm).
static func _seg_image(l: Dictionary, seg: String, rings: Array, w: int, hpx: int) -> Image:
	var key := _tex_key(l, seg)
	_mutex.lock()
	var cached: Image = _img_cache.get(key)
	_mutex.unlock()
	if cached:
		return cached
	var skin: Color = SKIN_TONES[l["sk"]]
	var data := PackedByteArray()
	data.resize(w * hpx * 3)
	var n := rings.size()
	for py in hpx:
		var v := float(py) / float(hpx - 1)
		var f := v * float(n - 1)
		var i := mini(int(f), n - 2)
		var y := lerpf(float(rings[i]["y"]), float(rings[i + 1]["y"]), f - float(i))
		var h := _seg_h(seg, y)
		for px in w:
			var du := (float(px) + 0.5) / float(w) - 0.5
			var pc := _px(l, seg, h, du, skin)
			var o := (py * w + px) * 3
			data[o] = int(clampf(pc.r, 0.0, 1.0) * 255.0)
			data[o + 1] = int(clampf(pc.g, 0.0, 1.0) * 255.0)
			data[o + 2] = int(clampf(pc.b, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(w, hpx, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	_store_img(key, img)
	return img

static func _store_img(key: String, img: Image) -> void:
	_mutex.lock()
	if _img_cache.size() > 500:
		_img_cache.clear()
	_img_cache[key] = img
	_mutex.unlock()

static func _tex_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.74
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.disable_receive_shadows = true
	m.rim_enabled = true
	m.rim = 0.14
	m.rim_tint = 0.7
	return m

static func _seg_part(l: Dictionary, seg: String, base: Array, w: int, hpx: int, segs: int) -> MeshInstance3D:
	var rings := _dressed_rings(l, seg, base)
	var mkey := "av_%s_%s_%s" % [seg, l["g"], str(rings.hash())]
	var mesh := Characters._loft_mesh(mkey, rings, segs, true, true)
	var mat := _tex_mat(_seg_tex(l, seg, rings, w, hpx))
	return Characters._mesh_part(mesh, Vector3.ZERO, mat)

static func _cloth(c: Color, rough := 0.86) -> StandardMaterial3D:
	return Characters._cloth_mat(c, rough)

static func _ring_part(rings: Array, y: float, thick: float, h: float, mat: Material) -> MeshInstance3D:
	var rz := _radius_at(rings, y)
	var cyl := Characters._cyl(1.0, 1.0, h, 18)
	return Characters._mesh_part(cyl, Vector3(0, y, 0), mat, Vector3.ZERO, Vector3(rz.x + thick, 1.0, rz.y + thick))

# ------------------------------------------------------------------ face
static func _head_key(l: Dictionary) -> String:
	var hs: String = hair_opts(l["g"])[l["hs"]][0]
	return "head|%s|%d|%d|%d|%s" % [l["g"], l["sk"], l["hc"], l["bd"], "fade" if hs == "fade" else "x"]

static func _head_mat(l: Dictionary) -> StandardMaterial3D:
	var key := _head_key(l)
	if _mat_cache.has(key):
		return _mat_cache[key]
	# Same shading as the body segments so the neck joins without a seam.
	var m := _tex_mat(ImageTexture.create_from_image(_head_image(l)))
	m.roughness = 0.62
	_mat_cache[key] = m
	return m

static func _head_image(l: Dictionary) -> Image:
	var key := _head_key(l)
	_mutex.lock()
	var cached: Image = _img_cache.get(key)
	_mutex.unlock()
	if cached:
		return cached
	var hs: String = hair_opts(l["g"])[l["hs"]][0]
	var img := AvatarHead.paint(l["g"] == "f", SKIN_TONES[l["sk"]], HAIR_COLS[l["hc"]], int(l["bd"]), hs == "fade")
	_store_img(key, img)
	return img

static func _build_face(l: Dictionary, head: Node3D) -> void:
	var fem: bool = l["g"] == "f"
	var skin: Color = SKIN_TONES[l["sk"]]
	var hair: Color = HAIR_COLS[l["hc"]]
	var mp := Characters._mesh_part
	head.add_child(mp.call(AvatarHead.mesh(fem), Vector3.ZERO, _head_mat(l)))
	# Ears: rim + inner bowl, set against the side of the skull.
	var ear_mat := Characters._skin_mat(skin.darkened(0.04))
	var ear_in := Characters._skin_mat(skin.darkened(0.20))
	var es := 0.92 if fem else 1.0
	var ear_x: float = AvatarHead.base_point(0.121, PI * 0.5, AvatarHead._shape(fem)).x * (0.955 if fem else 1.0)
	for side in [-1.0, 1.0]:
		var ep := Vector3(side * (ear_x + 0.004), 0.121 * (0.955 if fem else 1.0), -0.012)
		head.add_child(mp.call(Characters._sphere(0.024 * es, 14), ep, ear_mat, Vector3(-8, side * -22, side * -4), Vector3(0.30, 1.0, 0.62)))
		head.add_child(mp.call(Characters._sphere(0.013 * es, 10), ep + Vector3(side * 0.0035, -0.002, 0.003), ear_in, Vector3(-8, side * -22, 0), Vector3(0.22, 0.78, 0.46)))
		head.add_child(mp.call(Characters._sphere(0.008 * es, 10), ep + Vector3(side * 0.001, -0.021 * es, 0.004), ear_mat, Vector3.ZERO, Vector3(0.45, 0.9, 0.7))) # lobe
	# Eyes sit in the sockets; only an almond of each eyeball shows.
	var sclera := Characters._mat(Color(0.84, 0.80, 0.76), 0.0, 0.18)
	var iris := Characters._mat(Color(0.16, 0.09, 0.05), 0.1, 0.12)
	var pupil := Characters._mat(Color(0.02, 0.015, 0.012), 0.2, 0.06)
	for side in [-1.0, 1.0]:
		var fp := AvatarHead.face_point(side * 0.031 * (0.955 if fem else 1.0), 0.138 * (0.955 if fem else 1.0), fem)
		# Eyeball pokes ~5 mm out of the socket skin: the visible part is a
		# ~28 x 10 mm almond (narrower on the Asian eye), outer corner lifted.
		var c := fp + Vector3(0, 0, -0.0035)
		var tilt := Vector3(0, 0, side * -5)
		head.add_child(mp.call(Characters._sphere(0.0118, 18), c, sclera, tilt, Vector3(1.30, 0.44 if not fem else 0.47, 0.70)))
		head.add_child(mp.call(Characters._sphere(0.0056, 16), c + Vector3(0, 0.0003, 0.0076), iris, tilt, Vector3(1.0, 1.0, 0.30)))
		head.add_child(mp.call(Characters._sphere(0.0024, 10), c + Vector3(0, 0.0003, 0.0090), pupil, tilt, Vector3(1.0, 1.0, 0.25)))

static func _build_hair(l: Dictionary, head: Node3D) -> void:
	var fem: bool = l["g"] == "f"
	var hs: String = hair_opts(l["g"])[l["hs"]][0]
	var hm := Characters._hair_mat(HAIR_COLS[l["hc"]]).duplicate() as StandardMaterial3D
	hm.normal_scale = 0.16 # soft strand sheen, not plastic grooves
	hm.roughness = 0.58
	var mp := Characters._mesh_part
	head.add_child(mp.call(AvatarHead.hair_mesh(fem, hs), Vector3.ZERO, hm))
	var hatted: bool = l["ht"] != "none"
	var dbl := hm.duplicate() as StandardMaterial3D
	dbl.cull_mode = BaseMaterial3D.CULL_DISABLED
	match hs:
		"sidepart":
			if not hatted:
				head.add_child(mp.call(Characters._capsule(0.03, 0.10, 12), Vector3(0.012, 0.236, 0.045), hm, Vector3(0, 80, 88), Vector3(1.0, 1.0, 0.55)))
		"bun":
			if hatted:
				head.add_child(mp.call(Characters._sphere(0.026, 12), Vector3(0, 0.12, -0.112), hm))
			elif fem:
				head.add_child(mp.call(Characters._sphere(0.036, 14), Vector3(0, 0.245, -0.075), hm, Vector3.ZERO, Vector3(1.0, 0.9, 1.0)))
			else:
				head.add_child(mp.call(Characters._sphere(0.027, 12), Vector3(0, 0.215, -0.098), hm))
		"long":
			var y_end := -0.20 if fem else -0.03
			var rings := [_r(y_end, 0.084, -0.03, 0.050 if fem else 0.085, -0.06 if fem else -0.03, 0.08),
				_r(lerpf(y_end, 0.10, 0.5), 0.090, -0.03, 0.078 if fem else 0.098, -0.04 if fem else -0.02, 0.08),
				_r(0.10, 0.086, -0.02, 0.104, -0.012, 0.08), _r(0.20, 0.080, -0.01, 0.108, -0.008, 0.08)]
			head.add_child(mp.call(Characters._loft_mesh("av_long_" + l["g"], rings, 20, false, false), Vector3.ZERO, dbl))
		"ponytail":
			head.add_child(mp.call(Characters._sphere(0.016, 10), Vector3(0, 0.185, -0.103), hm))
			head.add_child(mp.call(Characters._capsule(0.024, 0.22, 12), Vector3(0, 0.08, -0.128), hm, Vector3(-14, 0, 0), Vector3(1.0, 1.0, 0.85)))
		"bob":
			var br := [_r(-0.005, 0.088, -0.01, 0.096, -0.008, 0.08), _r(0.05, 0.092, 0.0, 0.108, -0.008, 0.08),
				_r(0.13, 0.090, 0.02, 0.114, -0.008, 0.08), _r(0.21, 0.083, 0.04, 0.110, -0.007, 0.08)]
			head.add_child(mp.call(Characters._loft_mesh("av_bob", br, 22, false, false), Vector3.ZERO, dbl))
		"braid":
			for i in 7:
				var t := float(i) / 6.0
				head.add_child(mp.call(Characters._sphere(lerpf(0.024, 0.014, t), 10), Vector3(0, lerpf(0.14, -0.16, t), lerpf(-0.112, -0.135, t)), hm, Vector3.ZERO, Vector3(1.0, 1.25, 0.9)))

# ------------------------------------------------------------------ accessories
static func _build_eyewear(l: Dictionary, head: Node3D) -> void:
	var mp := Characters._mesh_part
	match l["ey"]:
		"glasses":
			var fr := Characters._mat(Color(0.10, 0.08, 0.07), 0.3, 0.35)
			var lens := Characters._mat(Color(0.85, 0.90, 0.95, 0.22), 0.0, 0.05)
			for side in [-1.0, 1.0]:
				var rim := TorusMesh.new()
				rim.inner_radius = 0.0158
				rim.outer_radius = 0.0192
				head.add_child(mp.call(rim, Vector3(side * 0.029, 0.144, 0.088), fr, Vector3(90, 0, 0), Vector3(1.1, 1.0, 0.85)))
				head.add_child(mp.call(Characters._cyl(0.016, 0.016, 0.002, 16), Vector3(side * 0.029, 0.144, 0.088), lens, Vector3(90, 0, 0), Vector3(1.1, 1.0, 0.85)))
				head.add_child(mp.call(Characters._box(Vector3(0.004, 0.004, 0.090)), Vector3(side * 0.069, 0.147, 0.043), fr))
			head.add_child(mp.call(Characters._box(Vector3(0.018, 0.004, 0.005)), Vector3(0, 0.148, 0.089), fr))
		"aviators":
			var gold := Characters._mat(Color(0.80, 0.66, 0.32), 0.88, 0.22)
			var lens2 := Characters._mat(Color(0.12, 0.10, 0.06, 0.88), 0.6, 0.08)
			for side in [-1.0, 1.0]:
				head.add_child(mp.call(Characters._cyl(0.021, 0.016, 0.005, 16), Vector3(side * 0.030, 0.141, 0.089), lens2, Vector3(90, 0, side * -6), Vector3(1.0, 1.0, 1.1)))
				head.add_child(mp.call(Characters._cyl(0.023, 0.018, 0.003, 16), Vector3(side * 0.030, 0.141, 0.087), gold, Vector3(90, 0, side * -6), Vector3(1.0, 1.0, 1.1)))
				head.add_child(mp.call(Characters._box(Vector3(0.003, 0.003, 0.090)), Vector3(side * 0.069, 0.147, 0.043), gold))
			head.add_child(mp.call(Characters._box(Vector3(0.026, 0.003, 0.004)), Vector3(0, 0.153, 0.091), gold))
			head.add_child(mp.call(Characters._box(Vector3(0.018, 0.003, 0.004)), Vector3(0, 0.144, 0.091), gold))
		"shades":
			var blk := Characters._mat(Color(0.05, 0.05, 0.06), 0.2, 0.3)
			var lens3 := Characters._mat(Color(0.04, 0.05, 0.07, 0.92), 0.7, 0.06)
			for side in [-1.0, 1.0]:
				head.add_child(mp.call(Characters._box(Vector3(0.038, 0.028, 0.006)), Vector3(side * 0.030, 0.145, 0.088), blk, Vector3(0, side * -8, 0)))
				head.add_child(mp.call(Characters._box(Vector3(0.032, 0.022, 0.003)), Vector3(side * 0.030, 0.144, 0.0915), lens3, Vector3(0, side * -8, 0)))
				head.add_child(mp.call(Characters._box(Vector3(0.005, 0.007, 0.090)), Vector3(side * 0.069, 0.150, 0.043), blk))
			head.add_child(mp.call(Characters._box(Vector3(0.080, 0.007, 0.007)), Vector3(0, 0.157, 0.089), blk))
		"goggles":
			var band := Characters._mat(Color(0.08, 0.08, 0.09), 0.0, 0.8)
			var lens4 := Characters._mat(Color(0.95, 0.55, 0.12, 0.85), 0.85, 0.06)
			var brd := [_r(0.132, 0.081, 0.096, 0.108, -0.006, 0.10), _r(0.160, 0.081, 0.096, 0.108, -0.006, 0.10)]
			head.add_child(mp.call(Characters._loft_mesh("av_goggle_band", brd, 22, false, false), Vector3.ZERO, band))
			head.add_child(mp.call(Characters._capsule(0.025, 0.112, 12), Vector3(0, 0.145, 0.091), band, Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.55)))
			head.add_child(mp.call(Characters._capsule(0.021, 0.104, 12), Vector3(0, 0.145, 0.097), lens4, Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.45)))

static func _build_hat(l: Dictionary, hat: Node3D) -> void:
	if l["ht"] == "none":
		return
	var c: Color = PALETTE[l["htc"]]
	var mp := Characters._mesh_part
	var cm := _cloth(c)
	match l["ht"]:
		"cap":
			var cr := [_r(0.168, 0.086, 0.098, 0.111, -0.006, 0.10), _r(0.212, 0.084, 0.096, 0.108, -0.006, 0.10),
				_r(0.246, 0.071, 0.082, 0.093, -0.006, 0.08), _r(0.268, 0.044, 0.051, 0.058, -0.006, 0.04), _r(0.276, 0.006, 0.007, 0.008, -0.006, 0.0)]
			hat.add_child(mp.call(Characters._loft_mesh("av_cap", cr, 24, true, true), Vector3.ZERO, cm))
			hat.add_child(mp.call(Characters._cyl(0.066, 0.066, 0.008, 20), Vector3(0, 0.176, 0.108), cm, Vector3(-6, 0, 0), Vector3(1.05, 1.0, 0.92)))
			hat.add_child(mp.call(Characters._sphere(0.007, 8), Vector3(0, 0.275, -0.006), _cloth(c.darkened(0.2))))
			hat.add_child(mp.call(Characters._box(Vector3(0.03, 0.018, 0.004)), Vector3(0, 0.212, 0.101), Characters._mat(Color(0.95, 0.95, 0.92), 0.0, 0.6), Vector3(-22, 0, 0)))
		"beanie":
			var br := [_r(0.155, 0.086, 0.098, 0.111, -0.006, 0.10), _r(0.215, 0.083, 0.095, 0.108, -0.006, 0.10),
				_r(0.262, 0.066, 0.076, 0.088, -0.006, 0.08), _r(0.288, 0.030, 0.034, 0.040, -0.006, 0.02), _r(0.294, 0.004, 0.004, 0.004, -0.006, 0.0)]
			hat.add_child(mp.call(Characters._loft_mesh("av_beanie", br, 24, true, true), Vector3.ZERO, cm))
			hat.add_child(mp.call(Characters._cyl(0.089, 0.090, 0.036, 24), Vector3(0, 0.168, -0.006), _cloth(c.darkened(0.12)), Vector3.ZERO, Vector3(1.0, 1.0, 1.17)))
		"topi":
			var tr := [_r(0.178, 0.081, 0.094, 0.107, -0.005, 0.12), _r(0.236, 0.078, 0.090, 0.103, -0.005, 0.12),
				_r(0.252, 0.060, 0.070, 0.080, -0.005, 0.10), _r(0.257, 0.004, 0.004, 0.004, -0.005, 0.0)]
			hat.add_child(mp.call(Characters._loft_mesh("av_topi", tr, 24, true, true), Vector3.ZERO, cm, Vector3(-4, 0, 0)))
			hat.add_child(mp.call(Characters._cyl(0.080, 0.082, 0.016, 24), Vector3(0, 0.190, -0.005), Characters._mat(Color(0.82, 0.66, 0.28), 0.7, 0.3), Vector3(-4, 0, 0), Vector3(1.0, 1.0, 1.15)))
		"bucket":
			var bkr := [_r(0.168, 0.086, 0.098, 0.111, -0.006, 0.14), _r(0.255, 0.076, 0.087, 0.098, -0.006, 0.14),
				_r(0.268, 0.004, 0.004, 0.004, -0.006, 0.0)]
			hat.add_child(mp.call(Characters._loft_mesh("av_bucket", bkr, 24, true, true), Vector3.ZERO, cm))
			var brim := [_r(0.140, 0.128, 0.140, 0.150, -0.006, 0.10), _r(0.172, 0.087, 0.099, 0.112, -0.006, 0.12)]
			var bm := _cloth(c.darkened(0.06))
			bm.cull_mode = BaseMaterial3D.CULL_DISABLED
			hat.add_child(mp.call(Characters._loft_mesh("av_bucket_brim", brim, 24, false, false), Vector3.ZERO, bm))

static func _build_foot(l: Dictionary, ankle: Node3D, skin_m: Material) -> void:
	var mp := Characters._mesh_part
	var kind: String = l["sh"]
	var c: Color = PALETTE[l["shc"]]
	var fk := 0.92 if l["g"] == "f" else 1.0
	var bare := [_r(-0.068, 0.038 * fk, 0.118 * fk, 0.050, 0.030, 0.22), _r(-0.050, 0.040 * fk, 0.116 * fk, 0.054, 0.030, 0.20),
		_r(-0.030, 0.036 * fk, 0.084 * fk, 0.050, 0.016, 0.16), _r(-0.008, 0.034 * fk, 0.050, 0.045, 0.006, 0.10), _r(0.030, 0.036 * fk, 0.040, 0.040, 0.0, 0.06)]
	match kind:
		"none", "sandals":
			ankle.add_child(mp.call(Characters._loft_mesh("av_foot_" + l["g"], bare, 16, true, true), Vector3.ZERO, skin_m))
			if kind == "sandals":
				var sole := [_r(-0.074, 0.044 * fk, 0.130 * fk, 0.060, 0.030, 0.26), _r(-0.064, 0.044 * fk, 0.130 * fk, 0.060, 0.030, 0.26)]
				ankle.add_child(mp.call(Characters._loft_mesh("av_sandal_" + l["g"], sole, 18, true, true), Vector3.ZERO, Characters._leather_mat(c.darkened(0.2), 0.6)))
				ankle.add_child(mp.call(Characters._box(Vector3(0.088 * fk, 0.010, 0.022)), Vector3(0, -0.040, 0.070), Characters._leather_mat(c, 0.5), Vector3(-30, 0, 0)))
				ankle.add_child(mp.call(Characters._cyl(0.004, 0.004, 0.03, 6), Vector3(0, -0.055, 0.115 * fk), Characters._leather_mat(c, 0.5), Vector3(20, 0, 0)))
		"sneakers":
			var up := [_r(-0.056, 0.048, 0.138, 0.062, 0.031, 0.24), _r(-0.036, 0.046, 0.128, 0.058, 0.026, 0.22),
				_r(-0.018, 0.040, 0.090, 0.052, 0.014, 0.18), _r(0.004, 0.040, 0.054, 0.050, 0.004, 0.12), _r(0.030, 0.043, 0.050, 0.050, 0.0, 0.10)]
			ankle.add_child(mp.call(Characters._loft_mesh("av_snk_up", up, 18, true, true), Vector3.ZERO, _cloth(c, 0.7)))
			var mid := [_r(-0.074, 0.052, 0.146, 0.066, 0.032, 0.26), _r(-0.054, 0.051, 0.143, 0.065, 0.032, 0.25)]
			ankle.add_child(mp.call(Characters._loft_mesh("av_snk_mid", mid, 18, true, true), Vector3.ZERO, Characters._mat(Color(0.94, 0.94, 0.92), 0.0, 0.7)))
			var acc := Characters._mat(c.darkened(0.45) if c.get_luminance() > 0.5 else Color(0.95, 0.95, 0.93), 0.1, 0.5)
			for sx in [-1.0, 1.0]:
				ankle.add_child(mp.call(Characters._box(Vector3(0.004, 0.012, 0.085)), Vector3(sx * 0.049, -0.040, 0.040), acc, Vector3(-14, 0, 0)))
			ankle.add_child(mp.call(Characters._box(Vector3(0.030, 0.006, 0.060)), Vector3(0, -0.006, 0.080), Characters._mat(Color(0.92, 0.92, 0.90), 0.0, 0.8), Vector3(-30, 0, 0)))
		"boots", "formal":
			var boot: bool = kind == "boots"
			var lm := Characters._leather_mat(c if boot else c.darkened(0.15), 0.42 if boot else 0.22)
			var up2 := [_r(-0.058, 0.047, 0.148 if not boot else 0.140, 0.060, 0.033, 0.26), _r(-0.040, 0.044, 0.136, 0.056, 0.028, 0.22),
				_r(-0.022, 0.038, 0.090, 0.050, 0.015, 0.18), _r(-0.006, 0.036, 0.055, 0.047, 0.006, 0.12),
				_r(0.10 if boot else 0.022, 0.045 if boot else 0.040, 0.050, 0.050, 0.0, 0.10)]
			ankle.add_child(mp.call(Characters._loft_mesh("av_boot_up" if boot else "av_formal_up", up2, 18, true, true), Vector3.ZERO, lm))
			var sole2 := [_r(-0.072, 0.050, 0.152, 0.064, 0.033, 0.26), _r(-0.060 if not boot else -0.054, 0.049, 0.149, 0.063, 0.033, 0.26)]
			ankle.add_child(mp.call(Characters._loft_mesh("av_sole_b" if boot else "av_sole_f", sole2, 18, true, true), Vector3.ZERO, Characters._mat(Color(0.07, 0.06, 0.06) if boot else Color(0.16, 0.10, 0.07), 0.0, 0.85)))
			if boot:
				for i in 4:
					ankle.add_child(mp.call(Characters._box(Vector3(0.034, 0.004, 0.006)), Vector3(0, -0.020 + i * 0.026, 0.068 - i * 0.012), Characters._mat(Color(0.12, 0.10, 0.08), 0.0, 0.8), Vector3(-40, 0, 0)))

static func _build_hand(elbow: Node3D, side_sign: float, skin_m: Material, fem: bool) -> Node3D:
	var mp := Characters._mesh_part
	# Hand hangs from a wrist joint (gun holds turn it to wrap grips).
	var wrist := Node3D.new()
	wrist.name = "Wrist"
	wrist.position = Characters.WRIST_PT
	elbow.add_child(wrist)
	var wp: Vector3 = Characters.WRIST_PT
	var k := 0.90 if fem else 1.04
	var palm := [{"y": 0.0, "rx": 0.020 * k, "rz_f": 0.028 * k, "rz_b": 0.028 * k, "sq": 0.20},
		{"y": -0.040, "rx": 0.016 * k, "rz_f": 0.037 * k, "rz_b": 0.037 * k, "sq": 0.28},
		{"y": -0.080, "rx": 0.014 * k, "rz_f": 0.036 * k, "rz_b": 0.036 * k, "sq": 0.30}]
	wrist.add_child(mp.call(Characters._loft_mesh("av_palm_" + str(k), palm, 14, true, true), Vector3(0, -0.252, 0.004) - wp, skin_m))
	var fin := [{"y": 0.0, "rx": 0.011 * k, "rz_f": 0.031 * k, "rz_b": 0.031 * k, "sq": 0.32},
		{"y": -0.040, "rx": 0.009 * k, "rz_f": 0.030 * k, "rz_b": 0.030 * k, "z_off": 0.007, "sq": 0.30},
		{"y": -0.078, "rx": 0.006 * k, "rz_f": 0.024 * k, "rz_b": 0.024 * k, "z_off": 0.014, "sq": 0.22}]
	wrist.add_child(mp.call(Characters._loft_mesh("av_fing_" + str(k), fin, 14, true, true), Vector3(side_sign * -0.004, -0.328, 0.008) - wp, skin_m, Vector3(0, 0, side_sign * -6)))
	wrist.add_child(mp.call(Characters._capsule(0.009 * k, 0.046 * k, 10), Vector3(-side_sign * 0.015, -0.298, 0.036) - wp, skin_m, Vector3(28, 0, side_sign * 16)))
	return wrist

# Open band (collar / hood edge) built from rings that skip the front.
static func _open_band(key: String, rows: Array, gap_deg: float) -> ArrayMesh:
	if Characters._mesh_cache.has(key):
		return Characters._mesh_cache[key]
	var segs := 20
	var pg: Array = []
	var ug: Array = []
	for r in rows.size():
		var d: Array = rows[r]
		var row: Array = []
		var urow: Array = []
		for s in segs:
			var t := float(s) / float(segs - 1)
			var phi := lerpf(deg_to_rad(gap_deg), deg_to_rad(360.0 - gap_deg), t)
			row.append(Vector3(sin(phi) * float(d[1]), float(d[0]), cos(phi) * float(d[2]) + float(d[3])))
			urow.append(Vector2(t, float(r) / float(rows.size() - 1)))
		pg.append(row)
		ug.append(urow)
	var m := Characters._mesh_from_grid(pg, ug, [], false, false, false)
	Characters._mesh_cache[key] = m
	return m

static func _build_garment_extras(l: Dictionary, torso: Node3D, pelvis: Node3D) -> void:
	var mp := Characters._mesh_part
	var tp: String = l["tp"]
	var c: Color = PALETTE[l["tpc"]]
	var dbl := _cloth(c)
	dbl.cull_mode = BaseMaterial3D.CULL_DISABLED
	match tp:
		"polo", "shirt", "halfshirt":
			torso.add_child(mp.call(_open_band("av_collar", [[0.296, 0.070, 0.074, -0.004], [0.335, 0.072, 0.076, -0.006], [0.352, 0.074, 0.078, -0.010]], 22.0), Vector3.ZERO, dbl))
			for side in [-1.0, 1.0]:
				torso.add_child(mp.call(Characters._box(Vector3(0.036, 0.004, 0.030)), Vector3(side * 0.030, 0.300, 0.072), dbl, Vector3(-62, side * 30, side * -14)))
		"hoodie":
			var hood := [_r(0.22, 0.110, 0.010, 0.090, -0.07, 0.14), _r(0.29, 0.100, 0.010, 0.085, -0.08, 0.14), _r(0.35, 0.070, 0.006, 0.060, -0.085, 0.10)]
			torso.add_child(mp.call(Characters._loft_mesh("av_hood", hood, 18, true, true), Vector3.ZERO, _cloth(c.darkened(0.06))))
			var str_m := Characters._mat(Color(0.92, 0.92, 0.90), 0.0, 0.7)
			for side in [-1.0, 1.0]:
				torso.add_child(mp.call(Characters._capsule(0.0035, 0.095, 6), Vector3(side * 0.028, 0.235, 0.108 if l["g"] == "m" else 0.128), str_m, Vector3(-8, 0, 0)))
		"jacket":
			torso.add_child(mp.call(_open_band("av_jk_collar", [[0.268, 0.094, 0.092, -0.008], [0.330, 0.082, 0.082, -0.012], [0.372, 0.084, 0.084, -0.016]], 34.0), Vector3.ZERO, _cloth(c.darkened(0.08))))
		"kurta":
			var km := _cloth(c)
			km.cull_mode = BaseMaterial3D.CULL_DISABLED
			torso.add_child(mp.call(Characters._build_open_skirt_mesh("av_kurta_skirt", -0.62, -0.20, false), Vector3.ZERO, km))
			var trim := Characters._mat(c.lerp(Color(0.85, 0.68, 0.30), 0.5), 0.4, 0.4)
			trim.cull_mode = BaseMaterial3D.CULL_DISABLED
			torso.add_child(mp.call(Characters._build_open_skirt_mesh("av_kurta_trim", -0.62, -0.20, true), Vector3.ZERO, trim))
			torso.add_child(mp.call(_open_band("av_kurta_collar", [[0.300, 0.066, 0.068, -0.004], [0.336, 0.066, 0.068, -0.006]], 8.0), Vector3.ZERO, trim))
	if l["bt"] == "skirt":
		var sk := [_r(-0.24, 0.200, 0.150, 0.162, 0.0, 0.10), _r(-0.13, 0.180, 0.128, 0.142, 0.0, 0.12),
			_r(-0.03, 0.162, 0.106, 0.122, 0.0, 0.14), _r(0.06, 0.156, 0.104, 0.116, -0.004, 0.14)]
		var sm := _cloth(PALETTE[l["btc"]])
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pelvis.add_child(mp.call(Characters._loft_mesh("av_skirt", sk, 26, false, false), Vector3.ZERO, sm))

# Texture resolution per segment: [u, v, radial segments]
const SEG_RES := {"pelvis": [48, 16, 24], "torso": [128, 80, 30], "uarm": [24, 32, 20], "farm": [24, 32, 20], "thigh": [32, 48, 20], "shin": [32, 48, 20]}

static func _base_rings(seg: String, g: String) -> Array:
	match seg:
		"pelvis": return _pelvis_rings(g)
		"torso": return _torso_rings(g)
		"uarm": return _uarm_rings(g)
		"farm": return _farm_rings(g)
		"thigh": return _thigh_rings(g)
	return _shin_rings(g)

# Paint every texture a look needs (thread-safe; no scene or GPU access).
static func prewarm(id: String) -> void:
	var l := decode(id)
	_head_image(l)
	for seg in SEG_RES:
		var r: Array = SEG_RES[seg]
		_seg_image(l, seg, _base_rings(seg, l["g"]), r[0], r[1])

# Paint on a worker thread; returns a WorkerThreadPool task id.
static func prewarm_async(id: String) -> int:
	return WorkerThreadPool.add_task(prewarm.bind(id), false, "avatar prewarm")

# Pre-paint the whole bot outfit pool in the background (lobby idle time).
static func prewarm_bots_async() -> int:
	return WorkerThreadPool.add_task(func():
		for i in 8:
			prewarm(random_id(i)), false, "avatar bot pool")

# ------------------------------------------------------------------ rig
static func build_rig(id: String, parent: Node3D) -> Dictionary:
	var l := decode(id)
	var fem: bool = l["g"] == "f"
	var parts := {}
	var skin: Color = SKIN_TONES[l["sk"]]
	var skin_m := Characters._skin_mat(skin)
	var mp := Characters._mesh_part

	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, Characters.PELVIS_STAND_Y, 0)
	parent.add_child(pelvis)
	parts["pelvis"] = pelvis
	pelvis.add_child(_seg_part(l, "pelvis", _base_rings("pelvis", l["g"]), SEG_RES["pelvis"][0], SEG_RES["pelvis"][1], SEG_RES["pelvis"][2]))

	var torso := Node3D.new()
	torso.position = Vector3(0, Characters.TORSO_OFFSET_Y, 0)
	pelvis.add_child(torso)
	parts["torso"] = torso
	torso.add_child(_seg_part(l, "torso", _base_rings("torso", l["g"]), SEG_RES["torso"][0], SEG_RES["torso"][1], SEG_RES["torso"][2]))
	_build_garment_extras(l, torso, pelvis)

	var head := Node3D.new()
	head.position = Vector3(0, 0.34, 0)
	torso.add_child(head)
	parts["head"] = head
	_build_face(l, head)
	_build_hair(l, head)
	_build_eyewear(l, head)

	# Arms (same pivots as the classic rig; narrower shoulders on the female body)
	var sh_x := 0.160 if fem else 0.175
	var td := _top_def(l)
	var idf := _in_def(l)
	var sleeve := maxf(float(td.get("sleeve", -1.0)), float(idf.get("sleeve", -1.0)))
	var sleeve_c: Color = PALETTE[l["tpc"]] if float(td.get("sleeve", -1.0)) >= sleeve and not td.is_empty() else PALETTE[l["inc"]]
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * sh_x, 0.206 if not fem else 0.198, -0.004)
		torso.add_child(shoulder)
		var ua_rings := _dressed_rings(l, "uarm", _uarm_rings(l["g"]))
		shoulder.add_child(_seg_part(l, "uarm", _base_rings("uarm", l["g"]), SEG_RES["uarm"][0], SEG_RES["uarm"][1], SEG_RES["uarm"][2]))
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0, -0.275, 0)
		shoulder.add_child(elbow)
		var fa_rings := _dressed_rings(l, "farm", _farm_rings(l["g"]))
		elbow.add_child(_seg_part(l, "farm", _base_rings("farm", l["g"]), SEG_RES["farm"][0], SEG_RES["farm"][1], SEG_RES["farm"][2]))
		# Sleeve hem / cuff ring for a crisp garment edge
		if sleeve > 0.0 and sleeve < 0.27:
			elbow.get_parent().add_child(_ring_part(ua_rings, -sleeve + 0.006, 0.003, 0.014, _cloth(sleeve_c.darkened(0.08))))
		elif sleeve >= 0.40:
			elbow.add_child(_ring_part(fa_rings, 0.275 - sleeve + 0.012, 0.004, 0.026, _cloth(sleeve_c.darkened(0.12))))
		var wrist := _build_hand(elbow, side, skin_m, fem)
		if side < 0.0:
			parts["left_arm"] = shoulder
			parts["left_elbow"] = elbow
			parts["left_wrist"] = wrist
		else:
			parts["right_arm"] = shoulder
			parts["right_elbow"] = elbow
			parts["right_wrist"] = wrist

	# Legs
	var bd := _bot_def(l)
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(side * (0.092 if fem else 0.088), -0.02, 0)
		pelvis.add_child(hip)
		var th_rings := _dressed_rings(l, "thigh", _thigh_rings(l["g"]))
		hip.add_child(_seg_part(l, "thigh", _base_rings("thigh", l["g"]), SEG_RES["thigh"][0], SEG_RES["thigh"][1], SEG_RES["thigh"][2]))
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0, -0.42, 0)
		hip.add_child(knee)
		var sn_rings := _dressed_rings(l, "shin", _shin_rings(l["g"]))
		knee.add_child(_seg_part(l, "shin", _base_rings("shin", l["g"]), SEG_RES["shin"][0], SEG_RES["shin"][1], SEG_RES["shin"][2]))
		if not bd.is_empty():
			var hem := float(bd["hem"])
			var bc: Color = PALETTE[l["btc"]]
			if hem > 0.47 and l["bt"] != "skirt":
				hip.add_child(_ring_part(th_rings, hem - 0.89 + 0.008, 0.003, 0.016, _cloth(bc.darkened(0.10))))
			elif hem < 0.47:
				knee.add_child(_ring_part(sn_rings, hem - 0.47 + 0.010, 0.003, 0.020, _cloth(bc.darkened(0.14))))
		var ankle := Node3D.new()
		ankle.name = "Ankle"
		ankle.position = Vector3(0, -0.40, 0)
		knee.add_child(ankle)
		_build_foot(l, ankle, skin_m)
		var pre := "left_" if side < 0.0 else "right_"
		parts[pre + "leg"] = hip
		parts[pre + "knee"] = knee
		parts[pre + "ankle"] = ankle

	var hat_group := Node3D.new()
	hat_group.name = "HatGroup"
	head.add_child(hat_group)
	parts["hat_group"] = hat_group
	_build_hat(l, hat_group)

	# Backpack in its own node so the lobby can hide it on the base outfit.
	var pack := Node3D.new()
	pack.name = "Backpack"
	torso.add_child(pack)
	Characters._build_backpack(id, data_for(id), pack)
	if fem:
		pack.position = Vector3(0, 0, -0.008)
	parts["backpack"] = pack

	Characters._build_armor_visuals(torso, head, parts)

	var weapon_mount := Node3D.new()
	weapon_mount.position = Vector3(0.0, -0.285, 0.036)
	(parts["right_elbow"] as Node3D).add_child(weapon_mount)
	parts["weapon_mount"] = weapon_mount
	return parts
