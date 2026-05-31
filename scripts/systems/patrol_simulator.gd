extends Node
## Simulates patrol movement and crime detection.

func simulate_hour(squad: SquadData, route: PatrolRoute) -> Array[Dictionary]:
	## Simulate one hour of patrol. Returns array of events (detections, coverage).
	var events: Array[Dictionary] = []

	if route == null or (route.node_ids.is_empty() and route.waypoints.is_empty()):
		return events
	if squad.current_status != SquadData.SquadStatus.ON_DUTY:
		return events
	if not _is_on_schedule(squad):
		return events

	# Advance patrol progress
	var speed: float = 0.05  # 5% of route per hour
	if route.is_loop:
		squad.patrol_progress = fmod(squad.patrol_progress + speed, 1.0)
	else:
		squad.patrol_progress += speed * squad.patrol_direction
		if squad.patrol_progress >= 1.0:
			squad.patrol_progress = 1.0
			squad.patrol_direction = -1
		elif squad.patrol_progress <= 0.0:
			squad.patrol_progress = 0.0
			squad.patrol_direction = 1

	# Get current position
	var squad_pos: Vector2 = route.get_position_at(squad.patrol_progress)

	# Check for crimes nearby
	var nearby_crimes: Array[CrimeEvent] = CrimeManager.get_crimes_in_radius(
		squad_pos, Constants.DETECTION_RADIUS
	)

	for crime: CrimeEvent in nearby_crimes:
		if crime.status != CrimeEvent.CrimeStatus.ACTIVE:
			continue

		var detection_chance: float = _calc_detection_chance(squad, crime)
		if randf() < detection_chance:
			CrimeManager.detect_crime(crime.id, squad.id)
			events.append({
				"type": "crime_detected",
				"crime_id": crime.id,
				"squad_id": squad.id,
				"position": squad_pos,
			})

	# Update patrol coverage for covered districts
	for district_id in route.covered_district_ids:
		DistrictManager.boost_patrol_coverage(
			district_id,
			DistrictManager.get_patrol_coverage_boost(district_id, route)
		)

	return events

func _calc_detection_chance(squad: SquadData, crime: CrimeEvent) -> float:
	var det_power: float = SquadManager.get_squad_detection_power(squad.id)
	var base_chance: float = (det_power / 20.0) * (1.0 - crime.detection_difficulty)

	# Night penalty (cancelled by night_vision / lantern)
	if TimeManager.current_phase == TimeManager.Phase.NIGHT:
		if not _squad_has_ability(squad, "night_vision"):
			base_chance *= Constants.NIGHT_DETECTION_MODIFIER

	# Watchtower bonus
	base_chance += BuildingManager.get_detection_bonus()

	return clampf(base_chance, Constants.MIN_DETECTION_CHANCE, Constants.MAX_DETECTION_CHANCE)

func _squad_has_ability(squad: SquadData, ability: String) -> bool:
	for gid in squad.member_ids:
		var g = GuardManager.get_guard(gid)
		if g and g.accessory and g.accessory.special_ability == ability:
			return true
	return false

func _is_on_schedule(squad: SquadData) -> bool:
	match squad.schedule:
		SquadData.Schedule.FULL:
			return true
		SquadData.Schedule.DAY:
			return TimeManager.current_phase in [TimeManager.Phase.MORNING, TimeManager.Phase.DAY]
		SquadData.Schedule.NIGHT:
			return TimeManager.current_phase in [TimeManager.Phase.EVENING, TimeManager.Phase.NIGHT]
	return true
