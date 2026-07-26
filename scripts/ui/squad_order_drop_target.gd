class_name SquadOrderDropTarget
extends PanelContainer
## Drop target for dispatching one squad to a route, crime, or investigation.

signal drop_requested(squad_id: int, target_kind: StringName, target_id: int)

var target_kind: StringName = &""
var target_id: int = -1
var accepts_drop: bool = false
var _base_style: StyleBoxFlat
var _hover_style: StyleBoxFlat

func _ready() -> void:
	mouse_exited.connect(_reset_style)

func configure(next_kind: StringName, next_id: int, can_accept: bool, label_text: String, detail_text: String) -> void:
	target_kind = next_kind
	target_id = next_id
	accepts_drop = can_accept
	custom_minimum_size.y = 50
	_base_style = _make_style(can_accept, false)
	_hover_style = _make_style(can_accept, true)
	add_theme_stylebox_override("panel", _base_style)
	tooltip_text = detail_text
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
	detail.add_theme_font_size_override("font_size", 11)
	detail.add_theme_color_override("font_color", Color("8fa1bb") if can_accept else Color("c98d8d"))
	box.add_child(detail)

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var accepted := accepts_drop and _is_squad_payload(data)
	add_theme_stylebox_override("panel", _hover_style if accepted else _base_style)
	return accepted

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_reset_style()
	if not accepts_drop or not _is_squad_payload(data):
		return
	drop_requested.emit(int(data.get("squad_id", -1)), target_kind, target_id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_reset_style()

func _is_squad_payload(data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.get("kind", &"") == &"squad_order" and int(data.get("squad_id", -1)) >= 0

func _reset_style() -> void:
	if _base_style:
		add_theme_stylebox_override("panel", _base_style)

func _make_style(can_accept: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("21303a") if can_accept else Color("2b2228")
	style.border_color = Color("d8c391") if hovered else (Color("6299bd") if can_accept else Color("74494d"))
	style.set_border_width_all(2 if hovered else 1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style
