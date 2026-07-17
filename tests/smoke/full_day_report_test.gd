extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

var _day_report_received := false
var _last_report: Dictionary = {}

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[FullDayReportTest] Starting full-day flow checks...")

	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	EventBus.day_report_ready.connect(_on_day_report_ready)

	var initial_day := TimeManager.current_day
	GameManager.run_full_day()

	await get_tree().process_frame
	await get_tree().process_frame

	_assert_condition(_day_report_received, "run_full_day() should emit day_report_ready.")
	_assert_condition(GameManager.state == GameManager.GameState.DAY_REPORT, "run_full_day() should leave the game in DAY_REPORT state.")
	_assert_condition(TimeManager.is_paused, "TimeManager should be paused while the day report is shown.")
	_assert_condition(TimeManager.current_day == initial_day + 1, "run_full_day() should advance the day by exactly 1.")
	_assert_condition(_last_report.get("day", 0) == TimeManager.current_day, "Day report should describe the current day.")
	_assert_condition(_last_report.has("guard_count"), "Day report should include guard_count.")
	_assert_condition(_last_report.has("total_guard_wages"), "Day report should include wage summary.")
	_assert_condition(_last_report.has("crime_stats"), "Day report should include crime summary.")
	_assert_condition(_last_report.has("gold") and _last_report.has("daily_balance"), "Day report should include economy summary.")
	_assert_condition(_last_report.has("overall_reputation") and _last_report.has("reputation_level"), "Day report should include reputation summary.")
	_assert_condition(_last_report.has("districts"), "Day report should include district summaries.")
	_assert_condition(_last_report.get("districts", []).size() >= 6, "Day report should include all default districts.")

	GameManager.proceed_to_planning()
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "proceed_to_planning() should return the game to PLANNING.")

	_finish_test("FullDayReportTest")

func _on_day_report_ready(report: Dictionary) -> void:
	_day_report_received = true
	_last_report = report.duplicate(true)

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
