extends CanvasLayer
## Day report popup. Shows at the end of each day.

var panel: PanelContainer
var content: VBoxContainer
var is_visible: bool = false
var footer: HBoxContainer
var continue_button: Button

func _ready() -> void:
	layer = 10
	visible = false
	EventBus.day_report_ready.connect(_show_report)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.new_game_requested.connect(_dismiss_transient_report)
	_build_ui()

func _on_game_loaded(_slot: int) -> void:
	_dismiss_transient_report()

func _dismiss_transient_report() -> void:
	visible = false
	is_visible = false
	if content:
		for child in content.get_children():
			child.queue_free()

func _build_ui() -> void:
	# Dimming overlay
	var overlay := ColorRect.new()
	overlay.name = "Overlay"
	overlay.anchor_right = 1
	overlay.anchor_bottom = 1
	overlay.color = Color(0, 0, 0, 0.6)
	add_child(overlay)

	# Center panel
	panel = PanelContainer.new()
	panel.anchor_left = 0.15
	panel.anchor_right = 0.85
	panel.anchor_top = 0.1
	panel.anchor_bottom = 0.9

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.15, 0.97)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.border_color = Color(0.4, 0.35, 0.25)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_width_left = 2
	style.border_width_right = 2
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var layout := VBoxContainer.new()
	panel.add_child(layout)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)

	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)

	footer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.custom_minimum_size.y = 56
	layout.add_child(footer)
	continue_button = Button.new()
	continue_button.text = "▶ Продолжить"
	continue_button.custom_minimum_size = Vector2(220, 44)
	continue_button.pressed.connect(_on_continue)
	footer.add_child(continue_button)

func _show_report(report: Dictionary) -> void:
	# Defer to next frame so UI can update
	call_deferred("_show_report_deferred", report.duplicate(true))

func _show_report_deferred(report: Dictionary) -> void:
	for child in content.get_children():
		child.queue_free()

	visible = true
	is_visible = true

	# Title
	var title := Label.new()
	title.text = "📜 Отчёт за день %d" % report.get("day", 0)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var sep := HSeparator.new()
	content.add_child(sep)

	# === Guard stats ===
	_add_section("👤 Стража")
	_add_stat("Стражников на службе", str(report.get("guard_count", 0)))
	_add_stat("Общий фонд зарплат", "%d💰/день" % report.get("total_guard_wages", 0))
	var injured_count: int = report.get("injured_count", 0)
	if injured_count > 0:
		_add_stat("Раненых", str(injured_count), Color.ORANGE)
	var guards_lost: int = report.get("total_guards_lost", 0)
	_add_stat("Боевых потерь (всего)", str(guards_lost), Color.RED if guards_lost > 0 else Color.WHITE)

	# === Crime stats ===
	_add_section("⚔ Преступность")
	var crime_stats: Dictionary = report.get("crime_stats", {})
	_add_stat("Произошло сегодня", str(crime_stats.get("occurred", 0)))
	_add_stat("Раскрыто (всего)", str(crime_stats.get("resolved", 0)), Color.GREEN)
	_add_stat("Нераскрытых дел", str(crime_stats.get("active", 0)), Color.YELLOW if crime_stats.get("active", 0) > 0 else Color.WHITE)
	_add_stat("Глухих дел", str(crime_stats.get("cold", 0)), Color.RED if crime_stats.get("cold", 0) > 0 else Color.WHITE)
	
	_add_stat("Активных расследований", str(report.get("active_investigations", 0)), Color.MEDIUM_PURPLE)
	_add_stat("Известных банд", str(report.get("gangs_known", 0)), Color.INDIAN_RED)
	if report.get("active_events", 0) > 0:
		_add_stat("Текущие городские события", str(report.get("active_events", 0)), Color.GOLD)

	# === Economy ===
	_add_section("💰 Экономика")
	_add_stat("Золото", str(report.get("gold", 0)))
	_add_stat("Доход за день", "+%d" % report.get("income", 0), Color.GREEN)
	_add_stat("Расход за день", "-%d" % report.get("expenses", 0), Color.ORANGE_RED)
	var balance: int = report.get("daily_balance", 0)
	var balance_color: Color = Color.GREEN if balance >= 0 else Color.RED
	_add_stat("Баланс", "%+d" % balance, balance_color)

	# === Morale & Fatigue ===
	_add_section("📊 Состояние гарнизона")
	var morale_val: float = report.get("avg_morale", 75.0)
	var fatigue_val: float = report.get("avg_fatigue", 0.0)
	var morale_color: Color = Color.GREEN if morale_val > 60 else (Color.YELLOW if morale_val > 30 else Color.RED)
	var fatigue_color: Color = Color.GREEN if fatigue_val < 0.3 else (Color.YELLOW if fatigue_val < 0.6 else Color.RED)
	_add_stat("Средняя мораль", "%.0f%%" % morale_val, morale_color)
	_add_stat("Средняя усталость", "%.0f%%" % (fatigue_val * 100), fatigue_color)
	if report.get("damaged_equip_count", 0) > 0:
		_add_stat("Повреждённое снаряжение", "%d стражников" % report.get("damaged_equip_count", 0), Color.ORANGE)
		_add_stat("Стоимость ремонта", "%d💰" % report.get("total_repair_cost", 0), Color.ORANGE)

	# === Investigations ===
	if report.get("active_investigations", 0) > 0:
		_add_section("🔍 Расследования")
		for inv in InvestigationManager.active_investigations:
			var phase_names := {0: "Открыто", 1: "Сбор улик", 2: "Улика найдена", 3: "Допрос",
				4: "Решение", 5: "Операция", 6: "Раскрыто", 7: "Провалено", 8: "Висяк"}
			var phase_text: String = phase_names.get(inv.current_phase, "?")
			var days_left: int = inv.get_days_remaining()
			var inv_color: Color = Color.GREEN if days_left > 5 else (Color.YELLOW if days_left > 2 else Color.RED)
			_add_stat(inv.title, "%s | %d дн." % [phase_text, days_left], inv_color)

	# === Gangs ===
	if report.get("gangs_known", 0) > 0:
		_add_section("🏴 Банды")
		for gang in GangManager.get_known_gangs():
			var status_name := {0: "?", 1: "Подозревается", 2: "Известна", 3: "Ослаблена", 4: "Уничтожена"}
			_add_stat(gang.gang_name, "Сила: %d | %s" % [gang.strength, status_name.get(gang.status, "?")], Color.INDIAN_RED)

	# === Events ===
	if report.get("active_events", 0) > 0:
		_add_section("🔔 Городские события")
		for ev in EventManager.active_events:
			var days_left: int = ev.duration_days - ev.days_active
			_add_stat(ev.title, "%d дн. осталось" % days_left, Color.GOLD)

	# === Reputation ===
	_add_section("⭐ Репутация")
	_add_stat("Общая", "%.0f%%" % report.get("overall_reputation", 0.0))
	_add_stat("Уровень", _translate_reputation(report.get("reputation_level", "average")))

	# === Factions ===
	_add_section("🏛 Фракции")
	for faction in FactionManager.get_all_factions():
		var level_name := FactionManager._translate_level(faction.get_standing_level())
		var faction_color: Color
		match faction.get_standing_level():
			"allied": faction_color = Color.GREEN
			"friendly": faction_color = Color.CYAN
			"neutral": faction_color = Color.WHITE
			"displeased": faction_color = Color.ORANGE
			"hostile": faction_color = Color.RED
			_: faction_color = Color.WHITE
		_add_stat(faction.faction_name, "%s (%.0f)" % [level_name, faction.standing], faction_color)

	# === Buildings ===
	var upgrading_buildings: Array = []
	for building in BuildingManager.get_all_buildings():
		if building.is_upgrading:
			upgrading_buildings.append(building)
	if not upgrading_buildings.is_empty():
		_add_section("🔨 Строительство")
		for b in upgrading_buildings:
			_add_stat("%s %s" % [b.icon, b.building_name], "Улучшение: %d дн." % b.upgrade_days_left, Color.YELLOW)

	# === Districts ===
	_add_section("🏘 Районы")
	for district: DistrictData in DistrictManager.get_all_districts():
		var danger_color: Color
		match district.get_danger_level():
			"low": danger_color = Color.GREEN
			"medium": danger_color = Color.YELLOW
			"high": danger_color = Color.ORANGE
			"critical": danger_color = Color.RED
			_: danger_color = Color.WHITE
		_add_stat(district.district_name, "Угроза: %s (%.0f%%)" % [_translate_danger(district.get_danger_level()), district.current_crime_rate * 100], danger_color)

func _on_continue() -> void:
	visible = false
	is_visible = false
	GameManager.proceed_to_planning()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_continue()
		get_viewport().set_input_as_handled()

func _add_section(title_text: String) -> void:
	var sep := HSeparator.new()
	content.add_child(sep)
	var label := Label.new()
	label.text = title_text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	content.add_child(label)

func _add_stat(label_text: String, value_text: String, color: Color = Color.WHITE) -> void:
	var hbox := HBoxContainer.new()
	content.add_child(hbox)

	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	hbox.add_child(label)

	var value := Label.new()
	value.text = value_text
	value.add_theme_font_size_override("font_size", 14)
	value.add_theme_color_override("font_color", color)
	hbox.add_child(value)

func _translate_reputation(level: String) -> String:
	match level:
		"excellent": return "Отличная"
		"good": return "Хорошая"
		"average": return "Средняя"
		"poor": return "Плохая"
		"terrible": return "Ужасная"
	return level

func _translate_danger(level: String) -> String:
	match level:
		"low": return "Низкая"
		"medium": return "Средняя"
		"high": return "Высокая"
		"critical": return "Критическая"
	return level
