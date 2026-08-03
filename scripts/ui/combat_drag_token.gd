extends Button
## Drag source for a guard snapshot token in combat planning.

var guard_id: int = -1

func configure(id: int) -> void:
	guard_id = id

func _get_drag_data(_at_position: Vector2) -> Variant:
	if disabled or guard_id < 0:
		return null
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(150, 44)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.14, 0.20, 0.92)
	style.border_color = Color("73b8e6")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	preview.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text.get_slice("\n", 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview.add_child(label)
	set_drag_preview(preview)
	return {
		"type": &"combat_guard",
		"guard_id": guard_id,
	}
