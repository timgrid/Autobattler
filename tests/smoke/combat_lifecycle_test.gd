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
		_record_assertion(overlay.find_child("ForcePolicyPicker", true, false) != null, "Combat overlay should expose force policy selection.")
		_record_assertion(overlay.find_child("ObjectiveSummary", true, false) != null, "Combat overlay should explain the scenario objective.")
		var risk_forecast := overlay.find_child("RiskForecast", true, false) as Label
		_record_assertion(
			risk_forecast != null and "Оценка риска" in risk_forecast.text,
			"Combat overlay should expose qualitative risk bands without percentages."
		)
		if not pending.is_empty():
			var planning_encounter: CombatEncounter = pending[0]
			var first_guard: Dictionary = planning_encounter.snapshot.actors[0]
			var guard_id := int(first_guard.get("persistent_id", -1))
			var placement: Dictionary = planning_encounter.placements.get(str(guard_id), {})
			var drop_cell := overlay.find_child(
				"Cell_%d_%d" % [int(placement.get("x", -1)), int(placement.get("y", -1))],
				true,
				false
			)
			_record_assertion(
				drop_cell != null and drop_cell._can_drop_data(
					Vector2.ZERO,
					{"type": &"combat_guard", "guard_id": guard_id}
				),
				"A roster guard drag payload should be accepted by a valid deployment cell."
			)
		await _check_combat_layout(overlay)

	if pending.is_empty():
		await _cleanup(game_world, squad.id)
		_finish_test("CombatLifecycleTest")
		return

	var encounter: CombatEncounter = pending[0]
	var snapshot_before_forecast := JSON.stringify(_canonicalize(encounter.snapshot))
	var forecast := CombatManager.get_risk_forecast(
		encounter.id,
		encounter.tactic,
		encounter.placements,
		encounter.force_policy
	)
	_record_assertion(bool(forecast.get("available", false)), "A valid plan should produce a qualitative forecast.")
	_record_assertion(
		JSON.stringify(_canonicalize(encounter.snapshot)) == snapshot_before_forecast,
		"Forecast sampling must not mutate the authoritative encounter snapshot."
	)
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
		encounter.force_policy == CombatEncounter.ForcePolicy.PROPORTIONAL,
		"Force policy should survive save/load with a safe default."
	)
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
		CombatManager.set_plan(
			encounter.id,
			CombatEncounter.Tactic.AMBUSH,
			placements,
			CombatEncounter.ForcePolicy.ARREST_FIRST
		),
		"Manual placement, tactic, and force policy should be accepted."
	)
	var result := CombatManager.resolve_encounter(encounter.id)
	_record_assertion(result != null, "Mandatory combat should resolve after player confirmation.")
	_record_assertion(encounter.state == CombatEncounter.State.APPLIED, "Resolved encounter should apply campaign effects exactly once.")
	_record_assertion(not encounter.action_log.is_empty(), "Resolved encounter should retain a replay log.")
	_record_assertion(
		result.force_policy == CombatEncounter.ForcePolicy.ARREST_FIRST,
		"Simulation result should retain the selected force policy."
	)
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
	_check_crime_objective_outcomes()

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

func _check_combat_layout(overlay: Node) -> void:
	var window := get_tree().root
	var original_size := window.size
	var original_content_scale_size := window.content_scale_size
	for viewport_size in [Vector2i(1024, 576), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		window.content_scale_size = viewport_size
		window.size = viewport_size
		await get_tree().process_frame
		await get_tree().process_frame
		var panel := overlay.find_child("CombatPanel", true, false) as Control
		var start_button := overlay.find_child("StartCombat", true, false) as Button
		var visible_width := overlay.get_viewport().get_visible_rect().size.x
		_record_assertion(
			panel != null and panel.get_global_rect().end.x <= visible_width + 1.0,
			"Combat panel should fit logical viewport width %d (rect: %s)." % [
				int(visible_width),
				panel.get_global_rect() if panel != null else Rect2(),
			]
		)
		_record_assertion(
			start_button != null and start_button.is_visible_in_tree(),
			"Combat start action should remain visible at viewport %s." % viewport_size
		)
	window.content_scale_size = original_content_scale_size
	window.size = original_size
	await get_tree().process_frame

func _create_robbery() -> CrimeEvent:
	var district: DistrictData = DistrictManager.get_all_districts()[0]
	var crime := CrimeEvent.new()
	crime.crime_type = CrimeEvent.CrimeType.ROBBERY
	crime.severity = CrimeEvent.Severity.MODERATE
	crime.district_id = district.id
	crime.location = district.get_center()
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = TimeManager.current_hour
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1
	crime.combat_difficulty = 0.10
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

func _check_crime_objective_outcomes() -> void:
	var district: DistrictData = DistrictManager.get_all_districts()[0]
	var escaped_crime := CrimeEvent.new()
	escaped_crime.status = CrimeEvent.CrimeStatus.IN_PROGRESS
	escaped_crime.district_id = district.id
	escaped_crime.day_occurred = TimeManager.current_day
	CrimeManager.register_crime(escaped_crime)
	var failed := CombatResult.new()
	failed.simulation_version = 2
	failed.outcome = CombatResult.Outcome.DEFEAT
	failed.objective_status = CombatResult.ObjectiveStatus.FAILED
	CrimeManager.complete_combat(escaped_crime.id, failed)
	_record_assertion(
		escaped_crime.status == CrimeEvent.CrimeStatus.ESCAPED,
		"A failed combat objective should mark the source crime as escaped, not resolved."
	)

	var partial_crime := CrimeEvent.new()
	partial_crime.status = CrimeEvent.CrimeStatus.IN_PROGRESS
	partial_crime.district_id = district.id
	partial_crime.day_occurred = TimeManager.current_day
	partial_crime.reward_gold = 20
	CrimeManager.register_crime(partial_crime)
	var partial := CombatResult.new()
	partial.simulation_version = 2
	partial.outcome = CombatResult.Outcome.PYRRHIC_VICTORY
	partial.objective_status = CombatResult.ObjectiveStatus.PARTIAL
	var gold_before := EconomyManager.gold
	CrimeManager.complete_combat(partial_crime.id, partial)
	_record_assertion(
		partial_crime.status == CrimeEvent.CrimeStatus.RESOLVED,
		"A partial combat objective should close the source crime."
	)
	_record_assertion(
		EconomyManager.gold == gold_before + 10,
		"A partial combat objective should award half of the crime reward."
	)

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
