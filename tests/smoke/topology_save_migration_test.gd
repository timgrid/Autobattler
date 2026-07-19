extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const FIXTURE_PATH := "res://tests/fixtures/saves/legacy_v21_graph_topology.json"
const TEST_SAVE_SLOT := 94

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[TopologySaveMigrationTest] Loading v21 graph fixture into topology v22...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)

	_assert_condition(_copy_fixture_to_test_slot(), "Topology migration fixture should be copied into the isolated save root.")
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "V21 topology fixture should load through GameManager.")
	await _wait_for_frames(2)
	_check_migrated_state()
	_check_resave_roundtrip()
	SaveManager.delete_save(TEST_SAVE_SLOT)
	_finish_test("TopologySaveMigrationTest")

func _copy_fixture_to_test_slot() -> bool:
	var fixture := FileAccess.open(FIXTURE_PATH, FileAccess.READ)
	if fixture == null:
		return false
	var fixture_data := fixture.get_as_text()
	fixture.close()

	var save_root := _get_test_save_root()
	if save_root.is_empty():
		return false
	var save_directory := save_root.path_join("saves")
	if DirAccess.make_dir_recursive_absolute(save_directory) != OK:
		return false
	var target := FileAccess.open(save_directory.path_join("save_%d.json" % TEST_SAVE_SLOT), FileAccess.WRITE)
	if target == null:
		return false
	target.store_string(fixture_data)
	target.close()
	return true

func _check_migrated_state() -> void:
	_assert_condition(TimeManager.current_day == 15 and TimeManager.current_hour == 9, "Graph migration should restore day and hour.")
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING and TimeManager.is_paused, "Graph migration should end in paused planning.")

	var route: PatrolRoute = RouteManager.get_route(1)
	_assert_condition(route != null and not route.path_node_ids.is_empty(), "V21 route should rebuild into graph-backed v22 route.")
	if route:
		_assert_condition(_all_route_nodes_valid(route), "Migrated route should contain only current layout node IDs.")

	var crime_squad: SquadData = SquadManager.get_squad(1)
	var investigation_squad: SquadData = SquadManager.get_squad(2)
	_assert_condition(crime_squad != null and crime_squad.current_status == SquadData.SquadStatus.EN_ROUTE, "Crime squad should remain EN_ROUTE after graph migration.")
	_assert_condition(investigation_squad != null and investigation_squad.current_status == SquadData.SquadStatus.EN_ROUTE, "Investigation squad should remain EN_ROUTE after graph migration.")
	if crime_squad:
		_assert_condition(crime_squad.assignment_type == SquadData.AssignmentType.RAID and crime_squad.target_crime_id == 42, "Crime squad assignment and target should survive migration.")
		_assert_condition(crime_squad.resume_patrol_after_response and crime_squad.patrol_route_id == 1, "Intercept squad should retain patrol-resume intent.")
		_assert_condition(_all_travel_nodes_valid(crime_squad), "Crime travel should rebuild on current graph nodes.")
	if investigation_squad:
		_assert_condition(investigation_squad.assignment_type == SquadData.AssignmentType.INVESTIGATE and investigation_squad.target_investigation_id == 43, "Investigation squad assignment and target should survive migration.")
		_assert_condition(_all_travel_nodes_valid(investigation_squad), "Investigation travel should rebuild on current graph nodes.")

	var crime: CrimeEvent = CrimeManager.get_crime(42)
	var investigation: InvestigationData = InvestigationManager.get_investigation(43)
	_assert_condition(crime != null and crime.responding_squad_id == 1, "Migration should not create an orphan crime response ID.")
	_assert_condition(investigation != null and investigation.assigned_squad_id == 2, "Migration should not create an orphan investigation assignment ID.")

func _check_resave_roundtrip() -> void:
	var route_before: PatrolRoute = RouteManager.get_route(1)
	var crime_squad_before: SquadData = SquadManager.get_squad(1)
	var investigation_squad_before: SquadData = SquadManager.get_squad(2)
	var expected_route_nodes: Array[int] = []
	var expected_crime_nodes: Array[int] = []
	var expected_investigation_nodes: Array[int] = []
	if route_before:
		expected_route_nodes = route_before.path_node_ids.duplicate()
	if crime_squad_before:
		expected_crime_nodes = crime_squad_before.travel_node_ids.duplicate()
	if investigation_squad_before:
		expected_investigation_nodes = investigation_squad_before.travel_node_ids.duplicate()

	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "Migrated V21 save should write current schema.")
	_assert_condition(_saved_layout_is_current(), "Resaved migration fixture should persist current layout identity.")
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "Resaved topology fixture should load through GameManager.")

	var restored_route: PatrolRoute = RouteManager.get_route(1)
	var restored_crime_squad: SquadData = SquadManager.get_squad(1)
	var restored_investigation_squad: SquadData = SquadManager.get_squad(2)
	_assert_condition(restored_route != null and restored_route.path_node_ids == expected_route_nodes, "Current-layout route IDs should remain stable after reloading.")
	_assert_condition(restored_crime_squad != null and restored_crime_squad.travel_node_ids == expected_crime_nodes, "Current-layout crime travel IDs should remain stable after reloading.")
	_assert_condition(restored_investigation_squad != null and restored_investigation_squad.travel_node_ids == expected_investigation_nodes, "Current-layout investigation travel IDs should remain stable after reloading.")

func _all_route_nodes_valid(route: PatrolRoute) -> bool:
	var layout = DistrictManager.get_current_layout()
	for node_id in route.path_node_ids:
		if layout.get_road_node(node_id) == null:
			return false
	return not route.path_node_ids.is_empty()

func _all_travel_nodes_valid(squad: SquadData) -> bool:
	var layout = DistrictManager.get_current_layout()
	if squad.travel_node_ids.size() < 2 or squad.travel_path_positions.size() < 2:
		return false
	for node_id in squad.travel_node_ids:
		if layout.get_road_node(node_id) == null:
			return false
	return true

func _saved_layout_is_current() -> bool:
	var save_root := _get_test_save_root()
	var save := FileAccess.open(save_root.path_join("saves/save_%d.json" % TEST_SAVE_SLOT), FileAccess.READ)
	if save == null:
		return false
	var json := JSON.new()
	var parse_error := json.parse(save.get_as_text())
	save.close()
	if parse_error != OK or not (json.data is Dictionary):
		return false
	var layout_identity = json.data.get("layout_identity", {})
	return layout_identity is Dictionary and DistrictManager.matches_layout_identity(layout_identity)

func _get_test_save_root() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--test-save-root="):
			return argument.trim_prefix("--test-save-root=")
	return ""

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
