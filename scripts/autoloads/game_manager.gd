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
	EventBus.new_game_requested.emit()
	print("[GameManager] New game started")

func reset_campaign_state() -> void:
	## Lifecycle boundary used by the world bootstrap before a fresh campaign.
	DistrictManager.setup_default_districts()
	GuardManager.deserialize_all([])
	TrainingSystem.deserialize_all({})
	CombatManager.deserialize_all({})
	SquadManager.deserialize_all([])
	RouteManager.deserialize_all([])
	CrimeManager.deserialize_all([])
	InvestigationManager.deserialize_all({})
	GangManager.deserialize_all([])
	GangManager.setup_default_gangs()
	EventManager.deserialize_all([])
	EconomyManager.deserialize_all({})
	StatsTracker.deserialize_all({})
	FactionManager.deserialize_all([])
	BuildingManager.deserialize_all([])
	StoryManager.deserialize_all({})
	FactionManager.setup_default_factions()
	BuildingManager.setup_default_buildings()

func load_saved_game(slot: int) -> bool:
	## The only UI-facing load entry point. A loaded campaign always returns to planning.
	if not SaveManager.load_game(slot):
		return false
	state = GameState.PLANNING
	TimeManager.pause_time()
	EventBus.game_loaded.emit(slot)
	return true

func start_simulation() -> void:
	## Player clicks "Start Day" — begin simulating.
	if CombatManager.has_pending_mandatory():
		EventBus.notification_requested.emit(
			"Сначала завершите обязательную боевую операцию.",
			"warning"
		)
		CombatManager.request_pending_presentation()
		return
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
	
	# Auto-save every 3 days
	SaveManager.auto_save()
	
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
	if CombatManager.has_pending_mandatory():
		EventBus.notification_requested.emit(
			"Нельзя завершить день до окончания обязательного боя.",
			"warning"
		)
		CombatManager.request_pending_presentation()
		return
	state = GameState.SIMULATING
	TimeManager.advance_full_day()
	if CombatManager.has_pending_mandatory():
		return
	# After advancing, show report
	if state != GameState.DAY_REPORT:
		end_day()

func _on_crime_resolved(_crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		total_crimes_resolved += 1

func _on_guard_died(_guard: GuardData) -> void:
	total_guards_lost += 1

func _generate_day_report() -> Dictionary:
	var guards = GuardManager.get_alive_guards()
	var avg_morale := 0.0
	var avg_fatigue := 0.0
	var injured_count := 0
	var damaged_equip_count := 0
	var total_repair_cost := 0
	var total_guard_wages := 0
	for g in guards:
		avg_morale += g.morale
		avg_fatigue += g.fatigue
		total_guard_wages += g.daily_wage
		if g.status == GuardData.Status.INJURED_LIGHT or g.status == GuardData.Status.INJURED_HEAVY:
			injured_count += 1
		# Equipment state
		var has_damaged := false
		for eq in [g.weapon, g.armor, g.accessory]:
			if eq and eq.durability < eq.max_durability:
				has_damaged = true
				total_repair_cost += (eq.max_durability - eq.durability) / 5
		if has_damaged:
			damaged_equip_count += 1
	if guards.size() > 0:
		avg_morale /= guards.size()
		avg_fatigue /= guards.size()

	var gang_strength := 0
	for gang in GangManager.get_known_gangs():
		gang_strength += gang.strength
	var crime_stats := CrimeManager.get_day_stats()

	var district_summary: Array = []
	for d in DistrictManager.get_all_districts():
		district_summary.append({
			"name": d.district_name, "crime_rate": d.current_crime_rate,
			"danger": d.get_danger_level(), "coverage": d.patrol_coverage,
		})

	return {
		"day": TimeManager.current_day,
		"total_crimes_resolved": total_crimes_resolved,
		"total_guards_lost": total_guards_lost,
		"active_investigations": InvestigationManager.active_investigations.size(),
		"gangs_known": GangManager.get_known_gangs().size(),
		"active_events": EventManager.active_events.size(),
		"guard_count": guards.size(),
		"total_guard_wages": total_guard_wages,
		"avg_morale": avg_morale,
		"avg_fatigue": avg_fatigue,
		"injured_count": injured_count,
		"damaged_equip_count": damaged_equip_count,
		"total_repair_cost": total_repair_cost,
		"gang_total_strength": gang_strength,
		"crime_stats": crime_stats.duplicate(true),
		"gold": EconomyManager.gold,
		"income": EconomyManager.last_day_income,
		"expenses": EconomyManager.last_day_expenses,
		"daily_balance": EconomyManager.get_daily_balance(),
		"overall_reputation": ReputationManager.overall_reputation,
		"reputation_level": ReputationManager.get_reputation_level(),
		"districts": district_summary,
	}
