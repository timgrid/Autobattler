extends RefCounted
## Category controller for city economy, buildings, factions, and statistics.

var _panel: Node

var stats_tab:
	get:
		return _panel.get("stats_tab")

var buildings_tab:
	get:
		return _panel.get("buildings_tab")

var factions_tab:
	get:
		return _panel.get("factions_tab")

func _init(panel: Node) -> void:
	_panel = panel

func refresh(subtab: int) -> void:
	match subtab:
		0:
			_refresh_buildings_list()
		1:
			_refresh_factions_list()
		2:
			_refresh_stats()

func _refresh_active_tab() -> void:
	_panel.call("_refresh_active_tab")

# ====================== STATS TAB ======================

func _refresh_stats() -> void:
	for child in stats_tab.get_children():
		child.queue_free()

	var header := Label.new()
	header.text = "📊 Статистика кампании"
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", Color.GOLD)
	stats_tab.add_child(header)

	stats_tab.add_child(HSeparator.new())

	_add_stat_line("🗓 Дней сыграно", str(StatsTracker.days_played))
	_add_stat_line("💰 Заработано золота", str(StatsTracker.total_gold_earned), Color.GREEN)
	_add_stat_line("💸 Потрачено золота", str(StatsTracker.total_gold_spent), Color.ORANGE_RED)

	stats_tab.add_child(HSeparator.new())

	_add_stat_line("🔴 Преступлений всего", str(StatsTracker.total_crimes_occurred))
	_add_stat_line("✅ Раскрыто", str(StatsTracker.total_crimes_resolved), Color.GREEN)
	_add_stat_line("❄ Глухих дел", str(StatsTracker.total_crimes_cold), Color.CORNFLOWER_BLUE)

	stats_tab.add_child(HSeparator.new())

	_add_stat_line("👤 Нанято стражников", str(StatsTracker.total_guards_hired))
	_add_stat_line("💀 Погибло стражников", str(StatsTracker.total_guards_lost), Color.RED)

	stats_tab.add_child(HSeparator.new())

	_add_stat_line("🔍 Расследований закрыто", str(StatsTracker.total_investigations_resolved))
	_add_stat_line("❌ Провалено расследований", str(StatsTracker.total_investigations_failed), Color.RED)
	_add_stat_line("🏴 Банд уничтожено", str(StatsTracker.total_gangs_destroyed))

	stats_tab.add_child(HSeparator.new())

	_add_stat_line("⭐ Макс. репутация", "%.0f%%" % StatsTracker.highest_reputation, Color.GREEN)
	_add_stat_line("⬇ Мин. репутация", "%.0f%%" % StatsTracker.lowest_reputation, Color.RED)

func _add_stat_line(label_text: String, value_text: String, color: Color = Color.WHITE) -> void:
	var hbox := HBoxContainer.new()
	stats_tab.add_child(hbox)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	hbox.add_child(label)
	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 12)
	value.add_theme_color_override("font_color", color)
	hbox.add_child(value)


# ====================== BUILDINGS TAB ======================

func _refresh_buildings_list() -> void:
	for child in buildings_tab.get_children():
		child.queue_free()

	var buildings := BuildingManager.get_all_buildings()
	if buildings.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет доступных зданий"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		buildings_tab.add_child(empty_label)
		return

	for building: BuildingData in buildings:
		var card := _create_building_card(building)
		buildings_tab.add_child(card)

func _create_building_card(building: BuildingData) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.14, 0.18, 0.2, 0.8)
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

	var hbox_title := HBoxContainer.new()
	hbox_title.add_theme_constant_override("separation", 6)
	vbox.add_child(hbox_title)

	var title := Label.new()
	title.text = "%s · уровень %d/%d" % [building.building_name, building.level, building.max_level]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	hbox_title.add_child(title)

	if building.is_upgrading:
		var prog := Label.new()
		prog.text = "Улучшение · %d дн." % building.upgrade_days_left
		prog.add_theme_font_size_override("font_size", 11)
		prog.add_theme_color_override("font_color", Color.YELLOW)
		hbox_title.add_child(prog)
	elif building.can_upgrade():
		var cost := building.get_upgrade_cost()
		var btn := Button.new()
		btn.text = "УЛУЧШИТЬ · %d" % cost
		btn.tooltip_text = "Стоимость: %d золота" % cost
		btn.custom_minimum_size = Vector2(112, 36)
		btn.disabled = not EconomyManager.can_afford(cost)
		btn.pressed.connect(_upgrade_building.bind(building.id))
		hbox_title.add_child(btn)

	var desc := Label.new()
	desc.text = building.description
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc)

	return card

func _upgrade_building(building_id: String) -> void:
	if BuildingManager.upgrade_building(building_id):
		_refresh_active_tab()

# ====================== FACTIONS TAB ======================

func _refresh_factions_list() -> void:
	for child in factions_tab.get_children():
		child.queue_free()

	var factions := FactionManager.get_all_factions()
	if factions.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Нет данных о фракциях"
		empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		factions_tab.add_child(empty_label)
		return

	for faction: FactionData in factions:
		var card := _create_faction_card(faction)
		factions_tab.add_child(card)

func _create_faction_card(faction: FactionData) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := StyleBoxFlat.new()

	# Color based on standing
	var stand_color: Color
	if faction.standing >= 70: stand_color = Color(0.1, 0.2, 0.1, 0.8)
	elif faction.standing >= 40: stand_color = Color(0.15, 0.15, 0.2, 0.8)
	else: stand_color = Color(0.2, 0.1, 0.1, 0.8)
	card_style.bg_color = stand_color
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

	var title := Label.new()
	var level_str := FactionManager.get_standing_level(faction.id)
	var level_icon: String
	match level_str:
		"allied": level_icon = "💚"
		"friendly": level_icon = "🟢"
		"neutral": level_icon = "🟡"
		"displeased": level_icon = "🟠"
		"hostile": level_icon = "🔴"
		_: level_icon = "⚪"
	title.text = "%s %s (%.0f)" % [level_icon, faction.faction_name, faction.standing]
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = faction.description
	desc.add_theme_font_size_override("font_size", 10)
	desc.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc)

	# Active quest
	if faction.has_quest():
		var quest_label := Label.new()
		quest_label.text = "📜 %s (осталось %d дн.)" % [faction.active_quest.get("title", ""), faction.active_quest.get("days_left", 0)]
		quest_label.add_theme_font_size_override("font_size", 11)
		quest_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
		vbox.add_child(quest_label)

	# Bonus info
	var bonus_label := Label.new()
	match faction.id:
		"council": bonus_label.text = "💰 Бюджет: %+.0f%%" % ((faction.standing - 50) * 0.2)
		"guild": bonus_label.text = "🏪 Цены: %+.0f%%" % ((50 - faction.standing) * 0.2)
		"church": bonus_label.text = "🏥 Лечение: %+.0f%%" % ((50 - faction.standing) * 0.3)
		"thieves": bonus_label.text = "🔍 Инфо о бандах: %+.0f%%" % ((faction.standing - 30) * 0.2)
	bonus_label.add_theme_font_size_override("font_size", 10)
	bonus_label.add_theme_color_override("font_color", Color(0.6, 0.7, 0.6))
	vbox.add_child(bonus_label)

	return card
