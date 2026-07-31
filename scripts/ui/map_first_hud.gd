extends CanvasLayer
## Map-first desktop shell. Dynamic rows resolve manager data by ID on every refresh.

const UIFlowCoordinatorScript := preload("res://scripts/ui/ui_flow_coordinator.gd")
const GuardAvailableIcon := preload("res://assets/icons/ui/guard_available.svg")
const GuardAssignedIcon := preload("res://assets/icons/ui/guard_assigned.svg")
const ChevronLeftIcon := preload("res://assets/icons/ui/chevron_left.svg")
const ChevronRightIcon := preload("res://assets/icons/ui/chevron_right.svg")
const GuardDragCardScript := preload("res://scripts/ui/guard_drag_card.gd")
const GuardAssignmentTargetsScript := preload("res://scripts/ui/guard_assignment_targets.gd")
const SquadDragCardScript := preload("res://scripts/ui/squad_drag_card.gd")
const SquadOrderTargetsScript := preload("res://scripts/ui/squad_order_targets.gd")

const TOP_BAR_HEIGHT := 50.0
const EVENT_RAIL_WIDTH := 248.0
const COMPACT_RAIL_WIDTH := 52.0
const DRAWER_WIDTH := 340.0
const COMPACT_DRAWER_WIDTH := 300.0
const LAST_EVENT_HEIGHT := 50.0
const DOCK_HEIGHT := 112.0
const COMPACT_DOCK_HEIGHT := 96.0

var flow: Node
var selected_kind: StringName = &""
var selected_id: Variant = -1
var dock_mode: StringName = &"guards"
var event_history: Array[Dictionary] = []
var _level_up_queue: Array[int] = []
var _level_up_overlay: Control
var _level_up_showing: bool = false

var day_label: Label
var time_label: Label
var gold_label: Label
var reputation_label: Label
var phase_label: Label
var guard_count_label: Label
var rail_panel: PanelContainer
var rail_body: VBoxContainer
var rail_toggle: Button
var rail_title: Label
var drawer_panel: PanelContainer
var drawer_content: VBoxContainer
var dock_panel: PanelContainer
var dock_cards: HBoxContainer
var dock_scroll: ScrollContainer
var dock_previous_button: Button
var dock_next_button: Button
var last_event_label: Label
var notification_stack: VBoxContainer
var map_layers_panel: PanelContainer
var route_toolbar: PanelContainer
var route_finish_button: Button
var _modal: Control
var _compact: bool = false
var _rail_expanded: bool = true
var _dragging_guard_id: int = -1
var _assignment_targets: Control
var _drawer_was_visible_before_drag: bool = false
var _dragging_squad_id: int = -1
var _squad_order_targets: Control
var _drawer_was_visible_before_squad_drag: bool = false
var _dock_refresh_queued: bool = false

func _ready() -> void:
	layer = 5
	flow = UIFlowCoordinatorScript.new()
	add_child(flow)
	_build_shell()
	_connect_game_signals()
	get_viewport().size_changed.connect(_apply_breakpoint)
	call_deferred("_connect_map")
	call_deferred("_refresh_all")

func _connect_game_signals() -> void:
	EventBus.hour_passed.connect(func(_hour: int): _refresh_status())
	EventBus.day_started.connect(func(day: int): _append_event("Начался день %d." % day, "info"); _refresh_all())
	EventBus.gold_changed.connect(func(_amount: int, _change: int): _refresh_status())
	EventBus.reputation_changed.connect(func(_amount: float, _change: float): _refresh_status())
	EventBus.phase_changed.connect(func(_phase: String): _refresh_status())
	EventBus.notification_requested.connect(_on_notification)
	EventBus.guard_leveled_up.connect(_on_guard_leveled_up)
	EventBus.crime_occurred.connect(func(_crime: CrimeEvent): _refresh_rail())
	EventBus.crime_resolved.connect(func(_crime: CrimeEvent, _result: CombatResult): _refresh_all())
	EventBus.combat_encounter_requested.connect(func(_encounter_id: int): _refresh_rail())
	EventBus.combat_resolved.connect(func(_encounter_id: int, _result: CombatResult): _refresh_all())
	InvestigationManager.investigation_opened.connect(func(_investigation: InvestigationData): _refresh_rail())
	InvestigationManager.investigation_updated.connect(func(_investigation: InvestigationData): _refresh_all())
	InvestigationManager.investigation_resolved.connect(func(_investigation: InvestigationData, _success: bool): _refresh_all())
	EventBus.squad_dispatched.connect(func(_squad: SquadData): _refresh_all())
	EventBus.squad_returned.connect(func(_squad: SquadData): _refresh_all())
	EventBus.guard_hired.connect(func(_guard: GuardData): _refresh_all())
	EventBus.guard_fired.connect(func(_guard: GuardData): _refresh_all())
	EventBus.guard_died.connect(func(_guard: GuardData): _refresh_all())
	SquadManager.membership_changed.connect(func(_guard_id: int, _previous_squad_id: int, _next_squad_id: int):
		if _dragging_guard_id < 0 and _dragging_squad_id < 0:
			_refresh_dock()
		if _dragging_guard_id < 0 and _dragging_squad_id < 0 and selected_kind != &"":
			_refresh_drawer()
	)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.new_game_requested.connect(_on_new_game_requested)

func _connect_map() -> void:
	var city_map := get_tree().root.find_child("CityMap", true, false)
	if city_map and city_map.has_signal("entity_selected"):
		city_map.entity_selected.connect(select_entity)
		city_map.selection_cleared.connect(clear_selection)
	var roster := get_tree().root.find_child("GuardRosterBar", true, false)
	if roster:
		roster.visible = false
	var management := get_tree().root.find_child("ManagementPanel", true, false)
	if management and management.has_signal("closed"):
		management.closed.connect(func(): flow.set_mode(UIFlowCoordinatorScript.Mode.MAP))
	var editor := get_tree().root.find_child("RouteEditor", true, false)
	if editor and editor.has_signal("editing_state_changed"):
		editor.editing_state_changed.connect(_on_route_editing_state_changed)
		editor.control_point_count_changed.connect(_on_route_control_point_count_changed)
	var modal_host := get_tree().root.find_child("ModalHost", true, false)
	if modal_host and modal_host.has_signal("opened"):
		modal_host.opened.connect(func(): flow.push_blocker(&"modal_host"))
		modal_host.closed.connect(func(): flow.pop_blocker(&"modal_host"))
	var dilemma := get_tree().root.find_child("DilemmaPopup", true, false)
	if dilemma and dilemma.has_signal("presentation_opened"):
		dilemma.presentation_opened.connect(_on_dilemma_presentation_opened)
		dilemma.presentation_closed.connect(_on_dilemma_presentation_closed)
	var combat_overlay := get_tree().root.find_child("CombatOverlay", true, false)
	if combat_overlay and combat_overlay.has_signal("presentation_opened"):
		combat_overlay.presentation_opened.connect(func(): flow.push_blocker(&"combat"))
		combat_overlay.presentation_closed.connect(func(): flow.pop_blocker(&"combat"))

func _build_shell() -> void:
	var top := get_node("TopBar") as PanelContainer
	var top_row := get_node("TopBar/Margin/Row") as HBoxContainer
	day_label = top_row.get_node("Day") as Label
	time_label = top_row.get_node("Time") as Label
	phase_label = top_row.get_node("Phase") as Label
	gold_label = top_row.get_node("Gold") as Label
	reputation_label = top_row.get_node("Reputation") as Label
	guard_count_label = top_row.get_node("GuardCount") as Label
	(top_row.get_node("Pause") as Button).pressed.connect(_pause_time)
	(top_row.get_node("SpeedNormal") as Button).pressed.connect(_play_normal)
	(top_row.get_node("SpeedFast") as Button).pressed.connect(_play_fast)
	(top_row.get_node("Save") as Button).pressed.connect(_show_save_dialog)
	(top_row.get_node("Load") as Button).pressed.connect(_show_load_dialog)
	(top_row.get_node("Management") as Button).pressed.connect(func(): open_management(&"garrison", -1))
	(top_row.get_node("Help") as Button).pressed.connect(_show_controls_help)
	top.add_theme_stylebox_override("panel", _panel_style(Color("151923"), 0))

	rail_panel = get_node("UrgentEventRail") as PanelContainer
	rail_title = get_node("UrgentEventRail/Box/Header/Title") as Label
	rail_toggle = get_node("UrgentEventRail/Box/Header/Toggle") as Button
	rail_body = get_node("UrgentEventRail/Box/Body") as VBoxContainer
	rail_toggle.pressed.connect(_toggle_rail)

	drawer_panel = get_node("ContextDrawer") as PanelContainer
	drawer_content = get_node("ContextDrawer/Scroll/Content") as VBoxContainer
	drawer_panel.add_theme_stylebox_override("panel", _panel_style(Color("1b202b"), 1))

	var last_panel := get_node("LastEventBar") as PanelContainer
	last_event_label = get_node("LastEventBar/Row/Text") as Label
	(last_panel.get_node("Row/Journal") as Button).pressed.connect(_show_journal)
	(last_panel.get_node("Row/Guards") as Button).pressed.connect(func(): _set_dock_mode(&"guards"))
	(last_panel.get_node("Row/Squads") as Button).pressed.connect(func(): _set_dock_mode(&"squads"))
	last_panel.add_theme_stylebox_override("panel", _panel_style(Color("121620"), 0))

	dock_panel = get_node("BottomDock") as PanelContainer
	dock_scroll = get_node("BottomDock/Box/DockRow/Scroll") as ScrollContainer
	dock_cards = get_node("BottomDock/Box/DockRow/Scroll/Cards") as HBoxContainer
	dock_previous_button = dock_panel.get_node("Box/DockRow/Previous") as Button
	dock_next_button = dock_panel.get_node("Box/DockRow/Next") as Button
	dock_previous_button.icon = ChevronLeftIcon
	dock_next_button.icon = ChevronRightIcon
	dock_previous_button.pressed.connect(_scroll_dock_by.bind(-1.0))
	dock_next_button.pressed.connect(_scroll_dock_by.bind(1.0))
	dock_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	dock_scroll.get_h_scroll_bar().value_changed.connect(func(_value: float): _update_dock_scroll_buttons())
	dock_panel.add_theme_stylebox_override("panel", _panel_style(Color("151923"), 1))
	notification_stack = get_node("NotificationStack") as VBoxContainer

	map_layers_panel = get_node("MapLayers") as PanelContainer
	map_layers_panel.add_theme_stylebox_override("panel", _panel_style(Color("151923"), 1))
	_connect_map_layer_button("Crimes", &"crimes")
	_connect_map_layer_button("Investigations", &"investigations")
	_connect_map_layer_button("Squads", &"squads")
	_connect_map_layer_button("Routes", &"routes")
	_connect_map_layer_button("Labels", &"labels")

	route_toolbar = get_node("RouteEditToolbar") as PanelContainer
	(route_toolbar.get_node("Row/Cancel") as Button).pressed.connect(func(): _route_editor_call("cancel_editing"))
	(route_toolbar.get_node("Row/Undo") as Button).pressed.connect(func(): _route_editor_call("undo_last_waypoint"))
	route_finish_button = route_toolbar.get_node("Row/Finish") as Button
	route_finish_button.pressed.connect(func(): _route_editor_call("finish_editing"))
	route_toolbar.add_theme_stylebox_override("panel", _panel_style(Color("202c38"), 1))

func _connect_map_layer_button(button_name: String, layer_name: StringName) -> void:
	var button := map_layers_panel.get_node("Row/%s" % button_name) as Button
	button.toggled.connect(_on_map_layer_toggled.bind(layer_name))

func _on_map_layer_toggled(visible: bool, layer_name: StringName) -> void:
	var city_map := get_tree().root.find_child("CityMap", true, false)
	if city_map and city_map.has_method("set_layer_visibility"):
		city_map.set_layer_visibility(layer_name, visible)

func _apply_breakpoint() -> void:
	_apply_breakpoint_for_size(get_viewport().get_visible_rect().size)

func _apply_breakpoint_for_size(viewport_size: Vector2) -> void:
	var was_compact := _compact
	_compact = viewport_size.x < 1280.0
	if _compact and not was_compact:
		_rail_expanded = false
	elif not _compact and was_compact:
		_rail_expanded = true
	var dock_height := COMPACT_DOCK_HEIGHT if _compact else DOCK_HEIGHT
	rail_panel.offset_bottom = -(LAST_EVENT_HEIGHT + dock_height)
	drawer_panel.offset_bottom = -(LAST_EVENT_HEIGHT + dock_height)
	drawer_panel.offset_left = -(COMPACT_DRAWER_WIDTH if _compact else DRAWER_WIDTH)
	dock_panel.offset_top = -dock_height
	phase_label.visible = not _compact
	guard_count_label.visible = not _compact
	var top_row := get_node("TopBar/Margin/Row") as HBoxContainer
	(top_row.get_node("Save") as Button).text = "СОХР." if _compact else "СОХРАНИТЬ"
	(top_row.get_node("Load") as Button).text = "ЗАГР." if _compact else "ЗАГРУЗИТЬ"
	(top_row.get_node("Management") as Button).text = "УПР." if _compact else "УПРАВЛЕНИЕ"
	var last_panel := get_node_or_null("LastEventBar") as Control
	if last_panel:
		last_panel.offset_top = -(LAST_EVENT_HEIGHT + dock_height)
		last_panel.offset_bottom = -dock_height
	if _compact and not _rail_expanded:
		rail_panel.offset_right = COMPACT_RAIL_WIDTH
	else:
		rail_panel.offset_right = EVENT_RAIL_WIDTH if not _compact else COMPACT_DRAWER_WIDTH
	if is_instance_valid(rail_title):
		rail_title.visible = not (_compact and not _rail_expanded)
	var rail_style := _panel_style(Color("171b25"), 1)
	if _compact and not _rail_expanded:
		rail_style.content_margin_left = 4
		rail_style.content_margin_right = 4
	rail_panel.add_theme_stylebox_override("panel", rail_style)
	_refresh_rail()

func _refresh_all() -> void:
	_apply_breakpoint()
	_refresh_status()
	_refresh_rail()
	if _dragging_guard_id < 0 and _dragging_squad_id < 0:
		_refresh_dock()
	if _dragging_guard_id < 0 and _dragging_squad_id < 0 and selected_kind != &"":
		_refresh_drawer()

func _refresh_status() -> void:
	if not is_instance_valid(day_label):
		return
	day_label.text = TimeManager.get_day_string()
	time_label.text = TimeManager.get_time_string()
	phase_label.text = _phase_name()
	gold_label.text = "ЗОЛОТО %d" % EconomyManager.gold
	reputation_label.text = "РЕПУТАЦИЯ %d%%" % roundi(ReputationManager.overall_reputation)
	guard_count_label.text = "СТРАЖА %d" % GuardManager.get_guard_count()

func _refresh_rail() -> void:
	if not is_instance_valid(rail_body):
		return
	for child in rail_body.get_children():
		child.queue_free()
	if _compact and not _rail_expanded:
		rail_toggle.text = "…"
		rail_toggle.tooltip_text = "Показать срочные события"
		return
	rail_toggle.text = "СВЕРНУТЬ" if not _compact else "СКРЫТЬ"
	rail_toggle.tooltip_text = ""
	var events: Array[Dictionary] = []
	for encounter: CombatEncounter in CombatManager.get_pending_encounters():
		events.append({
			"kind": &"combat",
			"id": encounter.id,
			"days": -1,
			"severity": 3,
			"title": "БОЕВАЯ ОПЕРАЦИЯ",
			"detail": String(encounter.snapshot.get("source_title", "Требуется приказ")),
		})
	for crime: CrimeEvent in CrimeManager.get_active_crimes():
		var days := 999 if crime.days_until_cold < 0 else crime.days_until_cold - crime.days_active
		events.append({"kind": &"crime", "id": crime.id, "days": days, "severity": crime.severity, "title": _crime_name(crime), "detail": _district_name(crime.district_id)})
	for investigation: InvestigationData in InvestigationManager.active_investigations:
		events.append({"kind": &"investigation", "id": investigation.investigation_id, "days": investigation.get_days_remaining(), "severity": 2, "title": investigation.title, "detail": "Улики: %d/%d" % [investigation.clues_found, investigation.clues_required]})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.days != b.days: return a.days < b.days
		if a.severity != b.severity: return a.severity > b.severity
		return str(a.id) < str(b.id)
	)
	var limit := events.size() if _rail_expanded else mini(5, events.size())
	for index in range(limit):
		var event: Dictionary = events[index]
		var text := "%s\n%s · %s" % [event.title, event.detail, _days_text(int(event.days))]
		var action := _open_combat.bind(int(event.id)) if event.kind == &"combat" else select_entity.bind(event.kind, event.id)
		var button := _button(text, action)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 46
		rail_body.add_child(button)
	if events.is_empty():
		rail_body.add_child(_label("Срочных событий нет.", 12, Color("9aa4b6")))
	elif not _rail_expanded:
		rail_body.add_child(_button("ВСЕ СОБЫТИЯ: %d" % events.size(), _toggle_rail))

func _refresh_dock() -> void:
	if _dock_refresh_queued:
		return
	_dock_refresh_queued = true
	call_deferred("_rebuild_dock")

func _rebuild_dock() -> void:
	_dock_refresh_queued = false
	if not is_instance_valid(dock_cards):
		return
	for child in dock_cards.get_children():
		child.free()
	dock_cards.custom_minimum_size.y = (COMPACT_DOCK_HEIGHT if _compact else DOCK_HEIGHT) - 14.0
	if dock_mode == &"guards":
		for guard: GuardData in GuardManager.get_alive_guards():
			var guard_card := _create_guard_dock_card(guard)
			dock_cards.add_child(guard_card)
			guard_card.name = "GuardCard_%d" % guard.id
		var recruit_card := _create_recruit_dock_card()
		dock_cards.add_child(recruit_card)
		recruit_card.name = "RecruitGuardCard"
	else:
		for squad: SquadData in SquadManager.get_all_squads():
			var card: Button = SquadDragCardScript.new()
			card.text = "%s\n%d бойца · %s" % [squad.squad_name, squad.get_size(), _squad_status(squad)]
			card.name = "SquadCard_%d" % squad.id
			card.set("squad_id", squad.id)
			card.set("drag_enabled", squad.can_deploy())
			card.custom_minimum_size = Vector2(190, 54)
			card.alignment = HORIZONTAL_ALIGNMENT_LEFT
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			card.tooltip_text = "Перетащите на задачу или маршрут" if squad.can_deploy() else _squad_unavailable_reason(squad)
			card.pressed.connect(select_entity.bind(&"squad", squad.id))
			card.connect("order_drag_started", _on_squad_drag_started)
			card.connect("order_drag_finished", _on_squad_drag_finished)
			dock_cards.add_child(card)
		var create_squad_card := _button("+\nСОЗДАТЬ ОТРЯД", _create_squad_from_dock)
		create_squad_card.name = "CreateSquadCard"
		create_squad_card.custom_minimum_size = Vector2(150, 54)
		create_squad_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dock_cards.add_child(create_squad_card)
	call_deferred("_update_dock_scroll_buttons")

func _scroll_dock_by(direction: float) -> void:
	if not is_instance_valid(dock_scroll):
		return
	var scroll_bar := dock_scroll.get_h_scroll_bar()
	scroll_bar.value = clampf(scroll_bar.value + direction * dock_scroll.size.x * 0.75, scroll_bar.min_value, scroll_bar.max_value)

func _update_dock_scroll_buttons() -> void:
	if not is_instance_valid(dock_scroll):
		return
	var scroll_bar := dock_scroll.get_h_scroll_bar()
	var has_overflow := scroll_bar.max_value > scroll_bar.min_value
	dock_previous_button.disabled = not has_overflow or is_zero_approx(scroll_bar.value - scroll_bar.min_value)
	dock_next_button.disabled = not has_overflow or is_equal_approx(scroll_bar.value, scroll_bar.max_value)

func _create_guard_dock_card(guard: GuardData) -> Button:
	var selected: bool = selected_kind == &"guard" and selected_id == guard.id
	var card: Button = GuardDragCardScript.new()
	card.name = "GuardCard_%d" % guard.id
	card.set("guard_id", guard.id)
	card.set("drag_enabled", SquadManager.can_begin_guard_assignment(guard.id))
	card.custom_minimum_size = Vector2(138, 68)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var assignment := "Свободен" if guard.squad_id < 0 else "Назначен в отряд #%d" % guard.squad_id
	card.tooltip_text = "%s\n%s · HP %d/%d · Мораль %d%% · Усталость %d%%\nЛКМ: сведения · ЭКИП.: снаряжение · перетащите: назначение" % [
		guard.guard_name,
		assignment,
		guard.current_hp,
		guard.max_hp,
		roundi(guard.morale),
		roundi(guard.fatigue * 100.0),
	]
	card.add_theme_stylebox_override("normal", _dock_card_style(selected, _guard_portrait_color(guard)))
	card.add_theme_stylebox_override("hover", _dock_card_style(true, _guard_portrait_color(guard).lightened(0.12)))
	card.add_theme_stylebox_override("pressed", _dock_card_style(true, Color("d3b46c")))
	card.pressed.connect(select_entity.bind(&"guard", guard.id))
	card.connect("assignment_drag_started", _on_guard_drag_started)
	card.connect("assignment_drag_finished", _on_guard_drag_finished)

	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(content)
	var name_label := _label(_guard_dock_name(guard.guard_name), 10, Color("f4f5f7"))
	name_label.anchor_right = 1.0
	name_label.offset_left = 4
	name_label.offset_top = 3
	name_label.offset_right = -50
	name_label.offset_bottom = 17
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(name_label)

	var portrait := PanelContainer.new()
	portrait.name = "PortraitSlot"
	portrait.anchor_left = 0.0
	portrait.anchor_right = 1.0
	portrait.anchor_top = 0.0
	portrait.anchor_bottom = 1.0
	portrait.offset_left = 5
	portrait.offset_top = 19
	portrait.offset_right = -5
	portrait.offset_bottom = -13
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait_style := _panel_style(_guard_portrait_color(guard), 1)
	portrait_style.corner_radius_top_left = 6
	portrait_style.corner_radius_top_right = 6
	portrait_style.corner_radius_bottom_left = 6
	portrait_style.corner_radius_bottom_right = 6
	portrait.add_theme_stylebox_override("panel", portrait_style)
	content.add_child(portrait)
	var portrait_content := Control.new()
	portrait_content.name = "PortraitContent"
	portrait_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.add_child(portrait_content)
	var initials := _label(_guard_initials(guard.guard_name), 16, Color("f4ecd3"))
	initials.set_anchors_preset(Control.PRESET_FULL_RECT)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_content.add_child(initials)

	var status_icon := TextureRect.new()
	status_icon.name = "AssignmentStatusIcon"
	status_icon.texture = GuardAvailableIcon if guard.squad_id < 0 else GuardAssignedIcon
	status_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	status_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	status_icon.anchor_left = 1.0
	status_icon.anchor_right = 1.0
	status_icon.anchor_top = 1.0
	status_icon.anchor_bottom = 1.0
	status_icon.offset_left = -15
	status_icon.offset_top = -15
	status_icon.offset_right = 1
	status_icon.offset_bottom = 1
	status_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_content.add_child(status_icon)

	var health_bar := ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.max_value = maxi(guard.max_hp, 1)
	health_bar.value = guard.current_hp
	health_bar.show_percentage = false
	health_bar.anchor_right = 1.0
	health_bar.anchor_top = 1.0
	health_bar.anchor_bottom = 1.0
	health_bar.offset_left = 5
	health_bar.offset_top = -9
	health_bar.offset_right = -5
	health_bar.offset_bottom = -3
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var health_background := StyleBoxFlat.new()
	health_background.bg_color = Color("301e27")
	var health_fill := StyleBoxFlat.new()
	health_fill.bg_color = Color("62b875") if guard.current_hp > guard.max_hp * 0.5 else Color("cf8557")
	health_bar.add_theme_stylebox_override("background", health_background)
	health_bar.add_theme_stylebox_override("fill", health_fill)
	content.add_child(health_bar)

	var equipment_button := Button.new()
	equipment_button.name = "EquipmentQuickAction"
	equipment_button.text = "ЭКИП."
	equipment_button.tooltip_text = "Открыть экипировку %s" % guard.guard_name
	equipment_button.anchor_left = 1.0
	equipment_button.anchor_right = 1.0
	equipment_button.offset_left = -48
	equipment_button.offset_top = 2
	equipment_button.offset_right = -4
	equipment_button.offset_bottom = 18
	equipment_button.focus_mode = Control.FOCUS_ALL
	equipment_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	equipment_button.add_theme_font_size_override("font_size", 8)
	equipment_button.pressed.connect(_open_guard_equipment.bind(guard.id))
	card.add_child(equipment_button)
	return card

func _on_guard_drag_started(guard_id: int) -> void:
	if not SquadManager.can_begin_guard_assignment(guard_id):
		return
	_dragging_guard_id = guard_id
	_drawer_was_visible_before_drag = drawer_panel.visible
	_show_assignment_targets(guard_id)

func _show_assignment_targets(guard_id: int) -> void:
	for child in drawer_content.get_children():
		child.queue_free()
	drawer_panel.visible = true
	var header := HBoxContainer.new()
	drawer_content.add_child(header)
	var title := _label("НАЗНАЧИТЬ В ОТРЯД", 16, Color("e4d3a1"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("ОТМЕНА", _finish_guard_assignment_drag.bind(guard_id)))
	drawer_content.add_child(HSeparator.new())
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard:
		var description := _label("Перетащите %s на доступный отряд или в резерв." % guard.guard_name, 12, Color("b9c2d2"))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		drawer_content.add_child(description)
	_assignment_targets = GuardAssignmentTargetsScript.new()
	_assignment_targets.name = "GuardAssignmentTargets"
	_assignment_targets.call("show_for_guard", guard_id)
	_assignment_targets.connect("assignment_applied", _on_guard_assignment_applied)
	_assignment_targets.connect("assignment_rejected", _on_guard_assignment_rejected)
	_assignment_targets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_content.add_child(_assignment_targets)

func _on_guard_assignment_applied(guard_id: int, previous_squad_id: int, next_squad_id: int) -> void:
	if guard_id != _dragging_guard_id:
		return
	var guard: GuardData = GuardManager.get_guard(guard_id)
	var guard_name := guard.guard_name if guard else "Стражник"
	var message := "%s оставлен в резерве." % guard_name
	if next_squad_id >= 0:
		var target_squad: SquadData = SquadManager.get_squad(next_squad_id)
		message = "%s назначен в %s." % [guard_name, target_squad.squad_name if target_squad else "отряд"]
	_append_event(message, "info")
	# Some platforms do not deliver DRAG_END to the source before the drop target
	# redraws. Finish explicitly so the stale pre-drop capacity list cannot remain.
	call_deferred("_finish_guard_assignment_drag", guard_id)

func _on_guard_assignment_rejected(guard_id: int, reason: String) -> void:
	if guard_id != _dragging_guard_id:
		return
	_append_event(reason, "danger")
	EventBus.notification_requested.emit(reason, "danger")
	_show_assignment_targets(guard_id)

func _on_guard_drag_finished(guard_id: int) -> void:
	# NOTIFICATION_DRAG_END is emitted while Godot still locks the drag source.
	# Rebuilding the dock synchronously here would free that locked card.
	call_deferred("_finish_guard_assignment_drag", guard_id)

func _finish_guard_assignment_drag(guard_id: int) -> void:
	if guard_id != _dragging_guard_id:
		return
	_dragging_guard_id = -1
	_assignment_targets = null
	if _drawer_was_visible_before_drag and selected_kind != &"":
		drawer_panel.visible = true
		_refresh_drawer()
	else:
		drawer_panel.visible = false
	_drawer_was_visible_before_drag = false
	_refresh_dock()

func _on_squad_drag_started(squad_id: int) -> void:
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if squad == null or not squad.can_deploy() or _dragging_guard_id >= 0:
		return
	_dragging_squad_id = squad_id
	_drawer_was_visible_before_squad_drag = drawer_panel.visible
	_show_squad_order_targets(squad_id)

func _show_squad_order_targets(squad_id: int) -> void:
	for child in drawer_content.get_children():
		child.queue_free()
	drawer_panel.visible = true
	var header := HBoxContainer.new()
	drawer_content.add_child(header)
	var title := _label("ОТПРАВИТЬ ОТРЯД", 16, Color("e4d3a1"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("ОТМЕНА", _finish_squad_order_drag.bind(squad_id)))
	drawer_content.add_child(HSeparator.new())
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if squad:
		var description := _label("Перетащите %s на преступление, расследование или маршрут." % squad.squad_name, 12, Color("b9c2d2"))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		drawer_content.add_child(description)
	_squad_order_targets = SquadOrderTargetsScript.new()
	_squad_order_targets.name = "SquadOrderTargets"
	_squad_order_targets.call("show_for_squad", squad_id)
	_squad_order_targets.connect("order_applied", _on_squad_order_applied)
	_squad_order_targets.connect("order_rejected", _on_squad_order_rejected)
	_squad_order_targets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_content.add_child(_squad_order_targets)

func _on_squad_order_applied(squad_id: int, target_kind: StringName, _target_id: int) -> void:
	if squad_id != _dragging_squad_id:
		return
	var target_name: String = {&"crime": "преступление", &"investigation": "расследование", &"route": "патрульный маршрут"}.get(target_kind, "задачу")
	_append_event("Отряд назначен на %s." % target_name, "success")
	call_deferred("_finish_squad_order_drag", squad_id)

func _on_squad_order_rejected(squad_id: int, reason: String) -> void:
	if squad_id != _dragging_squad_id:
		return
	_append_event(reason, "danger")
	EventBus.notification_requested.emit(reason, "danger")
	_show_squad_order_targets(squad_id)

func _on_squad_drag_finished(squad_id: int) -> void:
	call_deferred("_finish_squad_order_drag", squad_id)

func _finish_squad_order_drag(squad_id: int) -> void:
	if squad_id != _dragging_squad_id:
		return
	_dragging_squad_id = -1
	_squad_order_targets = null
	if _drawer_was_visible_before_squad_drag and selected_kind != &"":
		drawer_panel.visible = true
		_refresh_drawer()
	else:
		drawer_panel.visible = false
	_drawer_was_visible_before_squad_drag = false
	_refresh_dock()

func _create_recruit_dock_card() -> Button:
	var card := Button.new()
	card.name = "RecruitGuardCard"
	card.text = "+\nНАНЯТЬ"
	card.custom_minimum_size = Vector2(118, 68)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.tooltip_text = "Открыть список доступных рекрутов"
	card.add_theme_font_size_override("font_size", 12)
	card.add_theme_stylebox_override("normal", _dock_card_style(false, Color("bca75d")))
	card.add_theme_stylebox_override("hover", _dock_card_style(true, Color("dfc574")))
	card.pressed.connect(_show_recruitment)
	return card

func _create_squad_from_dock() -> void:
	var names := ["Альфа", "Бета", "Гамма", "Дельта", "Эпсилон", "Зета"]
	var squad_number := SquadManager.get_all_squads().size() + 1
	var squad := SquadManager.create_squad("Отряд %s" % names[(squad_number - 1) % names.size()])
	_append_event("Создан %s." % squad.squad_name, "success")
	_refresh_dock()
	select_entity(&"squad", squad.id)

func _dock_card_style(selected: bool, accent: Color) -> StyleBoxFlat:
	var style := _panel_style(Color("202837") if selected else Color("1b2230"), 1)
	style.border_color = accent if selected else Color("3b4a63")
	style.border_width_left = 2 if selected else 1
	style.border_width_right = 2 if selected else 1
	style.border_width_top = 2 if selected else 1
	style.border_width_bottom = 2 if selected else 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

func _guard_portrait_color(guard: GuardData) -> Color:
	match guard.background:
		"soldier": return Color("684f3a")
		"hunter": return Color("3d6652")
		"criminal": return Color("5b435d")
		"noble": return Color("5f5a8d")
	return Color("5d6b4a")

func _guard_initials(guard_name: String) -> String:
	var parts := guard_name.split(" ", false)
	var result := ""
	for part in parts:
		if not part.is_empty():
			result += part.left(1)
			if result.length() >= 2:
				break
	return result.to_upper()

func _guard_dock_name(guard_name: String) -> String:
	var parts := guard_name.split(" ", false)
	if parts.size() >= 2:
		return "%s. %s" % [parts[0].left(1), parts[parts.size() - 1]]
	return guard_name

func _show_recruitment() -> void:
	_open_modal("НАЙМ СТРАЖИ")
	var content := _modal.get_node("Panel/Content") as VBoxContainer
	var description := _label("Выберите кандидата. Стоимость найма — пять дневных жалований.", 12, Color("b9c2d2"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(description)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(controls)
	controls.add_child(_button("ОБНОВИТЬ РЕКРУТОВ", _refresh_recruitment_candidates))
	var scroll := ScrollContainer.new()
	scroll.name = "CandidatesScroll"
	scroll.custom_minimum_size.y = 250
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	var candidates := VBoxContainer.new()
	candidates.name = "RecruitCandidates"
	candidates.add_theme_constant_override("separation", 6)
	scroll.add_child(candidates)
	_populate_recruitment_candidates(candidates)

func _refresh_recruitment_candidates() -> void:
	var management := get_tree().root.find_child("ManagementPanel", true, false)
	if management and management.has_method("refresh_recruitment_candidates"):
		management.refresh_recruitment_candidates()
	var candidates := _modal.get_node_or_null("Panel/Content/CandidatesScroll/RecruitCandidates") as VBoxContainer if _modal else null
	if candidates:
		_populate_recruitment_candidates(candidates)

func _populate_recruitment_candidates(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()
	var management := get_tree().root.find_child("ManagementPanel", true, false)
	if management == null or not management.has_method("get_recruitment_candidates"):
		container.add_child(_label("Список рекрутов сейчас недоступен.", 12, Color("d99a9a")))
		return
	var candidates: Array = management.get_recruitment_candidates()
	if candidates.is_empty():
		container.add_child(_label("Нет доступных рекрутов.", 12, Color("b9c2d2")))
		return
	for candidate: GuardData in candidates:
		container.add_child(_create_recruitment_candidate_card(candidate))

func _create_recruitment_candidate_card(candidate: GuardData) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size.y = 58
	card.add_theme_stylebox_override("panel", _panel_style(Color("1c2830"), 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var portrait := PanelContainer.new()
	portrait.custom_minimum_size = Vector2(42, 42)
	portrait.add_theme_stylebox_override("panel", _panel_style(_guard_portrait_color(candidate), 1))
	row.add_child(portrait)
	var initials := _label(_guard_initials(candidate.guard_name), 14, Color("f4ecd3"))
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(initials)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(_label(candidate.guard_name, 13, Color("eef1f7")))
	info.add_child(_label("Сила %d · Восприятие %d · Выносливость %d" % [candidate.strength, candidate.perception, candidate.endurance], 11, Color("aebbd1")))
	info.add_child(_label("Жалование %d/день" % candidate.daily_wage, 11, Color("d1bc7a")))
	var cost := candidate.daily_wage * 5
	var hire := _button("НАНЯТЬ\n%d зол." % cost, _hire_recruitment_candidate.bind(candidate))
	hire.custom_minimum_size = Vector2(90, 42)
	hire.disabled = not EconomyManager.can_afford(cost)
	row.add_child(hire)
	return card

func _hire_recruitment_candidate(candidate: GuardData) -> void:
	var management := get_tree().root.find_child("ManagementPanel", true, false)
	if management == null or not management.has_method("hire_recruitment_candidate"):
		return
	if management.hire_recruitment_candidate(candidate):
		_refresh_status()
		_refresh_dock()
		var candidates := _modal.get_node_or_null("Panel/Content/CandidatesScroll/RecruitCandidates") as VBoxContainer if _modal else null
		if candidates:
			_populate_recruitment_candidates(candidates)

func select_entity(kind: StringName, entity_id: Variant) -> void:
	selected_kind = kind
	selected_id = entity_id
	_set_map_context_selection(kind, entity_id)
	# A dock card can be the source of this callback. Rebuilding it synchronously
	# would free the button while Godot still emits its `pressed` signal.
	call_deferred("_refresh_dock")
	drawer_panel.visible = true
	_refresh_drawer()
	_append_event("Выбрано: %s." % _kind_name(kind), "info")

func clear_selection() -> void:
	selected_kind = &""
	selected_id = -1
	_set_map_context_selection(&"", -1)
	_refresh_dock()
	if is_instance_valid(drawer_panel):
		drawer_panel.visible = false

func _set_map_context_selection(kind: StringName, entity_id: Variant) -> void:
	var city_map := get_tree().root.find_child("CityMap", true, false)
	if city_map == null:
		return
	if kind == &"" and city_map.has_method("clear_context_selection"):
		city_map.clear_context_selection()
	elif city_map.has_method("set_context_selection"):
		city_map.set_context_selection(kind, entity_id)

func _refresh_drawer() -> void:
	for child in drawer_content.get_children():
		child.queue_free()
	var header := HBoxContainer.new()
	drawer_content.add_child(header)
	var title := _label(_kind_name(selected_kind).to_upper(), 16, Color("e4d3a1"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("ЗАКРЫТЬ", clear_selection))
	drawer_content.add_child(HSeparator.new())
	match selected_kind:
		&"crime": _render_crime_drawer()
		&"investigation": _render_investigation_drawer()
		&"guard": _render_guard_drawer()
		&"squad": _render_squad_drawer()
		&"district": _render_district_drawer()
		&"building": _render_building_drawer()
		&"route": _render_route_drawer()
		_:
			clear_selection()

func _render_crime_drawer() -> void:
	var crime: CrimeEvent = CrimeManager.get_crime(int(selected_id))
	if crime == null:
		clear_selection()
		return
	_add_drawer_line("Событие", _crime_name(crime))
	_add_drawer_line("Район", _district_name(crime.district_id))
	_add_drawer_line("Тяжесть", _severity_name(crime.severity))
	_add_drawer_line("Угроза", str(roundi(crime.get_total_threat())))
	_add_drawer_line("Срок", _days_text(999 if crime.days_until_cold < 0 else crime.days_until_cold - crime.days_active))
	_add_drawer_line("Награда", "%d золота" % crime.reward_gold)
	drawer_content.add_child(_label("ДОСТУПНЫЕ ОТРЯДЫ", 12, Color("d8c391")))
	var assigned := SquadManager.get_squad(crime.responding_squad_id)
	if assigned:
		_add_drawer_line("Назначен", assigned.squad_name)
		return
	var squads := SquadManager.get_all_squads()
	if squads.is_empty():
		_add_drawer_empty_state("Сначала создайте отряд и добавьте в него бойцов.")
		drawer_content.add_child(_button("СОЗДАТЬ ОТРЯД", _create_squad_for_context))
		return
	for squad: SquadData in squads:
		var button := _button("ОТПРАВИТЬ: %s · сила %d" % [squad.squad_name, roundi(SquadManager.get_squad_combat_power(squad.id))], _assign_crime_squad.bind(crime.id, squad.id))
		button.disabled = not squad.can_deploy()
		button.tooltip_text = "Отряд готов к выезду" if squad.can_deploy() else _squad_unavailable_reason(squad)
		drawer_content.add_child(button)

func _render_investigation_drawer() -> void:
	var investigation: InvestigationData = InvestigationManager.get_investigation(int(selected_id))
	if investigation == null:
		clear_selection()
		return
	_add_drawer_line("Дело", investigation.title)
	_add_drawer_line("Район", investigation.district)
	_add_drawer_line("Улики", "%d/%d" % [investigation.clues_found, investigation.clues_required])
	_add_drawer_line("Срок", _days_text(investigation.get_days_remaining()))
	var assigned := SquadManager.get_squad(investigation.assigned_squad_id)
	if assigned:
		_add_drawer_line("Назначен", assigned.squad_name)
	else:
		var squads := SquadManager.get_all_squads()
		if squads.is_empty():
			_add_drawer_empty_state("Для расследования нужен сформированный отряд.")
			drawer_content.add_child(_button("СОЗДАТЬ ОТРЯД", _create_squad_for_context))
		for squad: SquadData in squads:
			var button := _button("НАЗНАЧИТЬ: %s" % squad.squad_name, _assign_investigation_squad.bind(investigation.investigation_id, squad.id))
			button.disabled = not squad.can_deploy()
			button.tooltip_text = "Отряд готов к расследованию" if squad.can_deploy() else _squad_unavailable_reason(squad)
			drawer_content.add_child(button)
	drawer_content.add_child(_button("ОТКРЫТЬ В РАЗВЕДКЕ", func(): open_management(&"intelligence", investigation.investigation_id, &"investigation")))

func _render_guard_drawer() -> void:
	var guard: GuardData = GuardManager.get_guard(int(selected_id))
	if guard == null:
		clear_selection()
		return
	_add_drawer_line("Имя", guard.guard_name)
	_add_drawer_line("Здоровье", "%d/%d" % [guard.current_hp, guard.max_hp])
	_add_drawer_line("Мораль", "%d%%" % roundi(guard.morale))
	_add_drawer_line("Усталость", "%d%%" % roundi(guard.fatigue * 100.0))
	var squad: SquadData = SquadManager.get_squad(guard.squad_id)
	_add_drawer_line("Назначение", squad.squad_name if squad else "Резерв")
	drawer_content.add_child(_label("ЭКИПИРОВКА", 12, Color("d8c391")))
	_add_equipment_slot_button("ОРУЖИЕ", guard.weapon, guard.id, &"weapon")
	_add_equipment_slot_button("ДОСПЕХ", guard.armor, guard.id, &"armor")
	_add_equipment_slot_button("АКСЕССУАР", guard.accessory, guard.id, &"accessory")
	if guard.skill_points > 0:
		drawer_content.add_child(_button("РАСПРЕДЕЛИТЬ ОЧКИ (%d)" % guard.skill_points, _show_level_up_for_guard.bind(guard.id)))
	drawer_content.add_child(_button("ОТКРЫТЬ В ГАРНИЗОНЕ", func(): open_management(&"garrison", guard.id, &"guard")))

func _render_squad_drawer() -> void:
	var squad: SquadData = SquadManager.get_squad(int(selected_id))
	if squad == null:
		clear_selection()
		return
	_add_drawer_line("Отряд", squad.squad_name)
	_add_drawer_line("Состав", "%d/%d" % [squad.get_size(), Constants.MAX_SQUAD_SIZE])
	_add_drawer_line("Статус", _squad_status(squad))
	_add_drawer_line("Боевая сила", str(roundi(SquadManager.get_squad_combat_power(squad.id))))
	var commander: GuardData = GuardManager.get_guard(squad.commander_id)
	_add_drawer_line("Командир", commander.guard_name if commander else "Не назначен")
	var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
	if route:
		_add_drawer_line("Маршрут", route.route_name)
	drawer_content.add_child(_label("СОСТАВ", 12, Color("d8c391")))
	if squad.member_ids.is_empty():
		_add_drawer_empty_state("Перетащите стражников из нижнего дока в этот отряд.")
	else:
		for member_id in squad.member_ids:
			var member: GuardData = GuardManager.get_guard(member_id)
			if member:
				_add_drawer_line(member.guard_name, "%d/%d HP" % [member.current_hp, member.max_hp])
	var pending_combat := _get_pending_combat_for_squad(squad.id)
	if pending_combat:
		drawer_content.add_child(_button("ОТКРЫТЬ БОЕВУЮ ОПЕРАЦИЮ", _open_combat.bind(pending_combat.id)))
	elif squad.current_status != SquadData.SquadStatus.IDLE:
		drawer_content.add_child(_button("ОТОЗВАТЬ ОТРЯД", func(): SquadManager.recall_squad(squad.id); _refresh_all()))
	elif squad.can_deploy():
		drawer_content.add_child(_label("НАЗНАЧИТЬ МАРШРУТ", 12, Color("d8c391")))
		var routes := RouteManager.get_all_routes()
		if routes.is_empty():
			_add_drawer_empty_state("Создайте патрульный маршрут в управлении.")
		for patrol_route: PatrolRoute in routes:
			drawer_content.add_child(_button("ПАТРУЛЬ: %s" % patrol_route.route_name, _assign_squad_to_route.bind(squad.id, patrol_route.id)))
	elif squad.get_size() < Constants.MIN_SQUAD_SIZE:
		_add_drawer_empty_state("Для выхода нужно минимум %d бойца." % Constants.MIN_SQUAD_SIZE)
	var latest_combat := _get_latest_combat_for_squad(squad.id)
	if latest_combat:
		drawer_content.add_child(_button("ПОСЛЕДНИЙ БОЕВОЙ РАПОРТ", _open_combat.bind(latest_combat.id)))
	drawer_content.add_child(_button("ОТКРЫТЬ В ГАРНИЗОНЕ", func(): open_management(&"garrison", squad.id, &"squad")))

func _render_district_drawer() -> void:
	var district: DistrictData = DistrictManager.get_district(int(selected_id))
	if district == null:
		clear_selection()
		return
	_add_drawer_line("Район", district.district_name)
	_add_drawer_line("Угроза", district.get_danger_level())
	var district_crimes: Array[CrimeEvent] = []
	for crime: CrimeEvent in CrimeManager.get_active_crimes():
		if crime.district_id == district.id:
			district_crimes.append(crime)
	var district_investigations: Array[InvestigationData] = []
	for investigation: InvestigationData in InvestigationManager.active_investigations:
		if investigation.district == district.district_name:
			district_investigations.append(investigation)
	_add_drawer_line("Активные события", str(district_crimes.size()))
	_add_drawer_line("Расследования", str(district_investigations.size()))
	if not district_crimes.is_empty() or not district_investigations.is_empty():
		drawer_content.add_child(_label("ТРЕБУЮТ ВНИМАНИЯ", 12, Color("d8c391")))
	for crime: CrimeEvent in district_crimes:
		var crime_button := _button("%s · угроза %d" % [_crime_name(crime), roundi(crime.get_total_threat())], select_entity.bind(&"crime", crime.id))
		crime_button.name = "DistrictCrime_%d" % crime.id
		crime_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		drawer_content.add_child(crime_button)
	for investigation: InvestigationData in district_investigations:
		var investigation_button := _button("%s · улики %d/%d" % [investigation.title, investigation.clues_found, investigation.clues_required], select_entity.bind(&"investigation", investigation.investigation_id))
		investigation_button.name = "DistrictInvestigation_%d" % investigation.investigation_id
		investigation_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		drawer_content.add_child(investigation_button)
	drawer_content.add_child(_button("ОТКРЫТЬ ГОРОД", func(): open_management(&"city", district.id, &"district")))

func _render_building_drawer() -> void:
	var building_layout = _find_building_layout(String(selected_id))
	if building_layout == null:
		clear_selection()
		return
	_add_drawer_line("Здание", building_layout.building_name)
	_add_drawer_line("Район", _district_name(building_layout.district_id))
	var building: BuildingData = BuildingManager.get_building(building_layout.building_id)
	if building:
		_add_drawer_line("Уровень", "%d/%d" % [building.level, building.max_level])
		_add_drawer_line("Состояние", "Улучшение" if building.is_upgrading else "Работает")
		if building.is_upgrading:
			_add_drawer_line("До завершения", "%d дн." % building.upgrade_days_left)
		elif building.can_upgrade():
			var cost := building.get_upgrade_cost()
			var upgrade_button := _button("УЛУЧШИТЬ ДО %d УР. · %d ЗОЛОТА" % [building.level + 1, cost], _request_building_upgrade.bind(building.id))
			upgrade_button.name = "UpgradeBuilding"
			upgrade_button.disabled = not EconomyManager.can_afford(cost)
			upgrade_button.tooltip_text = "Недостаточно золота" if upgrade_button.disabled else "Потребуется %d дн." % (building.level + 1)
			drawer_content.add_child(upgrade_button)
		else:
			_add_drawer_empty_state("Здание достигло максимального уровня.")
	drawer_content.add_child(_button("ОТКРЫТЬ ГОРОД", func(): open_management(&"city", building_layout.building_id, &"building")))

func _request_building_upgrade(building_id: String) -> void:
	var building: BuildingData = BuildingManager.get_building(building_id)
	if building == null or not building.can_upgrade():
		return
	var message := "Начать улучшение «%s» до %d уровня за %d золота?" % [building.building_name, building.level + 1, building.get_upgrade_cost()]
	_show_confirmation(message, _upgrade_building_from_drawer.bind(building_id))

func _upgrade_building_from_drawer(building_id: String) -> void:
	if BuildingManager.upgrade_building(building_id):
		_append_event("Начато улучшение здания.", "success")
		_refresh_all()
	else:
		_append_event("Улучшение здания сейчас недоступно.", "danger")

func _render_route_drawer() -> void:
	var route: PatrolRoute = RouteManager.get_route(int(selected_id))
	if route == null:
		clear_selection()
		return
	var point_count := route.node_ids.size() if not route.node_ids.is_empty() else route.waypoints.size()
	_add_drawer_line("Маршрут", route.route_name)
	_add_drawer_line("Точки", str(point_count))
	_add_drawer_line("Тип", "Кольцевой" if route.is_loop else "Линейный")
	drawer_content.add_child(_label("ОТРЯДЫ НА МАРШРУТЕ", 12, Color("d8c391")))
	var assigned_count := 0
	for squad: SquadData in SquadManager.get_all_squads():
		if squad.patrol_route_id == route.id and squad.assignment_type == SquadData.AssignmentType.PATROL:
			_add_drawer_line(squad.squad_name, _squad_status(squad))
			assigned_count += 1
	if assigned_count == 0:
		_add_drawer_empty_state("На маршруте пока нет патруля.")
	for squad: SquadData in SquadManager.get_all_squads():
		if not squad.can_deploy():
			continue
		drawer_content.add_child(_button("НАЗНАЧИТЬ: %s" % squad.squad_name, _assign_squad_to_route.bind(squad.id, route.id)))
	drawer_content.add_child(_button("ОТКРЫТЬ МАРШРУТЫ", func(): open_management(&"routes", route.id, &"route")))

func _find_building_layout(key: String):
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return null
	for building_layout in layout.building_layouts:
		var stable_key: String = building_layout.building_id if building_layout.building_id != "" else "%d:%s:%d:%d" % [
			building_layout.district_id,
			building_layout.building_name,
			roundi(building_layout.position.x),
			roundi(building_layout.position.y),
		]
		if stable_key == key:
			return building_layout
	return null

func _add_drawer_line(label_text: String, value_text: String) -> void:
	var row := HBoxContainer.new()
	drawer_content.add_child(row)
	var label := _label(label_text, 12, Color("9aa4b6"))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_label(value_text, 12))

func _add_drawer_empty_state(text: String) -> void:
	var label := _label(text, 12, Color("9aa4b6"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	drawer_content.add_child(label)

func _add_equipment_slot_button(label_text: String, equipment: EquipmentData, guard_id: int, slot_kind: StringName) -> void:
	var item_name := equipment.item_name if equipment else "Не экипировано"
	var button := _button("%s   %s" % [label_text, item_name], func(): open_management(&"equipment", guard_id, &"guard"))
	button.name = "EquipmentSlot_%s" % slot_kind
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = "Открыть выбор экипировки для этого стражника"
	drawer_content.add_child(button)

func _open_guard_equipment(guard_id: int) -> void:
	if GuardManager.get_guard(guard_id) == null:
		return
	open_management(&"equipment", guard_id, &"guard")

func _create_squad_for_context() -> void:
	var names := ["Альфа", "Бета", "Гамма", "Дельта", "Эпсилон", "Зета"]
	var squad_number := SquadManager.get_all_squads().size() + 1
	var squad := SquadManager.create_squad("Отряд %s" % names[(squad_number - 1) % names.size()])
	_append_event("Создан %s. Добавьте бойцов из нижнего дока." % squad.squad_name, "success")
	_set_dock_mode(&"squads")
	_refresh_drawer()

func _squad_unavailable_reason(squad: SquadData) -> String:
	if squad.current_status != SquadData.SquadStatus.IDLE:
		return "Отряд уже находится на задании"
	if squad.get_size() < Constants.MIN_SQUAD_SIZE:
		return "Нужно минимум %d бойца" % Constants.MIN_SQUAD_SIZE
	return "Отряд сейчас недоступен"

func _assign_crime_squad(crime_id: int, squad_id: int) -> void:
	if CrimeManager.assign_squad(crime_id, squad_id):
		_append_event("Отряд отправлен на преступление.", "success")
		_refresh_all()
	else:
		_append_event("Не удалось отправить отряд: проверьте его готовность и маршрут до цели.", "danger")

func _assign_investigation_squad(investigation_id: int, squad_id: int) -> void:
	if InvestigationManager.assign_squad(investigation_id, squad_id):
		_append_event("Отряд назначен на расследование.", "success")
		_refresh_all()
	else:
		_append_event("Не удалось назначить отряд на расследование.", "danger")

func _assign_squad_to_route(squad_id: int, route_id: int) -> void:
	if SquadManager.assign_patrol(squad_id, route_id):
		_append_event("Отряд вышел на патрульный маршрут.", "success")
		_refresh_all()
	else:
		_append_event("Не удалось назначить маршрут: отряд должен быть укомплектован и находиться в казарме.", "danger")

func open_management(section: StringName = &"garrison", entity_id: Variant = -1, entity_kind: StringName = &"") -> void:
	if flow.has_blocker():
		return
	var screen := get_tree().root.find_child("ManagementPanel", true, false)
	if screen and screen.has_method("open"):
		screen.open(section, entity_id, entity_kind)
		flow.set_mode(UIFlowCoordinatorScript.Mode.MANAGEMENT)

func _show_save_dialog() -> void:
	_show_slots("СОХРАНЕНИЕ", true)

func _show_load_dialog() -> void:
	_show_slots("ЗАГРУЗКА", false)

func _show_slots(title: String, saving: bool) -> void:
	_open_modal(title)
	var box := _modal.get_node("Panel/Content") as VBoxContainer
	for slot in [0, 1, 2, SaveManager.AUTO_SAVE_SLOT]:
		var info: Dictionary = SaveManager.get_save_info(slot)
		var slot_name := "Автосейв" if slot == SaveManager.AUTO_SAVE_SLOT else "Слот %d" % (slot + 1)
		var text := "%s · пусто" % slot_name if info.is_empty() else "%s · день %d · золото %d" % [slot_name, info.get("day", 0), info.get("gold", 0)]
		var row := HBoxContainer.new()
		box.add_child(row)
		var label := _label(text, 13)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if saving and slot != SaveManager.AUTO_SAVE_SLOT:
			row.add_child(_button("СОХРАНИТЬ", _request_save.bind(slot, not info.is_empty())))
		elif not saving and not info.is_empty():
			row.add_child(_button("ЗАГРУЗИТЬ", _request_load.bind(slot)))

func _request_save(slot: int, needs_confirmation: bool) -> void:
	if needs_confirmation:
		_show_confirmation("Перезаписать слот %d?" % (slot + 1), func(): SaveManager.save_game(slot); _close_modal())
	else:
		SaveManager.save_game(slot)
		_close_modal()

func _request_load(slot: int) -> void:
	_show_confirmation("Загрузить слот %d? Несохранённый прогресс будет потерян." % (slot + 1), func(): GameManager.load_saved_game(slot); _close_modal())

func _show_journal() -> void:
	_open_modal("ЖУРНАЛ СОБЫТИЙ")
	var box := _modal.get_node("Panel/Content") as VBoxContainer
	for entry in event_history:
		box.add_child(_label("[%s] %s" % [entry.time, entry.text], 12))

func _show_controls_help() -> void:
	_open_modal("УПРАВЛЕНИЕ")
	var box := _modal.get_node("Panel/Content") as VBoxContainer
	var shortcuts := [
		["Пробел", "Пауза / продолжить симуляцию"],
		["M", "Открыть управление городской стражей"],
		["Ctrl+S", "Открыть сохранение"],
		["Esc", "Закрыть окно, отменить перенос или очистить выбор"],
		["WASD / стрелки", "Перемещение по карте"],
		["Колесо мыши", "Масштаб карты"],
		["F1", "Показать эту справку"],
	]
	for shortcut: Array in shortcuts:
		_add_help_row(box, shortcut[0], shortcut[1])

func _add_help_row(box: VBoxContainer, shortcut: String, description: String) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var key_label := _label(shortcut, 12, Color("e4d3a1"))
	key_label.custom_minimum_size.x = 120
	row.add_child(key_label)
	var description_label := _label(description, 12, Color("c2c8d3"))
	description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(description_label)

func _open_modal(title: String) -> void:
	_close_modal()
	flow.push_blocker(&"modal")
	_modal = Control.new()
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal)
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.62)
	_modal.add_child(overlay)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.25
	panel.anchor_right = 0.75
	panel.anchor_top = 0.16
	panel.anchor_bottom = 0.84
	panel.add_theme_stylebox_override("panel", _panel_style(Color("202633"), 1))
	_modal.add_child(panel)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	content.add_child(_label(title, 18, Color("e4d3a1")))
	content.add_child(HSeparator.new())
	content.add_child(_button("ЗАКРЫТЬ", _close_modal))

func _show_confirmation(message: String, accept: Callable) -> void:
	var host := get_tree().root.find_child("ModalHost", true, false)
	if host and host.has_method("show_confirmation"):
		host.show_confirmation("ПОДТВЕРЖДЕНИЕ", message, accept)
		return
	_open_modal("ПОДТВЕРЖДЕНИЕ")
	var box := _modal.get_node("Panel/Content") as VBoxContainer
	box.add_child(_label(message, 14))
	box.add_child(_button("ПОДТВЕРДИТЬ", accept))

func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null
		flow.pop_blocker(&"modal")

func _append_event(text: String, type: String) -> void:
	event_history.append({"time": TimeManager.get_time_string(), "text": text, "type": type})
	if event_history.size() > 200:
		event_history.pop_front()
	if is_instance_valid(last_event_label):
		last_event_label.text = "Последнее: %s" % text

func _on_notification(text: String, type: String) -> void:
	_append_event(text, "danger" if type == "error" else type)
	_show_toast(text, "danger" if type == "error" else type)

func _show_toast(text: String, type: String = "info") -> void:
	if not is_instance_valid(notification_stack):
		return
	while notification_stack.get_child_count() >= 3:
		notification_stack.get_child(0).free()
	var toast := PanelContainer.new()
	toast.name = "Toast"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := Color("243041")
	var border := Color("6381a8")
	match type:
		"success":
			background = Color("1d382f")
			border = Color("62b98b")
		"danger", "error":
			background = Color("44242a")
			border = Color("dc6975")
		"warning":
			background = Color("443821")
			border = Color("d3ae58")
	var style := _panel_style(background, 1)
	style.border_color = border
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	toast.add_theme_stylebox_override("panel", style)
	var message := _label(text, 12)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.add_child(message)
	notification_stack.add_child(toast)
	toast.modulate.a = 0.0
	var tween := toast.create_tween()
	tween.tween_property(toast, "modulate:a", 1.0, 0.12)
	tween.tween_interval(3.2)
	tween.tween_property(toast, "modulate:a", 0.0, 0.25)
	tween.tween_callback(toast.queue_free)

func _on_guard_leveled_up(guard: GuardData) -> void:
	_append_event("%s достиг уровня %d." % [guard.guard_name, guard.level], "success")
	if guard.id not in _level_up_queue:
		_level_up_queue.append(guard.id)
	_try_show_next_level_up()

func _show_level_up_for_guard(guard_id: int) -> void:
	if guard_id not in _level_up_queue:
		_level_up_queue.push_front(guard_id)
	_try_show_next_level_up()

func _try_show_next_level_up() -> void:
	if _level_up_showing or _level_up_queue.is_empty() or flow.has_blocker():
		return
	if DilemmaManager.has_pending_dilemma():
		return
	var guard: GuardData = GuardManager.get_guard(_level_up_queue[0])
	if guard == null or guard.skill_points <= 0:
		_level_up_queue.pop_front()
		_try_show_next_level_up()
		return
	_level_up_showing = true
	flow.push_blocker(&"level_up")
	_level_up_overlay = Control.new()
	_level_up_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_up_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_level_up_overlay)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.58)
	_level_up_overlay.add_child(dim)
	var popup := LevelUpPopup.new()
	popup.anchor_left = 0.5
	popup.anchor_right = 0.5
	popup.anchor_top = 0.5
	popup.anchor_bottom = 0.5
	popup.offset_left = -175
	popup.offset_right = 175
	popup.offset_top = -200
	popup.offset_bottom = 200
	_level_up_overlay.add_child(popup)
	popup.setup(guard)
	popup.skill_points_distributed.connect(func(_updated_guard: GuardData): _finish_level_up(true))
	popup.distribution_deferred.connect(func(_guard_id: int): _finish_level_up(false))

func _finish_level_up(completed: bool) -> void:
	if _level_up_overlay:
		_level_up_overlay.queue_free()
		_level_up_overlay = null
	_level_up_showing = false
	flow.pop_blocker(&"level_up")
	if completed and not _level_up_queue.is_empty():
		_level_up_queue.pop_front()
	if completed:
		call_deferred("_try_show_next_level_up")

func _on_game_loaded(slot: int) -> void:
	flow.reset_to_map_after_load()
	_cancel_guard_assignment_drag()
	_cancel_squad_order_drag()
	clear_selection()
	_close_modal()
	event_history.clear()
	_clear_level_up_queue()
	_append_event("Загружен слот %d." % (slot + 1), "info")
	_refresh_all()

func _on_new_game_requested() -> void:
	flow.reset_to_map_after_load()
	_cancel_guard_assignment_drag()
	_cancel_squad_order_drag()
	clear_selection()
	_close_modal()
	event_history.clear()
	_clear_level_up_queue()

func _clear_level_up_queue() -> void:
	_level_up_queue.clear()
	if _level_up_overlay:
		_level_up_overlay.queue_free()
		_level_up_overlay = null
	if _level_up_showing:
		_level_up_showing = false
		flow.pop_blocker(&"level_up")

func _cancel_guard_assignment_drag() -> void:
	if _dragging_guard_id < 0:
		return
	var guard_id := _dragging_guard_id
	get_viewport().gui_cancel_drag()
	call_deferred("_finish_guard_assignment_drag", guard_id)

func _cancel_squad_order_drag() -> void:
	if _dragging_squad_id < 0:
		return
	var squad_id := _dragging_squad_id
	get_viewport().gui_cancel_drag()
	call_deferred("_finish_squad_order_drag", squad_id)

func _toggle_rail() -> void:
	_rail_expanded = not _rail_expanded
	_apply_breakpoint()

func _set_dock_mode(next_mode: StringName) -> void:
	dock_mode = next_mode
	_refresh_dock()

func _on_route_editing_state_changed(active: bool) -> void:
	route_toolbar.visible = active
	map_layers_panel.visible = not active
	flow.set_mode(UIFlowCoordinatorScript.Mode.ROUTE_EDIT if active else UIFlowCoordinatorScript.Mode.MAP)

func _on_dilemma_presentation_opened() -> void:
	flow.push_passive_blocker(&"dilemma")

func _on_dilemma_presentation_closed() -> void:
	flow.pop_passive_blocker(&"dilemma")
	call_deferred("_try_show_next_level_up")

func _on_route_control_point_count_changed(count: int) -> void:
	if route_finish_button:
		route_finish_button.disabled = count < 2

func _route_editor_call(method_name: String) -> void:
	var editor := get_tree().root.find_child("RouteEditor", true, false)
	if editor and editor.has_method(method_name):
		editor.call(method_name)

func _open_combat(encounter_id: int) -> void:
	var overlay := get_tree().root.find_child("CombatOverlay", true, false)
	if overlay and overlay.has_method("open_encounter"):
		overlay.open_encounter(encounter_id)

func _get_pending_combat_for_squad(squad_id: int) -> CombatEncounter:
	for encounter: CombatEncounter in CombatManager.get_pending_encounters():
		if encounter.squad_id == squad_id:
			return encounter
	return null

func _get_latest_combat_for_squad(squad_id: int) -> CombatEncounter:
	var recent := CombatManager.get_recent_encounters()
	recent.reverse()
	for encounter: CombatEncounter in recent:
		if encounter.squad_id == squad_id:
			return encounter
	return null

func _pause_time() -> void:
	TimeManager.pause_time()
	_append_event("Симуляция остановлена.", "info")

func _play_normal() -> void:
	if CombatManager.has_pending_mandatory():
		CombatManager.request_pending_presentation()
		return
	TimeManager.set_speed(1.0)
	TimeManager.resume_time()

func _play_fast() -> void:
	if CombatManager.has_pending_mandatory():
		CombatManager.request_pending_presentation()
		return
	TimeManager.set_speed(3.0)
	TimeManager.resume_time()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var modal_host := get_tree().root.find_child("ModalHost", true, false)
	if modal_host and modal_host.has_method("is_open") and modal_host.is_open():
		return
	var dilemma := get_tree().root.find_child("DilemmaPopup", true, false)
	if dilemma and dilemma.visible:
		return
	var day_report := get_tree().root.find_child("DayReport", true, false)
	if day_report and day_report.visible:
		return
	var combat_overlay := get_tree().root.find_child("CombatOverlay", true, false)
	if combat_overlay and combat_overlay.has_method("is_open") and combat_overlay.is_open():
		return
	if _level_up_overlay:
		return
	if event.keycode == KEY_ESCAPE:
		if _dragging_guard_id >= 0:
			_cancel_guard_assignment_drag()
		elif _dragging_squad_id >= 0:
			_cancel_squad_order_drag()
		elif _modal:
			_close_modal()
		elif selected_kind != &"":
			clear_selection()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_S and event.ctrl_pressed:
		_show_save_dialog()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_M:
		open_management(&"garrison", -1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F1:
		_show_controls_help()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_SPACE and flow.mode == UIFlowCoordinatorScript.Mode.MAP and not flow.has_blocker():
		if TimeManager.is_paused:
			_play_normal()
		else:
			_pause_time()
		get_viewport().set_input_as_handled()

func _panel_style(color: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("3b4558")
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style

func _label(text: String, size: int = 14, color: Color = Color("e6e9ef")) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", maxi(size, 12))
	result.add_theme_color_override("font_color", color)
	return result

func _button(text: String, callback: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 36
	result.add_theme_font_size_override("font_size", 12)
	result.pressed.connect(callback)
	return result

func _phase_name() -> String:
	match TimeManager.current_phase:
		TimeManager.Phase.MORNING: return "ПЛАНИРОВАНИЕ"
		TimeManager.Phase.DAY: return "ДЕНЬ"
		TimeManager.Phase.EVENING: return "ВЕЧЕР"
		TimeManager.Phase.NIGHT: return "НОЧЬ"
	return "ПЛАНИРОВАНИЕ"

func _crime_name(crime: CrimeEvent) -> String:
	var names := {CrimeEvent.CrimeType.THEFT: "Кража", CrimeEvent.CrimeType.BRAWL: "Драка", CrimeEvent.CrimeType.ROBBERY: "Ограбление", CrimeEvent.CrimeType.MURDER: "Убийство", CrimeEvent.CrimeType.KIDNAPPING: "Похищение", CrimeEvent.CrimeType.SMUGGLING: "Контрабанда", CrimeEvent.CrimeType.CONSPIRACY: "Заговор"}
	return names.get(crime.crime_type, "Преступление")

func _district_name(district_id: int) -> String:
	var district: DistrictData = DistrictManager.get_district(district_id)
	return district.district_name if district else "Неизвестный район"

func _severity_name(severity: int) -> String:
	return ["Низкая", "Средняя", "Высокая"][clampi(severity, 0, 2)]

func _days_text(days: int) -> String:
	if days < 0:
		return "Требуется сейчас"
	return "Без срока" if days >= 999 else "Осталось: %d дн." % maxi(days, 0)

func _squad_status(squad: SquadData) -> String:
	match squad.current_status:
		SquadData.SquadStatus.IDLE: return "Свободен"
		SquadData.SquadStatus.EN_ROUTE: return "В пути"
		SquadData.SquadStatus.ON_DUTY: return "На службе"
		SquadData.SquadStatus.IN_COMBAT: return "В бою"
		SquadData.SquadStatus.RETURNING: return "Возвращается"
	return "Неизвестно"

func _kind_name(kind: StringName) -> String:
	var names := {&"crime": "Преступление", &"investigation": "Расследование", &"district": "Район", &"building": "Здание", &"guard": "Стражник", &"squad": "Отряд", &"route": "Маршрут"}
	return names.get(kind, "Объект")
