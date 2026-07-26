class_name GuardAssignmentTargets
extends VBoxContainer
## Transient target list for one guard assignment drag. It stores IDs only.

signal assignment_applied(guard_id: int, previous_squad_id: int, next_squad_id: int)
signal assignment_rejected(guard_id: int, reason: String)

const SquadDropTargetScript := preload("res://scripts/ui/squad_drop_target.gd")

var guard_id: int = -1

func show_for_guard(next_guard_id: int) -> void:
	guard_id = next_guard_id
	_refresh()

func _refresh() -> void:
	for child in get_children():
		child.queue_free()
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null:
		return
	var squads := SquadManager.get_all_squads()
	if squads.is_empty():
		var empty := Label.new()
		empty.text = "Отрядов пока нет. Отпустите стражника на цель ниже — первый отряд будет создан автоматически."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 12)
		add_child(empty)
	for squad: SquadData in squads:
		var target: PanelContainer = SquadDropTargetScript.new()
		target.name = "SquadDropTarget_%d" % squad.id
		var can_accept := SquadManager.can_move_guard_to_squad(guard_id, squad.id)
		var detail := _target_detail(guard, squad, can_accept)
		target.call("configure", squad.id, can_accept, squad.squad_name, detail)
		target.connect("drop_requested", _drop_to_squad)
		add_child(target)
	var create_target: PanelContainer = SquadDropTargetScript.new()
	create_target.name = "CreateSquadDropTarget"
	create_target.call(
		"configure",
		-2,
		SquadManager.can_begin_guard_assignment(guard_id),
		"СОЗДАТЬ НОВЫЙ ОТРЯД",
		"Отпустите здесь, чтобы создать отряд и сразу назначить стражника"
	)
	create_target.connect("drop_requested", _drop_to_new_squad)
	add_child(create_target)
	if guard.squad_id >= 0:
		var reserve: Variant = SquadDropTargetScript.new()
		reserve.name = "ReserveDropTarget"
		var can_reserve := SquadManager.can_move_guard_to_reserve(guard_id)
		reserve.configure(-1, can_reserve, "ОСТАВИТЬ В РЕЗЕРВЕ", "Отпустите здесь, чтобы снять из idle-отряда" if can_reserve else "Снять можно только из idle-отряда")
		reserve.connect("drop_requested", _drop_to_reserve)
		add_child(reserve)

func _target_detail(guard: GuardData, squad: SquadData, can_accept: bool) -> String:
	if can_accept:
		return "Отпустите для назначения · %d/%d" % [squad.get_size(), Constants.MAX_SQUAD_SIZE]
	if squad.id == guard.squad_id:
		return "Стражник уже в этом отряде"
	if squad.current_status != SquadData.SquadStatus.IDLE:
		return "Отряд на задании"
	if squad.is_full():
		return "Нет мест · %d/%d" % [squad.get_size(), Constants.MAX_SQUAD_SIZE]
	return "Стражник недоступен для назначения"

func _drop_to_squad(dropped_guard_id: int, target_squad_id: int) -> void:
	var guard: GuardData = GuardManager.get_guard(dropped_guard_id)
	var previous_squad_id := guard.squad_id if guard else -1
	if SquadManager.move_guard_to_squad(dropped_guard_id, target_squad_id):
		assignment_applied.emit(dropped_guard_id, previous_squad_id, target_squad_id)
	else:
		assignment_rejected.emit(dropped_guard_id, _assignment_rejection_reason(dropped_guard_id, target_squad_id))

func _drop_to_reserve(dropped_guard_id: int, _unused_target_id: int) -> void:
	var guard: GuardData = GuardManager.get_guard(dropped_guard_id)
	var previous_squad_id := guard.squad_id if guard else -1
	if SquadManager.move_guard_to_reserve(dropped_guard_id):
		assignment_applied.emit(dropped_guard_id, previous_squad_id, -1)
	else:
		assignment_rejected.emit(dropped_guard_id, "Стражника больше нельзя снять в резерв.")

func _drop_to_new_squad(dropped_guard_id: int, _unused_target_id: int) -> void:
	var guard: GuardData = GuardManager.get_guard(dropped_guard_id)
	if guard == null or not SquadManager.can_begin_guard_assignment(dropped_guard_id):
		assignment_rejected.emit(dropped_guard_id, "Стражник больше недоступен для назначения.")
		return
	var previous_squad_id := guard.squad_id
	var names := ["Альфа", "Бета", "Гамма", "Дельта", "Эпсилон", "Зета"]
	var squad_number := SquadManager.get_all_squads().size() + 1
	var squad := SquadManager.create_squad("Отряд %s" % names[(squad_number - 1) % names.size()])
	if SquadManager.move_guard_to_squad(dropped_guard_id, squad.id):
		assignment_applied.emit(dropped_guard_id, previous_squad_id, squad.id)
		return
	SquadManager.disband_squad(squad.id)
	assignment_rejected.emit(dropped_guard_id, "Не удалось создать отряд для этого стражника.")

func _assignment_rejection_reason(dropped_guard_id: int, target_squad_id: int) -> String:
	var guard: GuardData = GuardManager.get_guard(dropped_guard_id)
	var squad: SquadData = SquadManager.get_squad(target_squad_id)
	if guard == null:
		return "Стражник больше не существует."
	if squad == null:
		return "Отряд больше не существует."
	if guard.status != GuardData.Status.HEALTHY:
		return "Назначать можно только здоровых стражников."
	if guard.squad_id >= 0:
		var source: SquadData = SquadManager.get_squad(guard.squad_id)
		if source == null or source.current_status != SquadData.SquadStatus.IDLE:
			return "Нельзя переводить стражника из отряда на задании."
	if squad.current_status != SquadData.SquadStatus.IDLE:
		return "Целевой отряд уже находится на задании."
	if squad.is_full():
		return "В целевом отряде больше нет мест."
	if guard.squad_id == target_squad_id:
		return "Стражник уже состоит в этом отряде."
	return "Назначение больше недоступно."
