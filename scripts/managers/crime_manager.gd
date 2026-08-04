extends Node
## Tracks active crimes, generates new ones, ages cold cases.

var _crimes: Dictionary = {}  # id -> CrimeEvent
var _next_id: int = 1

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func get_crime(id: int) -> CrimeEvent:
	return _crimes.get(id)

func get_active_crimes() -> Array[CrimeEvent]:
	var result: Array[CrimeEvent] = []
	for c: CrimeEvent in _crimes.values():
		if c.status in [CrimeEvent.CrimeStatus.ACTIVE, CrimeEvent.CrimeStatus.DETECTED, CrimeEvent.CrimeStatus.IN_PROGRESS]:
			result.append(c)
	return result

func get_all_crimes() -> Array[CrimeEvent]:
	var result: Array[CrimeEvent] = []
	for c in _crimes.values():
		result.append(c)
	return result

func register_crime(crime: CrimeEvent) -> void:
	crime.id = _next_id
	_next_id += 1
	_crimes[crime.id] = crime
	EventBus.crime_occurred.emit(crime)

func resolve_crime(crime_id: int, result: CombatResult) -> void:
	var crime: CrimeEvent = _crimes.get(crime_id)
	if crime == null:
		return
	crime.status = CrimeEvent.CrimeStatus.RESOLVED
	crime.responding_squad_id = -1
	EventBus.crime_resolved.emit(crime, result)

func complete_combat(crime_id: int, result: CombatResult) -> void:
	var crime: CrimeEvent = _crimes.get(crime_id)
	if crime == null or crime.status != CrimeEvent.CrimeStatus.IN_PROGRESS:
		return
	if result != null and result.is_success():
		resolve_crime(crime_id, result)
		return
	crime.status = CrimeEvent.CrimeStatus.ESCAPED
	crime.responding_squad_id = -1
	EventBus.crime_resolved.emit(crime, result)

func detect_crime(crime_id: int, squad_id: int) -> void:
	var crime: CrimeEvent = _crimes.get(crime_id)
	if crime == null:
		return
	crime.status = CrimeEvent.CrimeStatus.DETECTED
	EventBus.crime_detected.emit(crime, squad_id)

func assign_squad(crime_id: int, squad_id: int) -> bool:
	var crime: CrimeEvent = _crimes.get(crime_id)
	if crime == null or crime.status not in [CrimeEvent.CrimeStatus.ACTIVE, CrimeEvent.CrimeStatus.DETECTED]:
		return false
	if crime.responding_squad_id >= 0:
		return false

	var squad = SquadManager.get_squad(squad_id)
	if squad == null or not squad.can_deploy():
		return false
	if not SquadManager.dispatch_to_crime(squad_id, crime_id, crime.location):
		return false

	crime.responding_squad_id = squad_id
	crime.status = CrimeEvent.CrimeStatus.IN_PROGRESS
	EventBus.notification_requested.emit(
		"Отряд %s выдвинулся на перехват в %s" % [
			squad.squad_name,
			DistrictManager.get_district(crime.district_id).district_name if DistrictManager.get_district(crime.district_id) else "городе"
		],
		"warning"
	)
	return true

func assign_patrol_intercept(crime_id: int, squad_id: int) -> bool:
	var crime: CrimeEvent = _crimes.get(crime_id)
	if crime == null or crime.status not in [CrimeEvent.CrimeStatus.ACTIVE, CrimeEvent.CrimeStatus.DETECTED]:
		return false
	if crime.responding_squad_id >= 0:
		return false

	var squad = SquadManager.get_squad(squad_id)
	if squad == null:
		return false
	if not SquadManager.intercept_detected_crime(squad_id, crime_id, crime.location):
		return false

	crime.responding_squad_id = squad_id
	crime.status = CrimeEvent.CrimeStatus.IN_PROGRESS
	EventBus.notification_requested.emit(
		"Патруль %s начал преследование преступников" % squad.squad_name,
		"warning"
	)
	return true

func on_squad_arrived(crime_id: int, squad_id: int) -> void:
	var crime: CrimeEvent = _crimes.get(crime_id)
	if crime == null or crime.responding_squad_id != squad_id:
		return

	var squad: SquadData = SquadManager.get_squad(squad_id)
	var should_resume_patrol := squad != null and squad.resume_patrol_after_response
	if CombatManager.begin_crime_encounter(crime_id, squad_id, should_resume_patrol) < 0:
		EventBus.notification_requested.emit(
			"Не удалось подготовить бой по преступлению.",
			"danger"
		)

func on_squad_recalled(squad_id: int) -> void:
	for crime: CrimeEvent in _crimes.values():
		if crime.responding_squad_id != squad_id:
			continue
		crime.responding_squad_id = -1
		if crime.status == CrimeEvent.CrimeStatus.IN_PROGRESS:
			crime.status = CrimeEvent.CrimeStatus.DETECTED
		EventBus.notification_requested.emit("Отряд отозван с выезда на преступление", "warning")
		return

func get_crimes_in_radius(position: Vector2, radius: float) -> Array[CrimeEvent]:
	var result: Array[CrimeEvent] = []
	for crime: CrimeEvent in _crimes.values():
		if crime.status == CrimeEvent.CrimeStatus.ACTIVE:
			if crime.location.distance_to(position) <= radius:
				result.append(crime)
	return result

func _on_day_started(_day: int) -> void:
	_age_crimes()

func _age_crimes() -> void:
	for crime: CrimeEvent in _crimes.values():
		if crime.status in [CrimeEvent.CrimeStatus.ACTIVE, CrimeEvent.CrimeStatus.DETECTED, CrimeEvent.CrimeStatus.IN_PROGRESS]:
			crime.days_active += 1
			if crime.is_expired():
				crime.status = CrimeEvent.CrimeStatus.COLD_CASE
				crime.responding_squad_id = -1
				EventBus.crime_went_cold.emit(crime)

func get_day_stats() -> Dictionary:
	var stats := {"occurred": 0, "resolved": 0, "cold": 0, "escaped": 0, "active": 0}
	for crime: CrimeEvent in _crimes.values():
		if crime.day_occurred == TimeManager.current_day:
			stats["occurred"] += 1
		match crime.status:
			CrimeEvent.CrimeStatus.RESOLVED: stats["resolved"] += 1
			CrimeEvent.CrimeStatus.COLD_CASE: stats["cold"] += 1
			CrimeEvent.CrimeStatus.ESCAPED: stats["escaped"] += 1
			CrimeEvent.CrimeStatus.ACTIVE, CrimeEvent.CrimeStatus.DETECTED, CrimeEvent.CrimeStatus.IN_PROGRESS: stats["active"] += 1
	return stats

func serialize_all() -> Array:
	var result: Array = []
	for c: CrimeEvent in _crimes.values():
		if c.status in [CrimeEvent.CrimeStatus.ACTIVE, CrimeEvent.CrimeStatus.DETECTED, CrimeEvent.CrimeStatus.IN_PROGRESS]:
			result.append(c.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_crimes.clear()
	_next_id = 1
	for d in data:
		var c := CrimeEvent.from_dict(d)
		_crimes[c.id] = c
		if c.id >= _next_id:
			_next_id = c.id + 1
