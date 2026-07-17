extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TEST_SAVE_SLOT := 98

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[SmokeTest] Starting smoke checks...")

	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	_check_autoload_contracts()
	_check_boot_invariants()
	await _check_save_load_roundtrip()

	SaveManager.delete_save(TEST_SAVE_SLOT)

	_finish_test("SmokeTest")

func _check_autoload_contracts() -> void:
	_assert_condition(GameManager.has_method("start_new_game"), "GameManager is missing start_new_game().")
	_assert_condition(GameManager.has_method("load_saved_game"), "GameManager is missing load_saved_game().")
	_assert_condition(TimeManager.has_method("pause_time"), "TimeManager is missing pause_time().")
	_assert_condition(SaveManager.has_method("save_game"), "SaveManager is missing save_game().")
	_assert_condition(GuardManager.has_method("get_guard_count"), "GuardManager is missing get_guard_count().")
	_assert_condition(RouteManager.has_method("get_all_routes"), "RouteManager is missing get_all_routes().")
	_assert_condition(CrimeManager.has_method("get_active_crimes"), "CrimeManager is missing get_active_crimes().")
	_assert_condition(TrainingSystem.has_method("serialize_all"), "TrainingSystem is missing serialize_all().")
	_assert_condition(TrainingSystem.has_method("deserialize_all"), "TrainingSystem is missing deserialize_all().")

func _check_boot_invariants() -> void:
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Fresh boot should land in PLANNING state.")
	_assert_condition(TimeManager.current_day == 1, "Fresh boot should start on day 1.")
	_assert_condition(TimeManager.is_paused, "Fresh boot should leave time paused.")
	_assert_condition(
		GuardManager.get_guard_count() == Constants.STARTING_GUARDS,
		"Expected %d starting guards, got %d." % [Constants.STARTING_GUARDS, GuardManager.get_guard_count()]
	)

	var districts = DistrictManager.get_all_districts()
	_assert_condition(districts.size() >= 6, "Expected at least 6 default districts, got %d." % districts.size())
	for district in districts:
		_assert_condition(district.patrol_node_ids.size() >= 2, "District %s should expose patrol graph nodes." % district.district_name)
		_assert_condition(district.primary_entry_node_ids.size() >= 1, "District %s should expose a primary entry." % district.district_name)
		_assert_condition(district.secondary_entry_node_ids.size() >= 1, "District %s should expose a secondary entry." % district.district_name)
		_assert_condition(district.patrol_hotspot_node_ids.size() >= 2, "District %s should expose patrol hotspots." % district.district_name)

	var routes = RouteManager.get_all_routes()
	_assert_condition(routes.size() >= 1, "Expected at least one default patrol route.")
	for route in routes:
		_assert_condition(route.node_ids.size() >= 2, "Route %s should have at least 2 road nodes." % route.route_name)
		_assert_condition(
			route.path_node_ids.size() >= route.node_ids.size(),
			"Route %s should keep full path nodes separate from simplified logical nodes." % route.route_name
		)
		_check_route_preference(route)

	_assert_condition(CrimeManager.get_active_crimes().size() > 0, "Fresh boot should generate active crimes.")

func _check_save_load_roundtrip() -> void:
	var dispatch_state := _build_save_fixture()
	if dispatch_state.is_empty():
		return

	var snapshot := {
		"day": TimeManager.current_day,
		"hour": TimeManager.current_hour,
		"guards": GuardManager.get_guard_count(),
		"routes": RouteManager.get_all_routes().size(),
		"crimes": CrimeManager.get_active_crimes().size(),
		"all_crimes": CrimeManager.get_all_crimes().size(),
		"investigations": InvestigationManager.active_investigations.size(),
		"resolved": GameManager.total_crimes_resolved,
		"reputation": ReputationManager.overall_reputation,
		"patrol": _snapshot_squad(dispatch_state.patrol_squad_id),
		"crime_response": _snapshot_squad(dispatch_state.crime_squad_id),
		"investigation_response": _snapshot_squad(dispatch_state.investigation_squad_id),
		"crime_id": dispatch_state.crime_id,
		"investigation_id": dispatch_state.investigation_id,
		"training_guard_id": dispatch_state.training_guard_id,
		"training_skill": dispatch_state.training_skill,
		"training_hours_remaining": dispatch_state.training_hours_remaining,
		"training_skill_xp": dispatch_state.training_skill_xp,
	}

	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "SaveManager.save_game() failed.")
	_assert_condition(SaveManager.has_save(TEST_SAVE_SLOT), "Save file was not created.")

	TimeManager.current_day = snapshot.day + 5
	TimeManager.current_hour = 23
	GameManager.total_crimes_resolved = snapshot.resolved + 10
	ReputationManager.overall_reputation = 1.0
	CrimeManager.get_crime(snapshot.crime_id).responding_squad_id = -1
	InvestigationManager.active_investigations.clear()
	var mutated_squad: SquadData = SquadManager.get_squad(snapshot.crime_response.id)
	if mutated_squad:
		mutated_squad.travel_node_ids.clear()
		mutated_squad.target_crime_id = -1
	TrainingSystem.training_slots.clear()
	var mutated_training_guard: GuardData = GuardManager.get_guard(snapshot.training_guard_id)
	if mutated_training_guard:
		mutated_training_guard.status = GuardData.Status.HEALTHY
		mutated_training_guard.skill_experience[snapshot.training_skill] = 999

	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "GameManager.load_saved_game() failed.")
	_assert_condition(
		TimeManager.current_day == snapshot.day,
		"Load should restore current_day to %d, got %d." % [snapshot.day, TimeManager.current_day]
	)
	_assert_condition(
		TimeManager.current_hour == snapshot.hour,
		"Load should restore current_hour to %d, got %d." % [snapshot.hour, TimeManager.current_hour]
	)
	_assert_condition(
		GuardManager.get_guard_count() == snapshot.guards,
		"Load should restore guard count to %d, got %d." % [snapshot.guards, GuardManager.get_guard_count()]
	)
	_assert_condition(
		RouteManager.get_all_routes().size() == snapshot.routes,
		"Load should restore route count to %d, got %d." % [snapshot.routes, RouteManager.get_all_routes().size()]
	)
	_assert_condition(
		CrimeManager.get_active_crimes().size() == snapshot.crimes,
		"Load should restore active crime count to %d, got %d." % [snapshot.crimes, CrimeManager.get_active_crimes().size()]
	)
	_assert_condition(CrimeManager.get_all_crimes().size() == snapshot.all_crimes, "Load should restore all crimes without bootstrap duplicates.")
	_assert_condition(InvestigationManager.active_investigations.size() == snapshot.investigations, "Load should restore active investigations.")
	_assert_condition(
		GameManager.total_crimes_resolved == snapshot.resolved,
		"Load should restore total_crimes_resolved to %d, got %d." % [snapshot.resolved, GameManager.total_crimes_resolved]
	)
	_assert_condition(
		is_equal_approx(ReputationManager.overall_reputation, snapshot.reputation),
		"Load should restore reputation to %.2f, got %.2f." % [snapshot.reputation, ReputationManager.overall_reputation]
	)
	_assert_squad_restored(snapshot.patrol, "patrol")
	_assert_squad_restored(snapshot.crime_response, "crime response")
	_assert_squad_restored(snapshot.investigation_response, "investigation response")
	var restored_crime: CrimeEvent = CrimeManager.get_crime(snapshot.crime_id)
	_assert_condition(restored_crime != null and restored_crime.responding_squad_id == snapshot.crime_response.id, "Load should restore responding crime squad ID.")
	var restored_investigation := _get_investigation(snapshot.investigation_id)
	_assert_condition(restored_investigation != null and restored_investigation.assigned_squad_id == snapshot.investigation_response.id, "Load should restore investigation squad ID.")
	var restored_training_guard: GuardData = GuardManager.get_guard(snapshot.training_guard_id)
	var restored_training_slot: Dictionary = TrainingSystem.training_slots.get(snapshot.training_guard_id, {})
	_assert_condition(restored_training_guard != null, "Load should restore the training guard.")
	_assert_condition(not restored_training_slot.is_empty(), "Load should restore the active training slot.")
	if restored_training_guard and not restored_training_slot.is_empty():
		_assert_condition(restored_training_guard.status == GuardData.Status.TRAINING, "Load should restore TRAINING status for an active slot.")
		_assert_condition(restored_training_slot.get("skill", "") == snapshot.training_skill, "Load should restore the training skill.")
		_assert_condition(int(restored_training_slot.get("hours_remaining", 0)) == snapshot.training_hours_remaining, "Load should restore training hours remaining.")
		_assert_condition(restored_training_guard.skill_experience.get(snapshot.training_skill, 0) == snapshot.training_skill_xp, "Load should restore training skill XP.")
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Loaded game should return to PLANNING.")
	_assert_condition(TimeManager.is_paused, "Loaded game should leave time paused.")

	var counts_after_load := [GuardManager.get_guard_count(), RouteManager.get_all_routes().size(), CrimeManager.get_all_crimes().size()]
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_condition(counts_after_load == [GuardManager.get_guard_count(), RouteManager.get_all_routes().size(), CrimeManager.get_all_crimes().size()], "game_loaded must not bootstrap duplicate guards, routes, or crimes.")
	_check_restored_training_completion(snapshot)
	_check_legacy_training_default(snapshot.training_guard_id)
	await _check_new_campaign_clears_training(snapshot.training_guard_id)

func _build_save_fixture() -> Dictionary:
	var routes := RouteManager.get_all_routes()
	var districts := DistrictManager.get_all_districts()
	_assert_condition(not routes.is_empty() and not districts.is_empty(), "Save fixture requires a route and district.")
	if routes.is_empty() or districts.is_empty():
		return {}

	var patrol := _create_squad_with_guards("Save Patrol", 0)
	var investigation_response := _create_squad_with_guards("Save Investigation Response", Constants.MIN_SQUAD_SIZE)
	if patrol == null or investigation_response == null:
		return {}
	_assert_condition(SquadManager.assign_patrol(patrol.id, routes[0].id), "Save fixture should assign patrol route.")

	var district: DistrictData = districts[0]
	var location := district.waypoints[0] if not district.waypoints.is_empty() else district.get_center()
	var crime := CrimeEvent.new()
	crime.crime_type = CrimeEvent.CrimeType.THEFT
	crime.severity = CrimeEvent.Severity.MINOR
	crime.district_id = district.id
	crime.location = location
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = TimeManager.current_hour
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1
	CrimeManager.register_crime(crime)
	_assert_condition(CrimeManager.assign_patrol_intercept(crime.id, patrol.id), "Save fixture should dispatch the patrol to intercept a crime.")

	var investigation := InvestigationManager.open_investigation("murder", district.district_name, location)
	_assert_condition(investigation != null, "Save fixture should open an investigation.")
	if investigation == null:
		return {}
	_assert_condition(InvestigationManager.assign_squad(investigation.investigation_id, investigation_response.id), "Save fixture should dispatch an investigation squad.")

	var training_guard := GuardData.new()
	training_guard.guard_name = "Save Training"
	GuardManager.hire_guard(training_guard)
	_assert_condition(TrainingSystem.start_training(training_guard.id, "patrolling"), "Save fixture should start active training.")
	if not TrainingSystem.training_slots.has(training_guard.id):
		return {}
	TrainingSystem._on_hour_passed(TimeManager.current_hour)
	var training_slot: Dictionary = TrainingSystem.training_slots.get(training_guard.id, {})
	_assert_condition(not training_slot.is_empty(), "Save fixture should keep training active after one hour.")
	if training_slot.is_empty():
		return {}
	return {
		"patrol_squad_id": patrol.id,
		"crime_squad_id": patrol.id,
		"investigation_squad_id": investigation_response.id,
		"crime_id": crime.id,
		"investigation_id": investigation.investigation_id,
		"training_guard_id": training_guard.id,
		"training_skill": training_slot.get("skill", ""),
		"training_hours_remaining": training_slot.get("hours_remaining", 0),
		"training_skill_xp": training_guard.skill_experience.get("patrolling", 0),
	}

func _check_restored_training_completion(snapshot: Dictionary) -> void:
	var training_guard: GuardData = GuardManager.get_guard(snapshot.training_guard_id)
	if training_guard == null:
		return
	var remaining_hours := int(snapshot.training_hours_remaining)
	for hour in range(remaining_hours):
		TrainingSystem._on_hour_passed(hour)
	_assert_condition(not TrainingSystem.training_slots.has(training_guard.id), "Restored training should complete after its remaining hours.")
	_assert_condition(training_guard.status == GuardData.Status.HEALTHY, "Completed restored training should return the guard to HEALTHY.")

func _check_legacy_training_default(guard_id: int) -> void:
	var training_guard: GuardData = GuardManager.get_guard(guard_id)
	if training_guard == null:
		return
	training_guard.status = GuardData.Status.TRAINING
	TrainingSystem.deserialize_all({})
	_assert_condition(TrainingSystem.training_slots.is_empty(), "Missing training data should not create slots.")
	_assert_condition(training_guard.status == GuardData.Status.HEALTHY, "Missing training data should normalize legacy TRAINING status to HEALTHY.")

func _check_new_campaign_clears_training(guard_id: int) -> void:
	var training_guard: GuardData = GuardManager.get_guard(guard_id)
	if training_guard == null:
		return
	_assert_condition(TrainingSystem.start_training(training_guard.id, "patrolling"), "Training guard should start a new session before campaign reset.")
	GameManager.start_new_game()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_condition(TrainingSystem.training_slots.is_empty(), "New campaign should clear active training slots.")
	for guard: GuardData in GuardManager.get_all_guards():
		_assert_condition(guard.status != GuardData.Status.TRAINING, "New campaign should not retain TRAINING status.")

func _create_squad_with_guards(name: String, guard_offset: int) -> SquadData:
	var squad := SquadManager.create_squad(name)
	var guards := GuardManager.get_all_guards()
	for index in range(guard_offset, mini(guard_offset + Constants.MIN_SQUAD_SIZE, guards.size())):
		SquadManager.add_member(squad.id, guards[index].id)
	if not squad.can_deploy() or not SquadManager.set_commander(squad.id, squad.member_ids[0]):
		_assert_condition(false, "%s needs %d available guards." % [name, Constants.MIN_SQUAD_SIZE])
		return null
	return squad

func _snapshot_squad(squad_id: int) -> Dictionary:
	var squad: SquadData = SquadManager.get_squad(squad_id)
	return {
		"id": squad.id, "status": squad.current_status, "assignment": squad.assignment_type,
		"route_id": squad.patrol_route_id, "crime_id": squad.target_crime_id,
		"investigation_id": squad.target_investigation_id, "travel_nodes": squad.travel_node_ids.duplicate(),
	}

func _assert_squad_restored(expected: Dictionary, label: String) -> void:
	var squad: SquadData = SquadManager.get_squad(expected.id)
	_assert_condition(squad != null, "Load should restore %s squad." % label)
	if squad == null:
		return
	_assert_condition(squad.current_status == expected.status, "Load should restore %s status." % label)
	_assert_condition(squad.assignment_type == expected.assignment, "Load should restore %s assignment." % label)
	_assert_condition(squad.patrol_route_id == expected.route_id, "Load should restore %s route ID." % label)
	_assert_condition(squad.target_crime_id == expected.crime_id, "Load should restore %s crime ID." % label)
	_assert_condition(squad.target_investigation_id == expected.investigation_id, "Load should restore %s investigation ID." % label)
	_assert_condition(squad.travel_node_ids == expected.travel_nodes, "Load should restore %s graph travel nodes." % label)

func _get_investigation(investigation_id: int) -> InvestigationData:
	for investigation: InvestigationData in InvestigationManager.active_investigations:
		if investigation.investigation_id == investigation_id:
			return investigation
	return null

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)

func _check_route_preference(route: PatrolRoute) -> void:
	if route.route_name != "Р¦РµРЅС‚СЂР°Р»СЊРЅС‹Р№ РјР°СЂС€СЂСѓС‚":
		return

	var has_primary_entry := false
	var has_hotspot := false
	var has_arterial := false
	var layout = DistrictManager.get_current_layout()

	for district in DistrictManager.get_all_districts():
		for node_id in route.node_ids:
			if node_id in district.primary_entry_node_ids:
				has_primary_entry = true
			if node_id in district.patrol_hotspot_node_ids:
				has_hotspot = true
			if CityNavigation.get_node_primary_road_class(layout, node_id) == "arterial":
				has_arterial = true

	_assert_condition(has_primary_entry, "Default route should traverse at least one primary district entry.")
	_assert_condition(has_hotspot, "Default route should include at least one patrol hotspot.")
	_assert_condition(has_arterial, "Default route should use arterial roads for trunk movement.")
	_assert_condition(
		route.path_node_ids.size() > route.node_ids.size(),
		"Default route should simplify logical node density while preserving a richer rendered path."
	)

	var palace := DistrictManager.get_district_by_type(DistrictData.DistrictType.PALACE)
	var slums := DistrictManager.get_district_by_type(DistrictData.DistrictType.SLUMS)
	if palace and slums:
		var palace_nodes := DistrictManager.build_default_patrol_nodes(palace)
		var slum_nodes := DistrictManager.build_default_patrol_nodes(slums)
		_assert_condition(
			slum_nodes.size() >= palace_nodes.size(),
			"Dangerous districts should build patrol plans at least as deep as safe districts."
		)
		_assert_condition(
			_count_nodes_of_class(slum_nodes, "alley") >= _count_nodes_of_class(palace_nodes, "alley"),
			"Slum patrol plans should probe alleys at least as often as palace patrol plans."
		)

func _count_nodes_of_class(node_ids: Array[int], road_class: String) -> int:
	var total := 0
	var layout = DistrictManager.get_current_layout()
	for node_id in node_ids:
		if CityNavigation.get_node_primary_road_class(layout, node_id) == road_class:
			total += 1
	return total
