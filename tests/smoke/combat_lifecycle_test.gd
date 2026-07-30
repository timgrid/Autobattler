extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const SAVE_SLOT := 37
var _extra_squad_ids: Array[int] = []

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[CombatLifecycleTest] Starting manager, UI, and save checks...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	for _frame in range(5):
		await get_tree().process_frame

	var squad := _create_deployable_squad()
	_record_assertion(squad != null and squad.can_deploy(), "Test squad should be deployable.")
	if squad == null or not squad.can_deploy():
		await _cleanup(game_world, -1)
		_finish_test("CombatLifecycleTest")
		return

	var crime := _create_robbery()
	CrimeManager.register_crime(crime)
	_record_assertion(CrimeManager.assign_squad(crime.id, squad.id), "Robbery dispatch should succeed.")
	GameManager.start_simulation()
	var hop_budget := 30
	while squad.current_status == SquadData.SquadStatus.EN_ROUTE and hop_budget > 0:
		SquadManager.advance_travel_hour()
		hop_budget -= 1
	await get_tree().process_frame

	var pending := CombatManager.get_pending_encounters()
	_record_assertion(pending.size() == 1, "Robbery should create one mandatory pending encounter.")
	_record_assertion(squad.current_status == SquadData.SquadStatus.IN_COMBAT, "Squad should enter IN_COMBAT on arrival.")
	_record_assertion(crime.status == CrimeEvent.CrimeStatus.IN_PROGRESS, "Crime should remain IN_PROGRESS until combat resolves.")
	_record_assertion(TimeManager.is_paused, "Opening mandatory combat should pause active simulation.")

	var overlay := game_world.get_node_or_null("CombatOverlay")
	_record_assertion(overlay != null and overlay.is_open(), "Combat overlay should open for a mandatory encounter.")
	if overlay:
		var board := overlay.find_child("CombatBoard", true, false)
		_record_assertion(board != null and board.get_child_count() == 112, "Combat board should expose exactly 14x8 cells.")
		_record_assertion(overlay.find_child("TacticPicker", true, false) != null, "Combat overlay should expose tactic selection.")

	if pending.is_empty():
		await _cleanup(game_world, squad.id)
		_finish_test("CombatLifecycleTest")
		return

	var encounter: CombatEncounter = pending[0]
	var saved_seed := encounter.seed
	var saved_snapshot_json := JSON.stringify(_canonicalize(encounter.snapshot))
	_record_assertion(SaveManager.save_game(SAVE_SLOT), "Pending combat save should succeed.")

	CombatManager.deserialize_all({})
	squad.current_status = SquadData.SquadStatus.IDLE
	crime.responding_squad_id = -1
	_record_assertion(GameManager.load_saved_game(SAVE_SLOT), "Pending combat save should load.")
	for _frame in range(3):
		await get_tree().process_frame

	pending = CombatManager.get_pending_encounters()
	_record_assertion(pending.size() == 1, "Load should restore the mandatory pending encounter.")
	if pending.is_empty():
		await _cleanup(game_world, squad.id)
		_finish_test("CombatLifecycleTest")
		return
	encounter = pending[0]
	squad = SquadManager.get_squad(encounter.squad_id)
	crime = CrimeManager.get_crime(encounter.source_id)
	_record_assertion(encounter.seed == saved_seed, "Encounter seed should survive save/load.")
	_record_assertion(
		JSON.stringify(_canonicalize(encounter.snapshot)) == saved_snapshot_json,
		"Combat snapshot should survive save/load."
	)
	_record_assertion(squad != null and squad.current_status == SquadData.SquadStatus.IN_COMBAT, "Load should reconcile squad IN_COMBAT state.")
	_record_assertion(crime != null and crime.responding_squad_id == encounter.squad_id, "Load should retain crime responder ownership.")
	_record_assertion(TimeManager.is_paused and GameManager.state == GameManager.GameState.PLANNING, "Loaded combat should return to paused planning.")

	GameManager.start_simulation()
	_record_assertion(GameManager.state == GameManager.GameState.PLANNING, "Pending mandatory combat should block simulation start.")
	_record_assertion(TimeManager.is_paused, "Blocked simulation start should keep time paused.")
	var blocked_day := TimeManager.current_day
	var blocked_hour := TimeManager.current_hour
	TimeManager.advance_full_day()
	_record_assertion(
		TimeManager.current_day == blocked_day and TimeManager.current_hour == blocked_hour,
		"Direct full-day advancement must not move time past an existing mandatory encounter."
	)

	var placements := encounter.placements.duplicate(true)
	var placement_keys := placements.keys()
	if placement_keys.size() >= 2:
		var first_value = placements[placement_keys[0]]
		placements[placement_keys[0]] = placements[placement_keys[1]]
		placements[placement_keys[1]] = first_value
	_record_assertion(
		CombatManager.set_plan(encounter.id, CombatEncounter.Tactic.AMBUSH, placements),
		"Manual placement and tactic should be accepted."
	)
	var result := CombatManager.resolve_encounter(encounter.id)
	_record_assertion(result != null, "Mandatory combat should resolve after player confirmation.")
	_record_assertion(encounter.state == CombatEncounter.State.APPLIED, "Resolved encounter should apply campaign effects exactly once.")
	_record_assertion(not encounter.action_log.is_empty(), "Resolved encounter should retain a replay log.")
	_record_assertion(crime.status == CrimeEvent.CrimeStatus.RESOLVED, "Combat completion should resolve the source crime.")
	_record_assertion(squad.current_status == SquadData.SquadStatus.IDLE, "Non-patrol response squad should return to IDLE.")

	var operation_squad := _create_reserve_squad()
	_record_assertion(operation_squad != null, "A second squad should be available for the investigation operation.")
	if operation_squad:
		var district: DistrictData = DistrictManager.get_all_districts()[0]
		var investigation := InvestigationManager.open_investigation(
			"murder",
			district.district_name,
			district.get_center()
		)
		_record_assertion(investigation != null, "Investigation operation fixture should open.")
		if investigation:
			investigation.current_phase = InvestigationData.InvestigationPhase.OPERATION
			investigation.assigned_squad_id = operation_squad.id
			operation_squad.assignment_type = SquadData.AssignmentType.INVESTIGATE
			operation_squad.current_status = SquadData.SquadStatus.ON_DUTY
			var operation_request := InvestigationManager.execute_operation(
				investigation.investigation_id,
				operation_squad.id
			)
			_record_assertion(
				operation_request.get("pending", false),
				"Final investigation operation should create a mandatory encounter."
			)
			var operation_encounter := CombatManager.get_encounter(int(operation_request.get("encounter_id", -1)))
			_record_assertion(
				operation_encounter != null
				and operation_encounter.source_type == CombatEncounter.SourceType.INVESTIGATION,
				"Investigation encounter should retain its source type and id."
			)
			if operation_encounter:
				var operation_result := CombatManager.resolve_encounter(operation_encounter.id)
				_record_assertion(operation_result != null, "Investigation combat should resolve.")
				_record_assertion(
					investigation not in InvestigationManager.active_investigations,
					"Resolved investigation combat should close the operation."
				)
				_record_assertion(
					operation_squad.current_status == SquadData.SquadStatus.IDLE,
					"Investigation squad should return after operation completion."
				)

	var gold_after_resolution := EconomyManager.gold
	_record_assertion(SaveManager.save_game(SAVE_SLOT), "Resolved combat save should succeed.")
	_record_assertion(GameManager.load_saved_game(SAVE_SLOT), "Resolved combat save should reload.")
	await get_tree().process_frame
	var restored := CombatManager.get_encounter(encounter.id)
	_record_assertion(restored != null and restored.result != null, "Recent combat report should survive save/load.")
	if restored:
		CombatManager.resolve_encounter(restored.id)
	_record_assertion(EconomyManager.gold == gold_after_resolution, "Reopening a saved combat report must not duplicate rewards.")
	CombatManager.deserialize_all({
		"next_id": 1000,
		"encounters": [{
			"id": 999,
			"source_id": 1,
			"squad_id": 1,
			"seed": 1,
			"state": CombatEncounter.State.AWAITING_ORDER,
			"snapshot": "invalid",
		}],
		"recent_ids": [999],
	})
	_record_assertion(
		CombatManager.get_pending_encounters().is_empty()
			and CombatManager.get_recent_encounters().is_empty(),
		"Malformed combat save data should normalize to no encounters."
	)

	await _cleanup(game_world, encounter.squad_id)
	_finish_test("CombatLifecycleTest")

func _create_deployable_squad() -> SquadData:
	var squad := SquadManager.create_squad("Combat Lifecycle")
	var added := 0
	for guard in GuardManager.get_all_guards():
		if SquadManager.add_member(squad.id, guard.id):
			added += 1
		if added >= Constants.MIN_SQUAD_SIZE:
			break
	if not squad.member_ids.is_empty():
		SquadManager.set_commander(squad.id, squad.member_ids[0])
	return squad

func _create_robbery() -> CrimeEvent:
	var district: DistrictData = DistrictManager.get_all_districts()[0]
	var crime := CrimeEvent.new()
	crime.crime_type = CrimeEvent.CrimeType.ROBBERY
	crime.severity = CrimeEvent.Severity.MODERATE
	crime.district_id = district.id
	crime.location = district.get_center()
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = TimeManager.current_hour
	crime.perpetrator_count = 2
	crime.perpetrator_strength = 3
	crime.combat_difficulty = 0.35
	crime.detection_difficulty = 0.4
	crime.reward_gold = 25
	crime.reward_reputation = 8.0
	crime.reward_xp = 30
	return crime

func _create_reserve_squad() -> SquadData:
	var squad := SquadManager.create_squad("Investigation Operation")
	_extra_squad_ids.append(squad.id)
	var added := 0
	for guard in GuardManager.get_available_guards():
		if SquadManager.add_member(squad.id, guard.id):
			added += 1
		if added >= Constants.MIN_SQUAD_SIZE:
			break
	if added < Constants.MIN_SQUAD_SIZE:
		return null
	SquadManager.set_commander(squad.id, squad.member_ids[0])
	return squad

func _cleanup(game_world: Node, squad_id: int) -> void:
	SaveManager.delete_save(SAVE_SLOT)
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if squad:
		if squad.current_status == SquadData.SquadStatus.IN_COMBAT:
			squad.current_status = SquadData.SquadStatus.ON_DUTY
			SquadManager.recall_squad(squad.id)
		SquadManager.disband_squad(squad.id)
	for extra_squad_id in _extra_squad_ids:
		var extra_squad: SquadData = SquadManager.get_squad(extra_squad_id)
		if extra_squad:
			if extra_squad.current_status == SquadData.SquadStatus.IN_COMBAT:
				extra_squad.current_status = SquadData.SquadStatus.ON_DUTY
				SquadManager.recall_squad(extra_squad.id)
			SquadManager.disband_squad(extra_squad.id)
	_extra_squad_ids.clear()
	CombatManager.deserialize_all({})
	if game_world:
		game_world.queue_free()
	for _frame in range(3):
		await get_tree().process_frame

func _canonicalize(value: Variant) -> Variant:
	if value is Dictionary:
		var dictionary_entries: Array = []
		var keys: Array = value.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		for key in keys:
			dictionary_entries.append([str(key), _canonicalize(value[key])])
		return dictionary_entries
	if value is Array:
		var array_entries: Array = []
		for item in value:
			array_entries.append(_canonicalize(item))
		return array_entries
	if value is float and is_equal_approx(value, roundf(value)):
		return int(value)
	return value
