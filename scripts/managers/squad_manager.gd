extends Node
## Manages squads: creation, assignment, membership.

var _squads: Dictionary = {}  # id -> SquadData
var _next_id: int = 1

func get_squad(id: int) -> SquadData:
	return _squads.get(id)

func get_all_squads() -> Array[SquadData]:
	var result: Array[SquadData] = []
	for s in _squads.values():
		result.append(s)
	return result

func get_active_squads() -> Array[SquadData]:
	var result: Array[SquadData] = []
	for s: SquadData in _squads.values():
		if s.current_status == SquadData.SquadStatus.ON_DUTY:
			result.append(s)
	return result

func is_guard_on_duty(guard_id: int) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null or guard.squad_id < 0:
		return false
	var squad = get_squad(guard.squad_id)
	if squad and squad.current_status != SquadData.SquadStatus.IDLE:
		return true
	return false

func create_squad(squad_name: String) -> SquadData:
	var squad := SquadData.new()
	squad.id = _next_id
	_next_id += 1
	squad.squad_name = squad_name
	_squads[squad.id] = squad
	EventBus.squad_formed.emit(squad)
	print("[SquadManager] Created: %s (id=%d)" % [squad_name, squad.id])
	return squad

func disband_squad(id: int) -> bool:
	var squad: SquadData = _squads.get(id)
	if squad == null:
		return false
	# Unassign all members
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard:
			guard.squad_id = -1
	EventBus.squad_disbanded.emit(squad)
	_squads.erase(id)
	print("[SquadManager] Disbanded: %s" % squad.squad_name)
	return true

func add_member(squad_id: int, guard_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if squad == null or guard == null:
		return false
	if squad.is_full():
		return false
	if not guard.is_available():
		return false
	squad.member_ids.append(guard_id)
	guard.squad_id = squad_id
	return true

func remove_member(squad_id: int, guard_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	var idx: int = squad.member_ids.find(guard_id)
	if idx == -1:
		return false
	squad.member_ids.remove_at(idx)
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard:
		guard.squad_id = -1
	if squad.commander_id == guard_id:
		squad.commander_id = -1
	return true

func remove_guard_from_squad(guard_id: int) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null or guard.squad_id < 0:
		return false
	return remove_member(guard.squad_id, guard_id)

func set_commander(squad_id: int, guard_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	if guard_id not in squad.member_ids:
		return false
	squad.commander_id = guard_id
	return true

func assign_patrol(squad_id: int, route_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or not squad.can_deploy():
		return false
	squad.assignment_type = SquadData.AssignmentType.PATROL
	squad.patrol_route_id = route_id
	squad.current_status = SquadData.SquadStatus.ON_DUTY
	squad.patrol_progress = 0.0
	EventBus.squad_dispatched.emit(squad)
	print("[SquadManager] Squad '%s' dispatched on patrol" % squad.squad_name)
	return true

func recall_squad(squad_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	squad.assignment_type = SquadData.AssignmentType.IDLE
	squad.current_status = SquadData.SquadStatus.IDLE
	squad.patrol_route_id = -1
	squad.patrol_progress = 0.0
	EventBus.squad_returned.emit(squad)
	return true

func get_squad_combat_power(squad_id: int) -> float:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return 0.0
	var total: float = 0.0
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard and guard.is_alive():
			total += guard.get_combat_power()
	return total

func get_squad_detection_power(squad_id: int) -> float:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return 0.0
	var best: float = 0.0
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard and guard.is_alive():
			best = maxf(best, guard.get_detection_power())
	return best

func serialize_all() -> Array:
	var result: Array = []
	for s: SquadData in _squads.values():
		result.append(s.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_squads.clear()
	_next_id = 1
	for d in data:
		var s := SquadData.from_dict(d)
		_squads[s.id] = s
		if s.id >= _next_id:
			_next_id = s.id + 1
