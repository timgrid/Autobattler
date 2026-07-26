extends CanvasLayer
## Floating tooltip that shows information about districts, crimes, and landmarks.

const MIN_TOOLTIP_WIDTH := 300.0
const MAX_TOOLTIP_WIDTH := 430.0
const TOOLTIP_PADDING := Vector2(24.0, 16.0)
const TOOLTIP_OFFSET := Vector2(15.0, 15.0)

var tooltip_panel: PanelContainer
var tooltip_content: VBoxContainer
var _follow_mouse: bool = false

func _ready() -> void:
	layer = 5
	_build_ui()
	EventBus.game_loaded.connect(func(_slot: int): hide_tooltip())
	EventBus.new_game_requested.connect(hide_tooltip)

func _build_ui() -> void:
	tooltip_panel = PanelContainer.new()
	tooltip_panel.name = "TooltipPanel"
	tooltip_panel.visible = false
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.custom_minimum_size = Vector2(MIN_TOOLTIP_WIDTH, 0.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.12, 0.97)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.border_color = Color(0.44, 0.47, 0.62, 0.9)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 8
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	tooltip_panel.add_theme_stylebox_override("panel", style)
	add_child(tooltip_panel)

	tooltip_content = VBoxContainer.new()
	tooltip_content.add_theme_constant_override("separation", 6)
	tooltip_content.custom_minimum_size = Vector2(MIN_TOOLTIP_WIDTH - TOOLTIP_PADDING.x, 0.0)
	tooltip_panel.add_child(tooltip_content)

func show_district_info(district: DistrictData, screen_pos: Vector2) -> void:
	_clear()
	_add_title("Район", district.district_name, _get_district_accent(district.district_type))
	_add_tag_row([
		{"text": _get_district_type_name(district.district_type), "color": _get_district_accent(district.district_type)},
		{"text": "Население %d" % district.population, "color": Color(0.32, 0.60, 0.82)},
		{"text": "Богатство %d/5" % district.wealth_level, "color": Color(0.78, 0.66, 0.30)},
	])

	_add_section("Состояние района")
	_add_metric_line("Угроза", _get_danger_text(district.get_danger_level()), _get_danger_color(district.get_danger_level()))
	_add_metric_line("Преступность", "%.0f%%" % (district.current_crime_rate * 100.0))
	_add_metric_line("Покрытие патрулями", "%.0f%%" % (district.patrol_coverage * 100.0), Color(0.56, 0.86, 0.63))
	_add_metric_line("Репутация", "%.0f" % district.reputation, Color(0.84, 0.78, 0.95))

	_show_at(screen_pos)

func show_crime_info(crime: CrimeEvent, screen_pos: Vector2) -> void:
	_clear()
	_add_title("Инцидент", _get_crime_type_name(crime.crime_type), Color(0.90, 0.30, 0.30))
	_add_tag_row([
		{"text": _get_crime_severity_name(crime.severity), "color": _get_crime_severity_color(crime.severity)},
		{"text": "%d преступников" % crime.perpetrator_count, "color": Color(0.52, 0.74, 0.92)},
		{"text": "Угроза %.1f" % crime.get_total_threat(), "color": Color(0.94, 0.70, 0.32)},
	])

	_add_section("Сводка")
	_add_metric_line("Награда", "%d золота / %.0f репутации" % [crime.reward_gold, crime.reward_reputation], Color(0.95, 0.85, 0.45))

	var district: DistrictData = DistrictManager.get_district(crime.district_id)
	if district:
		_add_metric_line("Район", district.district_name, _get_district_accent(district.district_type))

	if crime.days_until_cold > 0:
		var remaining: int = crime.days_until_cold - crime.days_active
		_add_metric_line("Осталось дней", str(remaining), Color.ORANGE if remaining <= 2 else Color.WHITE)

	_add_section("Реакция")

	if crime.responding_squad_id >= 0:
		var responding_squad: SquadData = SquadManager.get_squad(crime.responding_squad_id)
		_add_notice(
			"На вызов уже едет %s" % (responding_squad.squad_name if responding_squad else "отряд"),
			Color(0.95, 0.80, 0.35)
		)

	var idle_squads: Array[SquadData] = []
	for squad: SquadData in SquadManager.get_all_squads():
		if squad.can_deploy():
			idle_squads.append(squad)

	if crime.responding_squad_id >= 0:
		pass
	elif idle_squads.is_empty():
		_add_notice("Нет свободных отрядов", Color(0.82, 0.48, 0.48))
	else:
		for squad: SquadData in idle_squads:
			var button := Button.new()
			button.text = "Отправить %s" % squad.squad_name
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size = Vector2(0.0, 34.0)
			button.mouse_filter = Control.MOUSE_FILTER_STOP
			_style_action_button(button)
			button.pressed.connect(_send_squad_to_crime.bind(squad.id, crime))
			tooltip_content.add_child(button)

	_show_at(screen_pos)

func _send_squad_to_crime(squad_id: int, crime: CrimeEvent) -> void:
	hide_tooltip()
	CrimeManager.assign_squad(crime.id, squad_id)

func show_building_info(building_layout, screen_pos: Vector2) -> void:
	_clear()
	var title: String = building_layout.building_name if building_layout.building_name != "" else "Городское здание"
	_add_title("Здание", title, Color(0.86, 0.72, 0.36))

	var district: DistrictData = DistrictManager.get_district(building_layout.district_id)
	var tags: Array = [{"text": "Ландмарк", "color": Color(0.74, 0.64, 0.34)}]
	if district:
		tags.append({"text": district.district_name, "color": _get_district_accent(district.district_type)})
	_add_tag_row(tags)

	var building_data: BuildingData = null
	if building_layout.building_id != "":
		building_data = BuildingManager.get_building(building_layout.building_id)

	if building_data:
		_add_section("Состояние")
		_add_metric_line("Уровень", "%d/%d" % [building_data.level, building_data.max_level], Color(0.76, 0.86, 0.95))
		if building_data.is_upgrading:
			_add_metric_line("Улучшение", "Осталось %d дн." % building_data.upgrade_days_left, Color.ORANGE)

		_add_section("Описание")
		_add_paragraph(building_data.description)
	else:
		_add_section("Описание")
		_add_paragraph("Ключевое городское здание, влияющее на жизнь квартала.")

	match building_layout.building_id:
		"barracks":
			_add_section("Эффект")
			_add_metric_line("Стражников", str(GuardManager.get_guard_count()), Color(0.56, 0.86, 0.63))
		"prison":
			_add_section("Эффект")
			_add_paragraph("Пассивный доход от заключённых.")
		"market":
			_add_section("Эффект")
			_add_paragraph("Даёт дополнительный дневной доход.")
		"tavern":
			_add_section("Эффект")
			_add_paragraph("Снимает усталость и повышает мораль.")
		"city_hall":
			_add_section("Эффект")
			_add_paragraph("Усиливает отношения с городским советом.")

	_show_at(screen_pos)

func hide_tooltip() -> void:
	tooltip_panel.visible = false
	_follow_mouse = false

func _clear() -> void:
	for child in tooltip_content.get_children():
		tooltip_content.remove_child(child)
		child.free()

func _add_title(kicker: String, text: String, accent: Color) -> void:
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 2)
	tooltip_content.add_child(wrapper)

	var kicker_label := Label.new()
	kicker_label.text = kicker.to_upper()
	kicker_label.add_theme_font_size_override("font_size", 10)
	kicker_label.add_theme_color_override("font_color", accent)
	wrapper.add_child(kicker_label)

	var title_label := Label.new()
	title_label.text = text
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	wrapper.add_child(title_label)

func _add_section(text: String) -> void:
	var section := Label.new()
	section.text = text
	section.add_theme_font_size_override("font_size", 11)
	section.add_theme_color_override("font_color", Color(0.60, 0.66, 0.82))
	tooltip_content.add_child(section)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.color = Color(0.28, 0.31, 0.40, 0.8)
	tooltip_content.add_child(line)

func _add_metric_line(key: String, value: String, color: Color = Color.WHITE) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_row_style())
	tooltip_content.add_child(card)

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var key_label := Label.new()
	key_label.text = key
	key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_label.add_theme_font_size_override("font_size", 12)
	key_label.add_theme_color_override("font_color", Color(0.62, 0.64, 0.72))
	hbox.add_child(key_label)

	var value_label := Label.new()
	value_label.text = value
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 12)
	value_label.add_theme_color_override("font_color", color)
	hbox.add_child(value_label)

func _add_paragraph(text: String, color: Color = Color(0.84, 0.85, 0.90)) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	tooltip_content.add_child(label)

func _add_notice(text: String, color: Color) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_notice_style(color))
	tooltip_content.add_child(card)

	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", color)
	card.add_child(label)

func _add_tag_row(tags: Array) -> void:
	if tags.is_empty():
		return

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	tooltip_content.add_child(flow)

	for tag_data in tags:
		var tag := Label.new()
		tag.text = str(tag_data.get("text", ""))
		tag.add_theme_font_size_override("font_size", 11)
		tag.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98))
		tag.add_theme_stylebox_override("normal", _make_tag_style(tag_data.get("color", Color(0.36, 0.46, 0.72))))
		flow.add_child(tag)

func _make_row_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.13, 0.18, 0.72)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _make_notice_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r * 0.12, accent.g * 0.12, accent.b * 0.12, 0.85)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style

func _make_tag_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(accent.r * 0.32, accent.g * 0.32, accent.b * 0.32, 0.92)
	style.corner_radius_top_left = 999
	style.corner_radius_top_right = 999
	style.corner_radius_bottom_left = 999
	style.corner_radius_bottom_right = 999
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _style_action_button(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.21, 0.29, 0.44, 0.96)
	normal.corner_radius_top_left = 6
	normal.corner_radius_top_right = 6
	normal.corner_radius_bottom_left = 6
	normal.corner_radius_bottom_right = 6
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate()
	hover.bg_color = Color(0.26, 0.36, 0.54, 0.98)

	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.16, 0.22, 0.34, 1.0)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))

func _show_at(screen_pos: Vector2) -> void:
	tooltip_panel.visible = true
	tooltip_panel.position = screen_pos + TOOLTIP_OFFSET
	tooltip_panel.size = Vector2.ZERO
	tooltip_content.custom_minimum_size.x = MIN_TOOLTIP_WIDTH - TOOLTIP_PADDING.x
	await get_tree().process_frame

	var content_size := tooltip_content.get_combined_minimum_size()
	var target_width := clampf(content_size.x + TOOLTIP_PADDING.x, MIN_TOOLTIP_WIDTH, MAX_TOOLTIP_WIDTH)
	tooltip_content.custom_minimum_size.x = target_width - TOOLTIP_PADDING.x
	tooltip_panel.custom_minimum_size.x = target_width
	tooltip_panel.reset_size()
	await get_tree().process_frame

	var panel_size := tooltip_panel.size
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if tooltip_panel.position.x + panel_size.x > viewport_size.x:
		tooltip_panel.position.x = screen_pos.x - panel_size.x - TOOLTIP_OFFSET.x
	if tooltip_panel.position.y + panel_size.y > viewport_size.y:
		tooltip_panel.position.y = screen_pos.y - panel_size.y - TOOLTIP_OFFSET.y

func _get_district_type_name(district_type: DistrictData.DistrictType) -> String:
	match district_type:
		DistrictData.DistrictType.RESIDENTIAL:
			return "Жилой"
		DistrictData.DistrictType.COMMERCIAL:
			return "Торговый"
		DistrictData.DistrictType.SLUMS:
			return "Трущобы"
		DistrictData.DistrictType.PORT:
			return "Портовый"
		DistrictData.DistrictType.TEMPLE:
			return "Храмовый"
		DistrictData.DistrictType.PALACE:
			return "Дворцовый"
	return "Неизвестно"

func _get_district_accent(district_type: DistrictData.DistrictType) -> Color:
	match district_type:
		DistrictData.DistrictType.RESIDENTIAL:
			return Color(0.48, 0.74, 0.56)
		DistrictData.DistrictType.COMMERCIAL:
			return Color(0.82, 0.66, 0.34)
		DistrictData.DistrictType.SLUMS:
			return Color(0.70, 0.44, 0.44)
		DistrictData.DistrictType.PORT:
			return Color(0.42, 0.65, 0.86)
		DistrictData.DistrictType.TEMPLE:
			return Color(0.70, 0.58, 0.86)
		DistrictData.DistrictType.PALACE:
			return Color(0.86, 0.74, 0.44)
	return Color(0.65, 0.65, 0.72)

func _get_danger_text(level: String) -> String:
	match level:
		"low":
			return "Низкая"
		"medium":
			return "Средняя"
		"high":
			return "Высокая"
		"critical":
			return "Критическая"
	return "Неизвестно"

func _get_danger_color(level: String) -> Color:
	match level:
		"low":
			return Color(0.54, 0.92, 0.58)
		"medium":
			return Color(0.96, 0.82, 0.36)
		"high":
			return Color(0.98, 0.54, 0.22)
		"critical":
			return Color(0.92, 0.28, 0.28)
	return Color.WHITE

func _get_crime_type_name(crime_type: CrimeEvent.CrimeType) -> String:
	match crime_type:
		CrimeEvent.CrimeType.THEFT:
			return "Кража"
		CrimeEvent.CrimeType.BRAWL:
			return "Драка"
		CrimeEvent.CrimeType.ROBBERY:
			return "Ограбление"
	return "Неизвестно"

func _get_crime_severity_name(severity: CrimeEvent.Severity) -> String:
	match severity:
		CrimeEvent.Severity.MINOR:
			return "Мелкое"
		CrimeEvent.Severity.MODERATE:
			return "Среднее"
		CrimeEvent.Severity.SEVERE:
			return "Тяжкое"
	return "Неизвестно"

func _get_crime_severity_color(severity: CrimeEvent.Severity) -> Color:
	match severity:
		CrimeEvent.Severity.MINOR:
			return Color(0.58, 0.86, 0.62)
		CrimeEvent.Severity.MODERATE:
			return Color(0.96, 0.82, 0.36)
		CrimeEvent.Severity.SEVERE:
			return Color(0.92, 0.38, 0.32)
	return Color.WHITE
