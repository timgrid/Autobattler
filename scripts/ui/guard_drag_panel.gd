class_name GuardDragPanel
extends PanelContainer
## Drag source for the full roster cards in ManagementScreen.

signal assignment_drag_started(guard_id: int)
signal assignment_drag_finished(guard_id: int)

var guard_id: int = -1
var drag_enabled: bool = true
var _drag_active: bool = false

func _get_drag_data(_at_position: Vector2) -> Variant:
	if guard_id < 0 or not drag_enabled:
		return null
	_drag_active = true
	assignment_drag_started.emit(guard_id)
	set_drag_preview(_create_drag_preview())
	return {"kind": &"guard_assignment", "guard_id": guard_id}

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _drag_active:
		_drag_active = false
		assignment_drag_finished.emit(guard_id)

func _create_drag_preview() -> Control:
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(176, 44)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.16, 0.23, 0.92)
	style.border_color = Color("d8c391")
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	preview.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	var guard: GuardData = GuardManager.get_guard(guard_id)
	label.text = guard.guard_name if guard else "Стражник"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	preview.add_child(label)
	return preview
