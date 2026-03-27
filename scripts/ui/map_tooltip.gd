extends CanvasLayer
## Floating tooltip that shows info on hover/click on map objects.

var tooltip_panel: PanelContainer
var tooltip_content: VBoxContainer
var _follow_mouse: bool = false

func _ready() -> void:
	layer = 5
	_build_ui()

func _build_ui() -> void:
	tooltip_panel = PanelContainer.new()
	tooltip_panel.name = "TooltipPanel"
	tooltip_panel.visible = false
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.border_color = Color(0.4, 0.4, 0.5, 0.8)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.border_width_right = 1
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	tooltip_panel.add_theme_stylebox_override("panel", style)
	add_child(tooltip_panel)

	tooltip_content = VBoxContainer.new()
	tooltip_content.add_theme_constant_override("separation", 4)
	tooltip_panel.add_child(tooltip_content)

func show_district_info(district: DistrictData, screen_pos: Vector2) -> void:
	_clear()
	_add_title(district.district_name)

	var type_names: Dictionary = {
		DistrictData.DistrictType.RESIDENTIAL: "Жилой",
		DistrictData.DistrictType.COMMERCIAL: "Торговый",
		DistrictData.DistrictType.SLUMS: "Трущобы",
	}
	_add_line("Тип", type_names.get(district.district_type, "???"))
	_add_line("Население", str(district.population))
	_add_line("Богатство", "★".repeat(district.wealth_level))

	var danger_text: String
	var danger_color: Color
	match district.get_danger_level():
		"low": danger_text = "Низкая"; danger_color = Color.GREEN
		"medium": danger_text = "Средняя"; danger_color = Color.YELLOW
		"high": danger_text = "Высокая"; danger_color = Color.ORANGE
		"critical": danger_text = "Критическая"; danger_color = Color.RED
		_: danger_text = "???"; danger_color = Color.WHITE
	_add_line("Угроза", danger_text, danger_color)
	_add_line("Преступность", "%.0f%%" % (district.current_crime_rate * 100))
	_add_line("Покрытие патрулями", "%.0f%%" % (district.patrol_coverage * 100))
	_add_line("Репутация", "%.0f" % district.reputation)

	_show_at(screen_pos)

func show_crime_info(crime: CrimeEvent, screen_pos: Vector2) -> void:
	_clear()
	var type_names: Dictionary = {
		CrimeEvent.CrimeType.THEFT: "Кража",
		CrimeEvent.CrimeType.BRAWL: "Драка",
		CrimeEvent.CrimeType.ROBBERY: "Ограбление",
	}
	var sev_names: Dictionary = {
		CrimeEvent.Severity.MINOR: "Мелкое",
		CrimeEvent.Severity.MODERATE: "Среднее",
		CrimeEvent.Severity.SEVERE: "Тяжкое",
	}
	_add_title("🔴 " + type_names.get(crime.crime_type, "Преступление"))
	_add_line("Тяжесть", sev_names.get(crime.severity, "???"))
	_add_line("Преступников", str(crime.perpetrator_count))
	_add_line("Угроза", "%.1f" % crime.get_total_threat())
	_add_line("Награда", "💰%d  ⭐%.0f" % [crime.reward_gold, crime.reward_reputation])

	var district: DistrictData = DistrictManager.get_district(crime.district_id)
	if district:
		_add_line("Район", district.district_name)

	if crime.days_until_cold > 0:
		var remaining: int = crime.days_until_cold - crime.days_active
		_add_line("Истечёт через", "%d дн." % remaining, Color.ORANGE if remaining <= 2 else Color.WHITE)

	# Add send squad buttons
	var sep := HSeparator.new()
	tooltip_content.add_child(sep)
	var idle_squads: Array[SquadData] = []
	for squad: SquadData in SquadManager.get_all_squads():
		if squad.can_deploy():
			idle_squads.append(squad)

	if idle_squads.is_empty():
		var no_squad_label := Label.new()
		no_squad_label.text = "Нет свободных отрядов"
		no_squad_label.add_theme_font_size_override("font_size", 11)
		no_squad_label.add_theme_color_override("font_color", Color(0.6, 0.4, 0.4))
		tooltip_content.add_child(no_squad_label)
	else:
		for squad: SquadData in idle_squads:
			var btn := Button.new()
			btn.text = "⚔ Отправить %s" % squad.squad_name
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.pressed.connect(_send_squad_to_crime.bind(squad.id, crime))
			tooltip_content.add_child(btn)

	_show_at(screen_pos)

func _send_squad_to_crime(squad_id: int, crime: CrimeEvent) -> void:
	hide_tooltip()
	# Resolve combat immediately
	var combat_resolver_node: Node = get_tree().root.find_child("CombatResolver", true, false)
	if combat_resolver_node == null:
		return
	var result: CombatResult = combat_resolver_node.resolve(squad_id, crime)
	CrimeManager.resolve_crime(crime.id, result)

func show_building_info(building_name: String, screen_pos: Vector2) -> void:
	_clear()
	_add_title("🏛 " + building_name)

	match building_name:
		"Казарма":
			_add_line("Описание", "Штаб городской стражи")
			_add_line("Стражников", str(GuardManager.get_guard_count()))
		"Тюрьма":
			_add_line("Описание", "Место содержания преступников")
		"Таверна":
			_add_line("Описание", "Источник слухов и драк")
		"Рынок":
			_add_line("Описание", "Центр торговли")
		_:
			_add_line("Описание", "Городское здание")

	_show_at(screen_pos)

func hide_tooltip() -> void:
	tooltip_panel.visible = false
	_follow_mouse = false

func _clear() -> void:
	for child in tooltip_content.get_children():
		child.queue_free()

func _add_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	tooltip_content.add_child(label)

func _add_line(key: String, value: String, color: Color = Color.WHITE) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	tooltip_content.add_child(hbox)

	var k := Label.new()
	k.text = key
	k.add_theme_font_size_override("font_size", 12)
	k.add_theme_color_override("font_color", Color(0.55, 0.55, 0.65))
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(k)

	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", 12)
	v.add_theme_color_override("font_color", color)
	hbox.add_child(v)

func _show_at(screen_pos: Vector2) -> void:
	tooltip_panel.visible = true
	tooltip_panel.position = screen_pos + Vector2(15, 15)
	# Clamp to screen
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	tooltip_panel.reset_size()
	await get_tree().process_frame
	var panel_size: Vector2 = tooltip_panel.size
	if tooltip_panel.position.x + panel_size.x > viewport_size.x:
		tooltip_panel.position.x = screen_pos.x - panel_size.x - 15
	if tooltip_panel.position.y + panel_size.y > viewport_size.y:
		tooltip_panel.position.y = screen_pos.y - panel_size.y - 15
