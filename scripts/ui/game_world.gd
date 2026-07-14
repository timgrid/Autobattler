extends Node2D
## Main game world bootstraps runtime systems and initializes a new campaign.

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
	EventBus.new_game_requested.connect(_on_new_game_requested)

	call_deferred("_request_initial_campaign")

func _request_initial_campaign() -> void:
	GameManager.start_new_game()

func _add_system(script_path: String, system_name: String) -> Node:
	var node := Node.new()
	node.name = system_name
	node.set_script(load(script_path))
	add_child(node)
	return node

func _start_new_game() -> void:
	_reset_serializable_campaign_state()
	for _i in range(Constants.STARTING_GUARDS):
		var guard: GuardData = guard_generator_node.generate_guard(1.0)
		GuardManager.hire_guard(guard)

	var route_node_ids := _build_default_route_node_ids()
	var route := RouteManager.create_graph_route("Центральный маршрут", route_node_ids, true)
	var covered_district_ids: Array[int] = []
	for district in DistrictManager.get_all_districts():
		for path_position in route.path_positions:
			if district.contains_point(path_position):
				covered_district_ids.append(district.id)
				break
	RouteManager.set_covered_districts(route.id, covered_district_ids)

	var initial_crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
	for crime: CrimeEvent in initial_crimes:
		CrimeManager.register_crime(crime)

	EventBus.notification_requested.emit("Добро пожаловать, капитан стражи!", "info")
	EventBus.notification_requested.emit(
		"У вас %d стражников. Формируйте отряды и назначайте патрули." % GuardManager.get_guard_count(),
		"info"
	)

	print("[GameWorld] Game initialized: %d guards, %d districts, %d crimes" % [
		GuardManager.get_guard_count(),
		DistrictManager.get_all_districts().size(),
		CrimeManager.get_active_crimes().size()
	])

func _on_new_game_requested() -> void:
	call_deferred("_start_new_game")

func _reset_serializable_campaign_state() -> void:
	GuardManager.deserialize_all([])
	SquadManager.deserialize_all([])
	RouteManager.deserialize_all([])
	CrimeManager.deserialize_all([])
	InvestigationManager.deserialize_all({})
	GangManager.deserialize_all([])
	EventManager.deserialize_all([])
	EconomyManager.deserialize_all({})
	StatsTracker.deserialize_all({})
	FactionManager.deserialize_all([])
	BuildingManager.deserialize_all([])
	StoryManager.deserialize_all({})
	FactionManager.setup_default_factions()
	BuildingManager.setup_default_buildings()

func _build_default_route_node_ids() -> Array[int]:
	var ordered_types: Array[DistrictData.DistrictType] = [
		DistrictData.DistrictType.PALACE,
		DistrictData.DistrictType.COMMERCIAL,
		DistrictData.DistrictType.PORT,
		DistrictData.DistrictType.SLUMS,
		DistrictData.DistrictType.TEMPLE,
		DistrictData.DistrictType.RESIDENTIAL,
	]

	var node_ids: Array[int] = []
	for district_type in ordered_types:
		var district := DistrictManager.get_district_by_type(district_type)
		if district == null:
			continue
		for node_id in _get_default_patrol_nodes_for_district(district):
			if node_id not in node_ids:
				node_ids.append(node_id)

	var layout = DistrictManager.get_current_layout()
	if node_ids.size() < 2 and layout and layout.road_nodes.size() >= 2:
		return [layout.road_nodes[0].node_id, layout.road_nodes[1].node_id]
	return node_ids

func _get_default_patrol_nodes_for_district(district: DistrictData) -> Array[int]:
	return DistrictManager.build_default_patrol_nodes(district)

func _on_hour_passed(_hour: int) -> void:
	SquadManager.advance_travel_hour()

	for squad: SquadData in SquadManager.get_active_squads():
		if squad.assignment_type != SquadData.AssignmentType.PATROL:
			continue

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

	if not CrimeManager.assign_patrol_intercept(crime.id, squad_id):
		var result: CombatResult = combat_resolver_node.resolve(squad_id, crime)
		CrimeManager.resolve_crime(crime.id, result)

func _on_day_started(_day: int) -> void:
	for guard in GuardManager.get_all_guards():
		if guard.is_alive() and randf() < 0.05:
			guard.reveal_random_trait()

	var crimes: Array[CrimeEvent] = crime_generator_node.generate_daily_crimes()
	for crime: CrimeEvent in crimes:
		CrimeManager.register_crime(crime)
