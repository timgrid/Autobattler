extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[AutoloadContractTest] Starting contract checks...")

	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	_assert_condition(EventBus.has_signal("day_started"), "EventBus should expose day_started.")
	_assert_condition(EventBus.has_signal("crime_resolved"), "EventBus should expose crime_resolved.")
	_assert_condition(EventBus.has_signal("game_loaded"), "EventBus should expose game_loaded.")
	_assert_condition(EventBus.has_signal("combat_encounter_requested"), "EventBus should expose combat encounter presentation.")
	_assert_condition(EventBus.has_signal("combat_resolved"), "EventBus should expose deterministic combat results.")
	_assert_condition(GameManager.has_method("start_new_game"), "GameManager should expose start_new_game().")
	_assert_condition(GameManager.has_method("load_saved_game"), "GameManager should expose load_saved_game().")
	_assert_condition(GameManager.has_method("run_full_day"), "GameManager should expose run_full_day().")
	_assert_condition(TimeManager.has_method("advance_full_day"), "TimeManager should expose advance_full_day().")
	_assert_condition(SaveManager.has_method("save_game"), "SaveManager should expose save_game().")
	_assert_condition(GuardManager.has_method("serialize_all"), "GuardManager should expose serialize_all().")
	_assert_condition(RouteManager.has_method("create_route"), "RouteManager should expose create_route().")
	_assert_condition(CrimeManager.has_method("get_active_crimes"), "CrimeManager should expose get_active_crimes().")
	_assert_condition(DistrictManager.has_method("get_all_districts"), "DistrictManager should expose get_all_districts().")
	_assert_condition(FactionManager.has_method("get_all_factions"), "FactionManager should expose get_all_factions().")
	_assert_condition(GangManager.has_method("setup_default_gangs"), "GangManager should expose setup_default_gangs().")
	_assert_condition(BuildingManager.has_method("get_all_buildings"), "BuildingManager should expose get_all_buildings().")
	_assert_condition(CombatManager.has_method("resolve_encounter"), "CombatManager should own encounter resolution.")

	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Fresh boot should leave GameManager in PLANNING.")
	_assert_condition(TimeManager.is_paused, "Fresh boot should leave TimeManager paused.")

	_finish_test("AutoloadContractTest")

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
