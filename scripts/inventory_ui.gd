extends CanvasLayer
class_name InventoryUI

var player: Node = null
var _tiles: Array = []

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

	vbox.add_child(HSeparator.new())

	var summary := Label.new()
	summary.text = _build_summary()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 14)
	vbox.add_child(summary)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.pressed.connect(close)
	vbox.add_child(close_btn)

func _build_summary() -> String:
	var lines: Array = []
	lines.append("Medkits: %d   Bandages: %d" % [player.medkits, player.bandages])
	lines.append("Armor: %d/%d   Helmet: %d/%d" % [int(player.armor), int(player.armor_capacity), int(player.helmet), int(player.helmet_capacity)])
	var t_parts: Array = []
	for k in player.throwables:
		t_parts.append("%s:%d" % [String(k).capitalize(), player.throwables[k]])
	lines.append(" | ".join(t_parts))
	return "\n".join(lines)

func close() -> void:
	get_tree().paused = false
	if player and player.has_method("refresh_input_mode"):
		player.refresh_input_mode()
	queue_free()
