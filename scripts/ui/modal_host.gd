extends CanvasLayer
## Shared host for dismissible blocking confirmations.

signal opened
signal closed

var _root: Control
var _panel: PanelContainer
var _content: VBoxContainer
var _accept: Callable

func _ready() -> void:
	layer = 20
	_build_ui()
	EventBus.game_loaded.connect(func(_slot: int): dismiss())
	EventBus.new_game_requested.connect(dismiss)

func show_confirmation(title: String, message: String, accept: Callable) -> void:
	_accept = accept
	_clear_content()
	_root.visible = true
	_content.add_child(_make_label(title, 18, Color.GOLD))
	_content.add_child(HSeparator.new())
	var description := _make_label(message, 14, Color(0.9, 0.91, 0.95))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(description)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 8)
	_content.add_child(actions)
	var cancel := Button.new()
	cancel.text = "ОТМЕНА"
	cancel.custom_minimum_size = Vector2(120, 36)
	cancel.pressed.connect(dismiss)
	actions.add_child(cancel)
	var confirm := Button.new()
	confirm.text = "ПОДТВЕРДИТЬ"
	confirm.custom_minimum_size = Vector2(140, 36)
	confirm.pressed.connect(_confirm)
	actions.add_child(confirm)
	opened.emit()
	confirm.grab_focus()

func dismiss() -> void:
	if _root == null or not _root.visible:
		return
	_root.visible = false
	_accept = Callable()
	closed.emit()

func is_open() -> bool:
	return _root != null and _root.visible

func _confirm() -> void:
	var accept := _accept
	dismiss()
	if accept.is_valid():
		accept.call()

func _unhandled_input(event: InputEvent) -> void:
	if is_open() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		dismiss()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.64)
	_root.add_child(overlay)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.30
	_panel.anchor_right = 0.70
	_panel.anchor_top = 0.30
	_panel.anchor_bottom = 0.70
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.13, 0.19, 0.99)
	style.border_color = Color(0.55, 0.38, 0.24, 0.9)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_panel.add_child(_content)

func _clear_content() -> void:
	for child in _content.get_children():
		child.queue_free()

func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
