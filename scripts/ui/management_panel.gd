extends CanvasLayer

signal closed

const ManagementRosterSquadsControllerScript := preload("res://scripts/ui/management_roster_squads_controller.gd")
const ManagementInvestigationsWorldControllerScript := preload("res://scripts/ui/management_investigations_world_controller.gd")
const ManagementEconomyBuildingsControllerScript := preload("res://scripts/ui/management_economy_buildings_controller.gd")
## Right-side management panel with categorized sidebar navigation.

# Content tabs (all point to content_container after init)
var guards_tab: VBoxContainer
var squads_tab: VBoxContainer
var hire_tab: VBoxContainer
var shop_tab: VBoxContainer
var inv_tab: VBoxContainer
var gang_tab: VBoxContainer
var stats_tab: VBoxContainer
var buildings_tab: VBoxContainer
var factions_tab: VBoxContainer

# Detail panel (modal overlay)
var detail_panel: Control
var detail_content: VBoxContainer

# State
var selected_guard_id: int = -1
var selected_squad_id: int = -1
var hire_candidates: Array[GuardData] = []

var _roster_squads_controller
var _investigations_world_controller
var _economy_buildings_controller

# Navigation
var sidebar: VBoxContainer
var sidebar_bg: PanelContainer
var content_panel: PanelContainer
var subtab_bar: HBoxContainer
var content_container: VBoxContainer
var category_buttons: Array[Button] = []
var subtab_buttons: Array[Button] = []
var collapse_btn: Button
var current_category: int = 0
var current_subtab: int = 0
var is_collapsed: bool = false
var _paused_before_open: bool = true

const CONTENT_RIGHT_MARGIN := 12.0
const DETAIL_COLUMN_WIDTH := 340.0

var _categories: Array = [
	{"icon": "ГАРНИЗОН", "name": "Гарнизон", "subtabs": ["Личный состав", "Отряды", "Маршруты", "Обучение"]},
	{"icon": "КАЗАРМЫ", "name": "Казармы", "subtabs": ["Найм", "Экипировка"]},
	{"icon": "ГОРОД", "name": "Город", "subtabs": ["Здания", "Фракции", "Статистика"]},
	{"icon": "РАЗВЕДКА", "name": "Разведка", "subtabs": ["Расследования", "Банды"]},
]

func _ready() -> void:
	layer = 8
	_build_ui_new()
	visible = false
	EventBus.guard_hired.connect(func(_g): _refresh_active_tab())
	EventBus.guard_fired.connect(func(_g): _refresh_active_tab())
	EventBus.guard_died.connect(func(_g): _refresh_active_tab())
	EventBus.squad_formed.connect(func(_s): _refresh_active_tab())
	EventBus.squad_disbanded.connect(func(_s): _refresh_active_tab())
	SquadManager.membership_changed.connect(func(_guard_id: int, _previous_squad_id: int, _next_squad_id: int):
		if _roster_squads_controller == null or not _roster_squads_controller.is_guard_assignment_dragging():
			_refresh_active_tab()
	)
	InvestigationManager.investigation_opened.connect(func(_i): _refresh_active_tab())
	InvestigationManager.investigation_updated.connect(func(_i): _refresh_active_tab(); if detail_panel.visible: _show_inv_detail(_i.investigation_id))
	InvestigationManager.investigation_resolved.connect(func(_i, _s): _refresh_active_tab())
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.new_game_requested.connect(_on_new_game_requested)
	call_deferred("_refresh_all")

func _build_ui_new() -> void:
	var background := ColorRect.new()
	background.name = "ManagementBackground"
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.055, 0.065, 0.095, 0.99)
	# Decorative backgrounds must never sit above interactive controls in hit testing.
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var header := HBoxContainer.new()
	header.anchor_right = 1.0
	header.offset_left = 16
	header.offset_right = -16
	header.offset_top = 12
	header.offset_bottom = 58
	add_child(header)
	var title := Label.new()
	title.text = "УПРАВЛЕНИЕ ГОРОДСКОЙ СТРАЖЕЙ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.GOLD)
	header.add_child(title)
	var pause_label := Label.new()
	pause_label.text = "ПАУЗА: УПРАВЛЕНИЕ"
	pause_label.add_theme_font_size_override("font_size", 12)
	pause_label.add_theme_color_override("font_color", Color(0.95, 0.75, 0.38))
	header.add_child(pause_label)
	var close_button := Button.new()
	close_button.text = "К КАРТЕ"
	close_button.custom_minimum_size = Vector2(110, 36)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	# === SIDEBAR (right edge, 48px wide) ===
	sidebar_bg = PanelContainer.new()
	sidebar_bg.name = "SidebarBG"
	sidebar_bg.anchor_left = 0.0
	sidebar_bg.anchor_right = 0.0
	sidebar_bg.anchor_top = 0.0
	sidebar_bg.anchor_bottom = 1.0
	sidebar_bg.offset_left = 12
	sidebar_bg.offset_top = 70
	sidebar_bg.offset_right = 190
	sidebar_bg.offset_bottom = -42
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	sb_style.content_margin_left = 2
	sb_style.content_margin_right = 2
	sb_style.content_margin_top = 6
	sb_style.content_margin_bottom = 6
	sidebar_bg.add_theme_stylebox_override("panel", sb_style)
	add_child(sidebar_bg)

	sidebar = VBoxContainer.new()
	sidebar.add_theme_constant_override("separation", 4)
	sidebar_bg.add_child(sidebar)

	for i in range(_categories.size()):
		_add_category_btn(_categories[i]["icon"], _categories[i]["name"], i)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)

	collapse_btn = Button.new()
	collapse_btn.text = "◀"
	collapse_btn.tooltip_text = "Свернуть панель"
	collapse_btn.custom_minimum_size = Vector2(44, 36)
	collapse_btn.pressed.connect(_toggle_collapse)
	_style_sidebar_btn(collapse_btn, false)
	sidebar.add_child(collapse_btn)

	# === CONTENT PANEL (380px wide, next to sidebar) ===
	content_panel = PanelContainer.new()
	content_panel.name = "ContentPanel"
	content_panel.anchor_left = 0.0
	content_panel.anchor_right = 1.0
	content_panel.anchor_top = 0.0
	content_panel.anchor_bottom = 1.0
	content_panel.offset_left = 202
	content_panel.offset_right = -352
	content_panel.offset_top = 70
	content_panel.offset_bottom = -42
	var cp_style := StyleBoxFlat.new()
	cp_style.bg_color = Color(0.12, 0.12, 0.16, 0.92)
	cp_style.corner_radius_top_left = 6
	cp_style.content_margin_left = 8
	cp_style.content_margin_right = 8
	cp_style.content_margin_top = 8
	cp_style.content_margin_bottom = 8
	content_panel.add_theme_stylebox_override("panel", cp_style)
	add_child(content_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 4)
	content_panel.add_child(main_vbox)

	subtab_bar = HBoxContainer.new()
	subtab_bar.add_theme_constant_override("separation", 2)
	main_vbox.add_child(subtab_bar)

	main_vbox.add_child(HSeparator.new())

	var content_scroll := ScrollContainer.new()
	content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(content_scroll)

	content_container = VBoxContainer.new()
	content_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_container.add_theme_constant_override("separation", 4)
	content_scroll.add_child(content_container)

	guards_tab = content_container
	squads_tab = content_container
	hire_tab = content_container
	shop_tab = content_container
	inv_tab = content_container
	gang_tab = content_container
	stats_tab = content_container
	buildings_tab = content_container
	factions_tab = content_container

	_build_detail_modal()
	_initialize_tab_controllers()
	_switch_category(0)

func _build_detail_modal() -> void:
	detail_panel = Control.new()
	detail_panel.name = "DetailOverlay"
	detail_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	detail_panel.visible = false
	# This is a layout container, not a blocking modal.  STOP here consumed every
	# click on the management screen whenever a detail card was open.
	detail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_panel.visibility_changed.connect(_sync_master_detail_layout)
	add_child(detail_panel)

	var detail_box := PanelContainer.new()
	detail_box.name = "DetailCard"
	detail_box.anchor_left = 1.0
	detail_box.anchor_right = 1.0
	detail_box.anchor_top = 0.0
	detail_box.anchor_bottom = 1.0
	detail_box.offset_left = -340
	detail_box.offset_right = -12
	detail_box.offset_top = 70
	detail_box.offset_bottom = -42
	# Only the visible card owns input; clicks outside it continue to the screen.
	detail_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color(0.14, 0.14, 0.2, 0.97)
	ds.corner_radius_top_left = 8
	ds.corner_radius_top_right = 8
	ds.corner_radius_bottom_left = 8
	ds.corner_radius_bottom_right = 8
	ds.border_color = Color(0.3, 0.3, 0.45)
	ds.border_width_top = 1
	ds.border_width_bottom = 1
	ds.border_width_left = 1
	ds.border_width_right = 1
	ds.content_margin_left = 14
	ds.content_margin_right = 14
	ds.content_margin_top = 12
	ds.content_margin_bottom = 12
	detail_box.add_theme_stylebox_override("panel", ds)
	detail_panel.add_child(detail_box)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_child(detail_scroll)

	detail_content = VBoxContainer.new()
	detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_theme_constant_override("separation", 6)
	detail_scroll.add_child(detail_content)
	_sync_master_detail_layout()

func _sync_master_detail_layout() -> void:
	if content_panel == null or detail_panel == null:
		return
	content_panel.offset_right = -DETAIL_COLUMN_WIDTH - CONTENT_RIGHT_MARGIN if detail_panel.visible else -CONTENT_RIGHT_MARGIN

func _initialize_tab_controllers() -> void:
	_roster_squads_controller = ManagementRosterSquadsControllerScript.new(self)
	_investigations_world_controller = ManagementInvestigationsWorldControllerScript.new(self)
	_economy_buildings_controller = ManagementEconomyBuildingsControllerScript.new(self)

# === NAVIGATION ===

func _add_category_btn(icon: String, tip: String, idx: int) -> void:
	var btn := Button.new()
	btn.text = icon
	btn.tooltip_text = tip
	btn.custom_minimum_size = Vector2(164, 40)
	btn.pressed.connect(_switch_category.bind(idx))
	_style_sidebar_btn(btn, idx == current_category)
	sidebar.add_child(btn)
	category_buttons.append(btn)

func _style_sidebar_btn(btn: Button, active: bool) -> void:
	var s := StyleBoxFlat.new()
	if active:
		s.bg_color = Color(0.22, 0.22, 0.38, 0.95)
		s.border_color = Color(0.5, 0.55, 0.9)
		s.border_width_left = 3
	else:
		s.bg_color = Color(0.12, 0.12, 0.18, 0.6)
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_bottom_right = 4
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_font_size_override("font_size", 12)
	var h := s.duplicate()
	h.bg_color = h.bg_color.lightened(0.15)
	btn.add_theme_stylebox_override("hover", h)

func _switch_category(category: int) -> void:
	current_category = category
	current_subtab = 0
	for i in range(category_buttons.size()):
		_style_sidebar_btn(category_buttons[i], i == current_category)
	_update_subtab_bar()
	_refresh_active_tab()

func _update_subtab_bar() -> void:
	for child in subtab_bar.get_children():
		child.queue_free()
	subtab_buttons.clear()
	var subtabs: Array = _categories[current_category]["subtabs"]
	for i in range(subtabs.size()):
		var btn := Button.new()
		btn.text = subtabs[i]
		btn.pressed.connect(_switch_subtab.bind(i))
		btn.custom_minimum_size.y = 30
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_subtab_btn(btn, i == current_subtab)
		subtab_bar.add_child(btn)
		subtab_buttons.append(btn)

func _style_subtab_btn(btn: Button, active: bool) -> void:
	var s := StyleBoxFlat.new()
	if active:
		s.bg_color = Color(0.2, 0.2, 0.32, 0.95)
		s.border_color = Color(0.45, 0.5, 0.8)
		s.border_width_bottom = 2
	else:
		s.bg_color = Color(0.12, 0.12, 0.18, 0.4)
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_font_size_override("font_size", 12)
	var h := s.duplicate()
	h.bg_color = h.bg_color.lightened(0.1)
	btn.add_theme_stylebox_override("hover", h)

func _switch_subtab(subtab: int) -> void:
	current_subtab = subtab
	for i in range(subtab_buttons.size()):
		_style_subtab_btn(subtab_buttons[i], i == current_subtab)
	_refresh_active_tab()

func _toggle_collapse() -> void:
	is_collapsed = !is_collapsed
	content_panel.visible = !is_collapsed
	collapse_btn.text = "▶" if is_collapsed else "◀"

func _refresh_active_tab() -> void:
	if _roster_squads_controller == null:
		return
	match current_category:
		0:
			_roster_squads_controller.refresh(current_subtab)
		1:
			_roster_squads_controller.refresh(current_subtab + 4)
		2:
			_economy_buildings_controller.refresh(current_subtab)
		3:
			_investigations_world_controller.refresh(current_subtab)

func _refresh_all() -> void:
	_refresh_active_tab()

func _on_game_loaded(_slot: int) -> void:
	_reset_transient_ui()
	_refresh_all()

func _on_new_game_requested() -> void:
	_reset_transient_ui()

func _reset_transient_ui() -> void:
	if _roster_squads_controller:
		_roster_squads_controller.reset_transient_state()
	visible = false
	hire_candidates.clear()
	selected_guard_id = -1
	selected_squad_id = -1
	is_collapsed = false
	if content_panel:
		content_panel.visible = true
	if detail_panel:
		detail_panel.visible = false
	if detail_content:
		for child in detail_content.get_children():
			child.queue_free()

func _refresh_guard_roster_bar() -> void:
	var roster := get_tree().root.find_child("GuardRosterBar", true, false)
	if roster and roster.has_method("refresh_roster"):
		roster.refresh_roster()

func _finish_management_guard_assignment_drag(guard_id: int) -> void:
	if _roster_squads_controller:
		_roster_squads_controller.call("_finish_guard_assignment_drag", guard_id)

func show_guard_detail_from_roster(guard_id: int) -> void:
	if GuardManager.get_guard(guard_id) == null:
		return
	if current_category != 0:
		_switch_category(0)
	if current_subtab != 0:
		_switch_subtab(0)
	_show_guard_detail(guard_id)

func get_recruitment_candidates() -> Array[GuardData]:
	return _roster_squads_controller.get_recruitment_candidates()

func refresh_recruitment_candidates() -> void:
	_roster_squads_controller.regenerate_recruitment_candidates()

func hire_recruitment_candidate(candidate: GuardData) -> bool:
	return _roster_squads_controller.hire_recruitment_candidate(candidate, candidate.daily_wage * 5)

func open(section: StringName = &"garrison", entity_id: Variant = -1, entity_kind: StringName = &"") -> void:
	_paused_before_open = TimeManager.is_paused
	TimeManager.pause_time()
	visible = true
	match section:
		&"barracks":
			_switch_category(1)
			_switch_subtab(0)
		&"equipment":
			_switch_category(1)
			_switch_subtab(1)
		&"city":
			_switch_category(2)
			_switch_subtab(0)
		&"intelligence":
			_switch_category(3)
			_switch_subtab(0)
		&"routes":
			_switch_category(0)
			_switch_subtab(2)
		_:
			_switch_category(0)
			_switch_subtab(0)
	match entity_kind:
		&"guard":
			if not (entity_id is int) or GuardManager.get_guard(entity_id) == null:
				return
			if section == &"equipment":
				_roster_squads_controller._show_shop_for_guard(entity_id)
			else:
				_show_guard_detail(entity_id)
		&"squad":
			if entity_id is int and SquadManager.get_squad(entity_id):
				_switch_category(0)
				_switch_subtab(1)
				_roster_squads_controller._show_squad_detail(entity_id)
		&"investigation":
			if entity_id is int and InvestigationManager.get_investigation(entity_id):
				_switch_category(3)
				_switch_subtab(0)
				_investigations_world_controller._show_inv_detail(entity_id)

func close() -> void:
	if not visible:
		return
	if detail_panel:
		detail_panel.visible = false
	visible = false
	if not _paused_before_open:
		TimeManager.resume_time()
	closed.emit()

func request_confirmation(title: String, message: String, accept: Callable) -> void:
	var host := get_tree().root.find_child("ModalHost", true, false)
	if host and host.has_method("show_confirmation"):
		host.show_confirmation(title, message, accept)
		return
	if accept.is_valid():
		accept.call()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _roster_squads_controller and _roster_squads_controller.is_guard_assignment_dragging():
			_roster_squads_controller.cancel_guard_assignment_drag()
		else:
			close()
		get_viewport().set_input_as_handled()

# ====================== HELPERS ======================

func _add_detail_line(label_text: String, value_text: String) -> void:
	var hbox := HBoxContainer.new()
	detail_content.add_child(hbox)

	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	hbox.add_child(label)

	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 12)
	value.add_theme_color_override("font_color", Color.WHITE)
	hbox.add_child(value)

func _add_detail_separator() -> void:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 4)
	detail_content.add_child(sep)

func _translate_squad_status(status: SquadData.SquadStatus) -> String:
	match status:
		SquadData.SquadStatus.IDLE: return "В казарме"
		SquadData.SquadStatus.EN_ROUTE: return "В пути"
		SquadData.SquadStatus.ON_DUTY: return "На дежурстве"
		SquadData.SquadStatus.IN_COMBAT: return "В бою"
		SquadData.SquadStatus.RETURNING: return "Возвращается"
	return "???"

func _translate_guard_status(status: GuardData.Status) -> String:
	match status:
		GuardData.Status.HEALTHY: return "Здоров"
		GuardData.Status.INJURED_LIGHT: return "Лёгкое ранение"
		GuardData.Status.INJURED_HEAVY: return "Тяжёлое ранение"
		GuardData.Status.DEAD: return "Погиб"
		GuardData.Status.DESERTED: return "Дезертировал"
	return "???"

# ====================== TAB CONTROLLER ENTRY POINTS ======================

func _show_guard_detail(guard_id: int) -> void:
	if _roster_squads_controller:
		_roster_squads_controller._show_guard_detail(guard_id)

func _show_inv_detail(inv_id: int) -> void:
	if _investigations_world_controller:
		_investigations_world_controller._show_inv_detail(inv_id)
