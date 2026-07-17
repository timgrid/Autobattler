extends Node
## Manages squads: creation, assignment, membership.

const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")

var _squads: Dictionary = {}  # id -> SquadData
var _next_id: int = 1

func get_squad(id: int) -> SquadData:
	return _squads.get(id)

func get_all_squads() -> Array[SquadData]:
	var result: Array[SquadData] = []
	for s in _squads.values():
		result.append(s)
	return result

func get_active_squads() -> Array[SquadData]:
	var result: Array[SquadData] = []
	for s: SquadData in _squads.values():
		if s.current_status in [SquadData.SquadStatus.EN_ROUTE, SquadData.SquadStatus.ON_DUTY]:
			result.append(s)
	return result

func is_guard_on_duty(guard_id: int) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null or guard.squad_id < 0:
		return false
	var squad = get_squad(guard.squad_id)
	if squad and squad.current_status != SquadData.SquadStatus.IDLE:
		return true
	return false

func create_squad(squad_name: String) -> SquadData:
	var squad := SquadData.new()
	squad.id = _next_id
	_next_id += 1
	squad.squad_name = squad_name
	_squads[squad.id] = squad
	EventBus.squad_formed.emit(squad)
	print("[SquadManager] Created: %s (id=%d)" % [squad_name, squad.id])
	return squad

func disband_squad(id: int) -> bool:
	var squad: SquadData = _squads.get(id)
	if squad == null:
		return false
	# Unassign all members
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard:
			guard.squad_id = -1
	EventBus.squad_disbanded.emit(squad)
	_squads.erase(id)
	print("[SquadManager] Disbanded: %s" % squad.squad_name)
	return true

func add_member(squad_id: int, guard_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if squad == null or guard == null:
		return false
	if squad.is_full():
		return false
	if not guard.is_available():
		return false
	squad.member_ids.append(guard_id)
	guard.squad_id = squad_id
	return true

func remove_member(squad_id: int, guard_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	var idx: int = squad.member_ids.find(guard_id)
	if idx == -1:
		return false
	squad.member_ids.remove_at(idx)
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard:
		guard.squad_id = -1
	if squad.commander_id == guard_id:
		squad.commander_id = -1
	return true

func remove_guard_from_squad(guard_id: int) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null or guard.squad_id < 0:
		return false
	return remove_member(guard.squad_id, guard_id)

func set_commander(squad_id: int, guard_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	if guard_id not in squad.member_ids:
		return false
	squad.commander_id = guard_id
	return true

func assign_patrol(squad_id: int, route_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or not squad.can_deploy():
		return false
	var route: PatrolRoute = RouteManager.get_route(route_id)
	if route == null:
		return false
	squad.assignment_type = SquadData.AssignmentType.PATROL
	squad.patrol_route_id = route_id
	squad.current_status = SquadData.SquadStatus.ON_DUTY
	squad.patrol_progress = 0.0
	squad.current_node_id = route.node_ids[0] if not route.node_ids.is_empty() else -1
	squad.current_world_position = route.get_position_at(0.0)
	_clear_travel_state(squad)
	EventBus.squad_dispatched.emit(squad)
	print("[SquadManager] Squad '%s' dispatched on patrol" % squad.squad_name)
	return true

func dispatch_to_investigation(squad_id: int, investigation_id: int, destination: Vector2) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or not squad.can_deploy():
		return false

	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return false

	var start_node_id := _get_reference_node_id(squad, layout)
	var destination_node_id := CityNavigationScript.get_nearest_node_id(layout, destination)
	if start_node_id < 0 or destination_node_id < 0:
		return false

	var node_ids: Array[int] = CityNavigationScript.find_path_node_ids(layout, start_node_id, destination_node_id)
	if node_ids.is_empty():
		return false

	squad.assignment_type = SquadData.AssignmentType.INVESTIGATE
	squad.patrol_route_id = -1
	squad.current_status = SquadData.SquadStatus.EN_ROUTE
	squad.target_investigation_id = investigation_id
	squad.current_node_id = start_node_id
	squad.current_world_position = layout.get_road_node_position(start_node_id)
	squad.travel_node_ids = node_ids
	squad.travel_path_positions = CityNavigationScript.build_positions_for_node_ids(layout, node_ids)
	squad.travel_progress = 0.0
	squad.target_crime_id = -1
	squad.resume_patrol_after_response = false
	EventBus.squad_dispatched.emit(squad)
	print("[SquadManager] Squad '%s' dispatched to investigation %d via %d road nodes" % [
		squad.squad_name, investigation_id, node_ids.size()
	])
	return true

func dispatch_to_crime(squad_id: int, crime_id: int, destination: Vector2) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or not squad.can_deploy():
		return false

	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return false

	var start_node_id := _get_reference_node_id(squad, layout)
	var destination_node_id := CityNavigationScript.get_nearest_node_id(layout, destination)
	if start_node_id < 0 or destination_node_id < 0:
		return false

	var node_ids: Array[int] = CityNavigationScript.find_path_node_ids(layout, start_node_id, destination_node_id)
	if node_ids.is_empty():
		return false

	squad.assignment_type = SquadData.AssignmentType.RAID
	squad.patrol_route_id = -1
	squad.current_status = SquadData.SquadStatus.EN_ROUTE
	squad.target_investigation_id = -1
	squad.target_crime_id = crime_id
	squad.current_node_id = start_node_id
	squad.current_world_position = layout.get_road_node_position(start_node_id)
	squad.travel_node_ids = node_ids
	squad.travel_path_positions = CityNavigationScript.build_positions_for_node_ids(layout, node_ids)
	squad.travel_progress = 0.0
	EventBus.squad_dispatched.emit(squad)
	print("[SquadManager] Squad '%s' dispatched to crime %d via %d road nodes" % [
		squad.squad_name, crime_id, node_ids.size()
	])
	return true

func intercept_detected_crime(squad_id: int, crime_id: int, destination: Vector2) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	if squad.current_status != SquadData.SquadStatus.ON_DUTY:
		return false
	if squad.assignment_type != SquadData.AssignmentType.PATROL:
		return false

	var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
	if route == null:
		return false

	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return false

	var patrol_position := route.get_position_at(squad.patrol_progress)
	var start_node_id := CityNavigationScript.get_nearest_node_id(layout, patrol_position)
	var destination_node_id := CityNavigationScript.get_nearest_node_id(layout, destination)
	if start_node_id < 0 or destination_node_id < 0:
		return false

	var node_ids: Array[int] = CityNavigationScript.find_path_node_ids(layout, start_node_id, destination_node_id)
	if node_ids.is_empty():
		return false

	squad.assignment_type = SquadData.AssignmentType.RAID
	squad.current_status = SquadData.SquadStatus.EN_ROUTE
	squad.target_investigation_id = -1
	squad.target_crime_id = crime_id
	squad.current_node_id = start_node_id
	squad.current_world_position = patrol_position
	squad.travel_node_ids = node_ids
	squad.travel_path_positions = CityNavigationScript.build_positions_for_node_ids(layout, node_ids)
	squad.travel_progress = 0.0
	squad.resume_patrol_after_response = true
	EventBus.squad_dispatched.emit(squad)
	print("[SquadManager] Patrol squad '%s' pursuing crime %d from route %d" % [
		squad.squad_name, crime_id, squad.patrol_route_id
	])
	return true

func advance_travel_hour() -> void:
	for squad: SquadData in _squads.values():
		if squad.current_status != SquadData.SquadStatus.EN_ROUTE:
			continue
		if squad.travel_path_positions.size() < 2:
			_finalize_travel_arrival(squad)
			continue

		var total_distance := squad.get_travel_total_distance()
		if total_distance <= 0.0:
			_finalize_travel_arrival(squad)
			continue

		var travel_step := Constants.ROAD_TRAVEL_UNITS_PER_HOUR / total_distance
		squad.travel_progress = minf(squad.travel_progress + travel_step, 1.0)
		squad.current_world_position = squad.get_travel_position()
		if squad.travel_progress >= 0.999:
			_finalize_travel_arrival(squad)

func recall_squad(squad_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return false
	if squad.assignment_type == SquadData.AssignmentType.INVESTIGATE:
		InvestigationManager.on_squad_recalled(squad.id)
	elif squad.assignment_type == SquadData.AssignmentType.RAID:
		CrimeManager.on_squad_recalled(squad.id)
	squad.assignment_type = SquadData.AssignmentType.IDLE
	squad.current_status = SquadData.SquadStatus.IDLE
	squad.patrol_route_id = -1
	squad.patrol_progress = 0.0
	squad.current_node_id = -1
	squad.current_world_position = Vector2.ZERO
	_clear_travel_state(squad)
	EventBus.squad_returned.emit(squad)
	return true

func get_squad_world_position(squad_id: int) -> Vector2:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return Vector2.ZERO

	if squad.current_status == SquadData.SquadStatus.EN_ROUTE:
		return squad.get_travel_position()

	var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
	if route:
		return route.get_position_at(squad.patrol_progress)

	return squad.current_world_position

func get_squad_combat_power(squad_id: int) -> float:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return 0.0
	var total: float = 0.0
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard and guard.is_alive():
			total += guard.get_combat_power()
	return total

func get_squad_detection_power(squad_id: int) -> float:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null:
		return 0.0
	var best: float = 0.0
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard and guard.is_alive():
			best = maxf(best, guard.get_detection_power())
	return best

func serialize_all() -> Array:
	var result: Array = []
	for s: SquadData in _squads.values():
		result.append(s.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_squads.clear()
	_next_id = 1
	for d in data:
		var s := SquadData.from_dict(d)
		_squads[s.id] = s
		if s.id >= _next_id:
			_next_id = s.id + 1

func _clear_travel_state(squad: SquadData) -> void:
	squad.travel_node_ids.clear()
	squad.travel_path_positions.clear()
	squad.travel_progress = 0.0
	squad.target_investigation_id = -1
	squad.target_crime_id = -1
	squad.resume_patrol_after_response = false

func _get_reference_node_id(squad: SquadData, layout) -> int:
	if squad.current_node_id >= 0:
		return squad.current_node_id

	if squad.current_status == SquadData.SquadStatus.ON_DUTY:
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route:
			var route_position := route.get_position_at(squad.patrol_progress)
			var nearest_route_node_id := CityNavigationScript.get_nearest_node_id(layout, route_position)
			if nearest_route_node_id >= 0:
				return nearest_route_node_id

	if squad.current_world_position != Vector2.ZERO:
		var nearest_node_id := CityNavigationScript.get_nearest_node_id(layout, squad.current_world_position)
		if nearest_node_id >= 0:
			return nearest_node_id

	if layout.road_nodes.is_empty():
		return -1
	return layout.road_nodes[0].node_id

func resume_patrol_after_response(squad_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or squad.patrol_route_id < 0:
		return false

	var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
	if route == null:
		return false

	squad.assignment_type = SquadData.AssignmentType.PATROL
	squad.current_status = SquadData.SquadStatus.ON_DUTY
	squad.patrol_progress = route.get_progress_for_position(squad.current_world_position)
	squad.resume_patrol_after_response = false
	_clear_travel_state(squad)
	EventBus.squad_dispatched.emit(squad)
	return true

func _finalize_travel_arrival(squad: SquadData) -> void:
	var layout = DistrictManager.get_current_layout()
	var arrival_node_id := squad.travel_node_ids[-1] if not squad.travel_node_ids.is_empty() else squad.current_node_id
	squad.current_node_id = arrival_node_id
	if layout and arrival_node_id >= 0:
		squad.current_world_position = layout.get_road_node_position(arrival_node_id)
	elif not squad.travel_path_positions.is_empty():
		squad.current_world_position = squad.travel_path_positions[-1]

	var assignment_type := squad.assignment_type
	var target_investigation_id := squad.target_investigation_id
	var target_crime_id := squad.target_crime_id
	var resume_patrol_after_response := squad.resume_patrol_after_response
	_clear_travel_state(squad)
	# Crime resolution needs this flag to restore the patrol assignment after combat.
	squad.resume_patrol_after_response = resume_patrol_after_response
	squad.current_status = SquadData.SquadStatus.ON_DUTY

	if assignment_type == SquadData.AssignmentType.INVESTIGATE and target_investigation_id >= 0:
		InvestigationManager.on_squad_arrived(target_investigation_id, squad.id)
	elif assignment_type == SquadData.AssignmentType.RAID and target_crime_id >= 0:
		CrimeManager.on_squad_arrived(target_crime_id, squad.id)
