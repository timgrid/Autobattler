class_name SquadOrderTargets
extends VBoxContainer
## Transient map drawer that dispatches one squad without preselecting a target.

signal order_applied(squad_id: int, target_kind: StringName, target_id: int)
signal order_rejected(squad_id: int, reason: String)

const SquadOrderDropTargetScript := preload("res://scripts/ui/squad_order_drop_target.gd")

var squad_id: int = -1

func show_for_squad(next_squad_id: int) -> void:
	squad_id = next_squad_id
	_refresh()

func _refresh() -> void:
	for child in get_children():
		child.queue_free()
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if squad == null:
		return
	var can_dispatch := squad.can_deploy()
	var target_count := 0

	var crimes: Array[CrimeEvent] = []
	for crime: CrimeEvent in CrimeManager.get_active_crimes():
		if crime.responding_squad_id < 0:
			crimes.append(crime)
	if not crimes.is_empty():
		_add_section("ПРЕСТУПЛЕНИЯ")
	for crime: CrimeEvent in crimes:
		var district: DistrictData = DistrictManager.get_district(crime.district_id)
		var district_name := district.district_name if district else "Неизвестный район"
		_add_target(&"crime", crime.id, can_dispatch, _crime_name(crime), "%s · угроза %d" % [district_name, roundi(crime.get_total_threat())])
		target_count += 1

	var investigations: Array[InvestigationData] = []
	for investigation: InvestigationData in InvestigationManager.active_investigations:
		if investigation.assigned_squad_id < 0:
			investigations.append(investigation)
	if not investigations.is_empty():
		_add_section("РАССЛЕДОВАНИЯ")
	for investigation: InvestigationData in investigations:
		_add_target(&"investigation", investigation.investigation_id, can_dispatch, investigation.title, "Улики %d/%d · %s" % [investigation.clues_found, investigation.clues_required, investigation.district])
		target_count += 1

	var routes := RouteManager.get_all_routes()
	if not routes.is_empty():
		_add_section("ПАТРУЛЬНЫЕ МАРШРУТЫ")
	for route: PatrolRoute in routes:
		var point_count := route.node_ids.size() if not route.node_ids.is_empty() else route.waypoints.size()
		_add_target(&"route", route.id, can_dispatch, route.route_name, "%d точек · %s" % [point_count, "кольцевой" if route.is_loop else "линейный"])
		target_count += 1

	if target_count == 0:
		var empty := Label.new()
		empty.text = "Сейчас нет преступлений, расследований или маршрутов для назначения."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", Color("9aa4b6"))
		add_child(empty)

func _add_section(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color("d8c391"))
	add_child(label)

func _add_target(kind: StringName, id: int, can_accept: bool, title: String, detail: String) -> void:
	var target: PanelContainer = SquadOrderDropTargetScript.new()
	target.name = "%sDropTarget_%d" % [kind.capitalize(), id]
	target.call("configure", kind, id, can_accept, title, detail if can_accept else "Отряд больше не готов к выходу")
	target.connect("drop_requested", _drop_to_target)
	add_child(target)

func _drop_to_target(dropped_squad_id: int, target_kind: StringName, target_id: int) -> void:
	var applied := false
	match target_kind:
		&"crime":
			applied = CrimeManager.assign_squad(target_id, dropped_squad_id)
		&"investigation":
			applied = InvestigationManager.assign_squad(target_id, dropped_squad_id)
		&"route":
			applied = SquadManager.assign_patrol(dropped_squad_id, target_id)
	if applied:
		order_applied.emit(dropped_squad_id, target_kind, target_id)
	else:
		order_rejected.emit(dropped_squad_id, "Назначение больше недоступно. Проверьте готовность отряда и путь до цели.")

func _crime_name(crime: CrimeEvent) -> String:
	return ["Кража", "Драка", "Ограбление", "Убийство", "Похищение", "Контрабанда", "Заговор"][crime.crime_type]
