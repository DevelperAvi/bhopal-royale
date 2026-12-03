extends Control
class_name PartyUI

# Lobby party UI: "NEARBY ON WI-FI" list with INVITE buttons, the invite
# popup (ACCEPT / DECLINE), the party line (members, LEAVE) and the party
# members standing next to you on the lobby stage (their own outfits).
# AppFlow adds it to the lobby and calls tick() every frame.

const STAGE_SLOTS := [Vector3(-1.45, 0.0, -0.35), Vector3(1.45, 0.0, -0.35), Vector3(-2.55, 0.0, -0.95)]

var _list: VBoxContainer
var _empty_lbl: Label
var _party_lbl: Label
var _leave_btn: Button
var _notice_lbl: Label
var _notice_t := 0.0
var _popup: PanelContainer
var _popup_lbl: Label
var _dirty := true
var _list_t := 0.0

# stage: peer id -> {char, root, parts}
var _stage: Dictionary = {}
var _stage_root: Node3D = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel()
	_build_popup()
	var p := PartyLink.ensure()
	if p:
		p.nearby_changed.connect(_mark_dirty)
		p.invite_received.connect(_on_invite)
		p.notice.connect(_show_notice)
		if not p.pending_invite.is_empty(): # arrived while the lobby was loading
			_on_invite(str(p.pending_invite["name"]), str(p.pending_invite["key"]))
	if NetSession.I:
		NetSession.I.peers_changed.connect(_mark_dirty)
		NetSession.I.status_changed.connect(_mark_dirty)

# (method, not lambda: NetSession outlives this UI and drops the link on free)
func _mark_dirty(_a: Variant = null) -> void:
	_dirty = true

func _panel_style(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.85)
	sb.set_corner_radius_all(10)
	sb.border_width_right = 3
	sb.border_color = border
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -300.0
	panel.offset_right = -18.0
	panel.offset_top = 128.0
	panel.add_theme_stylebox_override("panel", _panel_style(UITheme.COL_GOLD))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	var title := _label("NEARBY ON WI-FI", 12, Color.WHITE)
	UITheme.apply_gold_text(title)
	col.add_child(title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	col.add_child(_list)
	_empty_lbl = _label("Looking for nearby players…", 11, Color(0.75, 0.82, 0.9))
	col.add_child(_empty_lbl)
	var sep := HSeparator.new()
	col.add_child(sep)
	var prow := HBoxContainer.new()
	col.add_child(prow)
	_party_lbl = _label("PARTY: just you", 11, Color(0.8, 0.88, 0.96))
	_party_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prow.add_child(_party_lbl)
	_leave_btn = Button.new()
	_leave_btn.text = "LEAVE"
	_leave_btn.custom_minimum_size = Vector2(64, 28)
	UITheme.apply_action_button(_leave_btn, UITheme.COL_UTILITY, 8, 11)
	_leave_btn.pressed.connect(func():
		if NetSession.I:
			NetSession.I.leave()
		_dirty = true)
	prow.add_child(_leave_btn)
	_notice_lbl = _label("", 11, Color(1.0, 0.85, 0.4))
	_notice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_lbl.custom_minimum_size = Vector2(256, 0)
	col.add_child(_notice_lbl)

func _build_popup() -> void:
	_popup = PanelContainer.new()
	_popup.set_anchors_preset(Control.PRESET_CENTER)
	_popup.offset_left = -190.0
	_popup.offset_right = 190.0
	_popup.offset_top = -70.0
	_popup.offset_bottom = 70.0
	var sb := _panel_style(UITheme.COL_GOLD)
	sb.border_width_left = 3
	sb.border_width_top = 3
	sb.border_width_bottom = 3
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.96)
	_popup.add_theme_stylebox_override("panel", sb)
	_popup.visible = false
	add_child(_popup)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	_popup.add_child(col)
	var head := _label("PARTY INVITE", 13, Color.WHITE)
	UITheme.apply_gold_text(head)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	_popup_lbl = _label("", 15, Color.WHITE)
	_popup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_popup_lbl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var acc := Button.new()
	acc.text = "ACCEPT"
	acc.custom_minimum_size = Vector2(120, 40)
	UITheme.apply_action_button(acc, UITheme.COL_GOLD, 10, 14)
	acc.pressed.connect(func():
		_popup.visible = false
		if PartyLink.I:
			PartyLink.I.accept_invite())
	row.add_child(acc)
	var dec := Button.new()
	dec.text = "DECLINE"
	dec.custom_minimum_size = Vector2(120, 40)
	UITheme.apply_action_button(dec, UITheme.COL_UTILITY, 10, 14)
	dec.pressed.connect(func():
		_popup.visible = false
		if PartyLink.I:
			PartyLink.I.decline_invite())
	row.add_child(dec)

func _on_invite(from_name: String, _key: String) -> void:
	_popup_lbl.text = "%s invited you to their party" % from_name
	_popup.visible = true

func _show_notice(t: String) -> void:
	_notice_lbl.text = t
	_notice_t = 4.0

# ---------------- per frame (from AppFlow while the lobby shows) ----------------
func tick(delta: float, idle_time: float, viewport: SubViewport) -> void:
	if _notice_t > 0.0:
		_notice_t -= delta
		if _notice_t <= 0.0:
			_notice_lbl.text = ""
	_list_t -= delta
	if _dirty or _list_t <= 0.0:
		_dirty = false
		_list_t = 1.0
		_refresh_list()
		_refresh_party_line()
		_sync_stage(viewport)
	for id in _stage:
		var e: Dictionary = _stage[id]
		if not (e["parts"] as Dictionary).is_empty():
			Characters.animate(e["parts"], 0.0, 0.0, false, false, false, false, false, false, 0.0, false, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, idle_time + float(id % 7))

func _refresh_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var p := PartyLink.I
	var n := 0
	if p:
		for key in p.nearby:
			var e: Dictionary = p.nearby[key]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var nm := _label(("★ " if bool(e["leader"]) else "") + str(e["name"]), 13, Color.WHITE)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.clip_text = true
			row.add_child(nm)
			if p.is_member(key):
				row.add_child(_label("IN PARTY", 11, Color(0.45, 1.0, 0.55)))
			elif p.invited.has(key) and Time.get_ticks_msec() / 1000.0 - float(p.invited[key]) < 20.0:
				row.add_child(_label("INVITED…", 11, Color(1.0, 0.85, 0.4)))
			else:
				var b := Button.new()
				b.text = "INVITE"
				b.custom_minimum_size = Vector2(72, 28)
				UITheme.apply_action_button(b, UITheme.COL_GOLD, 8, 11)
				var k: String = key
				b.pressed.connect(func():
					PartyLink.I.invite(k)
					_dirty = true)
				b.disabled = NetSession.active() and not NetSession.hosting() # only the leader invites
				row.add_child(b)
			_list.add_child(row)
			n += 1
	_empty_lbl.visible = n == 0

func _refresh_party_line() -> void:
	var ns := NetSession.I
	if ns == null or not ns.is_active():
		_party_lbl.text = "PARTY: just you  •  invite someone above"
		_leave_btn.visible = false
		return
	var names: Array = []
	for id in ns.infos:
		names.append(str((ns.infos[id] as Dictionary).get("name", "Player")) + (" ★" if id == 1 else ""))
	_party_lbl.text = "PARTY (%d)  •  %s  •  %s" % [ns.infos.size(), ns.mode_text(), ", ".join(names)]
	_leave_btn.visible = true

# Party members (everyone in the session but me) stand beside my fighter.
func _sync_stage(viewport: SubViewport) -> void:
	if viewport == null or not is_instance_valid(viewport):
		return
	if _stage_root == null or not is_instance_valid(_stage_root):
		_stage_root = Node3D.new()
		_stage_root.name = "PartyStage"
		viewport.add_child(_stage_root)
		_stage.clear()
	var want: Array = []
	var ns := NetSession.I
	if ns and ns.is_active():
		var me := ns.multiplayer.get_unique_id()
		var ids: Array = ns.infos.keys()
		ids.sort()
		for id in ids:
			if id != me and want.size() < STAGE_SLOTS.size():
				want.append(id)
	for id in _stage.keys():
		var e: Dictionary = _stage[id]
		var info: Dictionary = ns.infos.get(id, {}) if ns else {}
		if not want.has(id) or str(info.get("char", "")) != str(e["char"]) or want.find(id) != int(e["slot"]):
			(e["root"] as Node3D).queue_free()
			_stage.erase(id)
	for i in want.size():
		var id: int = want[i]
		if _stage.has(id):
			continue
		var info: Dictionary = ns.infos[id]
		var root := Node3D.new()
		var slot: Vector3 = STAGE_SLOTS[i]
		root.position = slot
		root.rotation.y = -signf(slot.x) * 0.3
		_stage_root.add_child(root)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.55
		cm.bottom_radius = 0.62
		cm.height = 0.06
		disc.mesh = cm
		disc.position = Vector3(0, -0.03, 0)
		disc.material_override = Characters._mat(Color(0.13, 0.16, 0.22), 0.45, 0.40)
		root.add_child(disc)
		var char_id := str(info.get("char", "nawab_e_bhopal"))
		var parts: Dictionary = Characters.build_character_rig(char_id, root)
		if parts.has("backpack"):
			(parts["backpack"] as Node3D).visible = false
		var tag := Label3D.new()
		tag.text = str(info.get("name", "Player"))
		tag.position = Vector3(0, 2.15, 0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 40
		tag.outline_size = 10
		tag.pixel_size = 0.004
		tag.modulate = Color(0.45, 1.0, 0.55)
		root.add_child(tag)
		_stage[id] = {"char": char_id, "root": root, "parts": parts, "slot": i}
