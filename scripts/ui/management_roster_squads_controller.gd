extends RefCounted
## Category controller for guards, squads, recruiting, and equipment.

const DETAILS_ICON_PATH := "res://assets/icons/ui/details.svg"
const DISBAND_ICON_PATH := "res://assets/icons/ui/disband.svg"
const GuardDragPanelScript := preload("res://scripts/ui/guard_drag_panel.gd")
const GuardAssignmentTargetsScript := preload("res://scripts/ui/guard_assignment_targets.gd")

var _panel: Node
var _dragging_guard_id: int = -1
var _detail_was_visible_before_drag: bool = false
var _detail_guard_before_drag: int = -1
var _detail_squad_before_drag: int = -1
var _guard_search_query: String = ""
var _guard_filter: int = 0
var _guard_sort: int = 0

var guards_tab:
	get:
		return _panel.get("guards_tab")

var squads_tab:
	get:
		return _panel.get("squads_tab")

var hire_tab:
	get:
		return _panel.get("hire_tab")

var shop_tab:
	get:
		return _panel.get("shop_tab")

var detail_panel:
	get:
		return _panel.get("detail_panel")

var detail_content:
	get:
		return _panel.get("detail_content")

var selected_guard_id:
	get:
		return _panel.get("selected_guard_id")
	set(value):
		_panel.set("selected_guard_id", value)

var selected_squad_id:
	get:
		return _panel.get("selected_squad_id")
	set(value):
		_panel.set("selected_squad_id", value)

var hire_candidates:
	get:
		return _panel.get("hire_candidates")

func _init(panel: Node) -> void:
	_panel = panel

func reset_transient_state() -> void:
	_dragging_guard_id = -1
	_detail_was_visible_before_drag = false
	_detail_guard_before_drag = -1
	_detail_squad_before_drag = -1

func is_guard_assignment_dragging() -> bool:
	return _dragging_guard_id >= 0

func cancel_guard_assignment_drag() -> void:
	if _dragging_guard_id < 0:
		return
	var guard_id := _dragging_guard_id
	_get_tree().root.get_viewport().gui_cancel_drag()
	call_deferred("_finish_guard_assignment_drag", guard_id)

func refresh(subtab: int) -> void:
	match subtab:
		0:
			_refresh_guards_list()
		1:
			_refresh_squads_list()
		2:
			_refresh_routes_list()
		3:
			_refresh_training_list()
		4:
			_refresh_hire_list()
		5:
			_refresh_shop()

func _refresh_active_tab() -> void:
	_panel.call("_refresh_active_tab")

func _refresh_all() -> void:
	_panel.call("_refresh_all")

func _refresh_guard_roster_bar() -> void:
	_panel.call("_refresh_guard_roster_bar")

func _add_detail_line(label_text: String, value_text: String) -> void:
	_panel.call("_add_detail_line", label_text, value_text)

func _add_detail_separator() -> void:
	_panel.call("_add_detail_separator")

func _translate_squad_status(status: SquadData.SquadStatus) -> String:
	return str(_panel.call("_translate_squad_status", status))

func _translate_guard_status(status: GuardData.Status) -> String:
	return str(_panel.call("_translate_guard_status", status))

func _get_tree() -> SceneTree:
	return _panel.get_tree()

func _connect_route_editor_refresh(editor: Node) -> void:
	var refresh_callback := Callable(_panel, "_refresh_active_tab")
	if not editor.editor_closed.is_connected(refresh_callback):
		editor.editor_closed.connect(refresh_callback)

# ====================== GUARDS TAB ======================

func _refresh_guards_list() -> void:
	for child in guards_tab.get_children():
		child.free()
	_add_guard_roster_tools()
	var cards := VBoxContainer.new()
	cards.name = "GuardCards"
	cards.add_theme_constant_override("separation", 4)
	guards_tab.add_child(cards)
	_populate_guard_cards(cards)

func _populate_guard_cards(cards: VBoxContainer) -> void:
	for child in cards.get_children():
		child.free()
	var guards: Array[GuardData] = []
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.is_alive() and _guard_matches_roster_tools(guard):
			guards.append(guard)
	_sort_guards(guards)
	if guards.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет стражников по выбранным условиям"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		cards.add_child(empty_label)
		return

	for guard: GuardData in guards:
		var card := _create_guard_card(guard)
		cards.add_child(card)

func _add_guard_roster_tools() -> void:
	var tools := HBoxContainer.new()
	tools.name = "RosterTools"
	tools.add_theme_constant_override("separation", 6)
	guards_tab.add_child(tools)

	var search := LineEdit.new()
	search.name = "GuardSearch"
	search.placeholder_text = "Поиск по имени"
	search.text = _guard_search_query
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size = Vector2(180, 36)
	search.text_changed.connect(_on_guard_search_changed)
	tools.add_child(search)

	var filter := OptionButton.new()
	filter.name = "GuardFilter"
	filter.tooltip_text = "Фильтр состава"
	filter.add_item("Все")
	filter.add_item("Свободные")
	filter.add_item("В отрядах")
	filter.add_item("Требуют внимания")
	filter.selected = _guard_filter
	filter.item_selected.connect(_on_guard_filter_changed)
	tools.add_child(filter)

	var sort := OptionButton.new()
	sort.name = "GuardSort"
	sort.tooltip_text = "Сортировка состава"
	sort.add_item("По имени")
	sort.add_item("По уровню")
	sort.add_item("По готовности")
	sort.selected = _guard_sort
	sort.item_selected.connect(_on_guard_sort_changed)
	tools.add_child(sort)

func _on_guard_search_changed(query: String) -> void:
	_guard_search_query = query.strip_edges().to_lower()
	_refresh_guard_cards()

func _on_guard_filter_changed(filter_index: int) -> void:
	_guard_filter = filter_index
	_refresh_guard_cards()

func _on_guard_sort_changed(sort_index: int) -> void:
	_guard_sort = sort_index
	_refresh_guard_cards()

func _refresh_guard_cards() -> void:
	var cards := guards_tab.get_node_or_null("GuardCards") as VBoxContainer
	if cards:
		_populate_guard_cards(cards)

func _guard_matches_roster_tools(guard: GuardData) -> bool:
	if not _guard_search_query.is_empty() and not guard.guard_name.to_lower().contains(_guard_search_query):
		return false
	match _guard_filter:
		1:
			return guard.squad_id < 0
		2:
			return guard.squad_id >= 0
		3:
			return guard.current_hp < guard.max_hp or guard.fatigue >= 0.65 or guard.morale <= 35.0
	return true

func _sort_guards(guards: Array[GuardData]) -> void:
	match _guard_sort:
		1:
			guards.sort_custom(func(a: GuardData, b: GuardData) -> bool: return a.level > b.level)
		2:
			guards.sort_custom(func(a: GuardData, b: GuardData) -> bool: return _guard_readiness(a) > _guard_readiness(b))
		_:
			guards.sort_custom(func(a: GuardData, b: GuardData) -> bool: return a.guard_name.naturalnocasecmp_to(b.guard_name) < 0)

func _guard_readiness(guard: GuardData) -> float:
	var health: float = float(guard.current_hp) / float(maxi(1, guard.max_hp))
	return health * 0.6 + (1.0 - guard.fatigue) * 0.25 + clampf(guard.morale / 100.0, 0.0, 1.0) * 0.15

func _create_guard_card(guard: GuardData) -> PanelContainer:
	var card: PanelContainer = GuardDragPanelScript.new()
	card.set("guard_id", guard.id)
	card.set("drag_enabled", SquadManager.can_begin_guard_assignment(guard.id))
	card.connect("assignment_drag_started", _on_guard_drag_started)
	card.connect("assignment_drag_finished", _on_guard_drag_finished)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.18, 0.18, 0.24, 0.8)
	card_style.corner_radius_top_left = 4
	card_style.corner_radius_top_right = 4
	card_style.corner_radius_bottom_left = 4
	card_style.corner_radius_bottom_right = 4
	card_style.content_margin_left = 8
	card_style.content_margin_right = 8
	card_style.content_margin_top = 6
	card_style.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	card.add_child(hbox)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info_vbox)

	# Name + status
	var name_label := Label.new()
	name_label.text = "%s · ур. %d" % [guard.guard_name, guard.level]
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	info_vbox.add_child(name_label)
	var status_label := Label.new()
	status_label.text = "%s · мораль: %s" % [_translate_guard_status(guard.status), _guard_morale_label(guard.morale)]
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84))
	info_vbox.add_child(status_label)

	# Condition (HP and Fatigue)
	var cond_label := Label.new()
	var hp_percent = float(guard.current_hp) / float(max(1, guard.max_hp))
	var fatigue_percent = guard.fatigue

	cond_label.text = "Здоровье %d/%d · усталость %d%%" % [guard.current_hp, guard.max_hp, int(fatigue_percent * 100)]
	cond_label.add_theme_font_size_override("font_size", 11)
	if hp_percent < 0.3 or fatigue_percent > 0.8:
		cond_label.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
	else:
		cond_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
	info_vbox.add_child(cond_label)

	# Stats
	var stats_label := Label.new()
	stats_label.text = "Сила %d · внимание %d · стойкость %d · %d зол./д." % [guard.strength, guard.perception, guard.endurance, guard.daily_wage]
	stats_label.add_theme_font_size_override("font_size", 11)
	stats_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	info_vbox.add_child(stats_label)

	# Assignment
	var assign_label := Label.new()
	if guard.squad_id >= 0:
		var squad: SquadData = SquadManager.get_squad(guard.squad_id)
		assign_label.text = "Отряд: " + (squad.squad_name if squad else "не найден")
		assign_label.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
	else:
		assign_label.text = "Назначение: резерв"
		assign_label.add_theme_color_override("font_color", Color(0.8, 0.7, 0.4))
	assign_label.add_theme_font_size_override("font_size", 11)
	info_vbox.add_child(assign_label)

	# Detail button
	var btn := Button.new()
	btn.icon = load(DETAILS_ICON_PATH)
	btn.tooltip_text = "Открыть карточку стражника"
	btn.custom_minimum_size = Vector2(36, 36)
	btn.pressed.connect(_show_guard_detail.bind(guard.id))
	hbox.add_child(btn)

	return card

func _guard_morale_label(morale: float) -> String:
	if morale > 70.0:
		return "высокая"
	if morale > 40.0:
		return "стабильная"
	if morale > 15.0:
		return "низкая"
	return "критическая"

func _on_guard_drag_started(guard_id: int) -> void:
	if not SquadManager.can_begin_guard_assignment(guard_id):
		return
	_dragging_guard_id = guard_id
	_detail_was_visible_before_drag = detail_panel.visible
	_detail_guard_before_drag = selected_guard_id
	_detail_squad_before_drag = selected_squad_id
	_show_assignment_targets(guard_id)

func _show_assignment_targets(guard_id: int) -> void:
	for child in detail_content.get_children():
		child.queue_free()
	detail_panel.visible = true
	var header := Label.new()
	header.text = "НАЗНАЧИТЬ В ОТРЯД"
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color("e4d3a1"))
	detail_content.add_child(header)
	var guard: GuardData = GuardManager.get_guard(guard_id)
	var description := Label.new()
	description.text = "Перетащите %s на доступный отряд или в резерв." % (guard.guard_name if guard else "стражника")
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 12)
	description.add_theme_color_override("font_color", Color("b9c2d2"))
	detail_content.add_child(description)
	var cancel := Button.new()
	cancel.text = "ОТМЕНА"
	cancel.custom_minimum_size.y = 36
	cancel.pressed.connect(_finish_guard_assignment_drag.bind(guard_id))
	detail_content.add_child(cancel)
	var targets: Control = GuardAssignmentTargetsScript.new()
	targets.name = "GuardAssignmentTargets"
	targets.call("show_for_guard", guard_id)
	targets.connect("assignment_applied", _on_guard_assignment_applied)
	targets.connect("assignment_rejected", _on_guard_assignment_rejected)
	detail_content.add_child(targets)

func _on_guard_assignment_applied(guard_id: int, _previous_squad_id: int, _next_squad_id: int) -> void:
	if guard_id != _dragging_guard_id:
		return
	# Drop signals run while the source Control is locked by the GUI drag loop.
	# Defer list rebuilding and detail restoration until that loop unwinds.
	call_deferred("_complete_guard_assignment", guard_id)

func _complete_guard_assignment(guard_id: int) -> void:
	if guard_id != _dragging_guard_id:
		return
	_refresh_active_tab()
	_refresh_guard_roster_bar()
	_finish_guard_assignment_drag(guard_id)

func _on_guard_assignment_rejected(guard_id: int, reason: String) -> void:
	if guard_id != _dragging_guard_id:
		return
	EventBus.notification_requested.emit(reason, "danger")
	_show_assignment_targets(guard_id)

func _on_guard_drag_finished(guard_id: int) -> void:
	call_deferred("_finish_guard_assignment_drag", guard_id)

func _finish_guard_assignment_drag(guard_id: int) -> void:
	if guard_id != _dragging_guard_id:
		return
	_dragging_guard_id = -1
	if _detail_was_visible_before_drag:
		if _detail_guard_before_drag >= 0 and GuardManager.get_guard(_detail_guard_before_drag):
			_show_guard_detail(_detail_guard_before_drag)
		elif _detail_squad_before_drag >= 0 and SquadManager.get_squad(_detail_squad_before_drag):
			_show_squad_detail(_detail_squad_before_drag)
		else:
			detail_panel.visible = false
	else:
		detail_panel.visible = false
	_detail_was_visible_before_drag = false
	_detail_guard_before_drag = -1
	_detail_squad_before_drag = -1

# ====================== SQUADS TAB ======================

func _refresh_squads_list() -> void:
	for child in squads_tab.get_children():
		child.queue_free()

	# "New Squad" button
	var new_btn := Button.new()
	new_btn.text = "➕ Новый отряд"
	new_btn.pressed.connect(_create_new_squad)
	squads_tab.add_child(new_btn)

	var squads := SquadManager.get_all_squads()
	if squads.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет отрядов"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		squads_tab.add_child(empty_label)
		return

	for squad: SquadData in squads:
		var card := _create_squad_card(squad)
		squads_tab.add_child(card)

func _refresh_routes_list() -> void:
	for child in squads_tab.get_children():
		child.queue_free()

	var route_btn := Button.new()
	route_btn.text = "НОВЫЙ МАРШРУТ"
	route_btn.custom_minimum_size.y = 36
	route_btn.pressed.connect(_start_route_editor)
	squads_tab.add_child(route_btn)

	var routes := RouteManager.get_all_routes()
	if routes.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет патрульных маршрутов"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		squads_tab.add_child(empty_label)
		return

	for route: PatrolRoute in routes:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		squads_tab.add_child(row)
		var point_count := route.node_ids.size() if not route.node_ids.is_empty() else route.waypoints.size()
		var label := Label.new()
		label.text = "%s · %d узлов" % [route.route_name, point_count]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
		var delete_button := Button.new()
		delete_button.text = "УДАЛИТЬ"
		delete_button.custom_minimum_size = Vector2(92, 36)
		delete_button.pressed.connect(_delete_route.bind(route.id))
		row.add_child(delete_button)

func _refresh_training_list() -> void:
	for child in guards_tab.get_children():
		child.queue_free()

	var active_header := Label.new()
	active_header.text = "АКТИВНОЕ ОБУЧЕНИЕ"
	active_header.add_theme_font_size_override("font_size", 13)
	active_header.add_theme_color_override("font_color", Color.GOLD)
	guards_tab.add_child(active_header)
	if TrainingSystem.training_slots.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Активных тренировок нет"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		guards_tab.add_child(empty_label)
	else:
		for raw_guard_id in TrainingSystem.training_slots:
			var guard: GuardData = GuardManager.get_guard(int(raw_guard_id))
			var slot: Dictionary = TrainingSystem.training_slots[raw_guard_id]
			if guard == null:
				continue
			var row := Label.new()
			row.text = "%s · %s · осталось %d ч." % [guard.guard_name, slot.get("skill", "навык"), slot.get("hours_remaining", 0)]
			row.add_theme_font_size_override("font_size", 12)
			guards_tab.add_child(row)

	guards_tab.add_child(HSeparator.new())
	var available_header := Label.new()
	available_header.text = "ДОСТУПНЫЕ СТРАЖНИКИ"
	available_header.add_theme_font_size_override("font_size", 13)
	available_header.add_theme_color_override("font_color", Color(0.72, 0.8, 0.92))
	guards_tab.add_child(available_header)
	for guard: GuardData in GuardManager.get_alive_guards():
		if guard.status != GuardData.Status.HEALTHY or TrainingSystem.training_slots.has(guard.id):
			continue
		var row := HBoxContainer.new()
		guards_tab.add_child(row)
		var label := Label.new()
		label.text = guard.guard_name
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := Button.new()
		button.text = "ОБУЧАТЬ"
		button.custom_minimum_size = Vector2(90, 36)
		button.pressed.connect(_show_training_popup.bind(guard.id))
		row.add_child(button)

func _create_squad_card(squad: SquadData) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.16, 0.18, 0.24, 0.8)
	card_style.corner_radius_top_left = 4
	card_style.corner_radius_top_right = 4
	card_style.corner_radius_bottom_left = 4
	card_style.corner_radius_bottom_right = 4
	card_style.content_margin_left = 8
	card_style.content_margin_right = 8
	card_style.content_margin_top = 6
	card_style.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	# Squad name + status
	var status_icon: String
	match squad.current_status:
		SquadData.SquadStatus.IDLE: status_icon = "⬜"
		SquadData.SquadStatus.EN_ROUTE: status_icon = "🟡"
		SquadData.SquadStatus.ON_DUTY: status_icon = "🟢"
		SquadData.SquadStatus.IN_COMBAT: status_icon = "⚔"
		SquadData.SquadStatus.RETURNING: status_icon = "🔙"

	var name_label := Label.new()
	name_label.text = "%s %s (%d/%d)" % [status_icon, squad.squad_name, squad.get_size(), Constants.MAX_SQUAD_SIZE]
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	vbox.add_child(name_label)

	# Members
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard:
			var member_label := Label.new()
			member_label.text = "  • %s (ур. %d)" % [guard.guard_name, guard.level]
			member_label.add_theme_font_size_override("font_size", 11)
			member_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
			vbox.add_child(member_label)

	# Buttons row
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	vbox.add_child(btn_row)

	var detail_btn := Button.new()
	detail_btn.text = "ДЕТАЛИ"
	detail_btn.icon = load(DETAILS_ICON_PATH)
	detail_btn.custom_minimum_size = Vector2(84, 36)
	detail_btn.pressed.connect(_show_squad_detail.bind(squad.id))
	btn_row.add_child(detail_btn)

	if squad.current_status == SquadData.SquadStatus.IDLE and squad.can_deploy():
		var patrol_btn := Button.new()
		patrol_btn.text = "🚶 Патруль"
		patrol_btn.pressed.connect(_deploy_squad.bind(squad.id))

		btn_row.add_child(patrol_btn)
	elif squad.current_status in [SquadData.SquadStatus.EN_ROUTE, SquadData.SquadStatus.ON_DUTY]:
		var recall_btn := Button.new()
		recall_btn.text = "🔙 Отозвать"
		recall_btn.pressed.connect(_recall_squad.bind(squad.id))
		btn_row.add_child(recall_btn)

	var disband_btn := Button.new()
	disband_btn.text = "РАСФОРМИРОВАТЬ"
	disband_btn.icon = load(DISBAND_ICON_PATH)
	disband_btn.custom_minimum_size = Vector2(144, 36)
	disband_btn.pressed.connect(_disband_squad.bind(squad.id))
	btn_row.add_child(disband_btn)

	return card

# ====================== HIRE TAB ======================

func _refresh_hire_list() -> void:
	for child in hire_tab.get_children():
		child.queue_free()

	# Generate button
	var gen_btn := Button.new()
	gen_btn.text = "🔄 Обновить рекрутов"
	gen_btn.pressed.connect(_generate_candidates)
	hire_tab.add_child(gen_btn)

	if hire_candidates.is_empty():
		_generate_candidates()
		return

	for candidate: GuardData in hire_candidates:
		var card := _create_hire_card(candidate)
		hire_tab.add_child(card)

func _create_hire_card(guard: GuardData) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.15, 0.2, 0.15, 0.8)
	card_style.corner_radius_top_left = 4
	card_style.corner_radius_top_right = 4
	card_style.corner_radius_bottom_left = 4
	card_style.corner_radius_bottom_right = 4
	card_style.content_margin_left = 8
	card_style.content_margin_right = 8
	card_style.content_margin_top = 6
	card_style.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	card.add_child(hbox)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info_vbox)

	var name_label := Label.new()
	name_label.text = "%s (возр. %d)" % [guard.guard_name, guard.age]
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
	info_vbox.add_child(name_label)

	var stats_label := Label.new()
	stats_label.text = "⚔%d 👁%d 🛡%d" % [guard.strength, guard.perception, guard.endurance]
	stats_label.add_theme_font_size_override("font_size", 11)
	stats_label.add_theme_color_override("font_color", Color(0.6, 0.7, 0.6))
	info_vbox.add_child(stats_label)

	var bg_label := Label.new()
	var bg_map: Dictionary = {"peasant": "Крестьянин", "soldier": "Солдат", "hunter": "Охотник", "criminal": "Бывш. преступник", "noble": "Дворянин"}
	bg_label.text = bg_map.get(guard.background, guard.background) + " | 💰%d/д" % guard.daily_wage
	bg_label.add_theme_font_size_override("font_size", 11)
	bg_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6))
	info_vbox.add_child(bg_label)

	if not guard.traits.is_empty() or not guard.hidden_traits.is_empty():
		var trait_label := Label.new()
		var trait_names = []
		for t in guard.traits:
			trait_names.append(TraitsDictionary.get_trait_name(t))
		if not guard.hidden_traits.is_empty():
			trait_names.append("???")
		trait_label.text = "🏷 " + ", ".join(trait_names)
		trait_label.add_theme_font_size_override("font_size", 10)
		trait_label.add_theme_color_override("font_color", Color(0.7, 0.6, 0.8))
		info_vbox.add_child(trait_label)

	# Hire cost: first month wage
	var cost: int = guard.daily_wage * 5  # hiring bonus
	var hire_btn := Button.new()
	hire_btn.text = "Нанять\n💰%d" % cost
	hire_btn.custom_minimum_size = Vector2(70, 40)
	hire_btn.disabled = not EconomyManager.can_afford(cost)
	hire_btn.pressed.connect(_hire_candidate.bind(guard, cost))
	hbox.add_child(hire_btn)

	return card

# ====================== DETAIL PANELS ======================

func _show_guard_detail(guard_id: int) -> void:
	selected_guard_id = guard_id
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null:
		return

	for child in detail_content.get_children():
		child.queue_free()

	detail_panel.visible = true

	# Header
	var header := Label.new()
	header.text = guard.guard_name
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color.WHITE)
	detail_content.add_child(header)

	# Close button
	var close_btn := Button.new()
	close_btn.text = "✕ Закрыть"
	close_btn.pressed.connect(func(): detail_panel.visible = false)
	detail_content.add_child(close_btn)

	_add_detail_line("Уровень", str(guard.level))
	_add_detail_line("XP", "%d / %d" % [guard.xp, guard.xp_to_next_level()])
	_add_detail_line("Здоровье", "%d / %d" % [guard.current_hp, guard.max_hp])
	_add_detail_line("Статус", _translate_guard_status(guard.status))
	_add_detail_separator()
	_add_detail_line("⚔ Сила", str(guard.strength))
	_add_detail_line("👁 Восприятие", str(guard.perception))
	_add_detail_line("🛡 Выносливость", str(guard.endurance))
	_add_detail_separator()
	_add_detail_line("Мораль", "%.0f%%" % guard.morale)
	_add_detail_line("Усталость", "%.0f%%" % (guard.fatigue * 100.0))
	_add_detail_line("Зарплата", "%d/день" % guard.daily_wage)
	_add_detail_line("Боевая мощь", "%.1f" % guard.get_combat_power())
	_add_detail_line("Обнаружение", "%.1f" % guard.get_detection_power())

	if not guard.traits.is_empty() or not guard.hidden_traits.is_empty():
		_add_detail_separator()
		var trait_names = []
		for t in guard.traits:
			trait_names.append(TraitsDictionary.get_trait_name(t))
		if not guard.hidden_traits.is_empty():
			trait_names.append("??? (Скрытая черта)")
		_add_detail_line("Черты", ", ".join(trait_names))

	# Equipment
	_add_detail_separator()
	var equip_header := Label.new()
	equip_header.text = "Экипировка"
	equip_header.add_theme_font_size_override("font_size", 14)
	equip_header.add_theme_color_override("font_color", Color(0.8, 0.8, 0.5))
	detail_content.add_child(equip_header)
	for equipment_slot in [
		{"label": "Оружие", "item": guard.weapon},
		{"label": "Доспех", "item": guard.armor},
		{"label": "Аксессуар", "item": guard.accessory},
	]:
		var equipment: EquipmentData = equipment_slot.item
		var equipment_button := Button.new()
		equipment_button.text = "%s   %s" % [equipment_slot.label, equipment.item_name if equipment else "Не экипировано"]
		equipment_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		equipment_button.tooltip_text = "Открыть выбор экипировки"
		equipment_button.pressed.connect(_show_shop_for_guard.bind(guard.id))
		detail_content.add_child(equipment_button)

	# Action buttons
	_add_detail_separator()

	if guard.squad_id == -1 and guard.status == GuardData.Status.HEALTHY:
		var train_btn := Button.new()
		train_btn.text = "🏋️ Тренировать"
		train_btn.pressed.connect(_show_training_popup.bind(guard.id))
		detail_content.add_child(train_btn)

	if SquadManager.can_begin_guard_assignment(guard.id):
		var assign_header := Label.new()
		assign_header.text = "Назначить в отряд:"
		assign_header.add_theme_font_size_override("font_size", 12)
		assign_header.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
		detail_content.add_child(assign_header)

		for squad: SquadData in SquadManager.get_all_squads():
			if SquadManager.can_move_guard_to_squad(guard.id, squad.id):
				var assign_btn := Button.new()
				assign_btn.text = "→ %s (%d/%d)" % [squad.squad_name, squad.get_size(), Constants.MAX_SQUAD_SIZE]
				assign_btn.pressed.connect(_assign_guard_to_squad.bind(guard.id, squad.id))
				detail_content.add_child(assign_btn)
		if SquadManager.can_move_guard_to_reserve(guard.id):
			var reserve_btn := Button.new()
			reserve_btn.text = "ОСТАВИТЬ В РЕЗЕРВЕ"
			reserve_btn.pressed.connect(_move_guard_to_reserve.bind(guard.id))
			detail_content.add_child(reserve_btn)

	var fire_btn := Button.new()
	fire_btn.text = "🚫 Уволить"
	fire_btn.pressed.connect(_fire_guard.bind(guard.id))
	var fire_style := StyleBoxFlat.new()
	fire_style.bg_color = Color(0.4, 0.15, 0.15, 0.9)
	fire_style.corner_radius_top_left = 4
	fire_style.corner_radius_top_right = 4
	fire_style.corner_radius_bottom_left = 4
	fire_style.corner_radius_bottom_right = 4
	fire_btn.add_theme_stylebox_override("normal", fire_style)
	detail_content.add_child(fire_btn)

func _show_training_popup(guard_id: int) -> void:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if not guard: return

	var popup = AcceptDialog.new()
	popup.title = "Тренировка"
	popup.dialog_text = "Тренировка длится 8 часов и стоит 8 💰.\nВыберите навык:"

	var vbox = VBoxContainer.new()

	var skill_translations = {
		"swordsmanship": "Мечник", "archery": "Стрельба", "patrolling": "Патруль",
		"investigation": "Расследование", "interrogation": "Допрос",
		"first_aid": "Медицина", "command": "Командир", "stealth": "Скрытность"
	}

	for skill_name in guard.skills:
		var btn = Button.new()
		var s_name = skill_translations.get(skill_name, skill_name)
		btn.text = "%s (Ур. %d)" % [s_name, guard.skills[skill_name]]
		btn.pressed.connect(func():
			if TrainingSystem.start_training(guard_id, skill_name):
				_refresh_all()
				_show_guard_detail(guard_id)
			popup.queue_free()

		)
		if guard.skills[skill_name] >= 10:
			btn.disabled = true
			btn.text += " MAX"
		vbox.add_child(btn)

	var m = MarginContainer.new()
	m.add_theme_constant_override("margin_top", 40)
	m.add_child(vbox)

	popup.add_child(m)
	_panel.add_child(popup)
	popup.popup_centered(Vector2(300, 400))

func _show_squad_detail(squad_id: int) -> void:
	selected_squad_id = squad_id
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if squad == null:
		return

	for child in detail_content.get_children():
		child.queue_free()

	detail_panel.visible = true

	var header := Label.new()
	header.text = squad.squad_name
	header.add_theme_font_size_override("font_size", 18)
	header.add_theme_color_override("font_color", Color.WHITE)
	detail_content.add_child(header)

	var close_btn := Button.new()
	close_btn.text = "✕ Закрыть"
	close_btn.pressed.connect(func(): detail_panel.visible = false)
	detail_content.add_child(close_btn)

	_add_detail_line("Статус", _translate_squad_status(squad.current_status))
	_add_detail_line("Размер", "%d / %d" % [squad.get_size(), Constants.MAX_SQUAD_SIZE])
	_add_detail_line("Боевая мощь", "%.1f" % SquadManager.get_squad_combat_power(squad.id))
	_add_detail_line("Обнаружение", "%.1f" % SquadManager.get_squad_detection_power(squad.id))

	_add_detail_separator()
	var members_header := Label.new()
	members_header.text = "Состав:"
	members_header.add_theme_font_size_override("font_size", 14)
	members_header.add_theme_color_override("font_color", Color(0.8, 0.8, 0.5))
	detail_content.add_child(members_header)

	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			detail_content.add_child(row)

			var member_label := Label.new()
			member_label.text = "%s (ур.%d, ⚔%.0f)" % [guard.guard_name, guard.level, guard.get_combat_power()]
			member_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			member_label.add_theme_font_size_override("font_size", 12)
			row.add_child(member_label)

			var remove_btn := Button.new()
			remove_btn.text = "✕"
			remove_btn.custom_minimum_size = Vector2(28, 28)
			remove_btn.pressed.connect(_remove_from_squad.bind(squad.id, member_id))
			row.add_child(remove_btn)

	# Keep an equivalent keyboard path alongside drag and drop.
	if squad.current_status == SquadData.SquadStatus.IDLE and not squad.is_full():
		_add_detail_separator()
		var avail_header := Label.new()
		avail_header.text = "Добавить:"
		avail_header.add_theme_font_size_override("font_size", 12)
		avail_header.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
		detail_content.add_child(avail_header)

		for guard: GuardData in GuardManager.get_alive_guards():
			if not SquadManager.can_move_guard_to_squad(guard.id, squad.id):
				continue
			var add_btn := Button.new()
			add_btn.text = "+ %s (⚔%d 👁%d)" % [guard.guard_name, guard.strength, guard.perception]
			add_btn.pressed.connect(_assign_guard_to_squad.bind(guard.id, squad.id))
			detail_content.add_child(add_btn)

# ====================== ACTIONS ======================

func _create_new_squad() -> void:
	var squad_num: int = SquadManager.get_all_squads().size() + 1
	var names: Array[String] = ["Альфа", "Бета", "Гамма", "Дельта", "Эпсилон", "Зета"]
	var name_idx: int = (squad_num - 1) % names.size()
	SquadManager.create_squad("Отряд %s" % names[name_idx])
	_refresh_active_tab()

func _deploy_squad(squad_id: int) -> void:
	var routes := RouteManager.get_all_routes()
	if routes.is_empty():
		EventBus.notification_requested.emit("Нет маршрутов для патрулирования! Создайте маршрут.", "warning")
		return

	# Show routing selection in detail panel
	selected_squad_id = squad_id
	for child in detail_content.get_children():
		child.queue_free()
	detail_panel.visible = true

	var header := Label.new()
	header.text = "Выберите маршрут"
	header.add_theme_font_size_override("font_size", 16)
	detail_content.add_child(header)

	var close_btn := Button.new()
	close_btn.text = "✕ Отмена"
	close_btn.pressed.connect(func(): detail_panel.visible = false)
	detail_content.add_child(close_btn)

	_add_detail_separator()

	for route: PatrolRoute in routes:
		var btn := Button.new()
		btn.text = "🚶 " + route.route_name
		btn.pressed.connect(func():
			SquadManager.assign_patrol(squad_id, route.id)
			detail_panel.visible = false
			_refresh_active_tab()
		)
		detail_content.add_child(btn)

func _start_route_editor() -> void:
	var editor: Node = _get_tree().root.find_child("RouteEditor", true, false)
	if editor and editor.has_method("start_editing"):
		editor.start_editing()
		_panel.call("close")
		# Route editor owns its signal; the panel owns the refresh callback.
		_connect_route_editor_refresh(editor)

func _delete_route(route_id: int) -> void:
	# Check if any squads are using it
	var active_squads = false
	for squad: SquadData in SquadManager.get_all_squads():
		if squad.patrol_route_id == route_id:
			active_squads = true
			break

	if active_squads:
		EventBus.notification_requested.emit("Нельзя удалить маршрут, по которому идёт патруль!", "danger")
		return

	_panel.call("request_confirmation", "Удалить маршрут", "Маршрут будет удалён без возможности восстановления.", func():
		RouteManager.delete_route(route_id)
		_refresh_active_tab()
		var city_map = _get_tree().root.find_child("CityMap", true, false)
		if city_map and city_map.has_method("_update_routes_and_markers"):
			city_map._update_routes_and_markers()
	)

func _recall_squad(squad_id: int) -> void:
	SquadManager.recall_squad(squad_id)
	_refresh_active_tab()

func _disband_squad(squad_id: int) -> void:
	_panel.call("request_confirmation", "Расформировать отряд", "Бойцы вернутся в гарнизон, а отряд будет удалён.", func():
		SquadManager.disband_squad(squad_id)
		_refresh_active_tab()
	)

func _assign_guard_to_squad(guard_id: int, squad_id: int) -> void:
	var assigned := SquadManager.move_guard_to_squad(guard_id, squad_id)
	_refresh_active_tab()
	if assigned:
		_refresh_guard_roster_bar()
	# Refresh detail if open
	if detail_panel.visible:
		if selected_squad_id == squad_id:
			_show_squad_detail(squad_id)
		elif selected_guard_id == guard_id:
			_show_guard_detail(guard_id)

func _move_guard_to_reserve(guard_id: int) -> void:
	var removed := SquadManager.move_guard_to_reserve(guard_id)
	_refresh_active_tab()
	if removed:
		_refresh_guard_roster_bar()
	if detail_panel.visible and selected_guard_id == guard_id:
		_show_guard_detail(guard_id)

func _remove_from_squad(squad_id: int, guard_id: int) -> void:
	var removed := SquadManager.remove_member(squad_id, guard_id)
	_refresh_active_tab()
	if removed:
		_refresh_guard_roster_bar()
	_show_squad_detail(squad_id)

func _fire_guard(guard_id: int) -> void:
	_panel.call("request_confirmation", "Уволить стражника", "Стражник будет удалён из гарнизона.", func():
		GuardManager.fire_guard(guard_id)
		detail_panel.visible = false
		_refresh_active_tab()
	)

func _generate_candidates() -> void:
	regenerate_recruitment_candidates()
	_refresh_active_tab()

func get_recruitment_candidates() -> Array[GuardData]:
	if hire_candidates.is_empty():
		regenerate_recruitment_candidates()
	return hire_candidates

func regenerate_recruitment_candidates() -> void:
	hire_candidates.clear()
	# Generate 3-5 random candidates
	var count: int = randi_range(3, 5)
	var quality: float = ReputationManager.get_recruit_modifier()
	var gen: Node = _get_tree().root.find_child("GuardGenerator", true, false)
	if gen == null:
		return
	for i in range(count):
		var candidate: GuardData = gen.generate_guard(quality * randf_range(0.7, 1.3))
		hire_candidates.append(candidate)

func _hire_candidate(guard: GuardData, cost: int) -> void:
	hire_recruitment_candidate(guard, cost)

func hire_recruitment_candidate(guard: GuardData, cost: int) -> bool:
	if not EconomyManager.spend_gold(cost, "найм"):
		EventBus.notification_requested.emit("Недостаточно золота!", "warning")
		return false
	GuardManager.hire_guard(guard)
	hire_candidates.erase(guard)
	_refresh_active_tab()
	return true


# ====================== SHOP TAB ======================

func _refresh_shop() -> void:
	for child in shop_tab.get_children():
		child.queue_free()

	# Section: select guard to equip
	var select_label := Label.new()
	select_label.text = "Выберите стражника для закупки:"
	select_label.add_theme_font_size_override("font_size", 13)
	select_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.5))
	shop_tab.add_child(select_label)

	for guard: GuardData in GuardManager.get_all_guards():
		if not guard.is_alive():
			continue
		var btn := Button.new()
		btn.text = "%s (⚔%s | 🛡%s | 🎒%s)" % [
			guard.guard_name,
			guard.weapon.item_name if guard.weapon else "—",
			guard.armor.item_name if guard.armor else "—",
			guard.accessory.item_name if guard.accessory else "—"
		]
		btn.pressed.connect(_show_shop_for_guard.bind(guard.id))
		shop_tab.add_child(btn)

func _show_shop_for_guard(guard_id: int) -> void:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null:
		return

	for child in detail_content.get_children():
		child.queue_free()
	detail_panel.visible = true

	var header := Label.new()
	header.text = "🛡 Экипировка: %s" % guard.guard_name
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", Color.WHITE)
	detail_content.add_child(header)

	var close_btn := Button.new()
	close_btn.text = "✕ Закрыть"
	close_btn.pressed.connect(func(): detail_panel.visible = false)
	detail_content.add_child(close_btn)

	_add_detail_line("💰 Золото", str(EconomyManager.gold))
	_add_detail_separator()

	# Current equipment
	var current_header := Label.new()
	current_header.text = "Текущее:"
	current_header.add_theme_font_size_override("font_size", 14)
	current_header.add_theme_color_override("font_color", Color(0.8, 0.8, 0.5))
	detail_content.add_child(current_header)
	_add_detail_line("⚔ Оружие", "%s (%d%%)" % [guard.weapon.item_name, guard.weapon.durability] if guard.weapon else "—")
	_add_detail_line("🛡 Доспех", "%s (%d%%)" % [guard.armor.item_name, guard.armor.durability] if guard.armor else "—")
	_add_detail_line("🎒 Аксессуар", "%s (%d%%)" % [guard.accessory.item_name, guard.accessory.durability] if guard.accessory else "—")

	var repair_cost: int = 0
	if guard.weapon: repair_cost += (guard.weapon.max_durability - guard.weapon.durability) / 5
	if guard.armor: repair_cost += (guard.armor.max_durability - guard.armor.durability) / 5
	if guard.accessory: repair_cost += (guard.accessory.max_durability - guard.accessory.durability) / 5

	if repair_cost > 0:
		var rep_btn = Button.new()
		rep_btn.text = "🛠 Починить всё (💰%d)" % repair_cost
		rep_btn.disabled = not EconomyManager.can_afford(repair_cost)
		rep_btn.pressed.connect(func():
			if EconomyManager.spend_gold(repair_cost, "Ремонт: " + guard.guard_name):
				if guard.weapon: guard.weapon.repair_equipment()
				if guard.armor: guard.armor.repair_equipment()
				if guard.accessory: guard.accessory.repair_equipment()
				_show_shop_for_guard(guard_id)
				_refresh_active_tab()
		)
		detail_content.add_child(rep_btn)

	_add_detail_separator()

	# Weapons for sale
	var wpn_header := Label.new()
	wpn_header.text = "⚔ Оружие:"
	wpn_header.add_theme_font_size_override("font_size", 13)
	wpn_header.add_theme_color_override("font_color", Color(0.9, 0.6, 0.5))
	detail_content.add_child(wpn_header)
	for item: EquipmentData in EquipmentPresets.get_shop_weapons():
		_add_shop_item(guard_id, item)

	_add_detail_separator()
	var arm_header := Label.new()
	arm_header.text = "🛡 Доспехи:"
	arm_header.add_theme_font_size_override("font_size", 13)
	arm_header.add_theme_color_override("font_color", Color(0.5, 0.7, 0.9))
	detail_content.add_child(arm_header)
	for item: EquipmentData in EquipmentPresets.get_shop_armor():
		_add_shop_item(guard_id, item)

	_add_detail_separator()
	var acc_header := Label.new()
	acc_header.text = "🎒 Аксессуары:"
	acc_header.add_theme_font_size_override("font_size", 13)
	acc_header.add_theme_color_override("font_color", Color(0.6, 0.9, 0.6))
	detail_content.add_child(acc_header)
	for item: EquipmentData in EquipmentPresets.get_shop_accessories():
		_add_shop_item(guard_id, item)

func _add_shop_item(guard_id: int, item: EquipmentData) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	detail_content.add_child(hbox)

	var info := Label.new()
	var bonus_text: String = ""
	if item.attack_bonus > 0:
		bonus_text += "+%d⚔" % item.attack_bonus
	if item.defense_bonus > 0:
		bonus_text += "+%d🛡" % item.defense_bonus
	if item.perception_bonus > 0:
		bonus_text += "+%d👁" % item.perception_bonus
	info.text = "%s (%s)" % [item.item_name, bonus_text]
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("font_size", 11)
	info.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	hbox.add_child(info)

	var buy_btn := Button.new()
	buy_btn.text = "💰%d" % item.cost
	buy_btn.custom_minimum_size = Vector2(55, 26)
	buy_btn.disabled = not EconomyManager.can_afford(item.cost)
	buy_btn.pressed.connect(_buy_item.bind(guard_id, item))
	hbox.add_child(buy_btn)

func _buy_item(guard_id: int, item: EquipmentData) -> void:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null:
		return
	if not EconomyManager.spend_gold(item.cost, "покупка %s" % item.item_name):
		EventBus.notification_requested.emit("Недостаточно золота!", "warning")
		return
	match item.slot:
		EquipmentData.Slot.MAIN_WEAPON: guard.weapon = item
		EquipmentData.Slot.ARMOR: guard.armor = item
		EquipmentData.Slot.ACCESSORY: guard.accessory = item
	EventBus.notification_requested.emit("%s получил: %s" % [guard.guard_name, item.item_name], "success")
	_show_shop_for_guard(guard_id)  # refresh
	_refresh_active_tab()


# ====================== SPECIALIZATION ======================

func _choose_specialization(guard_id: int, spec: GuardData.Specialization) -> void:
	var guard := GuardManager.get_guard(guard_id)
	if guard:
		guard.set_specialization(spec)
		_show_guard_detail(guard_id)
		_refresh_active_tab()

# ====================== MENTORSHIP ======================

func _assign_mentorship(mentor_id: int, student_id: int) -> void:
	if MentorshipSystem.assign_mentor(mentor_id, student_id):
		_show_guard_detail(mentor_id)
		_refresh_active_tab()


# ====================== REPAIR HELPER ======================

func _repair_single_item(guard_id: int, eq: EquipmentData, cost: int) -> void:
	if EconomyManager.spend_gold(cost, "Ремонт: " + eq.item_name):
		eq.repair_equipment()
		_show_shop_for_guard(guard_id)
		_refresh_active_tab()
