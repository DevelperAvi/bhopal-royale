extends CanvasLayer
class_name InventoryUI

var player: Node = null
var _tiles: Array = []
var _attach_label: Label = null
var _summary_label: Label = null

const SCOPE_TIER_NAMES := {0: "Iron Sight", 1: "2x Scope", 2: "4x Scope", 3: "8x Scope"}

func open(p: Node) -> void:
	player = p
	layer = 29
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 420)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "INVENTORY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "Drag a weapon between slots, or onto Discard"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	vbox.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)

	for i in range(2):
		var tile := InventorySlotTile.new()
		row.add_child(tile)
		tile.setup(i, player)
		_tiles.append(tile)

	var discard := InventorySlotTile.new()
	row.add_child(discard)
	discard.setup(-2, player)
	_tiles.append(discard)

	var attach_label := Label.new()
	attach_label.text = _build_attachments_text()
	attach_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	attach_label.add_theme_font_size_override("font_size", 12)
	attach_label.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	vbox.add_child(attach_label)
	_attach_label = attach_label

	var attach_row := HBoxContainer.new()
	attach_row.alignment = BoxContainer.ALIGNMENT_CENTER
	attach_row.add_theme_constant_override("separation", 8)
	vbox.add_child(attach_row)

	var swap_btn := Button.new()
	swap_btn.text = "Swap Attachments (1 <-> 2)"
	swap_btn.custom_minimum_size = Vector2(0, 34)
	swap_btn.pressed.connect(func():
		_swap_attachments()
		attach_label.text = _build_attachments_text()
	)
	attach_row.add_child(swap_btn)

	var drop_btn := Button.new()
	drop_btn.text = "Quick Drop Attachment (Active)"
	drop_btn.custom_minimum_size = Vector2(0, 34)
	drop_btn.pressed.connect(func():
		_quick_drop_attachment()
		attach_label.text = _build_attachments_text()
	)
	attach_row.add_child(drop_btn)

	vbox.add_child(HSeparator.new())

	var summary := Label.new()
	summary.text = _build_summary()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 14)
	vbox.add_child(summary)
	_summary_label = summary

	var use_row := HBoxContainer.new()
	use_row.alignment = BoxContainer.ALIGNMENT_CENTER
	use_row.add_theme_constant_override("separation", 8)
	vbox.add_child(use_row)

	for spec in [
		["Medkit", "request_medkit"],
		["Bandage", "request_bandage"],
		["Energy/Boost", "request_use_boost"]
	]:
		var btn := Button.new()
		btn.text = spec[0]
		btn.custom_minimum_size = Vector2(120, 34)
		var m_name: String = spec[1]
		btn.pressed.connect(func():
			if player and player.has_method(m_name):
				player.call(m_name)
			summary.text = _build_summary()
		)
		use_row.add_child(btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.pressed.connect(close)
	vbox.add_child(close_btn)

func _build_summary() -> String:
	var lines: Array = []
	var e_drinks: int = int(player.get("energy_drinks")) if player.get("energy_drinks") != null else 0
	var pkills: int = int(player.get("painkillers")) if player.get("painkillers") != null else 0
	var boost_val: float = float(player.get("boost")) if player.get("boost") != null else 0.0
	lines.append("Medkits: %d   Bandages: %d   Energy: %d   Painkiller: %d   Boost: %d%%" % [player.medkits, player.bandages, e_drinks, pkills, int(boost_val)])
	lines.append("Armor: %d/%d   Helmet: %d/%d" % [int(player.armor), int(player.armor_capacity), int(player.helmet), int(player.helmet_capacity)])
	var t_parts: Array = []
	for k in player.throwables:
		t_parts.append("%s:%d" % [String(k).capitalize(), player.throwables[k]])
	lines.append(" | ".join(t_parts))

	var dmg_dealt: float = float(player.get("damage_dealt")) if player.get("damage_dealt") != null else 0.0
	var kills_val: int = int(player.kills)
	lines.append("Your Kills: %d   Damage Dealt: %.0f" % [kills_val, dmg_dealt])

	var gm: Node = get_tree().get_first_node_in_group("game_manager")
	if gm:
		var hs: int = int(gm.get("headshots")) if gm.get("headshots") != null else 0
		var longest: float = float(gm.get("longest_kill_m")) if gm.get("longest_kill_m") != null else 0.0
		lines.append("Match Headshots: %d   Longest Kill: %.0fm" % [hs, longest])
	return "\n".join(lines)

func _weapon_at_slot(idx: int) -> String:
	var slots: Array = player.weapon_slots
	if idx < 0 or idx >= slots.size():
		return "unarmed"
	return String(slots[idx])

func _build_attachments_text() -> String:
	var scope_dict: Variant = player.get("weapon_scope")
	var mag_dict: Variant = player.get("weapon_mag_bonus")
	var parts: Array = []
	for i in range(2):
		var wname: String = _weapon_at_slot(i)
		if wname == "unarmed":
			parts.append("Slot %d: --" % (i + 1))
			continue
		var tier: int = 0
		if scope_dict is Dictionary:
			tier = int((scope_dict as Dictionary).get(wname, 0))
		var mag_bonus: int = 0
		if mag_dict is Dictionary:
			mag_bonus = int((mag_dict as Dictionary).get(wname, 0))
		var scope_name: String = String(SCOPE_TIER_NAMES.get(tier, "Iron Sight"))
		var mag_name: String = "Quickdraw Mag (+%d)" % mag_bonus if mag_bonus > 0 else "Standard Mag"
		parts.append("Slot %d (%s): Scope=%s  Mag=%s  Suppressor=%s" % [i + 1, wname.capitalize(), scope_name, mag_name, "--"])
	return "\n".join(parts)

func _swap_attachments() -> void:
	var w0: String = _weapon_at_slot(0)
	var w1: String = _weapon_at_slot(1)
	if w0 == "unarmed" or w1 == "unarmed":
		return
	var scope_dict: Variant = player.get("weapon_scope")
	var mag_dict: Variant = player.get("weapon_mag_bonus")
	if scope_dict is Dictionary:
		var sd: Dictionary = scope_dict
		var tmp_scope: int = int(sd.get(w0, 0))
		sd[w0] = sd.get(w1, 0)
		sd[w1] = tmp_scope
	if mag_dict is Dictionary:
		var md: Dictionary = mag_dict
		var tmp_mag: int = int(md.get(w0, 0))
		md[w0] = md.get(w1, 0)
		md[w1] = tmp_mag

func _quick_drop_attachment() -> void:
	var wname: String = _weapon_at_slot(player.active_slot) if int(player.active_slot) < 2 else ""
	if wname == "" or wname == "unarmed":
		return
	var scope_dict: Variant = player.get("weapon_scope")
	var mag_dict: Variant = player.get("weapon_mag_bonus")
	if scope_dict is Dictionary:
		(scope_dict as Dictionary)[wname] = 0
	if mag_dict is Dictionary:
		(mag_dict as Dictionary)[wname] = 0

func close() -> void:
	get_tree().paused = false
	if player and player.has_method("refresh_input_mode"):
		player.refresh_input_mode()
	queue_free()
