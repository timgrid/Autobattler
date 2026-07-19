extends Node
## Manages patrol routes.

const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")

var _routes: Dictionary = {}  # id -> PatrolRoute
var _next_id: int = 1

func get_route(id: int) -> PatrolRoute:
	return _routes.get(id)

func get_all_routes() -> Array[PatrolRoute]:
	var result: Array[PatrolRoute] = []
	for r in _routes.values():
		result.append(r)
	return result

func create_route(route_name: String, waypoints: Array[Vector2], is_loop: bool = true) -> PatrolRoute:
	var route := PatrolRoute.new()
	route.id = _next_id
	_next_id += 1
	route.route_name = route_name
	route.waypoints = waypoints
	route.is_loop = is_loop
	_routes[route.id] = route
	print("[RouteManager] Created route: %s (%d waypoints)" % [route_name, waypoints.size()])
	return route

func create_graph_route(route_name: String, control_node_ids: Array[int], is_loop: bool = true) -> PatrolRoute:
	var layout = DistrictManager.get_current_layout()
	var route := PatrolRoute.new()
	route.id = _next_id
	_next_id += 1
	route.route_name = route_name
	route.path_node_ids = CityNavigationScript.build_route_node_ids(layout, control_node_ids, is_loop)
	route.node_ids = CityNavigationScript.simplify_path_node_ids(layout, route.path_node_ids, 96.0, is_loop)
	route.is_loop = is_loop
	route.rebuild_cached_path(layout)
	if route.node_ids.is_empty():
		route.node_ids = control_node_ids.duplicate()
		route.path_node_ids = route.node_ids.duplicate()
		route.rebuild_cached_path(layout)
	_routes[route.id] = route
	print("[RouteManager] Created graph route: %s (%d logical nodes / %d path nodes)" % [
		route_name, route.node_ids.size(), route.path_node_ids.size()
	])
	return route

func delete_route(id: int) -> bool:
	if not _routes.has(id):
		return false
	# Unassign any squads on this route
	for squad: SquadData in SquadManager.get_all_squads():
		if squad.patrol_route_id == id:
			SquadManager.recall_squad(squad.id)
	_routes.erase(id)
	return true

func set_covered_districts(route_id: int, district_ids: Array[int]) -> void:
	var route: PatrolRoute = _routes.get(route_id)
	if route:
		route.covered_district_ids = district_ids

func serialize_all() -> Array:
	var result: Array = []
	for r: PatrolRoute in _routes.values():
		result.append(r.to_dict())
	return result

func deserialize_all(data: Array, migrate_graph: bool = false) -> void:
	_routes.clear()
	_next_id = 1
	var layout = DistrictManager.get_current_layout()
	for d in data:
		var r := PatrolRoute.from_dict(d)
		if migrate_graph:
			_migrate_route_graph(r, layout)
		else:
			r.rebuild_cached_path(layout)
		_routes[r.id] = r
		if r.id >= _next_id:
			_next_id = r.id + 1

func _migrate_route_graph(route: PatrolRoute, layout) -> bool:
	if layout == null:
		return false

	var source_positions: Array[Vector2] = route.path_positions.duplicate()
	if source_positions.is_empty():
		source_positions = route.waypoints.duplicate()

	var control_node_ids: Array[int] = []
	for position in source_positions:
		var node_id := CityNavigationScript.get_nearest_node_id(layout, position)
		if node_id >= 0 and (control_node_ids.is_empty() or control_node_ids[-1] != node_id):
			control_node_ids.append(node_id)

	if control_node_ids.is_empty():
		for node_id in route.node_ids:
			if layout.get_road_node(node_id) != null and (control_node_ids.is_empty() or control_node_ids[-1] != node_id):
				control_node_ids.append(node_id)

	if control_node_ids.is_empty():
		route.node_ids.clear()
		route.path_node_ids.clear()
		route.path_positions.clear()
		route.waypoints = source_positions
		return false

	route.path_node_ids = CityNavigationScript.build_route_node_ids(layout, control_node_ids, route.is_loop)
	if route.path_node_ids.is_empty():
		route.path_node_ids = control_node_ids.duplicate()
	route.node_ids = CityNavigationScript.simplify_path_node_ids(layout, route.path_node_ids, 96.0, route.is_loop)
	if route.node_ids.is_empty():
		route.node_ids = control_node_ids.duplicate()
	route.rebuild_cached_path(layout)
	return not route.path_node_ids.is_empty()
