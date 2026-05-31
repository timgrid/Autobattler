class_name DistrictData
extends Resource
## Data for a city district.

enum DistrictType { RESIDENTIAL, COMMERCIAL, SLUMS, PORT, TEMPLE, PALACE }

@export var id: int = -1
@export var district_name: String = ""
@export var district_type: DistrictType = DistrictType.RESIDENTIAL
@export var base_crime_rate: float = 0.3  # 0.0 - 1.0
@export var current_crime_rate: float = 0.3
@export var population: int = 500
@export var wealth_level: int = 3  # 1-5
@export var patrol_coverage: float = 0.0  # 0.0 - 1.0
@export var reputation: float = 50.0  # local reputation with district residents
@export var map_position: Vector2 = Vector2.ZERO
@export var map_size: Vector2 = Vector2(200, 200)
@export var boundary_points: Array[Vector2] = []
@export var entry_node_ids: Array[int] = []
@export var patrol_node_ids: Array[int] = []
@export var waypoints: Array[Vector2] = []

func update_daily(patrol_was_present: bool) -> void:
	# Crime rate grows naturally, suppressed by patrols
	var growth: float = base_crime_rate * 0.02
	var suppression: float = patrol_coverage * 0.03
	current_crime_rate = clampf(current_crime_rate + growth - suppression, 0.05, 1.0)

	# Patrol coverage decays daily
	if not patrol_was_present:
		patrol_coverage = maxf(patrol_coverage - 0.1, 0.0)

func get_danger_level() -> String:
	if current_crime_rate < 0.2:
		return "low"
	elif current_crime_rate < 0.5:
		return "medium"
	elif current_crime_rate < 0.8:
		return "high"
	else:
		return "critical"

func contains_point(point: Vector2) -> bool:
	if boundary_points.size() >= 3:
		return Geometry2D.is_point_in_polygon(point, PackedVector2Array(boundary_points))
	return Rect2(map_position, map_size).has_point(point)

func get_center() -> Vector2:
	if boundary_points.size() >= 3:
		var total := Vector2.ZERO
		for boundary_point in boundary_points:
			total += boundary_point
		return total / float(boundary_points.size())
	return map_position + map_size / 2.0

func get_random_point() -> Vector2:
	if boundary_points.size() >= 3:
		var bounds := get_bounds()
		for _i in range(48):
			var candidate := Vector2(
				randf_range(bounds.position.x, bounds.end.x),
				randf_range(bounds.position.y, bounds.end.y)
			)
			if contains_point(candidate):
				return candidate
		return get_center()
	return Vector2(
		map_position.x + randf() * map_size.x,
		map_position.y + randf() * map_size.y
	)

func get_bounds() -> Rect2:
	if boundary_points.is_empty():
		return Rect2(map_position, map_size)

	var min_x := boundary_points[0].x
	var min_y := boundary_points[0].y
	var max_x := boundary_points[0].x
	var max_y := boundary_points[0].y
	for boundary_point in boundary_points:
		min_x = minf(min_x, boundary_point.x)
		min_y = minf(min_y, boundary_point.y)
		max_x = maxf(max_x, boundary_point.x)
		max_y = maxf(max_y, boundary_point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))

func to_dict() -> Dictionary:
	var wps: Array = []
	for w in waypoints:
		wps.append({"x": w.x, "y": w.y})
	var boundary: Array = []
	for boundary_point in boundary_points:
		boundary.append({"x": boundary_point.x, "y": boundary_point.y})
	return {
		"id": id, "district_name": district_name, "district_type": district_type,
		"base_crime_rate": base_crime_rate, "current_crime_rate": current_crime_rate,
		"population": population, "wealth_level": wealth_level,
		"patrol_coverage": patrol_coverage, "reputation": reputation,
		"map_pos_x": map_position.x, "map_pos_y": map_position.y,
		"map_size_x": map_size.x, "map_size_y": map_size.y,
		"boundary_points": boundary,
		"entry_node_ids": entry_node_ids.duplicate(),
		"patrol_node_ids": patrol_node_ids.duplicate(),
		"waypoints": wps,
	}

static func from_dict(d: Dictionary) -> DistrictData:
	var dd := DistrictData.new()
	dd.id = d.get("id", -1)
	dd.district_name = d.get("district_name", "")
	dd.district_type = d.get("district_type", 0)
	dd.base_crime_rate = d.get("base_crime_rate", 0.3)
	dd.current_crime_rate = d.get("current_crime_rate", 0.3)
	dd.population = d.get("population", 500)
	dd.wealth_level = d.get("wealth_level", 3)
	dd.patrol_coverage = d.get("patrol_coverage", 0.0)
	dd.reputation = d.get("reputation", 50.0)
	dd.map_position = Vector2(d.get("map_pos_x", 0), d.get("map_pos_y", 0))
	dd.map_size = Vector2(d.get("map_size_x", 200), d.get("map_size_y", 200))
	for node_id in d.get("entry_node_ids", []):
		dd.entry_node_ids.append(node_id)
	for node_id in d.get("patrol_node_ids", []):
		dd.patrol_node_ids.append(node_id)
	for boundary_point in d.get("boundary_points", []):
		dd.boundary_points.append(Vector2(boundary_point.get("x", 0), boundary_point.get("y", 0)))
	for w in d.get("waypoints", []):
		dd.waypoints.append(Vector2(w.get("x", 0), w.get("y", 0)))
	if dd.boundary_points.is_empty():
		dd.boundary_points = [
			dd.map_position,
			dd.map_position + Vector2(dd.map_size.x, 0),
			dd.map_position + dd.map_size,
			dd.map_position + Vector2(0, dd.map_size.y),
		]
	return dd
