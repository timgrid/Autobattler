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
	_check_combat_resolver()
	await _cleanup_runtime_state(game_world)

	_finish_test("SystemsSmokeTest")

func _check_crime_generator() -> void:
	var generator = CrimeGeneratorScript.new()
	var crimes = generator.generate_daily_crimes()
	_assert_condition(crimes.size() >= 1, "CrimeGenerator should create at least one crime on fresh boot.")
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
