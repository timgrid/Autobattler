class_name PatrolRoute
extends Resource
## A patrol route defined by waypoints on the city map.

@export var id: int = -1
@export var route_name: String = ""
@export var waypoints: Array[Vector2] = []
@export var is_loop: bool = true
@export var covered_district_ids: Array[int] = []

func get_total_distance() -> float:
	if waypoints.size() < 2:
		return 0.0
	var dist: float = 0.0
	for i in range(waypoints.size() - 1):
		dist += waypoints[i].distance_to(waypoints[i + 1])
	if is_loop and waypoints.size() > 2:
		dist += waypoints[-1].distance_to(waypoints[0])
	return dist

func get_estimated_time(squad_speed: float) -> float:
	if squad_speed <= 0.0:
		return INF
	return get_total_distance() / squad_speed

func get_position_at(progress: float) -> Vector2:
	## Returns world position along the route at given progress (0.0 - 1.0).
	if waypoints.size() == 0:
		return Vector2.ZERO
	if waypoints.size() == 1:
		return waypoints[0]

	var total_dist: float = get_total_distance()
	if total_dist == 0.0:
		return waypoints[0]

	var target_dist: float = progress * total_dist
	var accumulated: float = 0.0

	var points: Array[Vector2] = waypoints.duplicate()
	if is_loop and points.size() > 2:
		points.append(points[0])

	for i in range(points.size() - 1):
		var seg_length: float = points[i].distance_to(points[i + 1])
		if accumulated + seg_length >= target_dist:
			var t: float = (target_dist - accumulated) / maxf(seg_length, 0.001)
			return points[i].lerp(points[i + 1], t)
		accumulated += seg_length

	return points[-1]
