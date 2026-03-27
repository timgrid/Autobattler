extends Node
## Top-level game coordinator. Manages game state and day/night cycle.

enum GameState { MAIN_MENU, PLANNING, SIMULATING, DAY_REPORT, GAME_OVER }

var state: GameState = GameState.PLANNING
var total_crimes_resolved: int = 0
var total_guards_lost: int = 0

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	EventBus.guard_died.connect(_on_guard_died)

func start_new_game() -> void:
	state = GameState.PLANNING
	TimeManager.current_day = 1
	TimeManager.current_hour = Constants.MORNING_START
	TimeManager.pause_time()
	total_crimes_resolved = 0
	total_guards_lost = 0
	print("[GameManager] New game started")

func start_simulation() -> void:
	## Player clicks "Start Day" — begin simulating.
	state = GameState.SIMULATING
	TimeManager.resume_time()
	print("[GameManager] Day %d simulation started" % TimeManager.current_day)

func pause_simulation() -> void:
	TimeManager.pause_time()

func resume_simulation() -> void:
	if state == GameState.SIMULATING:
		TimeManager.resume_time()

func end_day() -> void:
	## Called when the day ends — show report and return to planning.
	TimeManager.pause_time()
	state = GameState.DAY_REPORT

	var report: Dictionary = _generate_day_report()
	EventBus.day_report_ready.emit(report)
	print("[GameManager] Day %d report ready" % TimeManager.current_day)

func proceed_to_planning() -> void:
	## After viewing report, go back to planning.
	state = GameState.PLANNING
	print("[GameManager] Planning phase for day %d" % TimeManager.current_day)

func _on_day_started(day: int) -> void:
	# Auto-end simulation when a new day starts
	if state == GameState.SIMULATING:
		end_day()

func run_full_day() -> void:
	## Called by "Next Day" button: simulate one day and show report.
	state = GameState.SIMULATING
	TimeManager.advance_full_day()
	# After advancing, show report
	if state != GameState.DAY_REPORT:
		end_day()

func _on_crime_resolved(_crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		total_crimes_resolved += 1

func _on_guard_died(_guard: GuardData) -> void:
	total_guards_lost += 1

func _generate_day_report() -> Dictionary:
	return {
		"day": TimeManager.current_day,
		"total_crimes_resolved": total_crimes_resolved,
		"total_guards_lost": total_guards_lost,
		"active_investigations": InvestigationManager.active_investigations.size(),
		"gangs_known": GangManager.get_known_gangs().size(),
		"active_events": EventManager.active_events.size()
	}
