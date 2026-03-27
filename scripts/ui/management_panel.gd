extends CanvasLayer
## Right-side management panel with tabs: Guards, Squads, Hire.

var main_panel: PanelContainer
var tab_container: TabContainer
var guards_tab: VBoxContainer
var squads_tab: VBoxContainer
var hire_tab: VBoxContainer
var shop_tab: VBoxContainer
var inv_tab: VBoxContainer
var gang_tab: VBoxContainer

# Detail panel
var detail_panel: PanelContainer
var detail_content: VBoxContainer

# State
var selected_guard_id: int = -1
var selected_squad_id: int = -1
var hire_candidates: Array[GuardData] = []

func _ready() -> void:
	layer = 1
	_build_ui()
	EventBus.guard_hired.connect(func(_g): _refresh_guards_list(); _refresh_shop())
	EventBus.guard_fired.connect(func(_g): _refresh_guards_list(); _refresh_shop())
	EventBus.guard_died.connect(func(_g): _refresh_guards_list(); _refresh_shop())
	EventBus.squad_formed.connect(func(_s): _refresh_squads_list())
	EventBus.squad_disbanded.connect(func(_s): _refresh_squads_list())
	InvestigationManager.investigation_opened.connect(func(_i): _refresh_investigations_list())
	InvestigationManager.investigation_updated.connect(func(_i): _refresh_investigations_list(); if detail_panel.visible: _show_inv_detail(_i.investigation_id))
	InvestigationManager.investigation_resolved.connect(func(_i, _s): _refresh_investigations_list(); _refresh_gangs_list())
	call_deferred("_refresh_all")

func _build_ui() -> void:
	# --- Main panel (right side) ---
	main_panel = PanelContainer.new()
	main_panel.name = "ManagementPanel"
	main_panel.anchor_left = 1.0
	main_panel.anchor_right = 1.0
	main_panel.anchor_top = 0.0
	main_panel.anchor_bottom = 1.0
	main_panel.offset_left = -320
	main_panel.offset_top = 48
	main_panel.offset_bottom = 0
	main_panel.offset_right = 0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.16, 0.92)
	style.corner_radius_top_left = 6
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	main_panel.add_theme_stylebox_override("panel", style)
	add_child(main_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	main_panel.add_child(vbox)

	# Tab container
	tab_container = TabContainer.new()
	tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(tab_container)

	# --- Guards Tab ---
	var guards_scroll := ScrollContainer.new()
	guards_scroll.name = "Стражники"
	guards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_child(guards_scroll)
	guards_tab = VBoxContainer.new()
	guards_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guards_tab.add_theme_constant_override("separation", 4)
	guards_scroll.add_child(guards_tab)

	# --- Squads Tab ---
	var squads_scroll := ScrollContainer.new()
	squads_scroll.name = "Отряды"
	squads_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_child(squads_scroll)
	squads_tab = VBoxContainer.new()
	squads_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squads_tab.add_theme_constant_override("separation", 4)
	squads_scroll.add_child(squads_tab)

	# --- Hire Tab ---
	var hire_scroll := ScrollContainer.new()
	hire_scroll.name = "Найм"
	hire_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_child(hire_scroll)
	hire_tab = VBoxContainer.new()
	hire_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hire_tab.add_theme_constant_override("separation", 4)
	hire_scroll.add_child(hire_tab)

	# --- Shop Tab ---
	var shop_scroll := ScrollContainer.new()
	shop_scroll.name = "Магазин"
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_child(shop_scroll)
	shop_tab = VBoxContainer.new()
	shop_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_tab.add_theme_constant_override("separation", 4)
	shop_scroll.add_child(shop_tab)

	# --- Investigations Tab ---
	var inv_scroll := ScrollContainer.new()
	inv_scroll.name = "Сыск"
	inv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_child(inv_scroll)
	inv_tab = VBoxContainer.new()
	inv_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_tab.add_theme_constant_override("separation", 4)
	inv_scroll.add_child(inv_tab)

	# --- Gangs Tab ---
	var gang_scroll := ScrollContainer.new()
	gang_scroll.name = "Банды"
	gang_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_container.add_child(gang_scroll)
	gang_tab = VBoxContainer.new()
	gang_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gang_tab.add_theme_constant_override("separation", 4)
	gang_scroll.add_child(gang_tab)

	# --- Detail panel (popup, hidden by default) ---
	detail_panel = PanelContainer.new()
	detail_panel.name = "DetailPanel"
	detail_panel.anchor_left = 1.0
	detail_panel.anchor_right = 1.0
	detail_panel.anchor_top = 0.0
	detail_panel.anchor_bottom = 1.0
	detail_panel.offset_left = -660
	detail_panel.offset_right = -324
	detail_panel.offset_top = 48
	detail_panel.offset_bottom = 0
	detail_panel.visible = false

	var detail_style := StyleBoxFlat.new()
	detail_style.bg_color = Color(0.14, 0.14, 0.2, 0.95)
	detail_style.corner_radius_top_left = 6
	detail_style.corner_radius_bottom_left = 6
	detail_style.content_margin_left = 10
	detail_style.content_margin_right = 10
	detail_style.content_margin_top = 10
	detail_style.content_margin_bottom = 10
	detail_panel.add_theme_stylebox_override("panel", detail_style)
	add_child(detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_child(detail_scroll)

	detail_content = VBoxContainer.new()
	detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_theme_constant_override("separation", 6)
	detail_scroll.add_child(detail_content)

func _refresh_all() -> void:
	_refresh_guards_list()
	_refresh_squads_list()
	_refresh_hire_list()
	_refresh_shop()
	_refresh_investigations_list()
	_refresh_gangs_list()

# ====================== GUARDS TAB ======================

func _refresh_guards_list() -> void:
	for child in guards_tab.get_children():
		child.queue_free()

	var guards := GuardManager.get_all_guards()
	if guards.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет стражников"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		guards_tab.add_child(empty_label)
		return

	for guard: GuardData in guards:
		if not guard.is_alive():
			continue
		var card := _create_guard_card(guard)
		guards_tab.add_child(card)

func _create_guard_card(guard: GuardData) -> PanelContainer:
	var card := PanelContainer.new()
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
	var status_icon: String = ""
	match guard.status:
		GuardData.Status.HEALTHY: status_icon = "🟢"
		GuardData.Status.INJURED_LIGHT: status_icon = "🩹"
		GuardData.Status.INJURED_HEAVY: status_icon = "🏥"
		GuardData.Status.DEAD: status_icon = "💀"
		GuardData.Status.DESERTED: status_icon = "🚪"
		GuardData.Status.EXHAUSTED: status_icon = "😴"
		GuardData.Status.TRAINING: status_icon = "🏋️"
		
	# Morale icon
	var morale_icon := ""
	if guard.morale > 70.0: morale_icon = "😊"
	elif guard.morale > 40.0: morale_icon = "😐"
	elif guard.morale > 15.0: morale_icon = "😟"
	else: morale_icon = "😡"
	
	name_label.text = "%s %s %s (ур. %d)" % [status_icon, morale_icon, guard.guard_name, guard.level]
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	info_vbox.add_child(name_label)
	
	# Condition (HP and Fatigue)
	var cond_label := Label.new()
	var hp_percent = float(guard.current_hp) / float(max(1, guard.max_hp))
	var fatigue_percent = guard.fatigue
	
	cond_label.text = "❤️ %d/%d  💤 %d%%" % [guard.current_hp, guard.max_hp, int(fatigue_percent * 100)]
	cond_label.add_theme_font_size_override("font_size", 11)
	if hp_percent < 0.3 or fatigue_percent > 0.8:
		cond_label.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
	else:
		cond_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
	info_vbox.add_child(cond_label)

	# Stats
	var stats_label := Label.new()
	stats_label.text = "⚔%d 👁%d 🛡%d  💰%d/д" % [guard.strength, guard.perception, guard.endurance, guard.daily_wage]
	stats_label.add_theme_font_size_override("font_size", 11)
	stats_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	info_vbox.add_child(stats_label)

	# Assignment
	var assign_label := Label.new()
	if guard.squad_id >= 0:
		var squad: SquadData = SquadManager.get_squad(guard.squad_id)
		assign_label.text = "📋 " + (squad.squad_name if squad else "???")
		assign_label.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
	else:
		assign_label.text = "📋 Свободен"
		assign_label.add_theme_color_override("font_color", Color(0.8, 0.7, 0.4))
	assign_label.add_theme_font_size_override("font_size", 11)
	info_vbox.add_child(assign_label)

	# Detail button
	var btn := Button.new()
	btn.text = "ℹ"
	btn.custom_minimum_size = Vector2(32, 32)
	btn.pressed.connect(_show_guard_detail.bind(guard.id))
	hbox.add_child(btn)

	return card

# ====================== SQUADS TAB ======================

func _refresh_squads_list() -> void:
	for child in squads_tab.get_children():
		child.queue_free()

	# "New Squad" button
	var new_btn := Button.new()
	new_btn.text = "➕ Новый отряд"
	new_btn.pressed.connect(_create_new_squad)
	squads_tab.add_child(new_btn)

	# "New Route" button
	var route_btn := Button.new()
	route_btn.text = "🗺 Новый маршрут"
	route_btn.pressed.connect(_start_route_editor)
	squads_tab.add_child(route_btn)

	# Existing routes list
	var routes := RouteManager.get_all_routes()
	if not routes.is_empty():
		var routes_header := Label.new()
		routes_header.text = "📍 Маршруты: " + str(routes.size())
		routes_header.add_theme_font_size_override("font_size", 12)
		routes_header.add_theme_color_override("font_color", Color(0.6, 0.7, 0.8))
		squads_tab.add_child(routes_header)
		for route: PatrolRoute in routes:
			var route_row := HBoxContainer.new()
			route_row.add_theme_constant_override("separation", 4)
			squads_tab.add_child(route_row)
			var rlabel := Label.new()
			rlabel.text = "  • " + route.route_name + " (" + str(route.waypoints.size()) + " точек)"
			rlabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rlabel.add_theme_font_size_override("font_size", 11)
			rlabel.add_theme_color_override("font_color", Color(0.5, 0.6, 0.7))
			route_row.add_child(rlabel)
			var del_btn := Button.new()
			del_btn.text = "✕"
			del_btn.custom_minimum_size = Vector2(24, 24)
			del_btn.pressed.connect(_delete_route.bind(route.id))
			route_row.add_child(del_btn)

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
	detail_btn.text = "📋"
	detail_btn.tooltip_text = "Управление"
	detail_btn.pressed.connect(_show_squad_detail.bind(squad.id))
	btn_row.add_child(detail_btn)

	if squad.current_status == SquadData.SquadStatus.IDLE and squad.can_deploy():
		var patrol_btn := Button.new()
		patrol_btn.text = "🚶 Патруль"
		patrol_btn.pressed.connect(_deploy_squad.bind(squad.id))
		btn_row.add_child(patrol_btn)
	elif squad.current_status == SquadData.SquadStatus.ON_DUTY:
		var recall_btn := Button.new()
		recall_btn.text = "🔙 Отозвать"
		recall_btn.pressed.connect(_recall_squad.bind(squad.id))
		btn_row.add_child(recall_btn)

	var disband_btn := Button.new()
	disband_btn.text = "❌"
	disband_btn.tooltip_text = "Распустить"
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
	_add_detail_line("Усталость", "%.0f%%" % guard.fatigue)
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
	_add_detail_line("Оружие", guard.weapon.item_name if guard.weapon else "—")
	_add_detail_line("Доспех", guard.armor.item_name if guard.armor else "—")
	_add_detail_line("Аксессуар", guard.accessory.item_name if guard.accessory else "—")

	# Action buttons
	_add_detail_separator()
	
	if guard.squad_id == -1 and guard.status == GuardData.Status.HEALTHY:
		var train_btn := Button.new()
		train_btn.text = "🏋️ Тренировать"
		train_btn.pressed.connect(_show_training_popup.bind(guard.id))
		detail_content.add_child(train_btn)
		
	if guard.squad_id == -1:
		var assign_header := Label.new()
		assign_header.text = "Назначить в отряд:"
		assign_header.add_theme_font_size_override("font_size", 12)
		assign_header.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
		detail_content.add_child(assign_header)

		for squad: SquadData in SquadManager.get_all_squads():
			if not squad.is_full():
				var assign_btn := Button.new()
				assign_btn.text = "→ %s (%d/%d)" % [squad.squad_name, squad.get_size(), Constants.MAX_SQUAD_SIZE]
				assign_btn.pressed.connect(_assign_guard_to_squad.bind(guard.id, squad.id))
				detail_content.add_child(assign_btn)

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
	add_child(popup)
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

	# Add available guards
	if not squad.is_full():
		_add_detail_separator()
		var avail_header := Label.new()
		avail_header.text = "Добавить:"
		avail_header.add_theme_font_size_override("font_size", 12)
		avail_header.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
		detail_content.add_child(avail_header)

		for guard: GuardData in GuardManager.get_available_guards():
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
	_refresh_squads_list()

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
			_refresh_squads_list()
		)
		detail_content.add_child(btn)

func _start_route_editor() -> void:
	var editor: Node = get_tree().root.find_child("RouteEditor", true, false)
	if editor and editor.has_method("start_editing"):
		editor.start_editing()
		# Subscribe to close event to refresh UI
		if not editor.editor_closed.is_connected(_refresh_squads_list):
			editor.editor_closed.connect(_refresh_squads_list)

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
		
	RouteManager.delete_route(route_id)
	_refresh_squads_list()
	
	# Need to trigger map redraw
	var city_map = get_tree().root.find_child("CityMap", true, false)
	if city_map and city_map.has_method("_update_routes_and_markers"):
		city_map._update_routes_and_markers()

func _recall_squad(squad_id: int) -> void:
	SquadManager.recall_squad(squad_id)
	_refresh_squads_list()

func _disband_squad(squad_id: int) -> void:
	SquadManager.disband_squad(squad_id)
	_refresh_squads_list()
	_refresh_guards_list()

func _assign_guard_to_squad(guard_id: int, squad_id: int) -> void:
	SquadManager.add_member(squad_id, guard_id)
	_refresh_guards_list()
	_refresh_squads_list()
	# Refresh detail if open
	if detail_panel.visible:
		if selected_squad_id == squad_id:
			_show_squad_detail(squad_id)
		elif selected_guard_id == guard_id:
			_show_guard_detail(guard_id)

func _remove_from_squad(squad_id: int, guard_id: int) -> void:
	SquadManager.remove_member(squad_id, guard_id)
	_refresh_guards_list()
	_show_squad_detail(squad_id)

func _fire_guard(guard_id: int) -> void:
	GuardManager.fire_guard(guard_id)
	detail_panel.visible = false
	_refresh_guards_list()

func _generate_candidates() -> void:
	hire_candidates.clear()
	# Generate 3-5 random candidates
	var count: int = randi_range(3, 5)
	var quality: float = ReputationManager.get_recruit_modifier()
	var gen: Node = get_tree().root.find_child("GuardGenerator", true, false)
	if gen == null:
		return
	for i in range(count):
		var candidate: GuardData = gen.generate_guard(quality * randf_range(0.7, 1.3))
		hire_candidates.append(candidate)
	_refresh_hire_list()

func _hire_candidate(guard: GuardData, cost: int) -> void:
	if not EconomyManager.spend_gold(cost, "найм"):
		EventBus.notification_requested.emit("Недостаточно золота!", "warning")
		return
	GuardManager.hire_guard(guard)
	hire_candidates.erase(guard)
	_refresh_hire_list()
	_refresh_guards_list()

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
				_refresh_shop()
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
	_refresh_guards_list()

# ====================== INVESTIGATIONS TAB ======================

func _refresh_investigations_list() -> void:
	if not is_instance_valid(inv_tab): return
	for child in inv_tab.get_children():
		child.queue_free()

	var invs = InvestigationManager.active_investigations
	if invs.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет активных расследований"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		inv_tab.add_child(empty_label)
		return

	for inv in invs:
		var card := _create_inv_card(inv)
		inv_tab.add_child(card)

func _create_inv_card(inv: InvestigationData) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.18, 0.16, 0.2, 0.8)
	card_style.corner_radius_top_left = 4
	card_style.corner_radius_top_right = 4
	card_style.corner_radius_bottom_left = 4
	card_style.corner_radius_bottom_right = 4
	card_style.content_margin_left = 8
	card_style.content_margin_right = 8
	card_style.content_margin_top = 6
	card_style.content_margin_bottom = 6
	if inv.current_phase in [InvestigationData.InvestigationPhase.INTERROGATION, InvestigationData.InvestigationPhase.DECISION_POINT]:
		card_style.border_color = Color(0.8, 0.6, 0.2, 0.8)
		card_style.border_width_left = 2
	card.add_theme_stylebox_override("panel", card_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	card.add_child(hbox)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info_vbox)

	var name_label := Label.new()
	var phase_str = ""
	match inv.current_phase:
		InvestigationData.InvestigationPhase.OPENED: phase_str = "Открыто"
		InvestigationData.InvestigationPhase.GATHERING_CLUES: phase_str = "Поиск улик"
		InvestigationData.InvestigationPhase.INTERROGATION: phase_str = "❗Допрос"
		InvestigationData.InvestigationPhase.DECISION_POINT: phase_str = "❗Решение"
		InvestigationData.InvestigationPhase.OPERATION: phase_str = "❗Операция"
	
	name_label.text = "🔍 %s [%s]" % [inv.title, phase_str]
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	info_vbox.add_child(name_label)
	
	var progress := Label.new()
	progress.text = "Улики: %d/%d | Срок: %d дн." % [inv.clues_found, inv.clues_required, inv.get_days_remaining()]
	progress.add_theme_font_size_override("font_size", 11)
	progress.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	info_vbox.add_child(progress)

	var assign_label := Label.new()
	if inv.assigned_squad_id >= 0:
		var squad: SquadData = SquadManager.get_squad(inv.assigned_squad_id)
		assign_label.text = "Ведёт: " + (squad.squad_name if squad else "ОШИБКА")
		assign_label.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
	else:
		assign_label.text = "Не назначен отряд"
		assign_label.add_theme_color_override("font_color", Color(0.8, 0.4, 0.4))
	assign_label.add_theme_font_size_override("font_size", 11)
	info_vbox.add_child(assign_label)

	var btn := Button.new()
	btn.text = "Дело"
	btn.custom_minimum_size = Vector2(50, 32)
	btn.pressed.connect(_show_inv_detail.bind(inv.investigation_id))
	hbox.add_child(btn)

	return card

func _show_inv_detail(inv_id: int) -> void:
	var inv = null
	for i in InvestigationManager.active_investigations:
		if i.investigation_id == inv_id:
			inv = i
			break
	if inv == null:
		detail_panel.visible = false
		return

	for child in detail_content.get_children():
		child.queue_free()
	detail_panel.visible = true

	var header := Label.new()
	header.text = inv.title
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", Color.WHITE)
	detail_content.add_child(header)

	var close_btn := Button.new()
	close_btn.text = "✕ Закрыть"
	close_btn.pressed.connect(func(): detail_panel.visible = false)
	detail_content.add_child(close_btn)

	_add_detail_separator()
	
	var desc := Label.new()
	desc.text = inv.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	detail_content.add_child(desc)
	
	_add_detail_separator()
	_add_detail_line("Район", inv.district)
	var ds = ""
	if inv.days_elapsed > 0: ds = "День %d из %d" % [inv.days_elapsed, inv.days_limit]
	else: ds = "%d дней на раскрытие" % inv.days_limit
	_add_detail_line("Срок", ds)
	
	if inv.clues_found > 0:
		_add_detail_separator()
		var cl_hdr := Label.new()
		cl_hdr.text = "Найденные улики:"
		cl_hdr.add_theme_font_size_override("font_size", 13)
		cl_hdr.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
		detail_content.add_child(cl_hdr)
		
		for c in inv.clue_descriptions:
			var cl := Label.new()
			cl.text = "• " + c
			cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl.add_theme_font_size_override("font_size", 11)
			cl.add_theme_color_override("font_color", Color(0.6, 0.7, 0.8))
			detail_content.add_child(cl)
	
	_add_detail_separator()
	
	# Действия
	if inv.current_phase == InvestigationData.InvestigationPhase.OPENED:
		var lbl = Label.new()
		lbl.text = "Назначьте отряд для начала сбора улик:"
		detail_content.add_child(lbl)
		
		for squad in SquadManager.get_all_squads():
			if squad.current_status == SquadData.SquadStatus.IDLE:
				var btn = Button.new()
				btn.text = "Назначить: %s" % squad.squad_name
				btn.pressed.connect(func():
					InvestigationManager.assign_squad(inv.investigation_id, squad.id)
					_show_inv_detail(inv_id)
				)
				detail_content.add_child(btn)
	
	elif inv.current_phase == InvestigationData.InvestigationPhase.INTERROGATION:
		var btn = Button.new()
		btn.text = "🗣 Провести допрос свидетеля/подозреваемого"
		btn.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
		btn.pressed.connect(func():
			var res = InvestigationManager.conduct_interrogation(inv.investigation_id)
			var popup = AcceptDialog.new()
			popup.title = "Результат допроса"
			popup.dialog_text = res.get("text", "")
			add_child(popup)
			popup.popup_centered(Vector2(300, 200))
			_show_inv_detail(inv_id)
		)
		detail_content.add_child(btn)
		
	elif inv.current_phase == InvestigationData.InvestigationPhase.DECISION_POINT:
		var lbl = Label.new()
		lbl.text = "Дело почти раскрыто. Примите решение:"
		lbl.add_theme_color_override("font_color", Color(1, 0.5, 0.5))
		detail_content.add_child(lbl)
		
		for d in inv.available_decisions:
			var btn = Button.new()
			btn.text = d.text
			btn.tooltip_text = d.description
			btn.pressed.connect(func():
				var r = InvestigationManager.make_decision(inv.investigation_id, d.id)
				if r.has("error"):
					EventBus.notification_requested.emit(r.error, "error")
				else:
					_show_inv_detail(inv_id)
			)
			detail_content.add_child(btn)
			
	elif inv.current_phase == InvestigationData.InvestigationPhase.OPERATION:
		var btn = Button.new()
		btn.text = "⚔ Начать финальную операцию!"
		btn.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
		btn.pressed.connect(func():
			var squad_id = inv.assigned_squad_id
			var res = InvestigationManager.execute_operation(inv.investigation_id, squad_id)
			var text = ""
			if res.success:
				text = "Успех! Взято преступников: %d. Золото: %d" % [res.combat_result.criminals_caught, res.reward_gold]
			else:
				text = "Провал операции! Преступники сбежали."
			var popup = AcceptDialog.new()
			popup.title = "Рапорт операции"
			popup.dialog_text = text
			add_child(popup)
			popup.popup_centered(Vector2(300, 200))
			detail_panel.visible = false
			_refresh_investigations_list()
		)
		detail_content.add_child(btn)

# ====================== GANGS TAB ======================

func _refresh_gangs_list() -> void:
	if not is_instance_valid(gang_tab): return
	for child in gang_tab.get_children():
		child.queue_free()

	var gangs = GangManager.get_known_gangs()
	if gangs.is_empty():
		var empty_label := Label.new()
		empty_label.text = "ОПГ не обнаружены"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		gang_tab.add_child(empty_label)
		return

	for gang in gangs:
		var card := _create_gang_card(gang)
		gang_tab.add_child(card)

func _create_gang_card(gang: GangData) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.2, 0.1, 0.1, 0.8)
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
	card.add_child(vbox)
	
	var title = Label.new()
	title.text = "💀 " + gang.gang_name
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
	vbox.add_child(title)
	
	var info = Label.new()
	var status = ""
	match gang.status:
		GangData.GangStatus.KNOWN, GangData.GangStatus.SUSPECTED: status = "Активна"
		GangData.GangStatus.WEAKENED: status = "Ослаблена"
		GangData.GangStatus.DESTROYED: status = "Уничтожена"
	info.text = "Лидер: %s | Район: %s\nСтатус: %s | Сила: %d/20" % [
		gang.leader_name if gang.is_revealed else "???",
		gang.territory_district,
		status,
		gang.strength
	]
	info.add_theme_font_size_override("font_size", 11)
	info.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(info)
	
	return card
