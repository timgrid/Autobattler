extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TEST_SAVE_SLOT := 97

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	seed(300315)
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	_advance_to_day(15)
	_assert_condition(TimeManager.current_day == 15, "Campaign should reach day 15 before its save point.")
	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "Campaign day-15 save should succeed.")

	_advance_to_day(18)
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "Campaign load should succeed through GameManager.")
	_assert_condition(TimeManager.current_day == 15, "Campaign load should return to day 15.")
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Loaded campaign should be in PLANNING.")
	_assert_condition(TimeManager.is_paused, "Loaded campaign should keep time paused.")

	_advance_to_day(30)
	_assert_condition(TimeManager.current_day == 30, "Campaign should complete 30 days.")
	_assert_condition(not RouteManager.get_all_routes().is_empty(), "Campaign routes should remain available.")
	_assert_condition(EconomyManager.gold >= 0, "Campaign economy should not become negative.")
	_check_squad_invariants()
	SaveManager.delete_save(TEST_SAVE_SLOT)
	_finish_test("Campaign30DayTest")

func _advance_to_day(target_day: int) -> void:
	while TimeManager.current_day < target_day:
		GameManager.run_full_day()
		GameManager.proceed_to_planning()

func _check_squad_invariants() -> void:
	for squad: SquadData in SquadManager.get_all_squads():
		_assert_condition(squad.current_status in SquadData.SquadStatus.values(), "Squad should have a known status.")
		if squad.current_status == SquadData.SquadStatus.EN_ROUTE:
			_assert_condition(squad.travel_node_ids.size() >= 2, "Travelling squad should retain a graph route.")
		if squad.target_crime_id >= 0:
			var crime := CrimeManager.get_crime(squad.target_crime_id)
			_assert_condition(crime != null and crime.responding_squad_id == squad.id, "Crime travel should not orphan a responding squad id.")

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
