extends CanvasLayer
## Bottom roster strip for fast guard selection.

const PANEL_HEIGHT := 112.0
const RIGHT_PANEL_WIDTH := 428.0
const EVENT_LOG_WIDTH_RATIO := 0.4
const CARD_SIZE := Vector2(86, 96)
const PORTRAIT_SIZE := Vector2(58, 46)

var selected_guard_id: int = -1
var _root_panel: PanelContainer
var _cards_row: HBoxContainer
var _guard_cards: Dictionary = {}

func _ready() -> void:
	layer = 2
	_build_ui()
	_connect_events()
	call_deferred("_refresh_roster")

func _build_ui() -> void:
	_root_panel = PanelContainer.new()
	_root_panel.name = "GuardRosterPanel"
	_root_panel.anchor_left = EVENT_LOG_WIDTH_RATIO
	_root_panel.anchor_right = 1.0
	_root_panel.anchor_top = 1.0
	_root_panel.anchor_bottom = 1.0
	_root_panel.offset_left = 8.0
	_root_panel.offset_right = -RIGHT_PANEL_WIDTH - 8.0
	_root_panel.offset_top = -PANEL_HEIGHT - 8.0
	_root_panel.offset_bottom = -8.0
	_root_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(_root_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	_root_panel.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)

	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 6)
	scroll.add_child(_cards_row)

func _connect_events() -> void:
	EventBus.guard_hired.connect(func(_guard): _refresh_roster())
	EventBus.guard_fired.connect(func(_guard): _refresh_roster())
	EventBus.guard_died.connect(func(_guard): _refresh_roster())
	EventBus.guard_injured.connect(func(_guard): _refresh_roster())
	EventBus.guard_leveled_up.connect(func(_guard): _refresh_roster())
	EventBus.squad_formed.connect(func(_squad): _refresh_roster())
	EventBus.squad_disbanded.connect(func(_squad): _refresh_roster())
	EventBus.squad_dispatched.connect(func(_squad): _refresh_roster())
	EventBus.squad_returned.connect(func(_squad): _refresh_roster())
	EventBus.game_loaded.connect(_on_game_loaded)

func refresh_roster() -> void:
	_refresh_roster()

func _on_game_loaded(_slot: int) -> void:
	var selected_guard: GuardData = GuardManager.get_guard(selected_guard_id)
	if selected_guard == null or not selected_guard.is_alive():
		selected_guard_id = -1
	_refresh_roster()

func _refresh_roster() -> void:
	if _cards_row == null:
		return
	for child in _cards_row.get_children():
		child.queue_free()
	_guard_cards.clear()

	var guards := GuardManager.get_alive_guards()
	guards.sort_custom(func(a: GuardData, b: GuardData) -> bool:
		return a.id < b.id
	)

	for guard: GuardData in guards:
		var card := _create_guard_card(guard)
		_cards_row.add_child(card)
		_guard_cards[guard.id] = card

func _create_guard_card(guard: GuardData) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Guard_%d" % guard.id
	card.custom_minimum_size = CARD_SIZE
	card.add_theme_stylebox_override("panel", _make_card_style(guard, guard.id == selected_guard_id))
	card.gui_input.connect(_on_guard_card_input.bind(guard.id))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var portrait := PanelContainer.new()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.add_theme_stylebox_override("panel", _make_portrait_style(guard))
	vbox.add_child(portrait)

	var initials := Label.new()
	initials.text = _get_guard_initials(guard)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initials.add_theme_font_size_override("font_size", 18)
	initials.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	portrait.add_child(initials)

	var name_label := Label.new()
	name_label.text = _get_short_name(guard.guard_name)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", 10)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	vbox.add_child(name_label)

	var level_label := Label.new()
	level_label.text = "Lv.%d %s" % [guard.level, _get_assignment_marker(guard)]
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.add_theme_font_size_override("font_size", 9)
	level_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.84))
	vbox.add_child(level_label)

	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 2)
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(bars)
	bars.add_child(_make_meter(guard.current_hp / float(maxi(guard.max_hp, 1)), Color(0.78, 0.2, 0.24)))
	bars.add_child(_make_meter(guard.morale / 100.0, Color(0.32, 0.72, 0.38)))
	bars.add_child(_make_meter(1.0 - guard.fatigue, Color(0.38, 0.55, 0.86)))

	card.tooltip_text = "%s\nHP %d/%d | Morale %.0f%% | Fatigue %.0f%%" % [
		guard.guard_name,
		guard.current_hp,
		guard.max_hp,
		guard.morale,
		guard.fatigue * 100.0,
	]
	return card

func _on_guard_card_input(event: InputEvent, guard_id: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_select_guard(guard_id)
			get_viewport().set_input_as_handled()

func _select_guard(guard_id: int) -> void:
	selected_guard_id = guard_id
	_refresh_roster()
	var panel := get_tree().root.find_child("ManagementPanel", true, false)
	if panel and panel.has_method("show_guard_detail_from_roster"):
		panel.show_guard_detail_from_roster(guard_id)

func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.90)
	style.border_color = Color(0.25, 0.26, 0.36, 0.85)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	return style

func _make_card_style(guard: GuardData, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.14, 0.19, 0.92)
	style.border_color = _get_status_color(guard).lightened(0.2) if selected else _get_status_color(guard)
	style.border_width_top = 2 if selected else 1
	style.border_width_bottom = 2 if selected else 1
	style.border_width_left = 2 if selected else 1
	style.border_width_right = 2 if selected else 1
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

func _make_portrait_style(guard: GuardData) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = _get_background_color(guard.background)
	style.border_color = Color(0.05, 0.05, 0.07, 0.7)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style

func _make_meter(value: float, color: Color) -> ColorRect:
	var meter := ColorRect.new()
	meter.custom_minimum_size = Vector2(20.0, 4.0)
	meter.color = color.darkened(clampf(1.0 - value, 0.0, 0.75))
	return meter

func _get_status_color(guard: GuardData) -> Color:
	match guard.status:
		GuardData.Status.HEALTHY:
			return Color(0.28, 0.72, 0.38, 0.95)
		GuardData.Status.INJURED_LIGHT, GuardData.Status.INJURED_HEAVY:
			return Color(0.88, 0.32, 0.26, 0.95)
		GuardData.Status.EXHAUSTED, GuardData.Status.TRAINING:
			return Color(0.82, 0.66, 0.28, 0.95)
	return Color(0.45, 0.45, 0.52, 0.95)

func _get_background_color(background: String) -> Color:
	match background:
		"soldier":
			return Color(0.26, 0.34, 0.45)
		"hunter":
			return Color(0.25, 0.42, 0.32)
		"criminal":
			return Color(0.38, 0.24, 0.30)
		"noble":
			return Color(0.42, 0.34, 0.55)
	return Color(0.34, 0.33, 0.28)

func _get_assignment_marker(guard: GuardData) -> String:
	if guard.squad_id >= 0:
		return "#%d" % guard.squad_id
	return "--"

func _get_short_name(full_name: String) -> String:
	var parts := full_name.split(" ", false)
	if parts.is_empty():
		return "Guard"
	if parts.size() == 1:
		return parts[0].left(10)
	return "%s. %s" % [parts[0].left(1), parts[-1].left(8)]

func _get_guard_initials(guard: GuardData) -> String:
	var parts := guard.guard_name.split(" ", false)
	if parts.is_empty():
		return "?"
	if parts.size() == 1:
		return parts[0].left(1).to_upper()
	return (parts[0].left(1) + parts[-1].left(1)).to_upper()
