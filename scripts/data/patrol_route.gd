class_name PatrolRoute
extends Resource
## A patrol route defined by waypoints on the city map.

@export var id: int = -1
@export var route_name: String = ""
@export var node_ids: Array[int] = []
@export var path_node_ids: Array[int] = []
@export var waypoints: Array[Vector2] = []
@export var path_positions: Array[Vector2] = []
@export var is_loop: bool = true
@export var covered_district_ids: Array[int] = []

func get_total_distance() -> float:
	var points := _get_points_for_navigation()
	if points.size() < 2:
		return 0.0
	var dist: float = 0.0
	for i in range(points.size() - 1):
		dist += points[i].distance_to(points[i + 1])
	return dist

func get_estimated_time(squad_speed: float) -> float:
	if squad_speed <= 0.0:
		return INF
	return get_total_distance() / squad_speed

func get_position_at(progress: float) -> Vector2:
	## Returns world position along the route at given progress (0.0 - 1.0).
	var points := _get_points_for_navigation()
	if points.size() == 0:
		return Vector2.ZERO
	if points.size() == 1:
		return points[0]

	var total_dist: float = get_total_distance()
	if total_dist == 0.0:
		return points[0]

	var target_dist: float = progress * total_dist
	var accumulated: float = 0.0

	for i in range(points.size() - 1):
		var seg_length: float = points[i].distance_to(points[i + 1])
		if accumulated + seg_length >= target_dist:
			var t: float = (target_dist - accumulated) / maxf(seg_length, 0.001)
			return points[i].lerp(points[i + 1], t)
		accumulated += seg_length

	return points[-1]

func get_progress_for_position(position: Vector2) -> float:
	var points := _get_points_for_navigation()
	if points.size() < 2:
		return 0.0

	var total_distance := get_total_distance()
	if total_distance <= 0.0:
		return 0.0

	var best_progress := 0.0
	var best_distance := INF
	var accumulated_distance := 0.0

	for i in range(points.size() - 1):
		var segment_start: Vector2 = points[i]
		var segment_end: Vector2 = points[i + 1]
		var segment_vector := segment_end - segment_start
		var segment_length := segment_vector.length()
		if segment_length <= 0.0:
			continue

		var local_t := clampf((position - segment_start).dot(segment_vector) / segment_vector.length_squared(), 0.0, 1.0)
		var closest_point := segment_start.lerp(segment_end, local_t)
		var distance_to_segment := closest_point.distance_to(position)
		if distance_to_segment < best_distance:
			best_distance = distance_to_segment
			best_progress = (accumulated_distance + segment_length * local_t) / total_distance

		accumulated_distance += segment_length

	return clampf(best_progress, 0.0, 1.0)

func rebuild_cached_path(layout) -> void:
	if layout == null:
		path_positions = waypoints.duplicate()
		return

	var source_node_ids: Array[int] = path_node_ids if not path_node_ids.is_empty() else node_ids
	if source_node_ids.is_empty():
		path_positions = waypoints.duplicate()
		return

	path_positions.clear()
	for node_id in source_node_ids:
		var position: Vector2 = layout.get_road_node_position(node_id)
		if path_positions.is_empty() or not path_positions[-1].is_equal_approx(position):
			path_positions.append(position)
	waypoints = path_positions.duplicate()

func _get_points_for_navigation() -> Array[Vector2]:
	var points: Array[Vector2] = path_positions if not path_positions.is_empty() else waypoints
	if is_loop and points.size() > 2:
		var loop_points: Array[Vector2] = points.duplicate()
		if not loop_points[-1].is_equal_approx(loop_points[0]):
			loop_points.append(loop_points[0])
		return loop_points
	return points

func to_dict() -> Dictionary:
	var wps: Array = []
	for w in waypoints:
		wps.append({"x": w.x, "y": w.y})
	var path_points_data: Array = []
	for point in path_positions:
		path_points_data.append({"x": point.x, "y": point.y})
	return {
		"id": id, "route_name": route_name, "node_ids": node_ids.duplicate(), "path_node_ids": path_node_ids.duplicate(), "waypoints": wps,
		"path_positions": path_points_data,
		"is_loop": is_loop, "covered_district_ids": covered_district_ids.duplicate(),
	}

static func from_dict(d: Dictionary) -> PatrolRoute:
	var r := PatrolRoute.new()
	r.id = d.get("id", -1)
	r.route_name = d.get("route_name", "")
	for node_id in d.get("node_ids", []):
		r.node_ids.append(node_id)
	for path_node_id in d.get("path_node_ids", []):
		r.path_node_ids.append(path_node_id)
	for w in d.get("waypoints", []):
		r.waypoints.append(Vector2(w.get("x", 0), w.get("y", 0)))
	for point in d.get("path_positions", []):
		r.path_positions.append(Vector2(point.get("x", 0), point.get("y", 0)))
	r.is_loop = d.get("is_loop", true)
	for did in d.get("covered_district_ids", []):
		r.covered_district_ids.append(did)
	return r
