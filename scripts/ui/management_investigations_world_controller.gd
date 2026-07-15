extends RefCounted
## Category controller for investigations and gangs.

var _panel: Node

var inv_tab:
	get:
		return _panel.get("inv_tab")

var gang_tab:
	get:
		return _panel.get("gang_tab")

var detail_panel:
	get:
		return _panel.get("detail_panel")

var detail_content:
	get:
		return _panel.get("detail_content")

func _init(panel: Node) -> void:
	_panel = panel

func refresh(subtab: int) -> void:
	match subtab:
		0:
			_refresh_investigations_list()
		1:
			_refresh_gangs_list()

func _refresh_active_tab() -> void:
	_panel.call("_refresh_active_tab")

func _add_detail_line(label_text: String, value_text: String) -> void:
	_panel.call("_add_detail_line", label_text, value_text)

func _add_detail_separator() -> void:
	_panel.call("_add_detail_separator")

func _get_tree() -> SceneTree:
	return _panel.get_tree()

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
		if squad and squad.current_status == SquadData.SquadStatus.EN_ROUTE:
			assign_label.text = "В пути: " + squad.squad_name
		else:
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
		if inv.assigned_squad_id >= 0:
			lbl.text = "Отряд уже выдвинулся к месту расследования."
		detail_content.add_child(lbl)

		if inv.assigned_squad_id < 0:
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
			_panel.add_child(popup)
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
			_panel.add_child(popup)
			popup.popup_centered(Vector2(300, 200))
			detail_panel.visible = false
			_refresh_active_tab()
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
