extends Node2D
## Main game world — bootstraps and runs the game.

@onready var city_map: Node2D = $CityMap
@onready var camera: Camera2D = $Camera2D

var combat_resolver_node: Node
var crime_generator_node: Node
var guard_generator_node: Node
var patrol_simulator_node: Node

func _ready() -> void:
	combat_resolver_node = _add_system("res://scripts/systems/combat_resolver.gd", "CombatResolver")
	crime_generator_node = _add_system("res://scripts/systems/crime_generator.gd", "CrimeGenerator")
	guard_generator_node = _add_system("res://scripts/systems/guard_generator.gd", "GuardGenerator")
	patrol_simulator_node = _add_system("res://scripts/systems/patrol_simulator.gd", "PatrolSimulator")

	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.hour_passed.connect(_on_hour_passed)
	EventBus.crime_detected.connect(_on_crime_detected)
	EventBus.day_started.connect(_on_day_started)

	call_deferred("_start_new_game")

func _add_system(script_path: String, system_name: String) -> Node:
	var node := Node.new()
	node.name = system_name
	node.set_script(load(script_path))
	add_child(node)
	return node

func _start_new_game() -> void:
	for _i in range(Constants.STARTING_GUARDS):
		var guard: GuardData = guard_generator_node.generate_guard(1.0)
		GuardManager.hire_guard(guard)

	var route_waypoints := _build_default_route_waypoints()
	var route := RouteManager.create_route("Центральный маршрут", route_waypoints, true)
	var covered_district_ids: Array[int] = []
	for district in DistrictManager.get_all_districts():
		for waypoint in route_waypoints:
			if district.contains_point(waypoint):
				covered_district_ids.append(district.id)
				break
	RouteManager.set_covered_districts(route.id, covered_district_ids)

	var initial_crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
	for crime: CrimeEvent in initial_crimes:
		CrimeManager.register_crime(crime)

	GameManager.start_new_game()

	EventBus.notification_requested.emit("Добро пожаловать, капитан стражи!", "info")
	EventBus.notification_requested.emit("У вас %d стражников. Формируйте отряды и назначайте патрули." % GuardManager.get_guard_count(), "info")

	print("[GameWorld] Game initialized: %d guards, %d districts, %d crimes" % [
		GuardManager.get_guard_count(),
		DistrictManager.get_all_districts().size(),
		CrimeManager.get_active_crimes().size()
	])

func _build_default_route_waypoints() -> Array[Vector2]:
	var ordered_types: Array[DistrictData.DistrictType] = [
		DistrictData.DistrictType.PALACE,
		DistrictData.DistrictType.COMMERCIAL,
		DistrictData.DistrictType.PORT,
		DistrictData.DistrictType.SLUMS,
		DistrictData.DistrictType.TEMPLE,
		DistrictData.DistrictType.RESIDENTIAL,
	]
	var waypoints: Array[Vector2] = []
	for district_type in ordered_types:
		var district := DistrictManager.get_district_by_type(district_type)
		if district == null:
			continue
		if district.waypoints.size() > 1:
			waypoints.append(district.waypoints[1])
		else:
			waypoints.append(district.get_center())
	if waypoints.size() < 2:
		return [Vector2(200, 200), Vector2(500, 300)]
	return waypoints

func _on_hour_passed(_hour: int) -> void:
	for squad: SquadData in SquadManager.get_active_squads():
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route:
			var events: Array[Dictionary] = patrol_simulator_node.simulate_hour(squad, route)
			for event: Dictionary in events:
				if event["type"] == "crime_detected":
					pass

		for guard_id in squad.member_ids:
			var guard: GuardData = GuardManager.get_guard(guard_id)
			if guard and guard.is_alive():
				guard.add_skill_xp("patrolling", 2)
				if guard.add_xp(XPRewards.XP_PATROL_PER_HOUR):
					EventBus.guard_leveled_up.emit(guard)
					EventBus.notification_requested.emit("⬆️ %s достиг уровня %d!" % [guard.guard_name, guard.level], "success")

func _on_phase_changed(_phase_name: String) -> void:
	pass

func _on_crime_detected(crime: CrimeEvent, squad_id: int) -> void:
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

	var result: CombatResult = combat_resolver_node.resolve(squad_id, crime)
	CrimeManager.resolve_crime(crime.id, result)

func _on_day_started(_day: int) -> void:
	for guard in GuardManager.get_all_guards():
		if guard.is_alive() and randf() < 0.05:
			guard.reveal_random_trait()

	var crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
	for crime: CrimeEvent in crimes:
		CrimeManager.register_crime(crime)
