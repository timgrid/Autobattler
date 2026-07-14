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
	_assert_condition(
		GameManager.total_crimes_resolved == snapshot.resolved,
		"Load should restore total_crimes_resolved to %d, got %d." % [snapshot.resolved, GameManager.total_crimes_resolved]
	)
	_assert_condition(
		is_equal_approx(ReputationManager.overall_reputation, snapshot.reputation),
		"Load should restore reputation to %.2f, got %.2f." % [snapshot.reputation, ReputationManager.overall_reputation]
	)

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
