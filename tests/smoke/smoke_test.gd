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
	_check_save_load_roundtrip()

	SaveManager.delete_save(TEST_SAVE_SLOT)

	_finish_test("SmokeTest")

func _check_autoload_contracts() -> void:
	_assert_condition(GameManager.has_method("start_new_game"), "GameManager is missing start_new_game().")
	_assert_condition(TimeManager.has_method("pause_time"), "TimeManager is missing pause_time().")
	_assert_condition(SaveManager.has_method("save_game"), "SaveManager is missing save_game().")
	_assert_condition(GuardManager.has_method("get_guard_count"), "GuardManager is missing get_guard_count().")
	_assert_condition(RouteManager.has_method("get_all_routes"), "RouteManager is missing get_all_routes().")
	_assert_condition(CrimeManager.has_method("get_active_crimes"), "CrimeManager is missing get_active_crimes().")

func _check_boot_invariants() -> void:
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Fresh boot should land in PLANNING state.")
	_assert_condition(TimeManager.current_day == 1, "Fresh boot should start on day 1.")
	_assert_condition(TimeManager.is_paused, "Fresh boot should leave time paused.")
	_assert_condition(GuardManager.get_guard_count() == Constants.STARTING_GUARDS,
		"Expected %d starting guards, got %d." % [Constants.STARTING_GUARDS, GuardManager.get_guard_count()])

	var districts = DistrictManager.get_all_districts()
	_assert_condition(districts.size() >= 6, "Expected at least 6 default districts, got %d." % districts.size())
	for district in districts:
		_assert_condition(district.waypoints.size() >= 4,
			"District %s should have generated waypoints." % district.district_name)

	var routes = RouteManager.get_all_routes()
	_assert_condition(routes.size() >= 1, "Expected at least one default patrol route.")
	for route in routes:
		_assert_condition(route.waypoints.size() >= 2,
			"Route %s should have at least 2 waypoints." % route.route_name)
		_assert_condition(route.node_ids.size() >= 2,
			"Route %s should have at least 2 road nodes." % route.route_name)

	_assert_condition(CrimeManager.get_active_crimes().size() > 0, "Fresh boot should generate active crimes.")

func _check_save_load_roundtrip() -> void:
	var snapshot := {
		"day": TimeManager.current_day,
		"hour": TimeManager.current_hour,
		"guards": GuardManager.get_guard_count(),
		"routes": RouteManager.get_all_routes().size(),
		"crimes": CrimeManager.get_active_crimes().size(),
		"resolved": GameManager.total_crimes_resolved,
		"reputation": ReputationManager.overall_reputation,
	}

	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "SaveManager.save_game() failed.")
	_assert_condition(SaveManager.has_save(TEST_SAVE_SLOT), "Save file was not created.")

	TimeManager.current_day = snapshot.day + 5
	TimeManager.current_hour = 23
	GameManager.total_crimes_resolved = snapshot.resolved + 10
	ReputationManager.overall_reputation = 1.0

	_assert_condition(SaveManager.load_game(TEST_SAVE_SLOT), "SaveManager.load_game() failed.")
	_assert_condition(TimeManager.current_day == snapshot.day,
		"Load should restore current_day to %d, got %d." % [snapshot.day, TimeManager.current_day])
	_assert_condition(TimeManager.current_hour == snapshot.hour,
		"Load should restore current_hour to %d, got %d." % [snapshot.hour, TimeManager.current_hour])
	_assert_condition(GuardManager.get_guard_count() == snapshot.guards,
		"Load should restore guard count to %d, got %d." % [snapshot.guards, GuardManager.get_guard_count()])
	_assert_condition(RouteManager.get_all_routes().size() == snapshot.routes,
		"Load should restore route count to %d, got %d." % [snapshot.routes, RouteManager.get_all_routes().size()])
	_assert_condition(CrimeManager.get_active_crimes().size() == snapshot.crimes,
		"Load should restore active crime count to %d, got %d." % [snapshot.crimes, CrimeManager.get_active_crimes().size()])
	_assert_condition(GameManager.total_crimes_resolved == snapshot.resolved,
		"Load should restore total_crimes_resolved to %d, got %d." % [snapshot.resolved, GameManager.total_crimes_resolved])
	_assert_condition(is_equal_approx(ReputationManager.overall_reputation, snapshot.reputation),
		"Load should restore reputation to %.2f, got %.2f." % [snapshot.reputation, ReputationManager.overall_reputation])

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
