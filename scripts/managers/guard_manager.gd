extends Node
## Manages all guard units: creation, deletion, lookup.

var _guards: Dictionary = {}  # id -> GuardData
var _next_id: int = 1

func get_guard(id: int) -> GuardData:
	return _guards.get(id)

func get_all_guards() -> Array[GuardData]:
	var result: Array[GuardData] = []
	for g in _guards.values():
		result.append(g)
	return result

func get_available_guards() -> Array[GuardData]:
	var result: Array[GuardData] = []
	for g in _guards.values():
		if g.is_available():
			result.append(g)
	return result

func get_alive_guards() -> Array[GuardData]:
	var result: Array[GuardData] = []
	for g in _guards.values():
		if g.is_alive():
			result.append(g)
	return result

func get_guard_count() -> int:
	return get_alive_guards().size()

func hire_guard(guard: GuardData) -> void:
	guard.id = _next_id
	_next_id += 1
	_guards[guard.id] = guard
	EventBus.guard_hired.emit(guard)
	print("[GuardManager] Hired: %s (id=%d)" % [guard.guard_name, guard.id])

func fire_guard(id: int) -> bool:
	var guard: GuardData = _guards.get(id)
	if guard == null:
		return false
	if guard.squad_id >= 0:
		SquadManager.remove_member(guard.squad_id, id)
	guard.status = GuardData.Status.DESERTED
	EventBus.guard_fired.emit(guard)
	print("[GuardManager] Fired: %s" % guard.guard_name)
	return true

func injure_guard(id: int, heavy: bool = false) -> void:
	var guard: GuardData = _guards.get(id)
	if guard == null:
		return
	InjurySystem.apply_injury(guard, heavy)
	EventBus.guard_injured.emit(guard)

func kill_guard(id: int) -> void:
	var guard: GuardData = _guards.get(id)
	if guard == null:
		return
	guard.status = GuardData.Status.DEAD
	guard.current_hp = 0
	if guard.squad_id >= 0:
		SquadManager.remove_member(guard.squad_id, id)
	EventBus.guard_died.emit(guard)
	print("[GuardManager] Killed: %s" % guard.guard_name)

func process_daily_healing() -> void:
	pass

func process_daily_fatigue() -> void:
	pass

func serialize_all() -> Array:
	var result: Array = []
	for guard: GuardData in _guards.values():
		result.append({
			"id": guard.id,
			"name": guard.guard_name,
			"strength": guard.strength,
			"perception": guard.perception,
			"endurance": guard.endurance,
			"level": guard.level,
			"xp": guard.xp,
			"status": guard.status,
			"daily_wage": guard.daily_wage,
			"squad_id": guard.squad_id,
		})
	return result
