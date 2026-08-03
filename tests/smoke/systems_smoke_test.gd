extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const CombatResolverScript := preload("res://scripts/systems/combat_resolver.gd")
const CrimeGeneratorScript := preload("res://scripts/systems/crime_generator.gd")
const InvestigationGeneratorScript := preload("res://scripts/systems/investigation_generator.gd")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[SystemsSmokeTest] Starting system-level checks...")

	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	_check_crime_generator()
	_check_investigation_generator()
	_check_investigation_dispatch()
	_check_crime_dispatch()
	_check_patrol_crime_intercept()
	_check_combat_resolver()
	await _cleanup_runtime_state(game_world)

	_finish_test("SystemsSmokeTest")

func _check_crime_generator() -> void:
	var generator = CrimeGeneratorScript.new()
	var crimes = generator.generate_daily_crimes()
	var total_events := crimes.size() + InvestigationManager.active_investigations.size()
	_assert_condition(total_events >= 1, "CrimeGenerator should create at least one crime or investigation on fresh boot.")
	for crime in crimes:
		_assert_condition(crime.district_id >= 0, "Generated crime should belong to a district.")
		_assert_condition(crime.day_occurred == TimeManager.current_day, "Generated crime should use the current game day.")
		_assert_condition(crime.location.x >= 0.0 and crime.location.y >= 0.0, "Generated crime should have a valid map position.")
	crimes.clear()
	generator.free()
	generator = null

func _check_investigation_generator() -> void:
	var generator = InvestigationGeneratorScript.new()
	var inv = generator.generate("murder", "Жилой квартал")
	_assert_condition(inv != null, "InvestigationGenerator should return an investigation for murder.")
	_assert_condition(inv.available_decisions.size() >= 1, "Generated investigation should expose at least one decision.")
	_assert_condition(inv.clues_required >= 1, "Generated investigation should require clues.")
	_assert_condition(inv.day_opened == TimeManager.current_day, "Generated investigation should use the current day.")
	inv = null
	generator = null

func _check_investigation_dispatch() -> void:
	var districts := DistrictManager.get_all_districts()
	_assert_condition(not districts.is_empty(), "Expected districts before investigation dispatch test.")
	if districts.is_empty():
		return

	var district: DistrictData = districts[0]
	var target_position: Vector2 = district.waypoints[0] if not district.waypoints.is_empty() else district.get_center()
	var inv = InvestigationManager.open_investigation("murder", district.district_name, target_position)
	_assert_condition(inv != null, "InvestigationManager should open an investigation for dispatch testing.")
	if inv == null:
		return

	var squad := SquadManager.create_squad("Dispatch Smoke")
	var added_members := 0
	for guard in GuardManager.get_all_guards():
		if SquadManager.add_member(squad.id, guard.id):
			added_members += 1
		if added_members >= Constants.MIN_SQUAD_SIZE:
			break

	_assert_condition(squad.can_deploy(), "Dispatch smoke squad should have enough members to deploy.")
	if not squad.can_deploy():
		return
	_assert_condition(SquadManager.set_commander(squad.id, squad.member_ids[0]), "Dispatch smoke squad should accept a commander.")
	_assert_condition(InvestigationManager.assign_squad(inv.investigation_id, squad.id), "Investigation assignment should create a road dispatch.")
	_assert_condition(squad.current_status == SquadData.SquadStatus.EN_ROUTE, "Assigned investigation squad should start EN_ROUTE.")
	_assert_condition(inv.current_phase == InvestigationData.InvestigationPhase.OPENED, "Investigation should stay OPENED until the squad arrives.")
	_assert_condition(squad.travel_node_ids.size() >= 2, "Investigation dispatch should produce a graph-backed travel path.")

	var hop_budget := 24
	while squad.current_status == SquadData.SquadStatus.EN_ROUTE and hop_budget > 0:
		SquadManager.advance_travel_hour()
		hop_budget -= 1

	_assert_condition(squad.current_status == SquadData.SquadStatus.ON_DUTY, "Investigation squad should eventually arrive on site.")
	_assert_condition(inv.current_phase == InvestigationData.InvestigationPhase.GATHERING_CLUES, "Investigation should switch to clue gathering on arrival.")
	_assert_condition(squad.travel_node_ids.is_empty(), "Travel node cache should clear after arrival.")

	SquadManager.recall_squad(squad.id)
	_assert_condition(SquadManager.disband_squad(squad.id), "Dispatch smoke squad should be disbanded during cleanup.")
	InvestigationManager.active_investigations.clear()
	InvestigationManager.closed_investigations.clear()

func _check_crime_dispatch() -> void:
	var districts := DistrictManager.get_all_districts()
	_assert_condition(not districts.is_empty(), "Expected districts before crime dispatch test.")
	if districts.is_empty():
		return

	var district: DistrictData = districts[0]
	var crime := CrimeEvent.new()
	crime.crime_type = CrimeEvent.CrimeType.THEFT
	crime.severity = CrimeEvent.Severity.MINOR
	crime.district_id = district.id
	crime.location = district.waypoints[0] if not district.waypoints.is_empty() else district.get_center()
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = TimeManager.current_hour
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1
	CrimeManager.register_crime(crime)

	var squad := SquadManager.create_squad("Crime Dispatch Smoke")
	var added_members := 0
	for guard in GuardManager.get_all_guards():
		if SquadManager.add_member(squad.id, guard.id):
			added_members += 1
		if added_members >= Constants.MIN_SQUAD_SIZE:
			break

	_assert_condition(squad.can_deploy(), "Crime dispatch smoke squad should have enough members to deploy.")
	if not squad.can_deploy():
		return
	_assert_condition(SquadManager.set_commander(squad.id, squad.member_ids[0]), "Crime dispatch smoke squad should accept a commander.")
	_assert_condition(CrimeManager.assign_squad(crime.id, squad.id), "Crime assignment should create a road dispatch.")
	_assert_condition(squad.current_status == SquadData.SquadStatus.EN_ROUTE, "Crime response squad should start EN_ROUTE.")
	_assert_condition(crime.responding_squad_id == squad.id, "Crime should remember its responding squad.")
	_assert_condition(crime.status == CrimeEvent.CrimeStatus.IN_PROGRESS, "Assigned crime should become IN_PROGRESS.")

	var hop_budget := 24
	while squad.current_status == SquadData.SquadStatus.EN_ROUTE and hop_budget > 0:
		SquadManager.advance_travel_hour()
		hop_budget -= 1

	_assert_condition(crime.status == CrimeEvent.CrimeStatus.RESOLVED, "Crime should resolve after the responding squad arrives.")
	_assert_condition(squad.current_status == SquadData.SquadStatus.IDLE, "Crime response squad should return to IDLE after resolution.")
	_assert_condition(crime.responding_squad_id == -1, "Resolved crime should clear its responding squad id.")
	_assert_condition(SquadManager.disband_squad(squad.id), "Crime dispatch smoke squad should be disbanded during cleanup.")

func _check_patrol_crime_intercept() -> void:
	var routes := RouteManager.get_all_routes()
	_assert_condition(not routes.is_empty(), "Expected a default route before patrol intercept test.")
	if routes.is_empty():
		return

	var route: PatrolRoute = routes[0]
	var squad := SquadManager.create_squad("Intercept Smoke")
	var added_members := 0
	for guard in GuardManager.get_all_guards():
		if SquadManager.add_member(squad.id, guard.id):
			added_members += 1
		if added_members >= Constants.MIN_SQUAD_SIZE:
			break

	_assert_condition(squad.can_deploy(), "Intercept smoke squad should have enough members to deploy.")
	if not squad.can_deploy():
		return
	_assert_condition(SquadManager.set_commander(squad.id, squad.member_ids[0]), "Intercept smoke squad should accept a commander.")
	_assert_condition(SquadManager.assign_patrol(squad.id, route.id), "Intercept smoke squad should deploy onto the patrol route.")

	var crime := CrimeEvent.new()
	crime.crime_type = CrimeEvent.CrimeType.BRAWL
	crime.severity = CrimeEvent.Severity.MINOR
	crime.district_id = DistrictManager.get_all_districts()[0].id
	crime.location = route.get_position_at(0.05)
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = TimeManager.current_hour
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1
	CrimeManager.register_crime(crime)

	_assert_condition(CrimeManager.assign_patrol_intercept(crime.id, squad.id), "Detected patrol crime should create a pursuit path.")
	_assert_condition(squad.current_status == SquadData.SquadStatus.EN_ROUTE, "Patrol intercept should move the squad to EN_ROUTE.")
	_assert_condition(squad.resume_patrol_after_response, "Patrol intercept should remember to resume patrol after combat.")

	var hop_budget := 24
	while squad.current_status == SquadData.SquadStatus.EN_ROUTE and hop_budget > 0:
		SquadManager.advance_travel_hour()
		hop_budget -= 1

	_assert_condition(
		crime.status in [CrimeEvent.CrimeStatus.RESOLVED, CrimeEvent.CrimeStatus.ESCAPED],
		"Intercepted patrol crime should reach a terminal combat outcome on arrival."
	)
	_assert_condition(crime.responding_squad_id == -1, "Patrol combat should release the responding squad id.")
	_assert_condition(squad.current_status == SquadData.SquadStatus.ON_DUTY, "Patrol intercept squad should return to ON_DUTY.")
	_assert_condition(squad.assignment_type == SquadData.AssignmentType.PATROL, "Patrol intercept squad should resume patrol assignment.")
	_assert_condition(not squad.resume_patrol_after_response, "Patrol intercept resume flag should clear after returning to patrol.")

	SquadManager.recall_squad(squad.id)
	_assert_condition(SquadManager.disband_squad(squad.id), "Intercept smoke squad should be disbanded during cleanup.")

func _check_combat_resolver() -> void:
	var squad := SquadManager.create_squad("Smoke Squad")
	var guards = GuardManager.get_alive_guards()
	var added := 0
	for guard in guards:
		if SquadManager.add_member(squad.id, guard.id):
			added += 1
		if added >= Constants.MIN_SQUAD_SIZE:
			break

	_assert_condition(squad.can_deploy(), "Smoke squad should have enough members to deploy.")
	_assert_condition(SquadManager.set_commander(squad.id, squad.member_ids[0]), "Smoke squad should allow setting a commander.")

	var resolver = CombatResolverScript.new()
	var crime := CrimeEvent.new()
	crime.id = 900001
	crime.crime_type = CrimeEvent.CrimeType.THEFT
	crime.severity = CrimeEvent.Severity.MINOR
	crime.district_id = DistrictManager.get_all_districts()[0].id
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1

	var result = resolver.resolve(squad.id, crime)
	_assert_condition(result != null, "CombatResolver should return a result.")
	_assert_condition(result.squad_id == squad.id, "Combat result should keep the squad id.")
	_assert_condition(result.crime_id == crime.id, "Combat result should keep the crime id.")
	_assert_condition(result.xp_earned >= 5, "Combat result should award at least the minimum XP.")
	_assert_condition(result.participating_guard_ids.size() == squad.member_ids.size(),
		"Combat result should list all participating guards.")
	_assert_condition(result.outcome in [
		CombatResult.Outcome.DECISIVE_VICTORY,
		CombatResult.Outcome.VICTORY,
		CombatResult.Outcome.PYRRHIC_VICTORY,
		CombatResult.Outcome.DEFEAT,
		CombatResult.Outcome.RETREAT
	], "Combat result should contain a known outcome.")

	_assert_condition(SquadManager.disband_squad(squad.id), "Smoke squad should be disbanded during cleanup.")
	InvestigationManager.active_investigations.clear()
	InvestigationManager.closed_investigations.clear()
	result = null
	crime = null
	resolver.free()
	resolver = null
	guards.clear()
	squad = null

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)

func _cleanup_runtime_state(game_world: Node) -> void:
	InvestigationManager.active_investigations.clear()
	InvestigationManager.closed_investigations.clear()

	if game_world:
		game_world.queue_free()

	for _i in range(3):
		await get_tree().process_frame
