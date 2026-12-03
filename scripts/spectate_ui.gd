class_name SpectateUI
extends CanvasLayer
# Shown when the local player dies in a team (LAN / online) match:
#   - BACK TO LOBBY: leave the match now.
#   - SPECTATE: follow teammates (then anyone still alive) with a chase
#     camera; arrows switch player, drag anywhere to orbit the camera.

var gm: Node
var _cam: Camera3D
var _targets: Array = []
var _idx := 0
var _spectating := false
var _yaw := 0.0
var _pitch := -0.32
var _dist := 4.2
var _drag_id := -1
var _last_pos := Vector3.ZERO
var _refresh_t := 0.0

var _death_panel: PanelContainer
var _bar: PanelContainer
var _name_lbl: Label
var _tag_lbl: Label

func _init(game_manager: Node) -> void:
	gm = game_manager
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_cam = get_viewport().get_camera_3d()
	_build_death_panel()
	_build_bar()
	_bar.visible = false
	if gm and gm.has_signal("match_ended"):
		gm.match_ended.connect(func(_w): queue_free()) # results screen takes over

func _btn(text: String, accent: Color, w: float = 200.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 52)
	b.focus_mode = Control.FOCUS_NONE
	UITheme.apply_hud_button(b, accent, 12, 16)
	return b

func _lbl(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _build_death_panel() -> void:
	_death_panel = PanelContainer.new()
	UITheme.apply_panel(_death_panel, UITheme.COL_DANGER, 16)
	_death_panel.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_death_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_death_panel.add_child(vb)
	vb.add_child(_lbl("YOU WERE ELIMINATED", 30, Color(1.0, 0.42, 0.36)))
	var mates := _count_mates()
	var sub := "%d teammate%s still fighting" % [mates, "" if mates == 1 else "s"] if mates > 0 else "Your team can still watch the fight"
	vb.add_child(_lbl(sub, 15, Color(0.85, 0.88, 0.92)))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	vb.add_child(hb)
	var spec := _btn("SPECTATE", UITheme.COL_GOLD)
	spec.pressed.connect(_start_spectating)
	hb.add_child(spec)
	var lobby := _btn("BACK TO LOBBY", UITheme.COL_NEUTRAL)
	lobby.pressed.connect(_back_to_lobby)
	hb.add_child(lobby)
	if NetSession.I and NetSession.I.is_host():
		vb.add_child(_lbl("You are hosting: leaving ends the match for everyone.", 12, Color(1.0, 0.8, 0.4)))
	var dsz := _death_panel.get_combined_minimum_size()
	_death_panel.offset_left = -dsz.x * 0.5
	_death_panel.offset_right = dsz.x * 0.5
	_death_panel.offset_top = -dsz.y * 0.5
	_death_panel.offset_bottom = dsz.y * 0.5

func _build_bar() -> void:
	_bar = PanelContainer.new()
	UITheme.apply_panel(_bar, UITheme.COL_NEUTRAL, 12)
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	add_child(_bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_child(hb)
	var prev := _btn("◀", UITheme.COL_NEUTRAL, 56)
	prev.pressed.connect(func(): _switch(-1))
	hb.add_child(prev)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(230, 0)
	mid.add_theme_constant_override("separation", 0)
	_tag_lbl = _lbl("SPECTATING", 12, Color(0.7, 0.75, 0.82))
	_name_lbl = _lbl("", 20, Color.WHITE)
	mid.add_child(_tag_lbl)
	mid.add_child(_name_lbl)
	hb.add_child(mid)
	var nxt := _btn("▶", UITheme.COL_NEUTRAL, 56)
	nxt.pressed.connect(func(): _switch(1))
	hb.add_child(nxt)
	var lobby := _btn("LOBBY", UITheme.COL_NEUTRAL, 110)
	lobby.pressed.connect(_back_to_lobby)
	hb.add_child(lobby)
	var sz := _bar.get_combined_minimum_size()
	_bar.offset_left = -sz.x * 0.5
	_bar.offset_right = sz.x * 0.5
	_bar.offset_top = -sz.y - 14.0
	_bar.offset_bottom = -14.0

func _count_mates() -> int:
	var n := 0
	for t in _fetch_targets():
		if t["mate"]:
			n += 1
	return n

func _fetch_targets() -> Array:
	if NetSession.I and NetSession.I.in_match:
		return NetSession.I.spectate_targets()
	# Offline (tests): every bot still alive.
	var out: Array = []
	for c in gm.get("combatants"):
		if is_instance_valid(c) and c is BotAI and (c as BotAI).move_state != BotAI.MoveState.PLANE:
			out.append({"node": c, "name": str(c.get("display_name")), "mate": false})
	return out

func _start_spectating() -> void:
	_targets = _fetch_targets()
	if _targets.is_empty():
		_name_lbl.text = "No one left to watch"
	_death_panel.visible = false
	_bar.visible = true
	_spectating = true
	_idx = 0
	_on_target_changed()

func _switch(step: int) -> void:
	_targets = _fetch_targets()
	if _targets.is_empty():
		return
	var cur: Variant = _current_node()
	var i := 0
	for k in _targets.size():
		if _targets[k]["node"] == cur:
			i = k
	_idx = posmod(i + step, _targets.size())
	_on_target_changed()

func _current_node() -> Variant:
	if _idx < _targets.size() and is_instance_valid(_targets[_idx]["node"]):
		return _targets[_idx]["node"]
	return null

func _on_target_changed() -> void:
	var n: Variant = _current_node()
	if n == null:
		_name_lbl.text = "No one left to watch"
		_tag_lbl.text = "SPECTATING"
		return
	var t: Dictionary = _targets[_idx]
	_name_lbl.text = str(t["name"])
	_tag_lbl.text = "SPECTATING  •  %s  (%d/%d)" % ["TEAMMATE" if t["mate"] else "ENEMY", _idx + 1, _targets.size()]
	_name_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.6) if t["mate"] else Color(1.0, 0.6, 0.55))
	_last_pos = (n as Node3D).global_position
	if _cam and is_instance_valid(_cam):
		var d := _cam.global_position - _last_pos
		_yaw = atan2(d.x, d.z)

func _back_to_lobby() -> void:
	if NetSession.I:
		NetSession.I.leave()
	if gm and gm.has_method("return_to_lobby_now"):
		gm.return_to_lobby_now()

func _process(delta: float) -> void:
	if not _spectating:
		return
	_refresh_t -= delta
	var n: Variant = _current_node()
	if n == null and _refresh_t <= 0.0:
		# Watched fighter died (or left): jump to the next one.
		_refresh_t = 0.5
		_targets = _fetch_targets()
		_idx = 0
		_on_target_changed()
		n = _current_node()
	if n == null or not _cam or not is_instance_valid(_cam):
		return
	var tp: Vector3 = (n as Node3D).global_position
	var vel := (tp - _last_pos) / maxf(delta, 1e-3)
	_last_pos = tp
	# Swing round behind a fighter that is moving (unless the user is orbiting).
	if _drag_id == -1 and Vector2(vel.x, vel.z).length() > 1.2:
		var behind := atan2(-vel.x, -vel.z)
		_yaw = lerp_angle(_yaw, behind, clampf(delta * 1.8, 0.0, 1.0))
	var off := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
	var focus := tp + Vector3(0, 1.45, 0)
	var want := focus + off
	# Pull in front of walls between the fighter and the camera.
	var space := _cam.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(focus, want)
	q.collision_mask = 1
	var ex: Array[RID] = []
	if n is CollisionObject3D:
		ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if hit:
		want = focus + (hit["position"] - focus) * 0.88
	_cam.current = true
	_cam.global_position = _cam.global_position.lerp(want, clampf(delta * 8.0, 0.0, 1.0)) if _cam.global_position.distance_to(want) < 30.0 else want
	_cam.look_at(focus, Vector3.UP)

func _input(event: InputEvent) -> void:
	if not _spectating:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _drag_id == -1 and not _bar.get_global_rect().has_point(t.position):
			_drag_id = t.index
		elif not t.pressed and t.index == _drag_id:
			_drag_id = -1
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _drag_id:
		_orbit((event as InputEventScreenDrag).relative)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_orbit((event as InputEventMouseMotion).relative)

func _orbit(rel: Vector2) -> void:
	_yaw -= rel.x * 0.008
	_pitch = clampf(_pitch - rel.y * 0.006, -1.1, 0.15)
