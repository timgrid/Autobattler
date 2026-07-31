extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TEST_SAVE_SLOT := 97

var _last_day_report: Dictionary = {}

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	seed(300315)
	EventBus.day_report_ready.connect(_on_day_report_ready)
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	await _exercise_operational_transitions()
	await _advance_to_day(15)
	_assert_condition(TimeManager.current_day == 15, "Campaign should reach day 15 before its save point.")
	_check_campaign_invariants("at day-15 save point")
	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "Campaign day-15 save should succeed.")

	await _advance_to_day(18)
	EconomyManager.gold = -1
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "Campaign load should succeed through GameManager.")
	_assert_condition(TimeManager.current_day == 15, "Campaign load should return to day 15.")
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Loaded campaign should be in PLANNING.")
	_assert_condition(TimeManager.is_paused, "Loaded campaign should keep time paused.")
	_assert_condition(EconomyManager.gold >= 0, "Campaign load should restore non-negative economy state.")
	_check_campaign_invariants("after day-15 reload")

	await _advance_to_day(30)
	_assert_condition(TimeManager.current_day == 30, "Campaign should complete 30 days.")
	_assert_condition(not RouteManager.get_all_routes().is_empty(), "Campaign routes should remain available.")
	_assert_condition(EconomyManager.gold >= 0, "Campaign economy should not become negative.")
	_check_campaign_invariants("at day 30")
	_assert_condition(_last_day_report.get("day", -1) == 30, "Day report should be generated for the final campaign day.")
	_assert_condition(_last_day_report.has("active_investigations"), "Day report should include investigation summary.")
	SaveManager.delete_save(TEST_SAVE_SLOT)
	_finish_test("Campaign30DayTest")

func _advance_to_day(target_day: int) -> void:
	while TimeManager.current_day < target_day:
		_resolve_pending_combats()
		GameManager.run_full_day()
		_resolve_pending_combats()
		if GameManager.state == GameManager.GameState.DAY_REPORT:
			GameManager.proceed_to_planning()
		await get_tree().process_frame

func _resolve_pending_combats() -> void:
	while not CombatManager.get_pending_encounters().is_empty():
		var encounter: CombatEncounter = CombatManager.get_pending_encounters()[0]
		var result := CombatManager.resolve_encounter(encounter.id)
		_assert_condition(result != null, "Campaign automation should resolve mandatory combat with its saved default plan.")
		if result == null:
			return
		var overlay := get_tree().root.find_child("CombatOverlay", true, false)
		if overlay and overlay.has_method("skip_to_result") and overlay.is_open():
			overlay.skip_to_result()
			overlay.close()

func _exercise_operational_transitions() -> void:
	var routes := RouteManager.get_all_routes()
	var districts := DistrictManager.get_all_districts()
	_assert_condition(not routes.is_empty() and not districts.is_empty(), "Campaign transitions require a route and district.")
	if routes.is_empty() or districts.is_empty():
		return
	var patrol := _create_squad_with_guards("Campaign Patrol", 0)
	var investigators := _create_squad_with_guards("Campaign Investigators", Constants.MIN_SQUAD_SIZE)
	if patrol == null or investigators == null:
		return
	_assert_condition(SquadManager.assign_patrol(patrol.id, routes[0].id), "Campaign should begin with a patrol transition.")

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
	_assert_condition(CrimeManager.assign_patrol_intercept(crime.id, patrol.id), "Campaign patrol should intercept a detected crime.")
	await _advance_squad_to_arrival(patrol)
	_assert_condition(crime.status == CrimeEvent.CrimeStatus.RESOLVED, "Campaign patrol intercept should resolve its crime.")
	_assert_condition(patrol.current_status == SquadData.SquadStatus.ON_DUTY and patrol.assignment_type == SquadData.AssignmentType.PATROL, "Campaign patrol should resume after intercept.")

	var investigation := InvestigationManager.open_investigation("murder", district.district_name, location)
	_assert_condition(investigation != null, "Campaign should open an investigation.")
	if investigation == null:
		return
	_assert_condition(InvestigationManager.assign_squad(investigation.investigation_id, investigators.id), "Campaign should dispatch an investigation squad.")
	await _advance_squad_to_arrival(investigators)
	_assert_condition(investigation.current_phase == InvestigationData.InvestigationPhase.GATHERING_CLUES, "Campaign investigation should arrive at clue-gathering.")

func _advance_squad_to_arrival(squad: SquadData) -> void:
	var hop_budget := 32
	while squad.current_status == SquadData.SquadStatus.EN_ROUTE and hop_budget > 0:
		SquadManager.advance_travel_hour()
		hop_budget -= 1
	_assert_condition(hop_budget > 0, "Campaign travel should arrive within its hop budget.")

func _create_squad_with_guards(name: String, guard_offset: int) -> SquadData:
	var squad := SquadManager.create_squad(name)
	var guards := GuardManager.get_all_guards()
	for index in range(guard_offset, mini(guard_offset + Constants.MIN_SQUAD_SIZE, guards.size())):
		SquadManager.add_member(squad.id, guards[index].id)
	if not squad.can_deploy() or not SquadManager.set_commander(squad.id, squad.member_ids[0]):
		_assert_condition(false, "%s needs %d available guards." % [name, Constants.MIN_SQUAD_SIZE])
		return null
	return squad

func _check_squad_invariants() -> void:
	for squad: SquadData in SquadManager.get_all_squads():
		_assert_condition(squad.current_status in SquadData.SquadStatus.values(), "Squad should have a known status.")
		if squad.current_status == SquadData.SquadStatus.EN_ROUTE:
			_assert_condition(squad.travel_node_ids.size() >= 2, "Travelling squad should retain a graph route.")
		if squad.target_crime_id >= 0:
			var crime := CrimeManager.get_crime(squad.target_crime_id)
			_assert_condition(crime != null and crime.responding_squad_id == squad.id, "Crime travel should not orphan a responding squad id.")
		if squad.target_investigation_id >= 0:
			var investigation := _get_investigation(squad.target_investigation_id)
			_assert_condition(investigation != null and investigation.assigned_squad_id == squad.id, "Investigation travel should not orphan an assigned squad id.")

func _check_campaign_invariants(stage: String) -> void:
	_assert_condition(EconomyManager.gold >= 0, "Campaign economy should not be negative %s." % stage)
	for route: PatrolRoute in RouteManager.get_all_routes():
		_assert_condition(route.node_ids.size() >= 2 and route.path_node_ids.size() >= route.node_ids.size(), "Campaign route graph should remain valid %s." % stage)
	_check_squad_invariants()
	for crime: CrimeEvent in CrimeManager.get_active_crimes():
		if crime.responding_squad_id >= 0:
			_assert_condition(SquadManager.get_squad(crime.responding_squad_id) != null, "Active crime should not reference a missing squad %s." % stage)

func _get_investigation(investigation_id: int) -> InvestigationData:
	for investigation: InvestigationData in InvestigationManager.active_investigations:
		if investigation.investigation_id == investigation_id:
			return investigation
	return null

func _on_day_report_ready(report: Dictionary) -> void:
	_last_day_report = report.duplicate(true)

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
