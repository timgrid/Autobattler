extends Node
## Manages patrol routes.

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

func deserialize_all(data: Array) -> void:
	_routes.clear()
	_next_id = 1
	for d in data:
		var r := PatrolRoute.from_dict(d)
		_routes[r.id] = r
		if r.id >= _next_id:
			_next_id = r.id + 1
