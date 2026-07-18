extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const FIXTURE_PATH := "res://tests/fixtures/saves/legacy_v1_missing_optional_fields.json"
const TEST_SAVE_SLOT := 95

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[LegacySaveCompatibilityTest] Loading a static pre-optional-fields fixture...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)

	_assert_condition(_copy_fixture_to_test_slot(), "Legacy fixture should be copied into the isolated save root.")
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "Legacy fixture should load through GameManager.")
	await _wait_for_frames(2)
	_check_legacy_defaults()
	await _check_no_duplicate_bootstrap()
	_check_resave_roundtrip()
	SaveManager.delete_save(TEST_SAVE_SLOT)
	_finish_test("LegacySaveCompatibilityTest")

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
	var target_path := save_directory.path_join("save_%d.json" % TEST_SAVE_SLOT)
	var target := FileAccess.open(target_path, FileAccess.WRITE)
	if target == null:
		return false
	target.store_string(fixture_data)
	target.close()
	return true

func _get_test_save_root() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--test-save-root="):
			return argument.trim_prefix("--test-save-root=")
	return ""

func _check_legacy_defaults() -> void:
	_assert_condition(TimeManager.current_day == 7 and TimeManager.current_hour == 14, "Legacy fixture should restore day and hour.")
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING and TimeManager.is_paused, "Legacy fixture should end in paused planning.")
	_assert_condition(GuardManager.get_guard_count() == 2, "Legacy fixture should restore both guards.")
	_assert_condition(SquadManager.get_all_squads().size() == 1, "Legacy fixture should restore its squad.")
	_assert_condition(RouteManager.get_all_routes().size() == 1, "Legacy fixture should restore its legacy route.")
	_assert_condition(DistrictManager.get_all_districts().size() == 1, "Legacy fixture should restore its district.")
	_assert_condition(TrainingSystem.training_slots.is_empty(), "Missing legacy training data should not create training slots.")

	var captain: GuardData = GuardManager.get_guard(1)
	_assert_condition(captain != null and captain.status == GuardData.Status.HEALTHY, "Missing training data should normalize legacy TRAINING status.")
	if captain:
		_assert_condition(captain.traits.is_empty() and captain.hidden_traits.is_empty(), "Missing legacy trait fields should use empty defaults.")
		_assert_condition(captain.weapon == null and captain.armor == null and captain.accessory == null, "Missing legacy equipment fields should use null defaults.")

	var squad: SquadData = SquadManager.get_squad(1)
	_assert_condition(squad != null, "Legacy fixture should restore the squad by id.")
	if squad:
		_assert_condition(squad.schedule == SquadData.Schedule.DAY, "Missing legacy schedule should default to DAY.")
		_assert_condition(squad.current_node_id == -1 and squad.travel_node_ids.is_empty(), "Missing legacy travel state should default safely.")
		_assert_condition(squad.target_crime_id == -1 and squad.target_investigation_id == -1, "Missing legacy targets should default safely.")

	var route: PatrolRoute = RouteManager.get_route(1)
	_assert_condition(route != null and route.path_positions.size() >= 2, "Legacy waypoint route should rebuild a usable render path.")
	_assert_condition(StoryManager.serialize_all().get("chains", []).size() == StoryManager._chains.size(), "Missing legacy story data should reset to default chain state.")

func _check_no_duplicate_bootstrap() -> void:
	var counts := [
		GuardManager.get_guard_count(),
		SquadManager.get_all_squads().size(),
		RouteManager.get_all_routes().size(),
		DistrictManager.get_all_districts().size(),
	]
	await _wait_for_frames(2)
	_assert_condition(counts == [
		GuardManager.get_guard_count(),
		SquadManager.get_all_squads().size(),
		RouteManager.get_all_routes().size(),
		DistrictManager.get_all_districts().size(),
	], "Legacy game_loaded should not bootstrap duplicate runtime state.")

func _check_resave_roundtrip() -> void:
	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "Loaded legacy fixture should save in the current schema.")
	TimeManager.current_day = 99
	var captain: GuardData = GuardManager.get_guard(1)
	if captain:
		captain.status = GuardData.Status.DESERTED
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "Resaved legacy fixture should load through GameManager.")
	_assert_condition(TimeManager.current_day == 7, "Resaved legacy fixture should restore its original day.")
	var restored_captain: GuardData = GuardManager.get_guard(1)
	_assert_condition(restored_captain != null and restored_captain.status == GuardData.Status.HEALTHY, "Resaved legacy fixture should preserve normalized guard state.")

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
