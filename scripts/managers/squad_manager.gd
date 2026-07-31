extends Node
## Manages squads: creation, assignment, membership.

const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")

signal membership_changed(guard_id: int, previous_squad_id: int, next_squad_id: int)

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
		if s.current_status in [
			SquadData.SquadStatus.EN_ROUTE,
			SquadData.SquadStatus.ON_DUTY,
			SquadData.SquadStatus.IN_COMBAT,
		]:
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
			membership_changed.emit(member_id, id, -1)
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
	membership_changed.emit(guard_id, -1, squad_id)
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
	membership_changed.emit(guard_id, squad_id, -1)
	return true

func remove_guard_from_squad(guard_id: int) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null or guard.squad_id < 0:
		return false
	return remove_member(guard.squad_id, guard_id)

func can_begin_guard_assignment(guard_id: int) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null or guard.status != GuardData.Status.HEALTHY:
		return false
	if guard.squad_id < 0:
		return true
	var source_squad: SquadData = get_squad(guard.squad_id)
	return source_squad != null and source_squad.current_status == SquadData.SquadStatus.IDLE

func can_move_guard_to_squad(guard_id: int, target_squad_id: int) -> bool:
	if not can_begin_guard_assignment(guard_id):
		return false
	var guard: GuardData = GuardManager.get_guard(guard_id)
	var target_squad: SquadData = get_squad(target_squad_id)
	if guard == null or target_squad == null:
		return false
	if guard.squad_id == target_squad_id:
		return false
	return target_squad.current_status == SquadData.SquadStatus.IDLE and not target_squad.is_full()

func can_move_guard_to_reserve(guard_id: int) -> bool:
	if not can_begin_guard_assignment(guard_id):
		return false
	var guard: GuardData = GuardManager.get_guard(guard_id)
	return guard != null and guard.squad_id >= 0

func move_guard_to_squad(guard_id: int, target_squad_id: int) -> bool:
	if not can_move_guard_to_squad(guard_id, target_squad_id):
		return false
	var guard: GuardData = GuardManager.get_guard(guard_id)
	var target_squad: SquadData = get_squad(target_squad_id)
	var previous_squad_id := guard.squad_id
	var previous_squad: SquadData = get_squad(previous_squad_id) if previous_squad_id >= 0 else null
	# All validation happens before either roster is mutated.
	if previous_squad:
		previous_squad.member_ids.erase(guard_id)
		if previous_squad.commander_id == guard_id:
			previous_squad.commander_id = -1
	target_squad.member_ids.append(guard_id)
	guard.squad_id = target_squad_id
	membership_changed.emit(guard_id, previous_squad_id, target_squad_id)
	return true

func move_guard_to_reserve(guard_id: int) -> bool:
	if not can_move_guard_to_reserve(guard_id):
		return false
	var guard: GuardData = GuardManager.get_guard(guard_id)
	var previous_squad_id := guard.squad_id
	var previous_squad: SquadData = get_squad(previous_squad_id)
	if previous_squad == null:
		return false
	previous_squad.member_ids.erase(guard_id)
	if previous_squad.commander_id == guard_id:
		previous_squad.commander_id = -1
	guard.squad_id = -1
	membership_changed.emit(guard_id, previous_squad_id, -1)
	return true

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
	if squad.current_status == SquadData.SquadStatus.IN_COMBAT:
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

	if squad.current_status in [SquadData.SquadStatus.EN_ROUTE, SquadData.SquadStatus.IN_COMBAT]:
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

func enter_combat(squad_id: int) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or squad.current_status != SquadData.SquadStatus.ON_DUTY:
		return false
	squad.current_status = SquadData.SquadStatus.IN_COMBAT
	return true

func finish_combat(squad_id: int, should_resume_patrol: bool) -> bool:
	var squad: SquadData = _squads.get(squad_id)
	if squad == null or squad.current_status != SquadData.SquadStatus.IN_COMBAT:
		return false

	if (
		should_resume_patrol
		and squad.member_ids.size() >= Constants.MIN_SQUAD_SIZE
		and squad.patrol_route_id >= 0
	):
		return resume_patrol_after_response(squad_id)

	squad.current_status = SquadData.SquadStatus.ON_DUTY
	return recall_squad(squad_id)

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

func reconcile_graph_state(migrate_graph: bool) -> void:
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return

	for squad: SquadData in _squads.values():
		_reconcile_squad_graph_state(squad, layout, migrate_graph)
	_reconcile_incident_assignments()

func _reconcile_squad_graph_state(squad: SquadData, layout, migrate_graph: bool) -> void:
	if squad.current_status == SquadData.SquadStatus.IDLE:
		return

	if squad.current_status == SquadData.SquadStatus.IN_COMBAT:
		if CombatManager.has_pending_for_squad(squad.id):
			return
		_recover_invalid_combat_state(squad)
		return

	if squad.current_status == SquadData.SquadStatus.EN_ROUTE:
		if migrate_graph or not _has_valid_travel_graph(squad, layout):
			if not _rebuild_travel_graph(squad, layout):
				_release_invalid_travel_assignment(squad, layout)
		return

	if squad.assignment_type == SquadData.AssignmentType.PATROL:
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route == null or route.path_node_ids.is_empty():
			_set_squad_idle(squad)
			return
		if migrate_graph or layout.get_road_node(squad.current_node_id) == null:
			var patrol_position := _get_saved_world_position(squad)
			if patrol_position == Vector2.ZERO:
				patrol_position = route.get_position_at(squad.patrol_progress)
			var nearest_node_id := CityNavigationScript.get_nearest_node_id(layout, patrol_position)
			if nearest_node_id >= 0:
				squad.current_node_id = nearest_node_id
				squad.current_world_position = layout.get_road_node_position(nearest_node_id)
			squad.patrol_progress = route.get_progress_for_position(patrol_position)
		return

	if migrate_graph or layout.get_road_node(squad.current_node_id) == null:
		var nearest_node_id := CityNavigationScript.get_nearest_node_id(layout, _get_saved_world_position(squad))
		if nearest_node_id >= 0:
			squad.current_node_id = nearest_node_id
			squad.current_world_position = layout.get_road_node_position(nearest_node_id)

func _has_valid_travel_graph(squad: SquadData, layout) -> bool:
	if squad.travel_node_ids.size() < 2:
		return false
	for node_id in squad.travel_node_ids:
		if layout.get_road_node(node_id) == null:
			return false
	return squad.travel_path_positions.size() >= 2

func _rebuild_travel_graph(squad: SquadData, layout) -> bool:
	var start_position := _get_saved_world_position(squad)
	var destination := _get_travel_destination(squad)
	if start_position == Vector2.ZERO or destination == Vector2.ZERO:
		return false

	var start_node_id := CityNavigationScript.get_nearest_node_id(layout, start_position)
	var destination_node_id := CityNavigationScript.get_nearest_node_id(layout, destination)
	if start_node_id < 0 or destination_node_id < 0:
		return false

	var node_ids: Array[int] = CityNavigationScript.find_path_node_ids(layout, start_node_id, destination_node_id)
	if node_ids.is_empty():
		return false

	squad.current_node_id = start_node_id
	squad.current_world_position = layout.get_road_node_position(start_node_id)
	squad.travel_node_ids = node_ids
	squad.travel_path_positions = CityNavigationScript.build_positions_for_node_ids(layout, node_ids)
	squad.travel_progress = 0.0
	return squad.travel_path_positions.size() >= 1

func _get_travel_destination(squad: SquadData) -> Vector2:
	if squad.target_investigation_id >= 0:
		var investigation: InvestigationData = InvestigationManager.get_investigation(squad.target_investigation_id)
		if investigation:
			return investigation.location
	if squad.target_crime_id >= 0:
		var crime: CrimeEvent = CrimeManager.get_crime(squad.target_crime_id)
		if crime:
			return crime.location
	if squad.resume_patrol_after_response and squad.patrol_route_id >= 0:
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route:
			return route.get_position_at(squad.patrol_progress)
	return Vector2.ZERO

func _get_saved_world_position(squad: SquadData) -> Vector2:
	if squad.current_world_position != Vector2.ZERO:
		return squad.current_world_position
	if not squad.travel_path_positions.is_empty():
		return squad.get_travel_position()
	return Vector2.ZERO

func _release_invalid_travel_assignment(squad: SquadData, layout) -> void:
	if squad.target_investigation_id >= 0:
		InvestigationManager.on_squad_recalled(squad.id)
	elif squad.target_crime_id >= 0:
		CrimeManager.on_squad_recalled(squad.id)

	if squad.resume_patrol_after_response and squad.patrol_route_id >= 0:
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route and not route.path_node_ids.is_empty():
			squad.assignment_type = SquadData.AssignmentType.PATROL
			squad.current_status = SquadData.SquadStatus.ON_DUTY
			squad.patrol_progress = route.get_progress_for_position(squad.current_world_position)
			var nearest_node_id := CityNavigationScript.get_nearest_node_id(layout, squad.current_world_position)
			if nearest_node_id >= 0:
				squad.current_node_id = nearest_node_id
				squad.current_world_position = layout.get_road_node_position(nearest_node_id)
			_clear_travel_state(squad)
			return

	_set_squad_idle(squad)

func _set_squad_idle(squad: SquadData) -> void:
	squad.assignment_type = SquadData.AssignmentType.IDLE
	squad.current_status = SquadData.SquadStatus.IDLE
	squad.patrol_route_id = -1
	squad.patrol_progress = 0.0
	squad.current_node_id = -1
	squad.current_world_position = Vector2.ZERO
	_clear_travel_state(squad)

func _recover_invalid_combat_state(squad: SquadData) -> void:
	if (
		squad.resume_patrol_after_response
		and squad.member_ids.size() >= Constants.MIN_SQUAD_SIZE
		and squad.patrol_route_id >= 0
	):
		squad.current_status = SquadData.SquadStatus.ON_DUTY
		if resume_patrol_after_response(squad.id):
			return
	squad.current_status = SquadData.SquadStatus.ON_DUTY
	recall_squad(squad.id)

func _reconcile_incident_assignments() -> void:
	for crime: CrimeEvent in CrimeManager.get_all_crimes():
		if crime.responding_squad_id < 0:
			continue
		var crime_squad: SquadData = get_squad(crime.responding_squad_id)
		if crime_squad == null or (
			crime_squad.target_crime_id != crime.id
			and not (crime_squad.assignment_type == SquadData.AssignmentType.RAID and crime_squad.current_status == SquadData.SquadStatus.EN_ROUTE)
			and not CombatManager.has_pending_for_source(CombatEncounter.SourceType.CRIME, crime.id)
		):
			crime.responding_squad_id = -1
			if crime.status == CrimeEvent.CrimeStatus.IN_PROGRESS:
				crime.status = CrimeEvent.CrimeStatus.DETECTED

	for investigation: InvestigationData in InvestigationManager.active_investigations:
		if investigation.assigned_squad_id < 0:
			continue
		var investigation_squad: SquadData = get_squad(investigation.assigned_squad_id)
		if investigation_squad == null or (
			investigation_squad.assignment_type != SquadData.AssignmentType.INVESTIGATE
			and not CombatManager.has_pending_for_source(
				CombatEncounter.SourceType.INVESTIGATION,
				investigation.investigation_id
			)
		):
			investigation.assigned_squad_id = -1
			if investigation.current_phase == InvestigationData.InvestigationPhase.GATHERING_CLUES:
				investigation.current_phase = InvestigationData.InvestigationPhase.OPENED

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
