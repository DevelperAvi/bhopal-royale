extends Panel
class_name InventorySlotTile

var slot_index: int = -1 # 0 or 1 = primary weapon slot, -2 = discard target
var player: Node = null
var label: Label

func setup(idx: int, p: Node) -> void:
	slot_index = idx
	player = p
	add_to_group("inventory_tiles")
	custom_minimum_size = Vector2(140, 90)

	label = Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(label)
	refresh()

func refresh() -> void:
	if not player:
		return
	if slot_index == -2:
		label.text = "DISCARD\n(drag here)"
		return
	var wname: String = player.weapon_slots[slot_index]
	if wname == "unarmed":
		label.text = "Primary %d\n(empty)" % (slot_index + 1)
	else:
		var lbl: String = player.WEAPON_TABLE[wname]["label"]
		label.text = "Primary %d\n%s\n%d/%d" % [slot_index + 1, lbl, player.ammo.get(wname, 0), player.reserve_ammo.get(wname, 0)]

func _get_drag_data(_at_position: Vector2):
	if slot_index < 0 or not player or player.weapon_slots[slot_index] == "unarmed":
		return null
	var preview := Label.new()
	preview.text = label.text
	preview.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	set_drag_preview(preview)
	return {"from_slot": slot_index}

func _can_drop_data(_at_position: Vector2, data) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.has("from_slot") and data["from_slot"] != slot_index

func _drop_data(_at_position: Vector2, data) -> void:
	var from: int = data["from_slot"]
	if slot_index == -2:
		player.weapon_slots[from] = "unarmed"
		if player.active_slot == from:
			player.select_slot(2)
	else:
		var tmp = player.weapon_slots[slot_index]
		player.weapon_slots[slot_index] = player.weapon_slots[from]
		player.weapon_slots[from] = tmp
		if player.active_slot == from:
			player.select_slot(slot_index)
		elif player.active_slot == slot_index:
			player.select_slot(from)
	get_tree().call_group("inventory_tiles", "refresh")
