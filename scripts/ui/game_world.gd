extends Node2D
## Main game world — bootstraps and runs the game.

@onready var city_map: Node2D = $CityMap
@onready var camera: Camera2D = $Camera2D

# Systems (instantiated as children, not autoload since they're not managers)
var combat_resolver_node: Node
var crime_generator_node: Node
var guard_generator_node: Node
var patrol_simulator_node: Node

func _ready() -> void:
	# Instantiate systems
	combat_resolver_node = _add_system("res://scripts/systems/combat_resolver.gd", "CombatResolver")
	crime_generator_node = _add_system("res://scripts/systems/crime_generator.gd", "CrimeGenerator")
	guard_generator_node = _add_system("res://scripts/systems/guard_generator.gd", "GuardGenerator")
	patrol_simulator_node = _add_system("res://scripts/systems/patrol_simulator.gd", "PatrolSimulator")

	# Connect events
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.hour_passed.connect(_on_hour_passed)
	EventBus.crime_detected.connect(_on_crime_detected)
	EventBus.day_started.connect(_on_day_started)

	# Initialize game
	call_deferred("_start_new_game")

func _add_system(script_path: String, system_name: String) -> Node:
	var node := Node.new()
	node.name = system_name
	node.set_script(load(script_path))
	add_child(node)
	return node

func _start_new_game() -> void:
	# Setup districts (done in city_map._ready via DistrictManager)
	# Generate starting guards
	for i in range(Constants.STARTING_GUARDS):
		var guard: GuardData = guard_generator_node.generate_guard(1.0)
		GuardManager.hire_guard(guard)

	# Create a default patrol route
	var route := RouteManager.create_route("Центральный маршрут", [
		Vector2(150, 180),
		Vector2(400, 150),
		Vector2(550, 250),
		Vector2(400, 450),
		Vector2(200, 400),
	], true)
	RouteManager.set_covered_districts(route.id, [0, 1, 2])

	# Generate initial crimes
	var initial_crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
	for crime: CrimeEvent in initial_crimes:
		CrimeManager.register_crime(crime)

	# Start game
	GameManager.start_new_game()

	EventBus.notification_requested.emit("Добро пожаловать, капитан стражи!", "info")
	EventBus.notification_requested.emit("У вас %d стражников. Формируйте отряды и назначайте патрули." % GuardManager.get_guard_count(), "info")

	print("[GameWorld] Game initialized: %d guards, %d districts, %d crimes" % [
		GuardManager.get_guard_count(),
		DistrictManager.get_all_districts().size(),
		CrimeManager.get_active_crimes().size()
	])

func _on_hour_passed(hour: int) -> void:
	# Simulate patrols every hour
	for squad: SquadData in SquadManager.get_active_squads():
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route:
			var events: Array[Dictionary] = patrol_simulator_node.simulate_hour(squad, route)
			for event: Dictionary in events:
				if event["type"] == "crime_detected":
					pass  # Handled by _on_crime_detected
					
		# Award Patrol XP
		for guard_id in squad.member_ids:
			var guard: GuardData = GuardManager.get_guard(guard_id)
			if guard and guard.is_alive():
				guard.add_skill_xp("patrolling", 2)
				if guard.add_xp(XPRewards.XP_PATROL_PER_HOUR):
					EventBus.guard_leveled_up.emit(guard)
					EventBus.notification_requested.emit("⬆️ %s достиг уровня %d!" % [guard.guard_name, guard.level], "success")

func _on_phase_changed(phase_name: String) -> void:
	# Generate new crimes at night
	if phase_name == "night":
		var crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
		for crime: CrimeEvent in crimes:
			if randf() < 0.5:  # Not all crimes happen at once
				CrimeManager.register_crime(crime)

func _on_crime_detected(crime: CrimeEvent, squad_id: int) -> void:
	# Give Detection XP
	var squad = SquadManager.get_squad(squad_id)
	if squad:
		for guard_id in squad.member_ids:
			var guard: GuardData = GuardManager.get_guard(guard_id)
			if guard and guard.is_alive():
				if guard.add_xp(XPRewards.XP_DETECTION):
					EventBus.guard_leveled_up.emit(guard)
					EventBus.notification_requested.emit("⬆️ %s достиг уровня %d!" % [guard.guard_name, guard.level], "success")
				guard.add_skill_xp("investigation", 1)
				guard.add_skill_xp("patrolling", 2)

	# Auto-engage in combat
	var result: CombatResult = combat_resolver_node.resolve(squad_id, crime)
	CrimeManager.resolve_crime(crime.id, result)

func _on_day_started(_day: int) -> void:
	# Chance to reveal hidden traits passively
	for guard in GuardManager.get_all_guards():
		if guard.is_alive() and randf() < 0.05:
			guard.reveal_random_trait()

	# Generate new day's crimes
	var crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
	for crime: CrimeEvent in crimes:
		CrimeManager.register_crime(crime)
