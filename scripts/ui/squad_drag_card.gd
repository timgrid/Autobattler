class_name SquadDragCard
extends Button
## Drag source for a deployable squad in the map dock.

signal order_drag_started(squad_id: int)
signal order_drag_finished(squad_id: int)

var squad_id: int = -1
var drag_enabled: bool = true
var _drag_active: bool = false

func _get_drag_data(_at_position: Vector2) -> Variant:
	if squad_id < 0 or not drag_enabled:
		return null
	_drag_active = true
	order_drag_started.emit(squad_id)
	set_drag_preview(_create_drag_preview())
	return {"kind": &"squad_order", "squad_id": squad_id}

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _drag_active:
		_drag_active = false
		order_drag_finished.emit(squad_id)

func _create_drag_preview() -> Control:
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(176, 44)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.16, 0.23, 0.92)
	style.border_color = Color("d8c391")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	preview.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	var squad: SquadData = SquadManager.get_squad(squad_id)
	label.text = squad.squad_name if squad else "Отряд"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	preview.add_child(label)
	return preview
