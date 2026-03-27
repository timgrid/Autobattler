extends CanvasLayer
## Day report popup. Shows at the end of each day.

var panel: PanelContainer
var content: VBoxContainer
var is_visible: bool = false

func _ready() -> void:
	layer = 10
	visible = false
	EventBus.day_report_ready.connect(_show_report)
	_build_ui()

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

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)

func _show_report(report: Dictionary) -> void:
	# Defer to next frame so UI can update
	call_deferred("_show_report_deferred", report)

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
	var guards := GuardManager.get_alive_guards()
	_add_stat("Стражников на службе", str(guards.size()))
	var total_wages: int = 0
	for g: GuardData in guards:
		total_wages += g.daily_wage
	_add_stat("Общий фонд зарплат", "%d💰/день" % total_wages)

	var injured: int = 0
	for g2: GuardData in guards:
		if g2.status == GuardData.Status.INJURED_LIGHT or g2.status == GuardData.Status.INJURED_HEAVY:
			injured += 1
	if injured > 0:
		_add_stat("Раненых", str(injured), Color.ORANGE)
	_add_stat("Боевых потерь (всего)", str(GameManager.total_guards_lost), Color.RED if GameManager.total_guards_lost > 0 else Color.WHITE)

	# === Crime stats ===
	_add_section("⚔ Преступность")
	var crime_stats: Dictionary = CrimeManager.get_day_stats()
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
	_add_stat("Золото", str(EconomyManager.gold))
	_add_stat("Доход за день", "+%d" % EconomyManager.last_day_income, Color.GREEN)
	_add_stat("Расход за день", "-%d" % EconomyManager.last_day_expenses, Color.ORANGE_RED)
	var balance: int = EconomyManager.get_daily_balance()
	var balance_color: Color = Color.GREEN if balance >= 0 else Color.RED
	_add_stat("Баланс", "%+d" % balance, balance_color)

	# === Reputation ===
	_add_section("⭐ Репутация")
	_add_stat("Общая", "%.0f%%" % ReputationManager.overall_reputation)
	_add_stat("Уровень", _translate_reputation(ReputationManager.get_reputation_level()))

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

	# === Continue button ===
	var sep2 := HSeparator.new()
	content.add_child(sep2)

	var continue_btn := Button.new()
	continue_btn.text = "▶ Следующий день"
	continue_btn.custom_minimum_size = Vector2(200, 50)
	continue_btn.pressed.connect(_on_continue)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.2, 0.4, 0.2, 0.9)
	btn_style.corner_radius_top_left = 8
	btn_style.corner_radius_top_right = 8
	btn_style.corner_radius_bottom_left = 8
	btn_style.corner_radius_bottom_right = 8
	continue_btn.add_theme_stylebox_override("normal", btn_style)
	continue_btn.add_theme_font_size_override("font_size", 18)

	var center := CenterContainer.new()
	center.add_child(continue_btn)
	content.add_child(center)

func _on_continue() -> void:
	visible = false
	is_visible = false
	GameManager.proceed_to_planning()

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
