extends CanvasLayer
class_name QuickChat

# PUBG Mobile style tactical Quick Chat wheel/drawer + spoken walkie-talkie radio
# messages, banner feed, enemy danger pings, and squad RPC broadcast.

const MESSAGES := [
	{"id": "msg_enemies_ahead", "label": "Enemies ahead!", "col": Color(0.95, 0.28, 0.25), "ping": true},
	{"id": "msg_help",          "label": "Help! Need backup!", "col": Color(0.95, 0.28, 0.25), "ping": false},
	{"id": "msg_follow_me",     "label": "Follow me!", "col": Color(0.98, 0.84, 0.28), "ping": false},
	{"id": "msg_get_in",        "label": "Get in the vehicle!", "col": Color(0.30, 0.86, 0.98), "ping": false},
	{"id": "msg_stay_alert",    "label": "Stay alert!", "col": Color(0.96, 0.68, 0.18), "ping": false},
	{"id": "msg_cover_me",      "label": "Cover me!", "col": Color(0.98, 0.84, 0.28), "ping": false},
	{"id": "msg_lets_go",       "label": "Let's go!", "col": Color(0.98, 0.84, 0.28), "ping": false},
	{"id": "msg_fall_back",     "label": "Fall back!", "col": Color(0.96, 0.68, 0.18), "ping": false},
	{"id": "msg_need_weapon",   "label": "I need a weapon!", "col": Color(0.74, 0.82, 0.92), "ping": false},
	{"id": "msg_need_meds",     "label": "I need medicine!", "col": Color(0.32, 0.92, 0.56), "ping": false},
	{"id": "msg_zone",          "label": "Get to the safe zone!", "col": Color(0.30, 0.86, 0.98), "ping": false},
	{"id": "msg_nice_shot",     "label": "Nice shot!", "col": Color(0.32, 0.92, 0.56), "ping": false},
]

signal message_triggered(msg_id: String, spec: Dictionary)

static var _voice_cache: Dictionary = {}

var _backdrop: Control
var _drawer: PanelContainer
var _feed: VBoxContainer
var _voice: AudioStreamPlayer
var _cooldown_until_ms: int = 0

func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	_voice = AudioStreamPlayer.new()
	_voice.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_voice)

	_backdrop = Control.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed:
			set_open(false)
	)
	root_ctrl.add_child(_backdrop)

	# Sleek top-right tactical quick-chat list (clear of radar & fire cluster)
	_drawer = PanelContainer.new()
	_drawer.anchor_left = 1.0
	_drawer.anchor_top = 0.0
	_drawer.anchor_right = 1.0
	_drawer.anchor_bottom = 0.0
	_drawer.offset_left = -272.0
	_drawer.offset_top = 166.0
	_drawer.offset_right = -18.0
	_drawer.offset_bottom = 472.0
	_drawer.visible = false
	UITheme.apply_panel(_drawer, UITheme.COL_GOLD, 12)
	root_ctrl.add_child(_drawer)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_drawer.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "QUICK CHAT  [V]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	UITheme.apply_gold_text(title)
	hdr.add_child(title)

	var cls := Button.new()
	cls.text = "X"
	cls.custom_minimum_size = Vector2(28, 26)
	UITheme.apply_hud_button(cls, UITheme.COL_DANGER, 6, 12)
	cls.pressed.connect(func(): set_open(false))
	hdr.add_child(cls)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(sc)

	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	sc.add_child(rows)

	for spec in MESSAGES:
		var btn := Button.new()
		btn.text = "  " + String(spec["label"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col: Color = spec["col"]
		UITheme.apply_hud_button(btn, col, 6, 13)
		btn.pressed.connect(func():
			set_open(false)
			_trigger_local(spec)
		)
		rows.add_child(btn)

	# Radio toast feed just below top-center compass
	_feed = VBoxContainer.new()
	_feed.anchor_left = 0.5
	_feed.anchor_top = 0.0
	_feed.anchor_right = 0.5
	_feed.anchor_bottom = 0.0
	_feed.offset_left = -165.0
	_feed.offset_top = 46.0
	_feed.offset_right = 165.0
	_feed.offset_bottom = 160.0
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.add_theme_constant_override("separation", 4)
	root_ctrl.add_child(_feed)

func is_open() -> bool:
	return _drawer != null and _drawer.visible

func set_open(open: bool) -> void:
	if _drawer:
		_drawer.visible = open
	if _backdrop:
		_backdrop.visible = open

func toggle() -> void:
	set_open(not is_open())

func _trigger_local(spec: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if now < _cooldown_until_ms:
		return
	_cooldown_until_ms = now + 750
	message_triggered.emit(String(spec["id"]), spec)

static func lookup(msg_id: String) -> Dictionary:
	for s in MESSAGES:
		if String(s["id"]) == msg_id:
			return s
	return {}

static func _voice_stream(msg_id: String) -> AudioStream:
	if not _voice_cache.has(msg_id):
		var path := "res://assets/sfx/%s.wav" % msg_id
		_voice_cache[msg_id] = load(path) if ResourceLoader.exists(path) else null
	return _voice_cache[msg_id]

func play_radio_message(sender_name: String, msg_id: String) -> void:
	var spec := lookup(msg_id)
	if spec.is_empty():
		return
	var st := _voice_stream(msg_id)
	if st and _voice:
		_voice.stream = st
		_voice.volume_db = -1.0
		_voice.pitch_scale = 1.0
		_voice.play()

	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = spec["col"]
	UITheme.apply_panel(pill, col, 8)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "RADIO [%s]: %s" % [sender_name, String(spec["label"])]
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 2)
	pill.add_child(lbl)
	_feed.add_child(pill)

	while _feed.get_child_count() > 3:
		_feed.get_child(0).queue_free()

	var t := get_tree().create_timer(4.2)
	t.timeout.connect(func():
		if is_instance_valid(pill):
			pill.queue_free()
	)
