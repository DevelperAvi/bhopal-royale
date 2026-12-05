extends CanvasLayer
class_name AppFlow

const LOGO_PATH := "res://assets/logo_bhopal_royale.png"
const SPLASH_DURATION := 2.0
const LOADING_DURATION := 1.25

const MAPS := [
	{
		"id": "bhopal_royale",
		"name": "BHOPAL ROYALE",
		"sub": "UPPER LAKE • OLD BHOPAL",
		"desc": "Real Old Bhopal: Taj-ul-Masajid, Upper Lake shore, Moti Masjid & Chowk lanes.",
		"mode": "CLASSIC • SOLO • TPP",
		"accent": Color(0.96, 0.78, 0.22),
		"locked": false
	},
	{
		"id": "van_vihar",
		"name": "VAN VIHAR WILDS",
		"sub": "DENSE JUNGLE FOG",
		"desc": "Low-visibility tactical jungle atmosphere with ambush sightlines.",
		"mode": "CLASSIC • SOLO • FOG",
		"accent": Color(0.28, 0.78, 0.42),
		"locked": false
	},
	{
		"id": "mp_nagar",
		"name": "MP NAGAR METRO",
		"sub": "URBAN HIGH-RISE DISTRICT",
		"desc": "Close-quarters neon towers and rooftop zipways.",
		"mode": "ARENA • COMING SOON",
		"accent": Color(0.50, 0.56, 0.68),
		"locked": true
	}
]

# Garage: the ride shown next to your fighter in the lobby. Stats are relative
# to the fastest / toughest vehicle (see BhopalVehicle._ready).
# Land vehicles come from VehicleModels.MODELS (one entry per model).
var VEHICLE_CATALOG: Array = _make_vehicle_catalog()

static func _make_vehicle_catalog() -> Array:
	var out: Array = []
	for id in VehicleModels.MODELS:
		var m: Dictionary = VehicleModels.MODELS[id]
		out.append({"id": id, "class": m["class"], "title": m["title"], "tag": m["tag"],
			"desc": m["desc"], "speed": m["speed"], "armor": m["armor"]})
	out.append({"id": "boat", "class": "boat", "title": "LAKE FERRY BOAT", "tag": "UPPER LAKE",
		"desc": "Cross the Upper Lake while everyone else takes the long road around.", "speed": 14.5, "armor": 750.0})
	return out

static func _vehicle_class(id: String) -> String:
	if id == "boat":
		return "boat"
	return String(VehicleModels.MODELS.get(id, {}).get("class", "bhopal_jeep"))

const WEAPON_CATALOG := [
	{"id": "", "title": "UNARMED DROP", "tag": "LOOT ON LANDING", "desc": "Drop empty-handed and scavenge weapons from Bhopal crates."},
	{"id": "assault_rifle", "title": "TIGER AR-30", "tag": "FULL-AUTO AR", "desc": "Balanced mid-range rifle with steady recoil & 30-rd mag."},
	{"id": "sniper", "title": "BHOJ SR-5", "tag": "BOLT-ACTION SR", "desc": "Extreme long-range precision rifle (250m) with lethal damage."},
	{"id": "dmr", "title": "LAKE DMR-20", "tag": "MARKSMAN RIFLE", "desc": "Fast semi-auto precision fire for mid-to-long engagements."},
	{"id": "smg", "title": "BAZAAR SMG-25", "tag": "HIGH ROF SMG", "desc": "Rapid close-quarters shredder with snappy handling."},
	{"id": "lmg", "title": "NAWAB LMG-45", "tag": "45-RD SQUAD MG", "desc": "Sustained suppression fire with large 45-round drum."},
	{"id": "shotgun", "title": "GALI SG-8", "tag": "7-PELLET CQB", "desc": "Devastating close-range room clearer inside buildings."},
	{"id": "pistol", "title": "CHOWK P-12", "tag": "SIDEARM", "desc": "Compact lightweight backup pistol with fast reload."}
]

const LOADING_TIPS := [
	"TIP: Gyroscope aiming is active — tilt your device in ADS to fine-tune headshots.",
	"TIP: Drag the move stick upward to lock Auto-Sprint across open Bhopal roads.",
	"TIP: Shoot from inside vehicles or ram enemies at speed with the Jeep or Auto-Rickshaw.",
	"TIP: Smoke grenades block enemy bot sightlines so you can heal or reposition safely.",
	"TIP: Pull back on the stick while parachuting to flare and soften your touchdown.",
	"TIP: Customize any HUD button's position, size, and opacity via the HUD Edit icon."
]

var game_manager: Node = null
var player_name: String = "Guest%d" % (randi() % 90000 + 10000)
var selected_character_id: String = Avatar.default_id()
var selected_map_id: String = "bhopal_royale"
var selected_weapon_id: String = ""
var selected_vehicle_id: String = "thar"

var _logo_tex: Texture2D = null
var _root: Control
var _splash: Control
var _permission: Control
var _login: Control
var _lobby: Control
var _loading: Control

# Splash FX & controls
var _splash_fx: Control
var _splash_bar: ProgressBar
var _splash_label: Label
var _splash_pct_lbl: Label
var _splash_logo_rect: TextureRect
var _splash_elapsed: float = 0.0
var _embers: Array = []

# Match Loading controls
var _load_bar: ProgressBar
var _load_status: Label
var _load_map_title: Label
var _load_brief_label: Label
var _load_tip_label: Label
var _load_map_canvas: Control
var _load_weapon_preview: Control
var _load_elapsed: float = 0.0
var _loading_active: bool = false

# Login & rename
var _name_edit: LineEdit
var _acc_user_edit: LineEdit
var _acc_pass_edit: LineEdit
var _acc_status: Label
var _rename_modal: Control = null
var _rename_edit: LineEdit = null

# Lobby header & cards
var _lobby_name_lbl: Label
var _lobby_lvl_lbl: Label
var _lobby_xp_bar: ProgressBar
var _lobby_stats_lbl: Label
var _lobby_rank_lbl: Label
var _lobby_tier_icon: Control
var _lobby_bp_lbl: Label
var _lobby_season_lbl: Label
var _lobby_avatar_bg: PanelContainer
var _lobby_avatar_lbl: Label = null
var _lobby_last_panel: PanelContainer = null
var _lobby_last_lbl: Label = null
var _nameplate: Control = null
var _lobby_map_name_lbl: Label
var _lobby_map_sub_lbl: Label
var _lobby_map_thumb: Control
var _lobby_loadout_chip: Label
var _lobby_gun_chip_icon: Control
var _start_btn: Button

# Right Drawer (Map / Clothes / Guns / Career)
var _drawer_panel: PanelContainer
var _drawer_title: Label
var _drawer_scroll: ScrollContainer
var _drawer_content: VBoxContainer
var _drawer_tab: String = ""
var _nav_buttons: Dictionary = {}

# Live 3D Character Stage
var _preview_container: SubViewportContainer
var _preview_viewport: SubViewport
var _preview_cam: Camera3D
var _preview_model_root: Node3D
var _preview_rig_parts: Dictionary = {}
var _preview_weapons: Dictionary = {}
var _preview_yaw: float = 0.24
var _preview_drag_active: bool = false
var _preview_drag_idx: int = -1
var _preview_drag_last_x: float = 0.0
var _idle_time: float = 0.0
var _preview_armor_lvl: int = 0

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	UITheme.install(get_tree().root) # app-wide inputs, tabs, sliders, scrollbars
	_load_logo()
	_load_from_profile()
	_init_embers()

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_build_splash()
	_build_permission()
	_build_login()
	_build_lobby()
	_build_loading()

	_show_only(_splash)
	if NetSession.I:
		NetSession.I.back_to_lobby() # stay connected, ready for the next LAN match
		if NetSession.hosting() and NetSession.I.peer_count() <= 1:
			NetSession.I.leave() # a quick match (or a party nobody joined) ends here

func _init_embers() -> void:
	_embers.clear()
	for i in range(28):
		_embers.append({
			"x": randf(),
			"y": randf(),
			"spd": randf_range(0.06, 0.18),
			"r": randf_range(1.4, 3.4),
			"a": randf_range(0.20, 0.75)
		})

func _load_logo() -> void:
	if ResourceLoader.exists(LOGO_PATH):
		_logo_tex = load(LOGO_PATH) as Texture2D
	if _logo_tex == null:
		var abs_img := Image.new()
		if abs_img.load(LOGO_PATH) == OK:
			_logo_tex = ImageTexture.create_from_image(abs_img)

func _load_from_profile() -> void:
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if not profile:
		return
	var saved_name: String = str(profile.get("player_name")) if profile.get("player_name") != null else ""
	if saved_name != "":
		player_name = saved_name
	var saved_char: String = str(profile.get("selected_character_id")) if profile.get("selected_character_id") != null else ""
	if saved_char != "" and Avatar.is_look(saved_char):
		selected_character_id = saved_char
	var saved_map: String = str(profile.get("selected_map_id")) if profile.get("selected_map_id") != null else ""
	if saved_map != "":
		selected_map_id = saved_map
	var saved_weap: String = str(profile.get("selected_weapon_id")) if profile.get("selected_weapon_id") != null else ""
	if saved_weap == "" or Player.WEAPON_TABLE.has(saved_weap):
		selected_weapon_id = saved_weap
	var saved_veh: String = str(profile.get("selected_vehicle_id")) if profile.get("selected_vehicle_id") != null else ""
	for v in VEHICLE_CATALOG:
		if v["id"] == saved_veh:
			selected_vehicle_id = saved_veh

func _save_to_profile(mark_perms: bool = false) -> void:
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if not profile:
		return
	if mark_perms:
		profile.set("permissions_granted", true)
	profile.set("player_name", player_name)
	profile.set("selected_character_id", selected_character_id)
	profile.set("selected_map_id", selected_map_id)
	profile.set("selected_weapon_id", selected_weapon_id)
	profile.set("selected_vehicle_id", selected_vehicle_id)
	if profile.has_method("save_profile"):
		profile.call("save_profile")

# ---------- real loading progress from GameManager ----------
# GameManager now builds the world in stages behind the splash. It reports
# progress here; the splash bar follows it (easing, plus a slow creep during
# long single steps like the threaded navmesh bake) and only moves on to the
# permission/login/lobby screens once loading has finished.
var _ext_loading := false
var _ext_done := false
var _ext_target := 0.0
var _ext_creep_to := -1.0
var _ext_shown := 0.0
var _ext_text := ""

func begin_external_loading() -> void:
	_ext_loading = true
	_ext_done = false
	_ext_target = 0.0
	_ext_shown = 0.0

func set_load_progress(frac: float, text: String, creep_to: float = -1.0) -> void:
	_ext_target = maxf(_ext_target, clampf(frac, 0.0, 1.0))
	_ext_creep_to = creep_to
	if text != "":
		_ext_text = text

func finish_external_loading() -> void:
	_ext_target = 1.0
	_ext_done = true
	if _lobby_map_thumb and is_instance_valid(_lobby_map_thumb):
		_lobby_map_thumb.queue_redraw() # real map is available now

# Returning from a match: skip splash/permission/login and open the lobby at
# once; the world keeps loading underneath and START MATCH unlocks when done.
func open_lobby_early() -> void:
	_enter_lobby()

func _world_ready() -> bool:
	return not _ext_loading or _ext_done

const START_LABEL := "START MATCH  ▸▸"

func _update_start_button(delta: float) -> void:
	if not _start_btn or not is_instance_valid(_start_btn):
		return
	if _world_ready():
		var want: String = START_LABEL
		var lock := false
		if NetSession.active() and not NetSession.hosting():
			want = "WAITING FOR HOST…"
			lock = true
		elif NetSession.hosting():
			want = "START ONLINE MATCH  ▸▸"
		if _start_btn.text != want:
			_start_btn.text = want
		if _start_btn.disabled != lock:
			_start_btn.disabled = lock
		_lan_auto_tick(delta)
		return
	var pct := int(_splash_progress(delta) * 100.0)
	var txt := "PREPARING MAP…  %d%%" % pct
	if _start_btn.text != txt:
		_start_btn.text = txt
	_start_btn.disabled = true

func _splash_progress(delta: float) -> float:
	if not _ext_loading:
		return clampf(_splash_elapsed / SPLASH_DURATION, 0.0, 1.0)
	# Creep slowly toward creep_to while a long step runs, never past it.
	if _ext_creep_to > _ext_target and not _ext_done:
		_ext_target = minf(_ext_creep_to, _ext_target + delta * 0.03)
	_ext_shown = lerpf(_ext_shown, _ext_target, minf(1.0, delta * 6.0))
	if _ext_done and _ext_target >= 1.0 and _ext_shown > 0.995:
		_ext_shown = 1.0
	return _ext_shown

func _has_saved_permissions() -> bool:
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if not profile:
		return false
	return profile.get("permissions_granted") == true

func _has_saved_player_name() -> bool:
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	if not profile:
		return false
	return str(profile.get("player_name")) != ""

func _process(delta: float) -> void:
	if _splash.visible:
		_splash_elapsed += delta
		for e in _embers:
			e["y"] = fmod(float(e["y"]) - float(e["spd"]) * delta + 1.0, 1.0)
		if _splash_fx:
			_splash_fx.queue_redraw()
		var frac: float = _splash_progress(delta)
		_splash_bar.value = frac * 100.0
		if _splash_pct_lbl:
			_splash_pct_lbl.text = "%d%%" % int(frac * 100.0)
		if _splash_logo_rect and _splash_logo_rect.scale.x < 1.0:
			# One smooth zoom-in on time, not on load progress: progress moves in
			# jumps while the world loads, which made the logo visibly flicker.
			var k: float = clampf(_splash_elapsed / 0.7, 0.0, 1.0)
			var sc: float = lerpf(0.9, 1.0, 1.0 - pow(1.0 - k, 3.0))
			_splash_logo_rect.pivot_offset = _splash_logo_rect.size * 0.5
			_splash_logo_rect.scale = Vector2(sc, sc) if k < 1.0 else Vector2.ONE
		var stage_txt := "INITIALIZING BHOPAL 3D TERRAIN..."
		if _ext_loading and _ext_text != "":
			stage_txt = _ext_text
		elif frac > 0.78:
			stage_txt = "PREPARING DROP ZONE..."
		elif frac > 0.48:
			stage_txt = "CALIBRATING BALLISTICS & GYRO SENSORS..."
		elif frac > 0.22:
			stage_txt = "LOADING LAKE CITY ARSENAL & FIGHTERS..."
		if _splash_label.text != stage_txt:
			_splash_label.text = stage_txt
		var ready_to_leave: bool = frac >= 1.0 and (not _ext_loading or _ext_done) and _splash_elapsed >= SPLASH_DURATION
		if ready_to_leave:
			if _has_saved_permissions():
				# PUBG-style: the account login is the gate. A restored session
				# (stay-logged-in) skips straight into the lobby, online.
				var O := get_node_or_null("/root/Online")
				if _lan_test_flags():
					_enter_lobby() # debug: --lan-host / --lan-join bypass the gate
				elif O and O.logged_in():
					_apply_account_profile()
					_enter_lobby()
				else:
					_show_only(_login)
			else:
				_show_only(_permission)

	if _loading_active and _loading.visible:
		_load_elapsed += delta
		var lfrac: float = clampf(_load_elapsed / LOADING_DURATION, 0.0, 1.0)
		_load_bar.value = lfrac * 100.0
		_load_status.text = "BOARDING DROP PLANE...  %d%%" % int(lfrac * 100.0)
		if _load_map_canvas:
			_load_map_canvas.queue_redraw()
		if lfrac >= 1.0:
			_loading_active = false
			_launch_match_now()

	if _lobby.visible:
		_idle_time += delta
		_update_start_button(delta)
		if _party_ui and is_instance_valid(_party_ui):
			_party_ui.tick(delta, _idle_time, _preview_viewport)
		if _preview_model_root and is_instance_valid(_preview_model_root):
			_preview_model_root.rotation.y = _preview_yaw # rig already faces +Z (the camera); PI showed its back
			if _preview_rig_parts.size() > 0:
				var is_armed := selected_weapon_id != ""
				Characters.animate(_preview_rig_parts, 0.0, 0.0, false, false, is_armed, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, _idle_time)
		if _hero_stage and is_instance_valid(_hero_stage):
			# Drawer open: the podium glides left across the hangar floor. (The
			# camera must stay put — the backdrop photo is baked for its view.)
			# Wardrobe (narrow drawer) and no drawer: fighter dead centre on screen.
			var target_x: float = -0.6 if (_drawer_tab != "" and _drawer_tab != "clothes") else 0.0
			_hero_stage.position.x = lerpf(_hero_stage.position.x, target_x, minf(1.0, delta * 8.0))
		if _start_btn and is_instance_valid(_start_btn):
			var glow: float = 0.94 + 0.06 * sin(_idle_time * 3.5)
			_start_btn.modulate = Color(1.0, glow, 0.88 + 0.12 * glow, 1.0)

func _show_only(target: Control) -> void:
	for c in [_splash, _permission, _login, _lobby, _loading]:
		c.visible = (c == target)

func _enter_lobby() -> void:
	_refresh_lobby_ui()
	_rebuild_preview_character()
	_show_only(_lobby)
	if not _bots_prewarmed:
		_bots_prewarmed = true
		Avatar.prewarm_bots_async() # bot outfits painted while the player browses

func _open_settings_ui() -> void:
	var ui := SettingsUI.new()
	add_child(ui)
	ui.open_in_lobby()
	ui.layer = 45

# ================= shared modal panel builder =================

func _panel_base(title_text: String, badge_text: String = "") -> Dictionary:
	var panel := Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(panel)

	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.draw.connect(func(): _draw_tactical_backdrop(bg, false))
	panel.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(580, 440)
	UITheme.apply_panel(box, UITheme.COL_GOLD, 16)
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	box.add_child(vbox)

	if _logo_tex:
		var logo_wrap := CenterContainer.new()
		vbox.add_child(logo_wrap)
		var mini := TextureRect.new()
		mini.texture = _logo_tex
		mini.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # no shimmer when drawn small
		mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mini.custom_minimum_size = Vector2(82, 82)
		logo_wrap.add_child(mini)

	if badge_text != "":
		var pill := Label.new()
		pill.text = badge_text
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.add_theme_font_size_override("font_size", 10)
		pill.add_theme_color_override("font_color", UITheme.COL_UTILITY.lightened(0.35))
		vbox.add_child(pill)

	if title_text != "":
		var title := Label.new()
		title.text = title_text
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 24)
		UITheme.apply_gold_text(title)
		vbox.add_child(title)

	return {"panel": panel, "vbox": vbox, "box": box}

func _draw_tactical_backdrop(canvas: Control, draw_embers: bool) -> void:
	var sz := canvas.size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	# Vertical dusk sky gradient
	var bands := 14
	for i in range(bands):
		var t0 := float(i) / float(bands)
		var c := Color(0.02, 0.03, 0.065).lerp(Color(0.06, 0.09, 0.16), t0)
		if t0 > 0.65:
			c = c.lerp(Color(0.14, 0.10, 0.07), (t0 - 0.65) * 1.4)
		canvas.draw_rect(Rect2(0.0, t0 * sz.y, sz.x, sz.y / float(bands) + 2.0), c)

	# Faint HUD tactical grid lines
	var grid_col := Color(0.75, 0.85, 1.0, 0.04)
	var step := 64.0
	var gx := 0.0
	while gx < sz.x:
		canvas.draw_line(Vector2(gx, 0.0), Vector2(gx, sz.y), grid_col, 1.0)
		gx += step
	var gy := 0.0
	while gy < sz.y:
		canvas.draw_line(Vector2(0.0, gy), Vector2(sz.x, gy), grid_col, 1.0)
		gy += step

	# Diagonal accent slash
	canvas.draw_line(Vector2(0.0, sz.y * 0.82), Vector2(sz.x, sz.y * 0.68), Color(UITheme.COL_GOLD.r, UITheme.COL_GOLD.g, UITheme.COL_GOLD.b, 0.12), 2.0)

	# Corner targeting brackets
	var m := 18.0
	var arm := 26.0
	var bcol := Color(UITheme.COL_GOLD.r, UITheme.COL_GOLD.g, UITheme.COL_GOLD.b, 0.48)
	for pts in [
		[Vector2(m, m + arm), Vector2(m, m), Vector2(m + arm, m)],
		[Vector2(sz.x - m - arm, m), Vector2(sz.x - m, m), Vector2(sz.x - m, m + arm)],
		[Vector2(m, sz.y - m - arm), Vector2(m, sz.y - m), Vector2(m + arm, sz.y - m)],
		[Vector2(sz.x - m - arm, sz.y - m), Vector2(sz.x - m, sz.y - m), Vector2(sz.x - m, sz.y - m - arm)]
	]:
		canvas.draw_polyline(PackedVector2Array(pts), bcol, 2.0)

	if draw_embers:
		for e in _embers:
			var ex := float(e["x"]) * sz.x
			var ey := float(e["y"]) * sz.y
			canvas.draw_circle(Vector2(ex, ey), float(e["r"]), Color(1.0, 0.72, 0.22, float(e["a"])))

# ================= 1. splash screen =================

func _build_splash() -> void:
	_splash = Control.new()
	_splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_splash)

	_splash_fx = Control.new()
	_splash_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_fx.draw.connect(func(): _draw_tactical_backdrop(_splash_fx, true))
	_splash.add_child(_splash_fx)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	if _logo_tex:
		var logo_center := CenterContainer.new()
		vbox.add_child(logo_center)
		_splash_logo_rect = TextureRect.new()
		_splash_logo_rect.texture = _logo_tex
		_splash_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # no shimmer when drawn small
		_splash_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_splash_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_splash_logo_rect.custom_minimum_size = Vector2(228, 228)
		_splash_logo_rect.scale = Vector2(0.9, 0.9) # eases to 1.0 in _process
		logo_center.add_child(_splash_logo_rect)

	var edition := Label.new()
	edition.text = "INDIA  •  LAKE CITY BATTLEGROUNDS  •  SEASON 1"
	edition.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	edition.add_theme_font_size_override("font_size", 11)
	edition.add_theme_color_override("font_color", UITheme.COL_UTILITY.lightened(0.35))
	vbox.add_child(edition)

	var logo_title := Label.new()
	logo_title.text = "BHOPAL ROYALE"
	logo_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo_title.add_theme_font_size_override("font_size", 42)
	UITheme.apply_gold_text(logo_title)
	vbox.add_child(logo_title)

	var tagline := Label.new()
	tagline.text = "DROP. LOOT. SURVIVE THE LAKE CITY."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 14)
	tagline.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
	vbox.add_child(tagline)

	var bar_row := HBoxContainer.new()
	bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bar_row)

	_splash_bar = ProgressBar.new()
	_splash_bar.custom_minimum_size = Vector2(420, 14)
	_splash_bar.max_value = 100.0
	UITheme.style_progress_bar(_splash_bar, UITheme.COL_GOLD, 7)
	bar_row.add_child(_splash_bar)

	_splash_pct_lbl = Label.new()
	_splash_pct_lbl.text = "0%"
	_splash_pct_lbl.custom_minimum_size = Vector2(42, 0)
	_splash_pct_lbl.add_theme_font_size_override("font_size", 13)
	UITheme.apply_gold_text(_splash_pct_lbl)
	bar_row.add_child(_splash_pct_lbl)

	_splash_label = Label.new()
	_splash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_splash_label.add_theme_font_size_override("font_size", 12)
	_splash_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vbox.add_child(_splash_label)

# ================= 2. one-time permissions =================

func _build_permission() -> void:
	var built := _panel_base("PERMISSIONS REQUIRED", "ONE-TIME INITIALIZATION")
	_permission = built["panel"]
	var vbox: VBoxContainer = built["vbox"]

	var note := Label.new()
	note.text = "Granted once — you will not see this screen again when restarting the app."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
	vbox.add_child(note)

	var specs := [
		{"icon": "storage", "title": "LOCAL STORAGE", "sub": "Save career XP, rank, HUD layout & control presets"},
		{"icon": "gyro", "title": "GYROSCOPE & MOTION", "sub": "Enable hardware tilt-to-aim precision sensors"},
		{"icon": "audio", "title": "SPATIAL AUDIO", "sub": "3D gunfire, footsteps, vehicles & tactical alerts"}
	]
	for sp in specs:
		var card := PanelContainer.new()
		UITheme.apply_card(card, false, 10)
		var csb: StyleBoxFlat = card.get_theme_stylebox("panel").duplicate()
		csb.content_margin_left = 10
		csb.content_margin_right = 10
		csb.content_margin_top = 7
		csb.content_margin_bottom = 7
		card.add_theme_stylebox_override("panel", csb)
		vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var ic := Control.new()
		ic.custom_minimum_size = Vector2(34, 34)
		var itype: String = sp["icon"]
		ic.draw.connect(func(): _draw_perm_icon(ic, itype))
		row.add_child(ic)

		var tvb := VBoxContainer.new()
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.add_theme_constant_override("separation", 1)
		row.add_child(tvb)

		var t1 := Label.new()
		t1.text = sp["title"]
		t1.add_theme_font_size_override("font_size", 13)
		UITheme.apply_gold_text(t1)
		tvb.add_child(t1)

		var t2 := Label.new()
		t2.text = sp["sub"]
		t2.add_theme_font_size_override("font_size", 11)
		t2.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
		tvb.add_child(t2)

	var btn := Button.new()
	btn.text = "ALLOW & CONTINUE  ▸"
	btn.custom_minimum_size = Vector2(0, 48)
	UITheme.apply_primary_button(btn, 12, 16)
	btn.pressed.connect(func():
		if OS.get_name() == "Android":
			OS.request_permissions()
		_save_to_profile(true)
		if _has_saved_player_name():
			_enter_lobby()
		else:
			_show_only(_login)
	)
	vbox.add_child(btn)

func _draw_perm_icon(cn: Control, kind: String) -> void:
	var c := cn.size * 0.5
	var r := 12.0
	var col := UITheme.COL_GOLD
	cn.draw_circle(c, 15.5, Color(0.06, 0.10, 0.18, 0.9))
	cn.draw_arc(c, 15.5, 0, TAU, 24, UITheme.COL_UTILITY, 1.5)
	match kind:
		"storage":
			cn.draw_rect(Rect2(c - Vector2(8, 6), Vector2(16, 12)), col, false, 1.8)
			cn.draw_line(c + Vector2(-8, -2), c + Vector2(8, -2), col, 1.6)
		"gyro":
			cn.draw_arc(c, r * 0.72, 0, TAU, 20, col, 1.8)
			cn.draw_circle(c, 2.5, UITheme.COL_FIRE)
			cn.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(1, 1, 1, 0.55), 1.3)
		"audio":
			cn.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -3), c + Vector2(-2, -3), c + Vector2(3, -7), c + Vector2(3, 7), c + Vector2(-2, 3), c + Vector2(-7, 3)]), col)
			cn.draw_arc(c + Vector2(3, 0), 6.0, -0.7, 0.7, 8, col, 1.8)

# ================= 3. guest / callsign login =================

func _build_login() -> void:
	var built := _panel_base("SIGN IN", "BHOPAL ROYALE")
	_login = built["panel"]
	(built["box"] as Control).custom_minimum_size = Vector2(580, 0)
	var vbox: VBoxContainer = built["vbox"]

	var sub := Label.new()
	sub.text = "Sign in to play online — your friends, invites and stats follow your account."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(sub)

	_acc_user_edit = LineEdit.new()
	_acc_user_edit.text = player_name if player_name != "" else ""
	_acc_user_edit.placeholder_text = "Username"
	_acc_user_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_acc_user_edit.custom_minimum_size = Vector2(0, 46)
	vbox.add_child(_acc_user_edit)

	_acc_pass_edit = LineEdit.new()
	_acc_pass_edit.placeholder_text = "Password (8+ characters)"
	_acc_pass_edit.secret = true
	_acc_pass_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_acc_pass_edit.custom_minimum_size = Vector2(0, 46)
	vbox.add_child(_acc_pass_edit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var login_btn := Button.new()
	login_btn.text = "LOG IN  ▸"
	login_btn.custom_minimum_size = Vector2(0, 48)
	login_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_primary_button(login_btn, 12, 16)
	login_btn.pressed.connect(func(): _account_auth(false))
	row.add_child(login_btn)
	var reg_btn := Button.new()
	reg_btn.text = "REGISTER"
	reg_btn.custom_minimum_size = Vector2(0, 48)
	reg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(reg_btn, UITheme.COL_NEUTRAL, 12, 16)
	reg_btn.pressed.connect(func(): _account_auth(true))
	row.add_child(reg_btn)

	_acc_status = Label.new()
	_acc_status.text = "New here? Pick a username + password and tap REGISTER."
	_acc_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_acc_status.add_theme_font_size_override("font_size", 11)
	_acc_status.add_theme_color_override("font_color", Color(0.8, 0.88, 0.96))
	_acc_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_acc_status)

	var offline_btn := Button.new()
	offline_btn.text = "Play offline"
	offline_btn.flat = true
	offline_btn.focus_mode = Control.FOCUS_NONE
	offline_btn.add_theme_font_size_override("font_size", 11)
	offline_btn.pressed.connect(func():
		if player_name.strip_edges() == "":
			player_name = "Player"
		_save_to_profile(true)
		_enter_lobby())
	vbox.add_child(offline_btn)

	var O := get_node_or_null("/root/Online")
	if O:
		if not O.notice.is_connected(_on_account_notice):
			O.notice.connect(_on_account_notice)
		if not O.auth_changed.is_connected(_on_account_auth):
			O.auth_changed.connect(_on_account_auth)

func _account_auth(create: bool) -> void:
	var O := get_node_or_null("/root/Online")
	if O == null:
		_acc_status.text = "Online service unavailable — try Play offline"
		return
	_acc_status.text = "Connecting…"
	await O.login(_acc_user_edit.text, _acc_pass_edit.text, create)

func _on_account_notice(msg: String) -> void:
	if _acc_status and is_instance_valid(_acc_status):
		_acc_status.text = msg

# Login succeeded (manual or restored) -> enter the game as that profile.
# Logout -> back to the sign-in gate.
func _on_account_auth(is_in: bool) -> void:
	if is_in:
		if _login != null and _login.visible:
			_apply_account_profile()
			_enter_lobby()
	else:
		if _lobby != null and _lobby.visible:
			_show_only(_login)

func _lan_test_flags() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--lan-host" or a.begins_with("--lan-join="):
			return true
	return false

func _apply_account_profile() -> void:
	var O := get_node_or_null("/root/Online")
	if O and O.username != "":
		player_name = O.username
		_save_to_profile(true)


# ================= 4. pubg-style lobby =================

func _build_lobby() -> void:
	_lobby = Control.new()
	_lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_lobby)

	_build_3d_lobby_stage()

	# Full-screen stage swipe listener (sits beneath all HUD cards/buttons)
	var drag_zone := Control.new()
	drag_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	drag_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	drag_zone.gui_input.connect(_on_preview_drag_input)
	_lobby.add_child(drag_zone)

	# ---- Top Header Bar ----
	var top_bar := Control.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_bottom = 90.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby.add_child(top_bar)

	# Top-left PUBG Profile Card
	var prof_card := PanelContainer.new()
	prof_card.position = Vector2(18, 12)
	prof_card.custom_minimum_size = Vector2(364, 68)
	UITheme.apply_panel(prof_card, UITheme.COL_GOLD, 12)
	var prof_sb: StyleBoxFlat = prof_card.get_theme_stylebox("panel").duplicate()
	prof_sb.content_margin_left = 10
	prof_sb.content_margin_right = 10
	prof_sb.content_margin_top = 8
	prof_sb.content_margin_bottom = 8
	prof_card.add_theme_stylebox_override("panel", prof_sb)
	top_bar.add_child(prof_card)

	var prof_row := HBoxContainer.new()
	prof_row.add_theme_constant_override("separation", 10)
	prof_card.add_child(prof_row)

	_lobby_avatar_bg = PanelContainer.new()
	_lobby_avatar_bg.custom_minimum_size = Vector2(48, 48)
	UITheme.apply_panel(_lobby_avatar_bg, UITheme.COL_GOLD, 10)
	var av_sb: StyleBoxFlat = _lobby_avatar_bg.get_theme_stylebox("panel").duplicate()
	av_sb.content_margin_left = 2
	av_sb.content_margin_right = 2
	av_sb.content_margin_top = 2
	av_sb.content_margin_bottom = 2
	_lobby_avatar_bg.add_theme_stylebox_override("panel", av_sb)
	# Player initial (the 44 px logo here was unreadable on phones).
	_lobby_avatar_lbl = Label.new()
	_lobby_avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lobby_avatar_lbl.add_theme_font_size_override("font_size", 26)
	_lobby_avatar_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_lobby_avatar_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_lobby_avatar_lbl.add_theme_constant_override("outline_size", 4)
	_lobby_avatar_lbl.text = _initial(player_name)
	_lobby_avatar_bg.add_child(_lobby_avatar_lbl)
	prof_row.add_child(_lobby_avatar_bg)

	var prof_info := VBoxContainer.new()
	prof_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prof_info.add_theme_constant_override("separation", 3)
	prof_row.add_child(prof_info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	prof_info.add_child(name_row)

	_lobby_name_lbl = Label.new()
	_lobby_name_lbl.add_theme_font_size_override("font_size", 15)
	_lobby_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_row.add_child(_lobby_name_lbl)

	_lobby_lvl_lbl = Label.new()
	_lobby_lvl_lbl.add_theme_font_size_override("font_size", 12)
	UITheme.apply_gold_text(_lobby_lvl_lbl)
	name_row.add_child(_lobby_lvl_lbl)

	_lobby_xp_bar = ProgressBar.new()
	_lobby_xp_bar.custom_minimum_size = Vector2(180, 7)
	UITheme.style_progress_bar(_lobby_xp_bar, UITheme.COL_GOLD, 3)
	prof_info.add_child(_lobby_xp_bar)

	_lobby_stats_lbl = Label.new()
	_lobby_stats_lbl.add_theme_font_size_override("font_size", 11)
	_lobby_stats_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	prof_info.add_child(_lobby_stats_lbl)

	var edit_name_btn := Button.new()
	edit_name_btn.text = "EDIT"
	edit_name_btn.custom_minimum_size = Vector2(46, 30)
	UITheme.apply_action_button(edit_name_btn, UITheme.COL_UTILITY, 8, 11)
	edit_name_btn.pressed.connect(_open_rename_dialog)
	prof_row.add_child(edit_name_btn)

	# Top-center Season & Fighter Perk Pill
	var season_pill := PanelContainer.new()
	season_pill.anchor_left = 0.5
	season_pill.anchor_right = 0.5
	season_pill.position = Vector2(-150, 12)
	season_pill.custom_minimum_size = Vector2(300, 32)
	UITheme.apply_panel(season_pill, UITheme.COL_UTILITY, 10)
	var sp_sb: StyleBoxFlat = season_pill.get_theme_stylebox("panel").duplicate()
	sp_sb.content_margin_left = 10
	sp_sb.content_margin_right = 10
	sp_sb.content_margin_top = 4
	sp_sb.content_margin_bottom = 4
	season_pill.add_theme_stylebox_override("panel", sp_sb)
	top_bar.add_child(season_pill)

	_lobby_season_lbl = Label.new()
	_lobby_season_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_season_lbl.add_theme_font_size_override("font_size", 11)
	_lobby_season_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	season_pill.add_child(_lobby_season_lbl)

	# Top-right Rank + BP + Settings + Quit Cluster
	var right_hdr := HBoxContainer.new()
	right_hdr.anchor_left = 1.0
	right_hdr.anchor_right = 1.0
	right_hdr.position = Vector2(-430, 14)
	right_hdr.size = Vector2(412, 46)
	right_hdr.alignment = BoxContainer.ALIGNMENT_END
	right_hdr.add_theme_constant_override("separation", 8)
	top_bar.add_child(right_hdr)

	_lobby_tier_icon = Control.new()
	_lobby_tier_icon.custom_minimum_size = Vector2(26, 26)
	_lobby_tier_icon.draw.connect(func():
		var c := Vector2(13, 13)
		_lobby_tier_icon.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -11), c + Vector2(9, -6), c + Vector2(8, 4), c + Vector2(0, 11), c + Vector2(-8, 4), c + Vector2(-9, -6)
		]), UITheme.COL_GOLD)
		_lobby_tier_icon.draw_circle(c, 3.5, Color(0.08, 0.12, 0.20))
	)
	right_hdr.add_child(_lobby_tier_icon)

	_lobby_rank_lbl = Label.new()
	_lobby_rank_lbl.add_theme_font_size_override("font_size", 12)
	UITheme.apply_gold_text(_lobby_rank_lbl)
	right_hdr.add_child(_lobby_rank_lbl)

	_lobby_bp_lbl = Label.new()
	_lobby_bp_lbl.add_theme_font_size_override("font_size", 12)
	_lobby_bp_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	right_hdr.add_child(_lobby_bp_lbl)

	var set_btn := Button.new()
	set_btn.custom_minimum_size = Vector2(46, 42)
	set_btn.tooltip_text = "Settings"
	UITheme.apply_action_button(set_btn, UITheme.COL_UTILITY, 12, 12)
	_icon_button(set_btn, "gear", Color(0.86, 0.92, 1.0), 22.0)
	set_btn.pressed.connect(_open_settings_ui)
	right_hdr.add_child(set_btn)

	# (Quit lives in Settings, behind a confirmation.)

	# ---- Bottom-Left PUBG Launch Cluster (Visual Map Card + START MATCH) ----
	var launch_col := VBoxContainer.new()
	launch_col.anchor_left = 0.0
	launch_col.anchor_top = 1.0
	launch_col.anchor_right = 0.0
	launch_col.anchor_bottom = 1.0
	launch_col.position = Vector2(18, -260)
	launch_col.size = Vector2(284, 244)
	launch_col.alignment = BoxContainer.ALIGNMENT_END # stays pinned above the bottom edge
	launch_col.add_theme_constant_override("separation", 8)
	_lobby.add_child(launch_col)
	_build_lan_panel()
	_build_online_panel()
	_party_ui = PartyUI.new() # nearby players, invites, party on the stage
	_lobby.add_child(_party_ui)

	# Last-match strip (links the results screen to the lobby).
	_lobby_last_panel = PanelContainer.new()
	var lm_sb := UITheme.panel_style(UITheme.COL_GOLD, 10)
	lm_sb.content_margin_left = 12
	lm_sb.content_margin_right = 12
	lm_sb.content_margin_top = 6
	lm_sb.content_margin_bottom = 6
	_lobby_last_panel.add_theme_stylebox_override("panel", lm_sb)
	_lobby_last_panel.visible = false
	launch_col.add_child(_lobby_last_panel)
	_lobby_last_lbl = Label.new()
	_lobby_last_lbl.add_theme_font_size_override("font_size", 11)
	_lobby_last_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	_lobby_last_panel.add_child(_lobby_last_lbl)

	launch_col.add_child(_mode_strip) # SOLO / DUO / SQUAD right above the map card

	var map_btn := Button.new()
	map_btn.text = ""
	map_btn.custom_minimum_size = Vector2(284, 72)
	UITheme.apply_action_button(map_btn, UITheme.COL_UTILITY, 12, 13)
	map_btn.pressed.connect(func(): _toggle_drawer("map"))
	launch_col.add_child(map_btn)

	var map_row := HBoxContainer.new()
	map_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_row.offset_left = 8.0
	map_row.offset_right = -10.0
	map_row.offset_top = 7.0
	map_row.offset_bottom = -7.0
	map_row.add_theme_constant_override("separation", 10)
	map_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_btn.add_child(map_row)

	_lobby_map_thumb = Control.new()
	_lobby_map_thumb.custom_minimum_size = Vector2(64, 54)
	_lobby_map_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_map_thumb.draw.connect(func(): _draw_map_thumbnail(_lobby_map_thumb, selected_map_id))
	map_row.add_child(_lobby_map_thumb)

	var map_inner := VBoxContainer.new()
	map_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_inner.add_theme_constant_override("separation", 2)
	map_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_row.add_child(map_inner)

	_lobby_map_name_lbl = Label.new()
	_lobby_map_name_lbl.add_theme_font_size_override("font_size", 15)
	UITheme.apply_gold_text(_lobby_map_name_lbl)
	_lobby_map_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_inner.add_child(_lobby_map_name_lbl)

	_lobby_map_sub_lbl = Label.new()
	_lobby_map_sub_lbl.add_theme_font_size_override("font_size", 10)
	_lobby_map_sub_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	_lobby_map_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_inner.add_child(_lobby_map_sub_lbl)

	var mode_chip := Label.new()
	mode_chip.text = "CHANGE BATTLEGROUND  ▾"
	mode_chip.add_theme_font_size_override("font_size", 10)
	mode_chip.add_theme_color_override("font_color", UITheme.COL_UTILITY.lightened(0.4))
	mode_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_inner.add_child(mode_chip)

	_start_btn = Button.new()
	_start_btn.text = START_LABEL
	_start_btn.custom_minimum_size = Vector2(284, 74)
	UITheme.apply_primary_button(_start_btn, 14, 22)
	for st_name in ["normal", "hover", "pressed", "disabled"]:
		var ssb: StyleBox = _start_btn.get_theme_stylebox(st_name)
		if ssb:
			ssb = ssb.duplicate()
			ssb.content_margin_bottom = 16
			_start_btn.add_theme_stylebox_override(st_name, ssb)
	var mode_line := Label.new()
	mode_line.text = "CLASSIC  •  SOLO  •  12 FIGHTERS"
	_mode_line = mode_line # shows the picked mode (see _refresh_lan_mode)
	_refresh_lan_mode()
	mode_line.add_theme_font_size_override("font_size", 11)
	mode_line.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02, 0.85))
	mode_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_line.anchor_left = 0.0
	mode_line.anchor_right = 1.0
	mode_line.anchor_top = 1.0
	mode_line.anchor_bottom = 1.0
	mode_line.offset_top = -22.0
	mode_line.offset_bottom = -6.0
	mode_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_btn.add_child(mode_line)
	_start_btn.pressed.connect(_on_start_match)
	launch_col.add_child(_start_btn)

	# ---- Fighter nameplate under the podium (fighter • perk • drop weapon) ----
	var nameplate := PanelContainer.new()
	_nameplate = nameplate
	nameplate.anchor_left = 0.5
	nameplate.anchor_right = 0.5
	nameplate.anchor_top = 1.0
	nameplate.anchor_bottom = 1.0
	nameplate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	nameplate.offset_top = -136.0 # above the nav dock (top -86) so they never overlap
	nameplate.offset_bottom = -100.0
	var np_sb := UITheme.panel_style(UITheme.COL_GOLD, 10)
	np_sb.content_margin_left = 14
	np_sb.content_margin_right = 14
	np_sb.content_margin_top = 4
	np_sb.content_margin_bottom = 4
	nameplate.add_theme_stylebox_override("panel", np_sb)
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby.add_child(nameplate)
	var chip_row := HBoxContainer.new()
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_row.add_theme_constant_override("separation", 10)
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nameplate.add_child(chip_row)

	_lobby_gun_chip_icon = Control.new()
	_lobby_gun_chip_icon.custom_minimum_size = Vector2(54, 24)
	_lobby_gun_chip_icon.draw.connect(func(): _draw_weapon_silhouette(_lobby_gun_chip_icon, selected_weapon_id))
	chip_row.add_child(_lobby_gun_chip_icon)

	_lobby_loadout_chip = Label.new()
	_lobby_loadout_chip.add_theme_font_size_override("font_size", 13)
	_lobby_loadout_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lobby_loadout_chip.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	chip_row.add_child(_lobby_loadout_chip)

	var nav_dock := PanelContainer.new()
	nav_dock.anchor_left = 1.0
	nav_dock.anchor_top = 1.0
	nav_dock.anchor_right = 1.0
	nav_dock.anchor_bottom = 1.0
	nav_dock.offset_left = -680.0 # five tabs
	nav_dock.offset_right = -18.0
	nav_dock.offset_top = -86.0
	nav_dock.offset_bottom = -14.0
	UITheme.apply_panel(nav_dock, UITheme.COL_NEUTRAL, 12)
	var dock_sb: StyleBoxFlat = nav_dock.get_theme_stylebox("panel").duplicate()
	dock_sb.content_margin_left = 8
	dock_sb.content_margin_right = 8
	dock_sb.content_margin_top = 6
	dock_sb.content_margin_bottom = 6
	nav_dock.add_theme_stylebox_override("panel", dock_sb)
	_lobby.add_child(nav_dock)

	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 8)
	nav_dock.add_child(dock_row)

	for tab_spec in [
		{"id": "clothes", "label": "CLOTHES"},
		{"id": "guns", "label": "ARMORY"},
		{"id": "garage", "label": "GARAGE"},
		{"id": "map", "label": "MAPS"},
		{"id": "career", "label": "CAREER"}
	]:
		var tid: String = tab_spec["id"]
		var b := Button.new()
		b.text = ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 58)
		UITheme.apply_action_button(b, UITheme.COL_NEUTRAL, 10, 13)
		var bv := VBoxContainer.new()
		bv.set_anchors_preset(Control.PRESET_FULL_RECT)
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", 2)
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bv)
		var bic := _make_icon({"clothes": "shirt", "guns": "rifle", "garage": "car", "map": "map", "career": "trophy"}[tid], UITheme.COL_GOLD, 22.0)
		bic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bv.add_child(bic)
		var bl := Label.new()
		bl.text = tab_spec["label"]
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_font_size_override("font_size", 12)
		bl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_child(bl)
		b.pressed.connect(func(): _toggle_drawer(tid))
		dock_row.add_child(b)
		_nav_buttons[tid] = b

	var spin_hint := Label.new()
	spin_hint.anchor_left = 0.5
	spin_hint.anchor_top = 1.0
	spin_hint.anchor_right = 0.5
	spin_hint.anchor_bottom = 1.0
	# Centred pill so it stays readable over the podium.
	spin_hint.offset_left = -105.0
	spin_hint.offset_right = 105.0
	spin_hint.offset_top = -36.0
	spin_hint.offset_bottom = -12.0
	spin_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spin_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spin_hint.text = "◀  DRAG TO ROTATE  ▶"
	spin_hint.add_theme_font_size_override("font_size", 12)
	spin_hint.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	var hint_sb := StyleBoxFlat.new()
	hint_sb.bg_color = Color(0.02, 0.04, 0.08, 0.55)
	hint_sb.set_corner_radius_all(14)
	spin_hint.add_theme_stylebox_override("normal", hint_sb)
	spin_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spin_hint.visible = false # the 5-tab dock sits here now; dragging still rotates
	_lobby.add_child(spin_hint)

	# ---- Right-Side PUBG Drawer ----
	_drawer_panel = PanelContainer.new()
	_drawer_panel.anchor_left = 0.50
	_drawer_panel.anchor_top = 0.13
	_drawer_panel.anchor_right = 0.985
	_drawer_panel.anchor_bottom = 0.84
	_drawer_panel.visible = false
	UITheme.apply_panel(_drawer_panel, UITheme.COL_GOLD, 14)
	(_drawer_panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.97 # solid: nothing shows through
	_lobby.add_child(_drawer_panel)

	var drawer_vb := VBoxContainer.new()
	drawer_vb.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(drawer_vb)

	var drawer_hdr := HBoxContainer.new()
	drawer_vb.add_child(drawer_hdr)

	_drawer_title = Label.new()
	_drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_title.add_theme_font_size_override("font_size", 16)
	UITheme.apply_gold_text(_drawer_title)
	drawer_hdr.add_child(_drawer_title)

	var close_drw := Button.new()
	close_drw.text = "✕"
	close_drw.custom_minimum_size = Vector2(30, 26)
	UITheme.apply_action_button(close_drw, UITheme.COL_DANGER, 8, 14)
	close_drw.pressed.connect(func(): _toggle_drawer(""))
	drawer_hdr.add_child(close_drw)

	_drawer_scroll = ScrollContainer.new()
	_drawer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_vb.add_child(_drawer_scroll)
	TouchScroll.attach(_drawer_scroll)

	_drawer_content = VBoxContainer.new()
	_drawer_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_content.add_theme_constant_override("separation", 8)
	_drawer_scroll.add_child(_drawer_content)

	_build_rename_modal()

const LOBBY_BACKDROP := "res://assets/lobby/dronachal_backdrop.jpg"
# The backdrop photo was baked (tools/make_lobby_backdrop.gd) for exactly this
# camera: same pitch + vertical FOV, ~1.6 m above the ground. Keep them
# in sync or the fighter stops "standing" on the photographed floor.
const STAGE_CAM_POS := Vector3(0.0, 1.6, 4.2)
const STAGE_CAM_PITCH := -5.5
const STAGE_CAM_FOV := 44.0
const STAGE_FLOOR_Y := 0.0 # the photographed floor; feet and wheels sit on it

var _hero_stage: Node3D = null # podium + fighter; slides aside for the drawer

func _build_3d_lobby_stage() -> void:
	# Real photographed scrubland at golden hour (Poly Haven "Dikhololo Sunset",
	# CC0) behind a transparent 3D layer: the Dronachal army gate, its memorial
	# tank, the fighter and the ride are composited onto it.
	var backdrop := TextureRect.new()
	backdrop.texture = load(LOBBY_BACKDROP) as Texture2D
	for a in OS.get_cmdline_user_args(): # dev: preview another baked backdrop
		if a.begins_with("--lobby-backdrop="):
			var img := Image.load_from_file(a.trim_prefix("--lobby-backdrop="))
			if img and not img.is_empty():
				backdrop.texture = ImageTexture.create_from_image(img)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby.add_child(backdrop)

	_preview_container = SubViewportContainer.new()
	_preview_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_container.stretch = true
	_preview_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby.add_child(_preview_container)
	# Cinematic grade over photo + 3D together: darker edges and a soft
	# bottom fade so the UI reads cleanly and the eye lands on the fighter.
	var vig := TextureRect.new()
	var vg := GradientTexture2D.new()
	vg.fill = GradientTexture2D.FILL_RADIAL
	vg.fill_from = Vector2(0.5, 0.48)
	vg.fill_to = Vector2(1.12, 1.12)
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.0))
	grad.set_color(1, Color(0.0, 0.01, 0.02, 0.72))
	vg.gradient = grad
	vig.texture = vg
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby.add_child(vig)
	var fade := TextureRect.new()
	var fg := GradientTexture2D.new()
	fg.fill_from = Vector2(0.5, 0.0)
	fg.fill_to = Vector2(0.5, 1.0)
	var fgrad := Gradient.new()
	fgrad.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	fgrad.colors = PackedColorArray([Color(0, 0, 0, 0.18), Color(0, 0, 0, 0.0), Color(0.0, 0.01, 0.02, 0.55)])
	fg.gradient = fgrad
	fade.texture = fg
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby.add_child(fade)

	_preview_viewport = SubViewport.new()
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true # the photo shows through
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_preview_viewport.msaa_3d = Viewport.MSAA_2X
	_preview_viewport.positional_shadow_atlas_size = 0
	_preview_container.add_child(_preview_viewport)

	# Light matched to the photo: low golden-hour sun from behind the camera
	# (left), cool sky fill, a faint backlight from the bright horizon.
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.6, 0.72)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	we.environment = env
	_preview_viewport.add_child(we)

	var key_light := DirectionalLight3D.new() # the setting sun
	key_light.rotation_degrees = Vector3(-14.0, -32.0, 0.0)
	key_light.light_energy = 1.45
	key_light.light_color = Color(1.0, 0.79, 0.56)
	key_light.light_specular = 0.4
	key_light.shadow_enabled = false
	_preview_viewport.add_child(key_light)

	var bay_rim := DirectionalLight3D.new() # bright western sky behind the set
	bay_rim.rotation_degrees = Vector3(-10.0, 165.0, 0.0)
	bay_rim.light_energy = 0.4
	bay_rim.light_color = Color(0.85, 0.82, 0.95)
	bay_rim.shadow_enabled = false
	bay_rim.light_specular = 0.0 # faces the camera: no glare
	_preview_viewport.add_child(bay_rim)

	var fill := OmniLight3D.new() # soft front fill so faces aren't flat
	fill.position = Vector3(-1.2, 1.8, 3.0)
	fill.light_color = Color(0.92, 0.94, 1.0)
	fill.light_energy = 0.4
	fill.omni_range = 8.0
	_preview_viewport.add_child(fill)

	_build_dronachal_set(_preview_viewport)

	# The fighter stands straight on the photographed floor (no podium).
	_hero_stage = Node3D.new()
	_preview_viewport.add_child(_hero_stage)
	_add_contact_shadow(_hero_stage, 0.85, 0.7)

	# The garage ride, parked on the ground to the right.
	_preview_vehicle_root = Node3D.new()
	_preview_vehicle_root.position = Vector3(-3.5, 0.0, -3.4)
	_preview_vehicle_root.rotation.y = 0.65
	_preview_viewport.add_child(_preview_vehicle_root)
	_rebuild_preview_vehicle()

	_preview_model_root = Node3D.new()
	_preview_model_root.rotation.y = _preview_yaw
	_hero_stage.add_child(_preview_model_root)

	_preview_cam = Camera3D.new()
	_preview_cam.position = STAGE_CAM_POS
	_preview_cam.rotation_degrees = Vector3(STAGE_CAM_PITCH, 0.0, 0.0)
	_preview_cam.fov = STAGE_CAM_FOV
	_preview_viewport.add_child(_preview_cam)

# ---------------- Dronachal set (lobby backdrop props) ----------------
# Bhopal's army cantonment at Neori Hills: an entrance gate in the classic
# Indian Army style (cream + maroon, gold lettering) and a T-55-style battle
# tank on a memorial plinth. Built from primitives with matte, weathered
# materials so it sits naturally in the photographed scrubland.
static func _set_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _set_cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, segs := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _flag(parent: Node3D, pos: Vector3, pole_h: float) -> void:
	var steel := Characters._mat(Color(0.75, 0.75, 0.74), 0.6, 0.35)
	_set_cyl(parent, 0.05, pole_h, pos + Vector3(0, pole_h * 0.5, 0), steel, Vector3.ZERO, 8)
	_set_cyl(parent, 0.09, 0.12, pos + Vector3(0, pole_h + 0.06, 0), Characters._mat(Color(0.8, 0.65, 0.3), 0.7, 0.3), Vector3.ZERO, 10)
	# Tricolour, 3:2, gently kinked as if in a breeze.
	var w := 1.8
	var band := w / 3.0 * 2.0 / 3.0 * 1.5
	var cols := [Color(1.0, 0.6, 0.2), Color(0.96, 0.96, 0.94), Color(0.07, 0.53, 0.03)]
	for i in 3:
		var y: float = pos.y + pole_h - 0.25 - band * (float(i) + 0.5)
		for seg in 2:
			var sx: float = pos.x + 0.05 + w * 0.25 + w * 0.5 * float(seg)
			var zk: float = 0.06 if seg == 1 else 0.0
			_set_box(parent, Vector3(w * 0.5, band, 0.02), Vector3(sx, y, pos.z + zk), Characters._mat(cols[i], 0.0, 0.85), Vector3(0, -8.0 if seg == 1 else 4.0, 0))
	var chakra := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.11
	t.outer_radius = 0.135
	t.rings = 24
	t.ring_segments = 6
	chakra.mesh = t
	chakra.rotation_degrees = Vector3(90, 0, 0)
	chakra.position = Vector3(pos.x + 0.05 + w * 0.5, pos.y + pole_h - 0.25 - band * 1.5, pos.z + 0.03)
	chakra.material_override = Characters._mat(Color(0.0, 0.0, 0.5), 0.0, 0.8)
	parent.add_child(chakra)

func _build_dronachal_set(vp: Node) -> void:
	var cream := Characters._mat(Color(0.86, 0.80, 0.68), 0.0, 0.9)
	var maroon := Characters._mat(Color(0.42, 0.09, 0.08), 0.0, 0.8)
	var gold := Characters._mat(Color(0.86, 0.66, 0.26), 0.75, 0.35)
	var concrete := Characters._mat(Color(0.60, 0.58, 0.54), 0.0, 0.95)
	var white := Characters._mat(Color(0.93, 0.93, 0.9), 0.0, 0.85)
	var red := Characters._mat(Color(0.78, 0.1, 0.08), 0.0, 0.7)

	# --- Entrance gate (left of the fighter, across the red-earth track) ---
	var gate := Node3D.new()
	gate.position = Vector3(-1.2, 0.0, -24.0)
	gate.rotation_degrees = Vector3(0, 3, 0)
	vp.add_child(gate)
	var shadow_g := Node3D.new()
	shadow_g.scale = Vector3(6.5, 1.0, 1.6)
	gate.add_child(shadow_g)
	_add_contact_shadow(shadow_g, 1.0, 0.55)
	var span := 8.4
	for side in [-1.0, 1.0]:
		var px: float = side * span * 0.5
		_set_box(gate, Vector3(1.4, 0.6, 1.4), Vector3(px, 0.3, 0), maroon)          # plinth band
		_set_box(gate, Vector3(1.2, 4.6, 1.2), Vector3(px, 2.9, 0), cream)           # pillar
		_set_box(gate, Vector3(1.4, 0.25, 1.4), Vector3(px, 5.3, 0), maroon)         # cap
		_set_box(gate, Vector3(0.7, 0.45, 0.7), Vector3(px, 5.65, 0), cream)         # finial base
		_set_cyl(gate, 0.2, 0.5, Vector3(px, 6.1, 0), gold, Vector3.ZERO, 12)        # brass finial
		# Boundary wall running off to each side.
		_set_box(gate, Vector3(14.0, 1.9, 0.4), Vector3(px + side * 7.6, 0.95, 0.2), cream)
		_set_box(gate, Vector3(14.0, 0.18, 0.5), Vector3(px + side * 7.6, 1.95, 0.2), maroon)
	# Overhead beam with the name board.
	_set_box(gate, Vector3(span + 1.2, 1.0, 1.0), Vector3(0, 4.55, 0), cream)
	_set_box(gate, Vector3(span + 1.3, 0.14, 1.1), Vector3(0, 4.0, 0), maroon)
	_set_box(gate, Vector3(span + 1.3, 0.14, 1.1), Vector3(0, 5.1, 0), maroon)
	_set_box(gate, Vector3(span - 1.0, 0.72, 0.08), Vector3(0, 4.55, 0.52), maroon)
	var name_lbl := Label3D.new()
	name_lbl.text = "DRONACHAL"
	name_lbl.font_size = 120
	name_lbl.outline_size = 0
	name_lbl.pixel_size = 0.0045
	name_lbl.modulate = Color(0.95, 0.76, 0.32)
	name_lbl.position = Vector3(0, 4.55, 0.57)
	name_lbl.shaded = true
	gate.add_child(name_lbl)
	# Chakra emblem over the arch.
	var emb := Node3D.new()
	emb.position = Vector3(0, 5.75, 0.1)
	gate.add_child(emb)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.64
	tm.rings = 32
	tm.ring_segments = 8
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.material_override = gold
	emb.add_child(ring)
	for k in 8:
		_set_box(emb, Vector3(0.06, 1.04, 0.06), Vector3.ZERO, gold, Vector3(0, 0, k * 22.5))
	_set_box(emb, Vector3(0.5, 0.4, 0.5), Vector3(0, -0.62, 0), cream)
	# Red-white boom barrier across the opening + sentry post.
	_set_box(gate, Vector3(0.35, 1.1, 0.35), Vector3(-span * 0.5 + 1.0, 0.55, 1.2), white)
	for s in 12:
		_set_box(gate, Vector3(0.55, 0.12, 0.12), Vector3(-span * 0.5 + 1.25 + s * 0.55, 1.05, 1.2), red if s % 2 == 0 else white)
	var post := Node3D.new()
	post.position = Vector3(span * 0.5 + 1.6, 0, 1.6)
	gate.add_child(post)
	_add_contact_shadow(post, 1.1, 0.5)
	_set_box(post, Vector3(1.3, 2.3, 1.3), Vector3(0, 1.15, 0), white)
	_set_box(post, Vector3(1.6, 0.16, 1.6), Vector3(0, 2.38, 0), maroon)
	_set_box(post, Vector3(0.7, 0.6, 0.05), Vector3(0, 1.5, 0.66), Characters._mat(Color(0.08, 0.09, 0.1), 0.2, 0.3))
	for side in [-1.0, 1.0]:
		_flag(gate, Vector3(side * (span * 0.5 + 2.6) - 0.9, 0.0, 0.6), 8.0)

	# --- Memorial tank on its plinth (right of the gate) ---
	var plinth := Node3D.new()
	plinth.position = Vector3(7.2, 0.0, -13.5)
	plinth.rotation_degrees = Vector3(0, -38, 0)
	vp.add_child(plinth)
	var shadow_p := Node3D.new()
	shadow_p.scale = Vector3(4.6, 1.0, 3.0)
	plinth.add_child(shadow_p)
	_add_contact_shadow(shadow_p, 1.0, 0.6)
	_set_box(plinth, Vector3(7.4, 0.9, 4.4), Vector3(0, 0.45, 0), concrete)
	_set_box(plinth, Vector3(7.6, 0.12, 4.6), Vector3(0, 0.96, 0), maroon)
	_set_box(plinth, Vector3(1.6, 0.5, 0.05), Vector3(0, 0.45, 2.23), Characters._mat(Color(0.62, 0.48, 0.2), 0.8, 0.35))
	var tank := Node3D.new()
	tank.position = Vector3(0, 1.02, 0)
	tank.rotation_degrees = Vector3(0, 162, 0) # three-quarter view, gun across the frame
	plinth.add_child(tank)
	_build_tank(tank)

# T-55-style main battle tank, ~6.2 m hull, olive drab. Front = -Z.
static func _build_tank(t: Node3D) -> void:
	var olive := Characters._mat(Color(0.27, 0.29, 0.19), 0.12, 0.78)
	var olive_dk := Characters._mat(Color(0.19, 0.2, 0.14), 0.1, 0.82)
	var track := Characters._mat(Color(0.11, 0.105, 0.1), 0.35, 0.7)
	var steel := Characters._mat(Color(0.3, 0.31, 0.29), 0.5, 0.5)
	for side in [-1.0, 1.0]:
		var x: float = side * 1.32
		_set_box(t, Vector3(0.62, 0.78, 5.9), Vector3(x, 0.42, 0), track)              # track run
		for k in 5:
			_set_cyl(t, 0.4, 0.56, Vector3(x + side * 0.04, 0.42, -2.0 + k * 1.0), olive_dk, Vector3(0, 0, 90), 14)
			_set_cyl(t, 0.13, 0.6, Vector3(x + side * 0.05, 0.42, -2.0 + k * 1.0), steel, Vector3(0, 0, 90), 8)
		_set_cyl(t, 0.3, 0.5, Vector3(x, 0.55, -2.85), olive_dk, Vector3(0, 0, 90), 12)   # idler
		_set_cyl(t, 0.32, 0.5, Vector3(x, 0.55, 2.85), steel, Vector3(0, 0, 90), 12)      # drive sprocket
		_set_box(t, Vector3(0.66, 0.06, 6.1), Vector3(x, 0.86, 0), olive)               # fender
		# Stowage boxes and fuel drums on the fenders.
		_set_box(t, Vector3(0.5, 0.32, 1.1), Vector3(x, 1.05, 0.9), olive_dk)
		_set_cyl(t, 0.22, 0.75, Vector3(x, 1.12, 2.3), olive, Vector3(90, 0, 0), 12)
	_set_box(t, Vector3(2.05, 0.55, 5.8), Vector3(0, 0.62, 0), olive)                  # lower hull
	_set_box(t, Vector3(3.2, 0.3, 4.6), Vector3(0, 1.0, 0.35), olive)                  # deck
	_set_box(t, Vector3(3.2, 0.3, 1.5), Vector3(0, 0.78, -2.55), olive, Vector3(-24, 0, 0)) # glacis
	_set_box(t, Vector3(2.6, 0.1, 1.2), Vector3(0, 1.18, 2.0), olive_dk)               # engine deck grille
	# Dome turret, gun and fittings.
	var turret := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 1.12
	dome.height = 1.05
	dome.radial_segments = 28
	dome.rings = 12
	dome.is_hemisphere = true
	turret.mesh = dome
	turret.position = Vector3(0, 1.15, -0.25)
	turret.scale = Vector3(1.0, 1.0, 1.08)
	turret.material_override = olive
	t.add_child(turret)
	_set_cyl(t, 0.42, 0.3, Vector3(0, 1.22, -1.15), olive_dk, Vector3(80, 0, 0), 14)   # mantlet
	_set_cyl(t, 0.075, 4.3, Vector3(0, 1.5, -3.45), olive, Vector3(84, 0, 0), 12)     # 100 mm barrel
	_set_cyl(t, 0.12, 0.5, Vector3(0, 1.38, -2.3), olive_dk, Vector3(84, 0, 0), 12)   # fume extractor
	_set_cyl(t, 0.27, 0.22, Vector3(0.45, 1.78, 0.05), olive_dk, Vector3.ZERO, 12)    # commander cupola
	_set_cyl(t, 0.22, 0.16, Vector3(-0.45, 1.74, 0.15), olive_dk, Vector3.ZERO, 12)   # loader hatch
	_set_cyl(t, 0.025, 1.6, Vector3(-0.7, 2.4, 0.6), steel, Vector3(10, 0, 0), 6)     # antenna
	_set_box(t, Vector3(0.22, 0.2, 0.3), Vector3(0.35, 1.6, -0.95), steel)            # searchlight

# Soft contact shadow on the photographed floor, so 3D objects sit in it.
static func _add_contact_shadow(parent: Node3D, radius: float, strength: float = 0.62) -> void:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, strength), Color(0, 0, 0, strength * 0.45), Color(0, 0, 0, 0)])
	tex.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	q.mesh = pm
	q.material_override = m
	q.position = Vector3(0.0, STAGE_FLOOR_Y + 0.004, 0.0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(q)

var _preview_vehicle_root: Node3D = null
# The garage ride on its own turntable to the right of the fighter.
func _rebuild_preview_vehicle() -> void:
	if _preview_vehicle_root == null or not is_instance_valid(_preview_vehicle_root):
		return
	for ch in _preview_vehicle_root.get_children():
		_preview_vehicle_root.remove_child(ch)
		ch.queue_free()
	_add_contact_shadow(_preview_vehicle_root, 2.6, 0.6)
	var spin := Node3D.new() # parked; kept as a node so the ride can be re-posed
	spin.name = "Spin"
	_preview_vehicle_root.add_child(spin)
	var veh := BhopalVehicle.new()
	veh.vehicle_variant = _vehicle_class(selected_vehicle_id)
	veh.model_id = "" if selected_vehicle_id == "boat" else selected_vehicle_id
	veh.showcase = true
	if selected_vehicle_id == "boat":
		veh.position.y = 0.2 # hull rests on the floor, not in it
	spin.add_child(veh)

func _rebuild_preview_character() -> void:
	if not _preview_model_root or not is_instance_valid(_preview_model_root):
		return
	for ch in _preview_model_root.get_children():
		_preview_model_root.remove_child(ch)
		ch.queue_free()
	_preview_rig_parts = Characters.build_character_rig(selected_character_id, _preview_model_root)
	if _preview_rig_parts.has("backpack"):
		(_preview_rig_parts["backpack"] as Node3D).visible = false # lobby shows the outfit, not the gear
	if _preview_rig_parts.has("weapon_mount"):
		_preview_weapons = Characters.build_weapon_set(_preview_rig_parts["weapon_mount"])
		for wkey in _preview_weapons:
			var wn: Node3D = _preview_weapons[wkey] as Node3D
			if wn:
				wn.visible = (selected_weapon_id != "" and wkey == selected_weapon_id)
	Characters.update_armor_visuals(_preview_rig_parts, _preview_armor_lvl, _preview_armor_lvl)
	if PartyLink.I:
		PartyLink.I.share_outfit() # party members see the new outfit on their stage

func _on_preview_drag_input(event: InputEvent) -> void:
	if not _lobby.visible:
		return
	var is_touch: bool = event is InputEventScreenTouch and event.device != InputEvent.DEVICE_ID_EMULATION
	var is_mouse: bool = event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if is_touch or is_mouse:
		var idx: int = (event as InputEventScreenTouch).index if is_touch else -99
		if event.pressed and not _preview_drag_active:
			_preview_drag_active = true
			_preview_drag_idx = idx
			_preview_drag_last_x = event.position.x
		elif not event.pressed and idx == _preview_drag_idx:
			_preview_drag_active = false
			_preview_drag_idx = -1
		return
	var is_t_drag: bool = event is InputEventScreenDrag and event.device != InputEvent.DEVICE_ID_EMULATION and (event as InputEventScreenDrag).index == _preview_drag_idx
	var is_m_drag: bool = event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and _preview_drag_idx == -99
	if _preview_drag_active and (is_t_drag or is_m_drag):
		var dx: float = event.position.x - _preview_drag_last_x
		_preview_drag_last_x = event.position.x
		_preview_yaw = wrapf(_preview_yaw + dx * 0.012, -PI, PI)

func _toggle_drawer(tab_id: String) -> void:
	if tab_id == "" or _drawer_tab == tab_id:
		_drawer_tab = ""
		_drawer_panel.visible = false
	else:
		_drawer_tab = tab_id
		_drawer_panel.visible = true
		_populate_drawer(tab_id)
		_show_friends(false) # same spot on screen
	if _nameplate:
		_nameplate.visible = _drawer_tab == "" # the drawer would cover it
	for tid in _nav_buttons:
		var b: Button = _nav_buttons[tid]
		UITheme.apply_action_button(b, UITheme.COL_GOLD if tid == _drawer_tab else UITheme.COL_NEUTRAL, 10, 13)

func _populate_drawer(tab_id: String) -> void:
	_drawer_content.add_theme_constant_override("separation", 8)
	for ch in _drawer_content.get_children():
		_drawer_content.remove_child(ch)
		ch.queue_free()

	match tab_id:
		"map":
			_drawer_title.text = "SELECT BATTLEGROUND"
			_build_drawer_maps()
		"clothes":
			_drawer_title.text = "WARDROBE — YOUR FIGHTER"
			_build_drawer_clothes()
		"guns":
			_drawer_title.text = "ARMORY — DROP WEAPON"
			_build_drawer_guns()
		"garage":
			_drawer_title.text = "GARAGE — YOUR RIDE"
			_build_drawer_garage()
		"career":
			_drawer_title.text = "CAREER & PARACHUTE"
			_build_drawer_career()
	_drawer_panel.anchor_left = 0.60 if tab_id == "clothes" else 0.50
	_fit_drawer()

# Shrink the drawer to its content (never taller than the old full height,
# where long lists scroll instead).
func _fit_drawer() -> void:
	await get_tree().process_frame
	if not is_instance_valid(_drawer_panel):
		return
	var vh := _drawer_panel.get_parent_area_size().y
	if vh <= 0.0:
		return
	var hdr_h := _drawer_title.get_combined_minimum_size().y + 6.0
	var sb := _drawer_panel.get_theme_stylebox("panel")
	var pad := (sb.content_margin_top + sb.content_margin_bottom) if sb else 24.0
	var need := _drawer_content.get_combined_minimum_size().y + hdr_h + pad + 4.0
	_drawer_panel.anchor_bottom = minf(0.84, _drawer_panel.anchor_top + need / vh)
	_drawer_panel.offset_bottom = 0.0

# ================= visual drawer art helpers =================

func _draw_map_thumbnail(cn: Control, map_id: String) -> void:
	var sz := cn.size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	var r := Rect2(Vector2.ZERO, sz)
	if map_id == "van_vihar":
		cn.draw_rect(r, Color(0.08, 0.18, 0.11))
		cn.draw_circle(Vector2(sz.x * 0.35, sz.y * 0.52), sz.y * 0.36, Color(0.16, 0.40, 0.22, 0.8))
		cn.draw_circle(Vector2(sz.x * 0.68, sz.y * 0.42), sz.y * 0.28, Color(0.24, 0.56, 0.30, 0.7))
		cn.draw_rect(r, UITheme.COL_HEAL, false, 1.5)
	elif map_id == "mp_nagar":
		cn.draw_rect(r, Color(0.09, 0.10, 0.15))
		for bx in [0.18, 0.42, 0.66]:
			cn.draw_rect(Rect2(sz.x * bx, sz.y * 0.24, sz.x * 0.16, sz.y * 0.54), Color(0.26, 0.32, 0.42))
		cn.draw_rect(r, UITheme.COL_NEUTRAL, false, 1.5)
	elif _draw_real_bhopal_map(cn):
		pass
	else:
		# Bhopal Royale: Upper Lake left + Old Bhopal blocks right + flight line
		cn.draw_rect(r, Color(0.14, 0.16, 0.12))
		cn.draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(sz.x * 0.45, 0), Vector2(sz.x * 0.32, sz.y), Vector2(0, sz.y)
		]), Color(0.10, 0.36, 0.56))
		for pt in [Vector2(0.55, 0.22), Vector2(0.74, 0.36), Vector2(0.60, 0.60), Vector2(0.78, 0.68)]:
			cn.draw_rect(Rect2(sz.x * pt.x, sz.y * pt.y, sz.x * 0.14, sz.y * 0.16), Color(0.55, 0.48, 0.34))
		cn.draw_dashed_line(Vector2(4, sz.y * 0.76), Vector2(sz.x - 4, sz.y * 0.22), UITheme.COL_GOLD, 1.5, 3.5)
		cn.draw_rect(r, UITheme.COL_GOLD, false, 1.5)

func _draw_weapon_silhouette(cn: Control, wname: String) -> void:
	var sz := cn.size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	var col := UITheme.COL_GOLD if wname != "" else Color(0.75, 0.82, 0.90, 0.7)
	if wname == "":
		var c := sz * 0.5
		cn.draw_arc(c + Vector2(0, 2), 9.0, PI, TAU, 14, col, 1.8)
		cn.draw_rect(Rect2(c + Vector2(-5, 3), Vector2(10, 6)), col, false, 1.5)
		return
	var x := 4.0
	var y := sz.y * 0.48
	var w := sz.x - 8.0
	var barrel_len := 0.52
	var stock := true
	var mag_h := 7.0
	var scope := false
	match wname:
		"sniper", "dmr":
			barrel_len = 0.68
			scope = true
			mag_h = 4.0 if wname == "sniper" else 6.0
		"shotgun":
			barrel_len = 0.62
			mag_h = 0.0
		"smg":
			barrel_len = 0.38
			w *= 0.82
		"pistol":
			barrel_len = 0.0
			stock = false
			x = sz.x * 0.28
			w = sz.x * 0.44
			mag_h = 8.0
		"lmg":
			barrel_len = 0.58
			mag_h = 9.0
	var b_start := x + (w * 0.22 if stock else 0.0)
	var b_end := x + w * (1.0 - barrel_len * 0.45) if barrel_len > 0.0 else x + w
	if stock:
		cn.draw_colored_polygon(PackedVector2Array([Vector2(x, y + 1), Vector2(b_start, y - 1), Vector2(b_start, y + 5), Vector2(x, y + 7)]), col)
	cn.draw_rect(Rect2(Vector2(b_start, y - 2), Vector2(b_end - b_start, 5.5)), col)
	if barrel_len > 0.0:
		cn.draw_line(Vector2(b_end, y), Vector2(x + w, y), col, 2.0)
	if mag_h > 0.0:
		cn.draw_rect(Rect2(Vector2(b_start + (b_end - b_start) * 0.46, y + 3.5), Vector2(4.0, mag_h)), col)
	if scope:
		cn.draw_rect(Rect2(Vector2(b_start + (b_end - b_start) * 0.28, y - 5.5), Vector2((b_end - b_start) * 0.48, 2.5)), Color.WHITE)

func _add_stat_bar(parent: Control, label_txt: String, ratio: float, bar_col: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(54, 0)
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
	row.add_child(l)

	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(96, 7)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.max_value = 100.0
	pb.value = clampf(ratio * 100.0, 6.0, 100.0)
	UITheme.style_progress_bar(pb, bar_col, 3)
	row.add_child(pb)

func _build_drawer_maps() -> void:
	for m in MAPS:
		var mid: String = m["id"]
		var is_sel: bool = (mid == selected_map_id)
		var locked: bool = bool(m["locked"])
		var card := PanelContainer.new()
		UITheme.apply_card(card, is_sel, 12)
		_drawer_content.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var thumb := Control.new()
		thumb.custom_minimum_size = Vector2(96, 68)
		thumb.draw.connect(func(): _draw_map_thumbnail(thumb, mid))
		row.add_child(thumb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		row.add_child(vb)

		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var title := Label.new()
		title.text = m["name"]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", 15)
		UITheme.apply_gold_text(title)
		if not is_sel: title.add_theme_color_override("font_color", UITheme.TEXT)
		hdr.add_child(title)

		var pick := Button.new()
		pick.text = "LOCKED" if locked else ("SELECTED" if is_sel else "SELECT")
		pick.disabled = locked
		pick.custom_minimum_size = Vector2(88, 28)
		UITheme.apply_action_button(pick, UITheme.COL_GOLD if is_sel else UITheme.COL_UTILITY, 8, 11)
		pick.pressed.connect(func():
			selected_map_id = mid
			_save_to_profile()
			_refresh_lobby_ui()
			_populate_drawer("map")
		)
		hdr.add_child(pick)

		var desc := Label.new()
		desc.text = "%s\n%s" % [m["mode"], m["desc"]]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 11)
		desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
		vb.add_child(desc)

func _build_drawer_clothes() -> void:
	_drawer_content.add_theme_constant_override("separation", 4)
	# Armor gear preview selector bar (lets player inspect Lv1/Lv2/Lv3 vest + helmet on fighter)
	var gear_bar := PanelContainer.new()
	UITheme.apply_card(gear_bar, false, 8); _wr_tight_panel(gear_bar)
	_drawer_content.add_child(gear_bar)
	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 6)
	gear_bar.add_child(g_row)
	var g_lbl := Label.new()
	g_lbl.text = "ARMOR"
	g_lbl.add_theme_font_size_override("font_size", 10)
	g_lbl.add_theme_color_override("font_color", UITheme.COL_NEUTRAL)
	g_row.add_child(g_lbl)
	for lvl_idx in range(4):
		var g_btn := Button.new()
		g_btn.text = "NONE" if lvl_idx == 0 else ("LV.%d" % lvl_idx)
		g_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_btn.custom_minimum_size = Vector2(44, 24)
		var is_cur: bool = (lvl_idx == _preview_armor_lvl)
		UITheme.apply_action_button(g_btn, UITheme.COL_GOLD if is_cur else UITheme.COL_NEUTRAL, 6, 10); _wr_compact(g_btn)
		var target_lvl: int = lvl_idx
		g_btn.pressed.connect(func():
			_preview_armor_lvl = target_lvl
			Characters.update_armor_visuals(_preview_rig_parts, _preview_armor_lvl, _preview_armor_lvl)
			_populate_drawer("clothes")
		)
		g_row.add_child(g_btn)

	_build_wardrobe()

# ---------------- wardrobe: custom fighter ----------------
var _wr_tab := "body"

func _wr_look() -> Dictionary:
	return Avatar.decode(selected_character_id)

func _wr_set(key: String, val) -> void:
	var l := _wr_look()
	l[key] = val
	if key == "g":
		l["hs"] = 0
		l["bd"] = 0
		if val == "m" and l["bt"] == "skirt":
			l["bt"] = "shorts"
	_wr_apply(Avatar.encode(l))

var _bots_prewarmed := false
var preview_ready_id := ""   # look the lobby preview currently shows (tests wait on it)

func _wr_apply(id: String) -> void:
	selected_character_id = id
	_save_to_profile()
	_refresh_lobby_ui()
	var sv := _drawer_scroll.scroll_vertical if _drawer_scroll else 0
	_populate_drawer("clothes")
	_restore_drawer_scroll(sv)
	# Paint the new outfit on a worker thread so the UI never stalls, then
	# swap the preview (skipped if a newer tap superseded this one).
	var task := Avatar.prewarm_async(id)
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if selected_character_id != id:
		return
	_rebuild_preview_character()
	preview_ready_id = id

func _restore_drawer_scroll(sv: int) -> void:
	for i in 2:
		await get_tree().process_frame
	if _drawer_scroll:
		_drawer_scroll.scroll_vertical = sv

func _wr_header(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 10)
	UITheme.apply_gold_text(l)
	_drawer_content.add_child(l)

# A grid of text options (one selected).
func _wr_options(title: String, key: String, opts: Array, cur: String) -> void:
	_wr_header(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_drawer_content.add_child(grid)
	for o in opts:
		var oid: String = o[0]
		var b := Button.new()
		b.text = o[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 26)
		var sel := oid == cur
		UITheme.apply_action_button(b, UITheme.COL_GOLD if sel else UITheme.COL_NEUTRAL, 6, 10); _wr_compact(b)
		b.pressed.connect(func(): _wr_set(key, oid))
		grid.add_child(b)

# Same, for integer-indexed options (hair style, beard).
func _wr_options_i(title: String, key: String, opts: Array, cur: int) -> void:
	var as_s := []
	for i in opts.size():
		as_s.append([str(i), opts[i][1]])
	_wr_header(title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_drawer_content.add_child(grid)
	for i in opts.size():
		var b := Button.new()
		b.text = opts[i][1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 26)
		UITheme.apply_action_button(b, UITheme.COL_GOLD if i == cur else UITheme.COL_NEUTRAL, 6, 10); _wr_compact(b)
		var idx := i
		b.pressed.connect(func(): _wr_set(key, idx))
		grid.add_child(b)

# A row of colour swatches.
func _wr_swatches(title: String, key: String, cols: Array, cur: int) -> void:
	if title != "":
		_wr_header(title)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 3)
	flow.add_theme_constant_override("v_separation", 4)
	_drawer_content.add_child(flow)
	for i in cols.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(24, 24)
		var sb := StyleBoxFlat.new()
		sb.bg_color = cols[i]
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(3 if i == cur else 1)
		sb.set_content_margin_all(0)
		sb.border_color = UITheme.COL_GOLD if i == cur else Color(1, 1, 1, 0.35)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		var idx := i
		b.pressed.connect(func(): _wr_set(key, idx))
		flow.add_child(b)

func _wr_table(t: Dictionary, g: String) -> Array:
	var out := []
	for k in t:
		if k == "skirt" and g != "f":
			continue
		out.append([k, Avatar.label_of(t, k, g)])
	return out

func _build_wardrobe() -> void:
	var l := _wr_look()
	var g: String = l["g"]
	# Section tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	_drawer_content.add_child(tabs)
	for t in [["body", "BODY"], ["tops", "TOPS"], ["bottoms", "BOTTOMS"], ["shoes", "SHOES"], ["extras", "EXTRAS"]]:
		var b := Button.new()
		b.text = t[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 26)
		UITheme.apply_action_button(b, UITheme.COL_GOLD if _wr_tab == t[0] else UITheme.COL_UTILITY, 6, 10); _wr_compact(b)
		var tid: String = t[0]
		b.pressed.connect(func():
			_wr_tab = tid
			_populate_drawer("clothes"))
		tabs.add_child(b)
	match _wr_tab:
		"body":
			_wr_options("CHARACTER", "g", [["m", "MALE"], ["f", "FEMALE"]], g)
			_wr_swatches("SKIN TONE", "sk", Avatar.SKIN_TONES, l["sk"])
			_wr_options_i("HAIR STYLE", "hs", Avatar.hair_opts(g), l["hs"])
			_wr_swatches("HAIR COLOUR", "hc", Avatar.HAIR_COLS, l["hc"])
			if g == "m":
				_wr_options_i("FACIAL HAIR", "bd", Avatar.BEARDS, l["bd"])
		"tops":
			_wr_options("TOP", "tp", _wr_table(Avatar.TOPS, g), l["tp"])
			if l["tp"] != "none":
				_wr_swatches("", "tpc", Avatar.PALETTE, l["tpc"])
			_wr_options("INNER WEAR", "in", _wr_table(Avatar.INNERS, g), l["in"])
			if l["in"] != "none":
				_wr_swatches("", "inc", Avatar.PALETTE, l["inc"])
		"bottoms":
			_wr_options("BOTTOMS", "bt", _wr_table(Avatar.BOTTOMS, g), l["bt"])
			if l["bt"] != "none":
				_wr_swatches("", "btc", Avatar.PALETTE, l["btc"])
		"shoes":
			_wr_options("FOOTWEAR", "sh", _wr_table(Avatar.SHOES, g), l["sh"])
			if l["sh"] != "none":
				_wr_swatches("", "shc", Avatar.PALETTE, l["shc"])
		"extras":
			_wr_options("GLASSES & GOGGLES", "ey", _wr_table(Avatar.EYES, g), l["ey"])
			_wr_options("HATS", "ht", _wr_table(Avatar.HATS, g), l["ht"])
			if l["ht"] != "none":
				_wr_swatches("", "htc", Avatar.PALETTE, l["htc"])
	# Quick actions
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_drawer_content.add_child(row)
	var rnd := Button.new()
	rnd.text = "RANDOM"
	rnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rnd.custom_minimum_size = Vector2(0, 26)
	UITheme.apply_action_button(rnd, UITheme.COL_UTILITY, 6, 10); _wr_compact(rnd)
	rnd.pressed.connect(func():
		var r := Avatar.decode(Avatar.random_id(randi()))
		var cur := _wr_look()
		for k in ["g", "sk", "hs", "hc", "bd"]: # keep the body, change the clothes
			r[k] = cur[k]
		if r["g"] == "m" and r["bt"] == "skirt":
			r["bt"] = "jeans"
		_wr_apply(Avatar.encode(r)))
	row.add_child(rnd)
	var rst := Button.new()
	rst.text = "RESET"
	rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rst.custom_minimum_size = Vector2(0, 26)
	UITheme.apply_action_button(rst, UITheme.COL_NEUTRAL, 6, 10); _wr_compact(rst)
	rst.pressed.connect(func():
		var cur := _wr_look()
		var b := Avatar.DEFAULTS.duplicate()
		for k in ["g", "sk", "hs", "hc", "bd"]:
			b[k] = cur[k]
		_wr_apply(Avatar.encode(b)))
	row.add_child(rst)

func _build_drawer_guns() -> void:
	for opt in WEAPON_CATALOG:
		var wid: String = opt["id"]
		var is_sel: bool = (wid == selected_weapon_id)
		var card := PanelContainer.new()
		UITheme.apply_card(card, is_sel, 12)
		_drawer_content.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var sil := Control.new()
		sil.custom_minimum_size = Vector2(74, 48)
		sil.draw.connect(func(): _draw_weapon_silhouette(sil, wid))
		row.add_child(sil)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		row.add_child(vb)

		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var title_l := Label.new()
		title_l.text = "%s  •  %s" % [opt["title"], opt["tag"]]
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.add_theme_font_size_override("font_size", 14)
		UITheme.apply_gold_text(title_l)
		if not is_sel: title_l.add_theme_color_override("font_color", UITheme.TEXT)
		hdr.add_child(title_l)

		var eq_btn := Button.new()
		eq_btn.text = "EQUIPPED" if is_sel else "EQUIP"
		eq_btn.custom_minimum_size = Vector2(86, 28)
		UITheme.apply_action_button(eq_btn, UITheme.COL_GOLD if is_sel else UITheme.COL_UTILITY, 8, 11)
		eq_btn.pressed.connect(func():
			selected_weapon_id = wid
			_save_to_profile()
			_rebuild_preview_character()
			_refresh_lobby_ui()
			_populate_drawer("guns")
		)
		hdr.add_child(eq_btn)

		var desc := Label.new()
		desc.text = opt["desc"]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 11)
		desc.add_theme_color_override("font_color", Color(0.78, 0.85, 0.92))
		vb.add_child(desc)

		if wid != "" and Player.WEAPON_TABLE.has(wid):
			var ws: Dictionary = Player.WEAPON_TABLE[wid]
			var dmg_total: float = float(ws["damage"]) * float(ws["pellets"])
			var bars := HBoxContainer.new()
			bars.add_theme_constant_override("separation", 10)
			vb.add_child(bars)
			_add_stat_bar(bars, "DMG", dmg_total / 85.0, UITheme.COL_FIRE)
			_add_stat_bar(bars, "RNG", float(ws["range"]) / 250.0, UITheme.COL_UTILITY)

func _build_drawer_garage() -> void:
	for opt in VEHICLE_CATALOG:
		var vid: String = opt["id"]
		var is_sel: bool = (vid == selected_vehicle_id)
		var card := PanelContainer.new()
		UITheme.apply_card(card, is_sel, 12)
		_drawer_content.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var ic := _make_icon("car", UITheme.COL_GOLD if is_sel else UITheme.TEXT_MUTED, 40.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		row.add_child(vb)
		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var title_l := Label.new()
		title_l.text = "%s  •  %s" % [opt["title"], opt["tag"]]
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.add_theme_font_size_override("font_size", 14)
		UITheme.apply_gold_text(title_l)
		if not is_sel: title_l.add_theme_color_override("font_color", UITheme.TEXT)
		hdr.add_child(title_l)
		var pick := Button.new()
		pick.text = "SELECTED" if is_sel else "SELECT"
		pick.custom_minimum_size = Vector2(90, 28)
		UITheme.apply_action_button(pick, UITheme.COL_GOLD if is_sel else UITheme.COL_UTILITY, 8, 11)
		pick.pressed.connect(func():
			selected_vehicle_id = vid
			_save_to_profile()
			_rebuild_preview_vehicle()
			_populate_drawer("garage"))
		hdr.add_child(pick)
		var desc := Label.new()
		desc.text = opt["desc"]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 11)
		desc.add_theme_color_override("font_color", Color(0.78, 0.85, 0.92))
		vb.add_child(desc)
		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 10)
		vb.add_child(bars)
		_add_stat_bar(bars, "SPEED", float(opt["speed"]) / 32.0, UITheme.COL_GOLD)
		_add_stat_bar(bars, "ARMOR", float(opt["armor"]) / 1100.0, UITheme.COL_HEAL)

func _build_drawer_career() -> void:
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	var matches: int = int(profile.get("matches_played")) if profile != null else 0
	var kills_tot: int = int(profile.get("total_kills")) if profile != null else 0
	var best: int = int(profile.get("best_placement")) if profile != null else 999
	var lvl: int = int(profile.get("level")) if profile != null else 1
	var xp_v: int = int(profile.get("xp")) if profile != null else 0
	var best_txt := "#%d" % best if best < 999 else "--"
	var kd: float = float(kills_tot) / maxf(1.0, float(matches))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_drawer_content.add_child(grid)

	for m_card in [
		{"k": "MATCHES PLAYED", "v": str(matches), "c": UITheme.COL_UTILITY},
		{"k": "TOTAL KILLS", "v": "%d (%.1f/M)" % [kills_tot, kd], "c": UITheme.COL_FIRE},
		{"k": "BEST FINISH", "v": best_txt, "c": UITheme.COL_GOLD},
		{"k": "RANK TIER", "v": "%s • LV.%d" % [_compute_rank_name(lvl, kills_tot), lvl], "c": UITheme.COL_HEAL}
	]:
		var mc := PanelContainer.new()
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_card(mc, false, 10)
		grid.add_child(mc)
		var mvb := VBoxContainer.new()
		mc.add_child(mvb)
		var ml := Label.new()
		ml.text = m_card["k"]
		ml.add_theme_font_size_override("font_size", 10)
		ml.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
		mvb.add_child(ml)
		var mv := Label.new()
		mv.text = m_card["v"]
		mv.add_theme_font_size_override("font_size", 16)
		UITheme.apply_gold_text(mv)
		mvb.add_child(mv)

	var cdata := Characters.get_data(selected_character_id)
	var chute_card := PanelContainer.new()
	UITheme.apply_card(chute_card, false, 12)
	_drawer_content.add_child(chute_card)

	var ch_row := HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 12)
	chute_card.add_child(ch_row)

	var wing_art := Control.new()
	wing_art.custom_minimum_size = Vector2(90, 44)
	var cp: Color = cdata["color_primary"]
	var cs: Color = cdata["color_secondary"]
	wing_art.draw.connect(func():
		for ci in range(7):
			var wx := 4.0 + ci * 12.0
			var wy := 8.0 + pow(absf(float(ci) - 3.0), 1.6) * 2.0
			var use_p: bool = (ci == 3 or ci == 0 or ci == 6)
			wing_art.draw_rect(Rect2(wx, wy, 10.5, 22.0), cp if use_p else cs)
			wing_art.draw_rect(Rect2(wx, wy, 10.5, 22.0), Color(0, 0, 0, 0.45), false, 1.0)
	)
	ch_row.add_child(wing_art)

	var ch_vb := VBoxContainer.new()
	ch_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_row.add_child(ch_vb)
	var ch_t := Label.new()
	ch_t.text = "7-CELL RAM-AIR WING: %s" % String(cdata["display_name"]).to_upper()
	ch_t.add_theme_font_size_override("font_size", 13)
	UITheme.apply_gold_text(ch_t)
	ch_vb.add_child(ch_t)
	var ch_d := Label.new()
	ch_d.text = "Steerable airfoil deploys automatically or manually before touchdown (XP: %d)." % xp_v
	ch_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ch_d.add_theme_font_size_override("font_size", 11)
	ch_d.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
	ch_vb.add_child(ch_d)

func _build_rename_modal() -> void:
	_rename_modal = Control.new()
	_rename_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rename_modal.visible = false
	_lobby.add_child(_rename_modal)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rename_modal.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rename_modal.add_child(cc)

	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(380, 175)
	UITheme.apply_panel(p, UITheme.COL_GOLD, 14)
	cc.add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	var t := Label.new()
	t.text = "UPDATE SOLDIER CALLSIGN"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_gold_text(t)
	vb.add_child(t)

	_rename_edit = LineEdit.new()
	_rename_edit.custom_minimum_size = Vector2(0, 38)
	vb.add_child(_rename_edit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	var cancel := Button.new()
	cancel.text = "CANCEL"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(cancel, UITheme.COL_NEUTRAL, 8, 12)
	cancel.pressed.connect(func(): _rename_modal.visible = false)
	row.add_child(cancel)

	var ok := Button.new()
	ok.text = "SAVE"
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_primary_button(ok, 8, 12)
	ok.pressed.connect(func():
		var txt := _rename_edit.text.strip_edges()
		if txt != "":
			player_name = txt
			_save_to_profile()
			_refresh_lobby_ui()
		_rename_modal.visible = false
	)
	row.add_child(ok)

func _open_rename_dialog() -> void:
	if _rename_edit and _rename_modal:
		_rename_edit.text = player_name
		_rename_modal.visible = true

func _compute_rank_name(lvl: int, kills_tot: int) -> String:
	var score := lvl * 2 + int(kills_tot / 3)
	if score >= 24:
		return "CONQUEROR"
	elif score >= 16:
		return "ACE CROWN"
	elif score >= 10:
		return "DIAMOND"
	elif score >= 5:
		return "GOLD"
	return "SILVER"

func _refresh_lobby_ui() -> void:
	_refresh_last_match()
	if _lobby_avatar_lbl:
		_lobby_avatar_lbl.text = _initial(player_name)
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	var lvl: int = int(profile.get("level")) if profile != null else 1
	var xp_val: int = int(profile.get("xp")) if profile != null else 0
	var xp_need: int = int(profile.call("xp_for_next_level")) if profile != null and profile.has_method("xp_for_next_level") else 500
	var kills_tot: int = int(profile.get("total_kills")) if profile != null else 0
	var matches: int = int(profile.get("matches_played")) if profile != null else 0
	var best: int = int(profile.get("best_placement")) if profile != null else 999

	if _lobby_name_lbl:
		_lobby_name_lbl.text = player_name
	if _lobby_lvl_lbl:
		_lobby_lvl_lbl.text = "LV.%d" % lvl
	if _lobby_xp_bar:
		_lobby_xp_bar.max_value = float(max(1, xp_need))
		_lobby_xp_bar.value = float(xp_val)
	if _lobby_stats_lbl:
		var best_str := "#%d" % best if best < 999 else "--"
		_lobby_stats_lbl.text = "KILLS: %d  •  MATCHES: %d  •  BEST: %s" % [kills_tot, matches, best_str]
	if _lobby_rank_lbl:
		_lobby_rank_lbl.text = _compute_rank_name(lvl, kills_tot)
	if _lobby_bp_lbl:
		var bp: int = 1200 + xp_val + kills_tot * 150
		_lobby_bp_lbl.text = "BP %d" % bp

	var cdata := Characters.get_data(selected_character_id)
	if _lobby_avatar_bg:
		UITheme.apply_panel(_lobby_avatar_bg, cdata["color_secondary"], 10)
	if _lobby_season_lbl:
		_lobby_season_lbl.text = "SEASON 1  •  LAKE CITY"

	var map_name := "BHOPAL ROYALE"
	var map_mode := "CLASSIC • SOLO • TPP"
	for m in MAPS:
		if m["id"] == selected_map_id:
			map_name = m["name"]
			map_mode = m["mode"]
			break
	if _lobby_map_name_lbl:
		_lobby_map_name_lbl.text = map_name
	_map_mode_base = map_mode
	_update_map_mode_text()
	if _lobby_map_thumb:
		_lobby_map_thumb.queue_redraw()

	var w_label := "Unarmed Drop"
	if selected_weapon_id != "" and Player.WEAPON_TABLE.has(selected_weapon_id):
		w_label = Player.WEAPON_TABLE[selected_weapon_id]["label"]
	if _lobby_loadout_chip:
		_lobby_loadout_chip.text = "%s   •   %s   •   DROP: %s" % [String(cdata["display_name"]).to_upper(), String(cdata["perk_label"]).to_upper(), w_label.to_upper()]
	if _lobby_gun_chip_icon:
		_lobby_gun_chip_icon.queue_redraw()

# ================= 5. pre-match tactical loading screen =================

func _build_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_loading)

	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.draw.connect(func(): _draw_tactical_backdrop(bg, false))
	_loading.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	_loading.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	outer.add_child(hdr)

	if _logo_tex:
		var logo := TextureRect.new()
		logo.texture = _logo_tex
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # no shimmer when drawn small
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(68, 68)
		hdr.add_child(logo)

	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hvb)

	_load_map_title = Label.new()
	_load_map_title.add_theme_font_size_override("font_size", 30)
	UITheme.apply_gold_text(_load_map_title)
	hvb.add_child(_load_map_title)

	_load_brief_label = Label.new()
	_load_brief_label.add_theme_font_size_override("font_size", 13)
	_load_brief_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	hvb.add_child(_load_brief_label)

	var mid_row := HBoxContainer.new()
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.add_theme_constant_override("separation", 14)
	outer.add_child(mid_row)

	# Left: Live Animated C-130 Drop Trajectory Map
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_panel(map_frame, UITheme.COL_UTILITY, 14)
	mid_row.add_child(map_frame)

	_load_map_canvas = Control.new()
	_load_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_load_map_canvas.draw.connect(_draw_loading_flight_map)
	map_frame.add_child(_load_map_canvas)

	# Right: Deployment Briefing Card
	var brief_card := PanelContainer.new()
	brief_card.custom_minimum_size = Vector2(340, 0)
	UITheme.apply_panel(brief_card, UITheme.COL_GOLD, 14)
	mid_row.add_child(brief_card)

	var bvb := VBoxContainer.new()
	bvb.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_theme_constant_override("separation", 10)
	brief_card.add_child(bvb)

	var bt := Label.new()
	bt.text = "DROP BRIEFING"
	bt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bt.add_theme_font_size_override("font_size", 18)
	UITheme.apply_gold_text(bt)
	bvb.add_child(bt)

	_load_weapon_preview = Control.new()
	_load_weapon_preview.custom_minimum_size = Vector2(220, 62)
	_load_weapon_preview.draw.connect(func(): _draw_weapon_silhouette(_load_weapon_preview, selected_weapon_id))
	bvb.add_child(_load_weapon_preview)

	_load_tip_label = Label.new()
	_load_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_tip_label.add_theme_font_size_override("font_size", 13)
	_load_tip_label.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	bvb.add_child(_load_tip_label)

	_load_bar = ProgressBar.new()
	_load_bar.custom_minimum_size = Vector2(0, 14)
	_load_bar.max_value = 100.0
	UITheme.style_progress_bar(_load_bar, UITheme.COL_GOLD, 7)
	outer.add_child(_load_bar)

	_load_status = Label.new()
	_load_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_status.add_theme_font_size_override("font_size", 12)
	_load_status.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	outer.add_child(_load_status)

func _draw_loading_flight_map() -> void:
	if not _load_map_canvas:
		return
	var sz := _load_map_canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	_draw_map_thumbnail(_load_map_canvas, selected_map_id)
	# Animated C-130 aircraft gliding along the flight corridor
	var t := clampf(_load_elapsed / LOADING_DURATION, 0.0, 1.0)
	var p0 := Vector2(8.0, sz.y * 0.76)
	var p1 := Vector2(sz.x - 8.0, sz.y * 0.22)
	var corr: Array = _flight_corridor(_load_map_canvas)
	if not corr.is_empty():
		p0 = corr[0]
		p1 = corr[1]
	var pos := p0.lerp(p1, t)
	var fwd := (p1 - p0).normalized()
	var right := Vector2(-fwd.y, fwd.x)
	_load_map_canvas.draw_circle(pos, 14.0, Color(UITheme.COL_GOLD.r, UITheme.COL_GOLD.g, UITheme.COL_GOLD.b, 0.22))
	_load_map_canvas.draw_colored_polygon(PackedVector2Array([
		pos + fwd * 11.0,
		pos - fwd * 5.0 + right * 9.0,
		pos - fwd * 9.0,
		pos - fwd * 5.0 - right * 9.0
	]), Color.WHITE)

func _on_start_match() -> void:
	if not _world_ready():
		return # map still loading (button shows progress)
	if NetSession.active() and not _net_starting:
		if NetSession.hosting():
			NetSession.I.host_start_match() # comes back to every peer as net_begin_match()
		return
	if not _net_starting and NetSession.I and NetSession.I.host():
		# Quick match (no party): a private session of 20 fighters in the
		# picked mode; bots fill our team and every other team.
		_save_to_profile()
		NetSession.I.host_start_match()
		return
	_save_to_profile()
	var map_name := "BHOPAL ROYALE"
	for m in MAPS:
		if m["id"] == selected_map_id:
			map_name = m["name"]
			break
	var cdata := Characters.get_data(selected_character_id)
	var w_label := "Loot on Drop"
	if selected_weapon_id != "" and Player.WEAPON_TABLE.has(selected_weapon_id):
		w_label = Player.WEAPON_TABLE[selected_weapon_id]["label"]
	_load_map_title.text = "DEPLOYING TO %s" % map_name
	_load_brief_label.text = "%s  •  OUTFIT: %s  •  LOADOUT: %s%s" % [player_name, cdata["display_name"], w_label, "  •  GYRO ON" if SettingsManager.gyro_enabled else ""]
	_load_tip_label.text = LOADING_TIPS[randi() % LOADING_TIPS.size()]
	_load_elapsed = 0.0
	_loading_active = true
	if _load_weapon_preview:
		_load_weapon_preview.queue_redraw()
	_show_only(_loading)

func _launch_match_now() -> void:
	_root.visible = false
	if NetSession.active():
		seed(NetSession.I.match_seed) # same zone / plane on every peer
	if game_manager and game_manager.has_method("begin_match"):
		game_manager.begin_match(selected_character_id, selected_weapon_id, selected_map_id)
	queue_free()

static func _initial(n: String) -> String:
	var s := n.strip_edges()
	return s.substr(0, 1).to_upper() if s != "" else "?"

# Real Bhopal Royale map from the loaded world: ground, the Upper Lake
# swimming zone, every enterable building footprint (rotated), a dashed
# flight corridor and the playable border. Same orientation as the minimap
# (world X -> right, world Z -> down). Returns false if the world isn't ready.
func _draw_real_bhopal_map(cn: Control) -> bool:
	if RealMap.minimap_texture() == null:
		return false
	var sz := cn.size
	var half_w: float = RealMap.half() # perimeter walls
	var side: float = minf(sz.x, sz.y) - 8.0
	var scale: float = side / (half_w * 2.0)
	var origin := sz * 0.5
	var to_cn := func(wx: float, wz: float) -> Vector2:
		return origin + Vector2(wx, wz) * scale
	cn.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.06, 0.09))
	var map_rect := Rect2(to_cn.call(-half_w, -half_w), Vector2(half_w * 2.0, half_w * 2.0) * scale)
	# Real Old Bhopal (OpenStreetMap): lake, roads, buildings, landmarks.
	RealMap.draw_map(cn, map_rect, sz.x >= 300.0, 10 if sz.x < 600.0 else 12)
	# Flight corridor across the map
	var corr: Array = _flight_corridor(cn)
	cn.draw_dashed_line(corr[0], corr[1], UITheme.COL_GOLD, 1.5, 4.0)
	if sz.x >= 280.0:
		var lf := ThemeDB.fallback_font
		var np := Vector2(map_rect.end.x - 16.0, map_rect.position.y + 16.0)
		cn.draw_circle(np, 9.0, Color(0.05, 0.08, 0.12, 0.78))
		cn.draw_string(lf, np + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.COL_GOLD)
	cn.draw_rect(map_rect, UITheme.COL_GOLD, false, 1.5)
	return true

# Canvas endpoints of the drawn flight corridor (empty if no real map yet).
func _flight_corridor(cn: Control) -> Array:
	if RealMap.minimap_texture() == null:
		return []
	var sz := cn.size
	var half_w: float = RealMap.half()
	var scale: float = (minf(sz.x, sz.y) - 8.0) / (half_w * 2.0)
	var origin := sz * 0.5
	# Same line as GameManager._spawn_plane (+-0.86, -+0.44 of RealMap.half()).
	return [
		origin + Vector2(-half_w * 0.86, half_w * 0.44) * scale,
		origin + Vector2(half_w * 0.86, -half_w * 0.44) * scale,
	]

# ---------------- lobby icons (vector-drawn, no image assets) ----------------
static func _make_icon(kind: String, col: Color, sz: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): _draw_icon(c, kind, col))
	return c

static func _draw_icon(c: Control, kind: String, col: Color) -> void:
	var s: Vector2 = c.size
	var m: Vector2 = s * 0.5
	var r: float = minf(s.x, s.y) * 0.5
	match kind:
		"gear":
			for i in 8:
				var a := TAU * float(i) / 8.0
				c.draw_line(m + Vector2(cos(a), sin(a)) * r * 0.55, m + Vector2(cos(a), sin(a)) * r * 0.92, col, r * 0.28)
			c.draw_circle(m, r * 0.62, col)
			c.draw_circle(m, r * 0.26, Color(0.05, 0.07, 0.11))
		"power":
			c.draw_arc(m, r * 0.7, -PI * 0.5 + 0.7, PI * 1.5 - 0.7, 24, col, r * 0.16)
			c.draw_line(m + Vector2(0, -r * 0.9), m + Vector2(0, -r * 0.15), col, r * 0.16)
		"shirt":
			c.draw_colored_polygon(PackedVector2Array([
				m + Vector2(-r * 0.35, -r * 0.8), m + Vector2(-r * 0.95, -r * 0.45), m + Vector2(-r * 0.72, -r * 0.05),
				m + Vector2(-r * 0.5, -r * 0.18), m + Vector2(-r * 0.5, r * 0.85), m + Vector2(r * 0.5, r * 0.85),
				m + Vector2(r * 0.5, -r * 0.18), m + Vector2(r * 0.72, -r * 0.05), m + Vector2(r * 0.95, -r * 0.45),
				m + Vector2(r * 0.35, -r * 0.8), m + Vector2(0, -r * 0.5)]), col)
		"rifle":
			c.draw_rect(Rect2(m + Vector2(-r * 0.95, -r * 0.18), Vector2(r * 1.5, r * 0.3)), col)          # body+barrel
			c.draw_rect(Rect2(m + Vector2(r * 0.5, -r * 0.1), Vector2(r * 0.45, r * 0.12)), col)          # muzzle
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.95, -r * 0.18), m + Vector2(-r * 0.6, -r * 0.18), m + Vector2(-r * 0.75, r * 0.4), m + Vector2(-r * 1.0, r * 0.3)]), col) # stock
			c.draw_rect(Rect2(m + Vector2(-r * 0.15, r * 0.1), Vector2(r * 0.22, r * 0.5)), col)          # magazine
			c.draw_rect(Rect2(m + Vector2(-r * 0.45, r * 0.1), Vector2(r * 0.16, r * 0.38)), col)         # grip
		"map":
			var pts := PackedVector2Array([m + Vector2(-r * 0.9, -r * 0.6), m + Vector2(-r * 0.3, -r * 0.8), m + Vector2(r * 0.3, -r * 0.6), m + Vector2(r * 0.9, -r * 0.8),
				m + Vector2(r * 0.9, r * 0.6), m + Vector2(r * 0.3, r * 0.8), m + Vector2(-r * 0.3, r * 0.6), m + Vector2(-r * 0.9, r * 0.8)])
			c.draw_colored_polygon(pts, col)
			var dark := Color(0.05, 0.07, 0.11, 0.7)
			c.draw_line(m + Vector2(-r * 0.3, -r * 0.8), m + Vector2(-r * 0.3, r * 0.6), dark, 1.5)
			c.draw_line(m + Vector2(r * 0.3, -r * 0.6), m + Vector2(r * 0.3, r * 0.8), dark, 1.5)
		"car":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.95, r * 0.25), m + Vector2(-r * 0.95, -r * 0.1), m + Vector2(-r * 0.55, -r * 0.2), m + Vector2(-r * 0.3, -r * 0.6), m + Vector2(r * 0.35, -r * 0.6), m + Vector2(r * 0.6, -r * 0.2), m + Vector2(r * 0.95, -r * 0.1), m + Vector2(r * 0.95, r * 0.25)]), col)
			var dk := Color(0.05, 0.07, 0.11)
			c.draw_rect(Rect2(m + Vector2(-r * 0.22, -r * 0.5), Vector2(r * 0.22, r * 0.26)), dk)
			c.draw_rect(Rect2(m + Vector2(r * 0.05, -r * 0.5), Vector2(r * 0.24, r * 0.26)), dk)
			for wx in [-0.52, 0.52]:
				c.draw_circle(m + Vector2(r * wx, r * 0.3), r * 0.25, dk)
				c.draw_circle(m + Vector2(r * wx, r * 0.3), r * 0.17, col)
		"trophy":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.6, -r * 0.85), m + Vector2(r * 0.6, -r * 0.85), m + Vector2(r * 0.45, -r * 0.1), m + Vector2(r * 0.12, r * 0.15), m + Vector2(-r * 0.12, r * 0.15), m + Vector2(-r * 0.45, -r * 0.1)]), col)
			c.draw_arc(m + Vector2(-r * 0.6, -r * 0.45), r * 0.28, PI * 0.5, PI * 1.5, 12, col, r * 0.12)
			c.draw_arc(m + Vector2(r * 0.6, -r * 0.45), r * 0.28, -PI * 0.5, PI * 0.5, 12, col, r * 0.12)
			c.draw_rect(Rect2(m + Vector2(-r * 0.1, r * 0.1), Vector2(r * 0.2, r * 0.45)), col)
			c.draw_rect(Rect2(m + Vector2(-r * 0.5, r * 0.55), Vector2(r * 1.0, r * 0.25)), col)

static func _icon_button(btn: Button, kind: String, col: Color, icon_sz: float) -> void:
	btn.text = ""
	var ic := _make_icon(kind, col, icon_sz)
	ic.set_anchors_preset(Control.PRESET_CENTER)
	ic.offset_left = -icon_sz * 0.5
	ic.offset_top = -icon_sz * 0.5
	ic.offset_right = icon_sz * 0.5
	ic.offset_bottom = icon_sz * 0.5
	btn.add_child(ic)

func _refresh_last_match() -> void:
	if _lobby_last_panel == null:
		return
	var profile: Node = get_node_or_null("/root/PlayerProfile")
	var place: int = int(profile.get("last_placement")) if profile != null and profile.get("last_placement") != null else 0
	_lobby_last_panel.visible = place > 0
	if place <= 0:
		return
	var won: bool = profile.get("last_won") == true
	_lobby_last_lbl.text = "LAST MATCH   %s   •   %d KILLS   •   +%d XP" % [
		"WIN #1" if won else "#%d" % place, int(profile.get("last_kills")), int(profile.get("last_xp_gain"))]
	_lobby_last_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD if won else UITheme.TEXT)

# ---------------- LAN play (multiplayer phase 1) ----------------
var _net_starting := false
var _lan_ip_edit: LineEdit = null
var _lan_status: Label = null
var _party_ui: PartyUI = null
var _lan_auto_done := false

var _mode_strip: PanelContainer = null

# Team-mode strip above the map card: a segmented SOLO / DUO / SQUAD control.
# The host picks; joined players see it locked. (Hosting / joining friends
# lives in the Friends panel.)
func _build_lan_panel() -> void:
	_mode_strip = PanelContainer.new()
	var sb := UITheme.panel_style(UITheme.COL_GOLD, 12)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	_mode_strip.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_mode_strip.add_child(row)
	_lan_mode_btns.clear()
	for ts in [1, 2, 4]:
		var mb := Button.new()
		mb.text = NetSession.mode_name(ts)
		mb.toggle_mode = true
		mb.custom_minimum_size = Vector2(0, 34)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.apply_action_button(mb, UITheme.COL_NEUTRAL, 8, 13)
		mb.pressed.connect(func():
			if NetSession.I:
				NetSession.I.set_team_size(ts)
			_refresh_lan_mode())
		row.add_child(mb)
		_lan_mode_btns[ts] = mb
	_refresh_lan_mode()
	if NetSession.I and not NetSession.I.status_changed.is_connected(_on_net_status):
		NetSession.I.status_changed.connect(_on_net_status)
	if NetSession.I and not NetSession.I.mode_changed.is_connected(_refresh_lan_mode):
		NetSession.I.mode_changed.connect(_refresh_lan_mode)

var _lan_mode_btns: Dictionary = {}
var _map_mode_base := "CLASSIC • SOLO • TPP"

# Map card subtitle follows the picked team mode (SOLO / DUO / SQUAD).
func _update_map_mode_text() -> void:
	if _lobby_map_sub_lbl == null or not is_instance_valid(_lobby_map_sub_lbl):
		return
	var mt: String = NetSession.I.mode_text() if NetSession.I else "SOLO"
	_lobby_map_sub_lbl.text = _map_mode_base.replace("SOLO", mt)
var _mode_line: Label = null

# HOST: an online match relayed by the server when signed in (friends join
# from anywhere with the code); same-Wi-Fi hosting when not.
func _host_pressed() -> void:
	if NetSession.I == null:
		return
	var O := get_node_or_null("/root/Online")
	if O and O.logged_in():
		if await NetSession.I.host_online() and NetSession.I.online_code != "":
			DisplayServer.clipboard_set(NetSession.I.online_code)
	else:
		NetSession.I.host()

# Highlight the current mode; only the host (or nobody, offline) may change it.
func _refresh_lan_mode() -> void:
	if NetSession.I == null:
		return
	if _mode_line and is_instance_valid(_mode_line):
		_mode_line.text = "CLASSIC  •  %s  •  %d FIGHTERS" % [NetSession.I.mode_text(), NetSession.MATCH_SIZE]
	_update_map_mode_text()
	var cur: int = NetSession.I.team_size
	var locked := NetSession.active() and not NetSession.hosting()
	for ts in _lan_mode_btns:
		var b: Button = _lan_mode_btns[ts]
		if not is_instance_valid(b):
			continue
		b.set_pressed_no_signal(ts == cur)
		b.disabled = locked
		UITheme.apply_action_button(b, UITheme.COL_GOLD if ts == cur else UITheme.COL_NEUTRAL, 8, 12)

func _on_net_status(t: String) -> void:
	if _lan_status and is_instance_valid(_lan_status):
		_lan_status.text = t
	if _invite_code_lbl and is_instance_valid(_invite_code_lbl) and NetSession.I:
		var c: String = NetSession.I.online_code
		_invite_code_lbl.text = ("Your code: %s" % c) if c != "" else "No code yet"

# Runs on every peer when the host presses START.
func net_begin_match() -> void:
	if game_manager and game_manager.has_method("net_prepare_world"):
		game_manager.net_prepare_world(NetSession.I.match_seed)
	_net_starting = true
	_on_start_match()
	_net_starting = false

# Hands-free testing: laptop "--lan-join=IP", phone debug file user://lan_host.
func _lan_auto_tick(_delta: float) -> void:
	if _lan_auto_done:
		return
	_lan_auto_done = true
	if NetSession.I == null or NetSession.active():
		return # already hosting / joined (e.g. back from a LAN match)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lan-join="):
			var ip: String = arg.trim_prefix("--lan-join=")
			if _lan_ip_edit:
				_lan_ip_edit.text = ip
			NetSession.I.join(ip)
			return
	if NetSession._auto_host_flag() and not NetSession.active():
		NetSession.I.host()

# ---------------- online accounts, friends & invites ----------------
var _online_panel: PanelContainer = null
var _friends_btn: Button = null

func _show_friends(on: bool) -> void:
	if _online_panel == null or not is_instance_valid(_online_panel):
		return
	if on and _drawer_tab != "":
		_toggle_drawer("") # close the drawer: it uses the same side of the screen
	_online_panel.visible = on
	if _friends_btn and is_instance_valid(_friends_btn):
		UITheme.apply_action_button(_friends_btn, UITheme.COL_GOLD if on else UITheme.COL_NEUTRAL, 10, 13)
	if on:
		_refresh_friends()
var _online_status: Label = null
var _online_user_edit: LineEdit = null
var _online_pass_edit: LineEdit = null
var _online_auth_row: Control = null
var _online_live_box: Control = null
var _friend_add_edit: LineEdit = null
var _friends_list: VBoxContainer = null
var _invite_popup: Control = null
var _invite_popup_lbl: Label = null
var _invite_pending_addr := ""       # match id from the last invite
var _invite_code_lbl: Label = null
var _code_join_edit: LineEdit = null

func _build_online_panel() -> void:
	var O := get_node_or_null("/root/Online")
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-388, 96)
	panel.custom_minimum_size = Vector2(368, 0)
	UITheme.apply_compact_panel(panel)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.96
	_online_panel = panel
	panel.visible = false # opened from the FRIENDS button
	_lobby.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "FRIENDS & INVITES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_section_title(title)
	head.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(30, 28)
	UITheme.apply_action_button(close_btn, UITheme.COL_NEUTRAL, 8, 13)
	close_btn.pressed.connect(func(): _show_friends(false))
	head.add_child(close_btn)

	# Session status (hosting / joined / errors).
	_lan_status = Label.new()
	_lan_status.text = "Host a match or join a friend's code"
	_lan_status.add_theme_font_size_override("font_size", 11)
	_lan_status.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_lan_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lan_status.custom_minimum_size = Vector2(340, 0)
	col.add_child(_lan_status)

	# FRIENDS button (left side, under the profile card) opens this panel.
	_friends_btn = Button.new()
	_friends_btn.text = "FRIENDS & INVITES"
	_friends_btn.position = Vector2(18, 140)
	_friends_btn.custom_minimum_size = Vector2(200, 40)
	UITheme.apply_action_button(_friends_btn, UITheme.COL_NEUTRAL, 10, 13)
	_friends_btn.pressed.connect(func(): _show_friends(not _online_panel.visible))
	_lobby.add_child(_friends_btn)

	# --- not-logged-in: username + password ---
	_online_auth_row = VBoxContainer.new()
	(_online_auth_row as VBoxContainer).add_theme_constant_override("separation", 5)
	col.add_child(_online_auth_row)
	_online_user_edit = LineEdit.new()
	_online_user_edit.placeholder_text = "Username"
	_online_user_edit.custom_minimum_size = Vector2(0, 32)
	_online_auth_row.add_child(_online_user_edit)
	_online_pass_edit = LineEdit.new()
	_online_pass_edit.placeholder_text = "Password"
	_online_pass_edit.secret = true
	_online_pass_edit.custom_minimum_size = Vector2(0, 32)
	_online_auth_row.add_child(_online_pass_edit)
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	_online_auth_row.add_child(btn_row)
	var login_btn := Button.new()
	login_btn.text = "LOG IN"
	login_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(login_btn, UITheme.COL_UTILITY, 7, 12)
	login_btn.pressed.connect(func(): _do_online_auth(false))
	btn_row.add_child(login_btn)
	var reg_btn := Button.new()
	reg_btn.text = "REGISTER"
	reg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(reg_btn, UITheme.COL_GOLD, 7, 12)
	reg_btn.pressed.connect(func(): _do_online_auth(true))
	btn_row.add_child(reg_btn)

	# --- logged-in: invite address, add friend, friends list ---
	_online_live_box = VBoxContainer.new()
	(_online_live_box as VBoxContainer).add_theme_constant_override("separation", 5)
	_online_live_box.visible = false
	col.add_child(_online_live_box)

	# --- online match: host (gets a short code) + join by code (friend) ---
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 6)
	_online_live_box.add_child(code_row)
	var make_code_btn := Button.new()
	make_code_btn.text = "HOST ONLINE"
	make_code_btn.custom_minimum_size = Vector2(118, 30)
	UITheme.apply_primary_button(make_code_btn, 8, 11)
	make_code_btn.pressed.connect(_host_pressed)
	code_row.add_child(make_code_btn)
	_invite_code_lbl = Label.new()
	_invite_code_lbl.text = "No code yet"
	_invite_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invite_code_lbl.add_theme_font_size_override("font_size", 13)
	UITheme.apply_gold_text(_invite_code_lbl)
	code_row.add_child(_invite_code_lbl)

	var join_code_row := HBoxContainer.new()
	join_code_row.add_theme_constant_override("separation", 6)
	_online_live_box.add_child(join_code_row)
	_code_join_edit = LineEdit.new()
	_code_join_edit.placeholder_text = "Enter friend's code"
	_code_join_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_join_edit.custom_minimum_size = Vector2(0, 30)
	join_code_row.add_child(_code_join_edit)
	var join_code_btn := Button.new()
	join_code_btn.text = "JOIN BY CODE"
	join_code_btn.custom_minimum_size = Vector2(118, 30)
	UITheme.apply_action_button(join_code_btn, UITheme.COL_UTILITY, 7, 11)
	join_code_btn.pressed.connect(func():
		var code := _code_join_edit.text.strip_edges().to_upper()
		if NetSession.I and code != "":
			if _lan_ip_edit: _lan_ip_edit.text = code
			_on_online_notice("Joining code %s…" % code)
			NetSession.I.join_any(code))
	join_code_row.add_child(join_code_btn)

	var add_row := HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 6)
	_online_live_box.add_child(add_row)
	_friend_add_edit = LineEdit.new()
	_friend_add_edit.placeholder_text = "Add friend by username"
	_friend_add_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend_add_edit.custom_minimum_size = Vector2(0, 30)
	add_row.add_child(_friend_add_edit)
	var add_btn := Button.new()
	add_btn.text = "ADD"
	add_btn.custom_minimum_size = Vector2(62, 30)
	UITheme.apply_action_button(add_btn, UITheme.COL_GOLD, 7, 12)
	add_btn.pressed.connect(func():
		if O and _friend_add_edit.text.strip_edges() != "":
			await O.add_friend(_friend_add_edit.text)
			_friend_add_edit.text = ""
			_refresh_friends())
	add_row.add_child(add_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_online_live_box.add_child(scroll)
	TouchScroll.attach(scroll)
	_friends_list = VBoxContainer.new()
	_friends_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friends_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_friends_list)

	var btm_row := HBoxContainer.new()
	btm_row.add_theme_constant_override("separation", 6)
	_online_live_box.add_child(btm_row)
	var refresh_btn := Button.new()
	refresh_btn.text = "REFRESH"
	refresh_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_action_button(refresh_btn, UITheme.COL_UTILITY, 6, 11)
	refresh_btn.pressed.connect(_refresh_friends)
	btm_row.add_child(refresh_btn)
	var logout_btn := Button.new()
	logout_btn.text = "LOG OUT"
	logout_btn.custom_minimum_size = Vector2(96, 30)
	UITheme.apply_action_button(logout_btn, UITheme.COL_UTILITY, 6, 11)
	logout_btn.pressed.connect(func():
		if O: O.logout())
	btm_row.add_child(logout_btn)

	_online_status = Label.new()
	_online_status.text = "Log in or register to add friends"
	_online_status.add_theme_font_size_override("font_size", 10)
	_online_status.add_theme_color_override("font_color", Color(0.8, 0.88, 0.96))
	_online_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_status.custom_minimum_size = Vector2(344, 0)
	col.add_child(_online_status)

	if O:
		if not O.notice.is_connected(_on_online_notice):
			O.notice.connect(_on_online_notice)
		if not O.auth_changed.is_connected(_on_online_auth_changed):
			O.auth_changed.connect(_on_online_auth_changed)
		if not O.friends_changed.is_connected(_refresh_friends):
			O.friends_changed.connect(_refresh_friends)
		if not O.invite_received.is_connected(_on_invite_received):
			O.invite_received.connect(_on_invite_received)
		if O.logged_in():
			_on_online_auth_changed(true)

func _do_online_auth(create: bool) -> void:
	var O := get_node_or_null("/root/Online")
	if O == null:
		return
	_online_status.text = "Connecting…"
	await O.login(_online_user_edit.text, _online_pass_edit.text, create)

func _on_online_notice(msg: String) -> void:
	if _online_status and is_instance_valid(_online_status):
		_online_status.text = msg

func _on_online_auth_changed(is_in: bool) -> void:
	if _online_auth_row and is_instance_valid(_online_auth_row):
		_online_auth_row.visible = not is_in
	if _online_live_box and is_instance_valid(_online_live_box):
		_online_live_box.visible = is_in
	var O := get_node_or_null("/root/Online")
	if is_in and O:
		_online_status.text = "Signed in as %s" % O.username
		_refresh_friends()

func _refresh_friends() -> void:
	var O := get_node_or_null("/root/Online")
	if O == null or _friends_list == null or not is_instance_valid(_friends_list):
		return
	if not O.logged_in():
		return
	var friends: Array = await O.list_friends()
	for c in _friends_list.get_children():
		c.queue_free()
	if friends.is_empty():
		var empty := Label.new()
		empty.text = "No friends yet — add one above"
		empty.add_theme_font_size_override("font_size", 10)
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.8))
		_friends_list.add_child(empty)
		return
	for fr in friends:
		_friends_list.add_child(_friend_row(fr))

func _friend_row(fr: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var dot := Label.new()
	var on: bool = bool(fr.get("online", false))
	dot.text = "●"
	dot.add_theme_color_override("font_color", Color(0.3, 0.95, 0.4) if on else Color(0.5, 0.55, 0.6))
	row.add_child(dot)
	var nm := Label.new()
	nm.text = str(fr.get("name", "?"))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 12)
	nm.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	row.add_child(nm)
	var state: int = int(fr.get("state", 0))
	# Online / offline word next to mutual friends.
	if state == 0:
		var st := Label.new()
		st.text = "online" if on else "offline"
		st.add_theme_font_size_override("font_size", 10)
		st.add_theme_color_override("font_color", Color(0.4, 0.95, 0.5) if on else Color(0.62, 0.67, 0.73))
		row.add_child(st)
	var O := get_node_or_null("/root/Online")
	if state == 2: # incoming request
		var acc := Button.new()
		acc.text = "ACCEPT"
		acc.custom_minimum_size = Vector2(84, 30)
		UITheme.apply_action_button(acc, UITheme.COL_GOLD, 6, 10)
		acc.pressed.connect(func():
			if O: await O.add_friend(str(fr.get("name")))
			_refresh_friends())
		row.add_child(acc)
	elif state == 1: # outgoing request
		var p := Label.new()
		p.text = "pending"
		p.add_theme_font_size_override("font_size", 10)
		p.add_theme_color_override("font_color", Color(0.8, 0.75, 0.5))
		row.add_child(p)
	else: # mutual friend
		var inv := Button.new()
		inv.text = "INVITE"
		inv.custom_minimum_size = Vector2(84, 30)
		UITheme.apply_action_button(inv, UITheme.COL_UTILITY, 6, 10)
		inv.pressed.connect(func():
			if O: await O.invite(str(fr.get("user_id"))))
		row.add_child(inv)
	return row

# Incoming invite -> popup with JOIN / DECLINE.
func _on_invite_received(from_name: String, match_id: String) -> void:
	_invite_pending_addr = match_id
	_ensure_invite_popup()
	_invite_popup_lbl.text = "%s invited you to their match" % from_name
	_invite_popup.visible = true

func _ensure_invite_popup() -> void:
	if _invite_popup and is_instance_valid(_invite_popup):
		return
	var pop := PanelContainer.new()
	pop.set_anchors_preset(Control.PRESET_CENTER)
	pop.custom_minimum_size = Vector2(420, 0)
	var sb := UITheme.panel_style(UITheme.COL_GOLD, 14)
	sb.bg_color.a = 0.97
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	pop.add_theme_stylebox_override("panel", sb)
	_root.add_child(pop)
	_invite_popup = pop
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 12)
	pop.add_child(c)
	_invite_popup_lbl = Label.new()
	_invite_popup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite_popup_lbl.add_theme_font_size_override("font_size", 15)
	_invite_popup_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	c.add_child(_invite_popup_lbl)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(r)
	var join := Button.new()
	join.text = "JOIN  ▸"
	join.custom_minimum_size = Vector2(150, 44)
	UITheme.apply_primary_button(join, 10, 14)
	join.pressed.connect(func():
		_invite_popup.visible = false
		if NetSession.I and _invite_pending_addr != "":
			NetSession.I.join_online(_invite_pending_addr))
	r.add_child(join)
	var dec := Button.new()
	dec.text = "DECLINE"
	dec.custom_minimum_size = Vector2(130, 44)
	UITheme.apply_action_button(dec, UITheme.COL_UTILITY, 8, 14)
	dec.pressed.connect(func(): _invite_popup.visible = false)
	r.add_child(dec)
	pop.visible = false

# Wardrobe: strip the roomy default padding so each control is only as big
# as its label (buttons stay >= 26 px tall for a finger).
func _wr_compact(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st)
		if sb == null:
			continue
		var c := sb.duplicate() as StyleBox
		c.content_margin_top = 2
		c.content_margin_bottom = 2
		c.content_margin_left = 4
		c.content_margin_right = 4
		b.add_theme_stylebox_override(st, c)

func _wr_tight_panel(p: PanelContainer) -> void:
	var sb := p.get_theme_stylebox("panel")
	if sb:
		var c := sb.duplicate() as StyleBox
		c.content_margin_top = 4
		c.content_margin_bottom = 4
		c.content_margin_left = 6
		c.content_margin_right = 6
		p.add_theme_stylebox_override("panel", c)
