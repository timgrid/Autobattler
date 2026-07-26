class_name SquadDropTarget
extends PanelContainer
## Local drop target used by map and management assignment drawers.

signal drop_requested(guard_id: int, target_squad_id: int)

var target_squad_id: int = -1
var accepts_drop: bool = false
var _base_style: StyleBoxFlat
var _hover_style: StyleBoxFlat

func _ready() -> void:
	mouse_exited.connect(_reset_style)

func configure(next_target_squad_id: int, can_accept: bool, label_text: String, detail_text: String) -> void:
	target_squad_id = next_target_squad_id
	accepts_drop = can_accept
	custom_minimum_size.y = 46
	_base_style = _make_style(can_accept, false)
	_hover_style = _make_style(can_accept, true)
	add_theme_stylebox_override("panel", _base_style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("e8edf5"))
	box.add_child(label)
	var detail := Label.new()
	detail.text = detail_text
	tooltip_text = detail_text
	detail.add_theme_font_size_override("font_size", 11)
	detail.add_theme_color_override("font_color", Color("8fa1bb") if can_accept else Color("c98d8d"))
	box.add_child(detail)

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var accepted := accepts_drop and _is_guard_payload(data)
	add_theme_stylebox_override("panel", _hover_style if accepted else _base_style)
	return accepted

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	add_theme_stylebox_override("panel", _base_style)
	if not accepts_drop or not _is_guard_payload(data):
		return
	drop_requested.emit(int(data.get("guard_id", -1)), target_squad_id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _base_style:
		_reset_style()

func _reset_style() -> void:
	if _base_style:
		add_theme_stylebox_override("panel", _base_style)

func _is_guard_payload(data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.get("kind", &"") == &"guard_assignment" and int(data.get("guard_id", -1)) >= 0

func _make_style(can_accept: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("26372d") if can_accept else Color("2b2228")
	style.border_color = Color("d8c391") if hovered else (Color("6fbe82") if can_accept else Color("74494d"))
	style.border_width_left = 2 if hovered else 1
	style.border_width_right = 2 if hovered else 1
	style.border_width_top = 2 if hovered else 1
	style.border_width_bottom = 2 if hovered else 1
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style
