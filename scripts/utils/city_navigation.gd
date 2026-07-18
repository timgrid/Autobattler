class_name CityNavigation
extends RefCounted
## Graph navigation helpers for generated city layouts.

const CityRoadNodeDataScript := preload("res://scripts/data/city_road_node_data.gd")

static func get_nearest_node_id(layout, point: Vector2, max_distance: float = INF) -> int:
	if layout == null:
		return -1

	var best_node_id := -1
	var best_distance: float = max_distance
	for road_node in layout.road_nodes:
		if road_node == null:
			continue
		var distance: float = road_node.position.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best_node_id = road_node.node_id
	return best_node_id

static func find_path_node_ids(layout, start_node_id: int, end_node_id: int) -> Array[int]:
	if layout == null or start_node_id < 0 or end_node_id < 0:
		return []
	if start_node_id == end_node_id:
		return [start_node_id]

	var adjacency := _build_adjacency(layout)
	if not adjacency.has(start_node_id) or not adjacency.has(end_node_id):
		return []

	var distances := {start_node_id: 0.0}
	var previous: Dictionary = {}
	var open: Array[int] = [start_node_id]

	while not open.is_empty():
		var current: int = _pop_lowest_distance(open, distances)
		if current == end_node_id:
			break

		for neighbor_data in adjacency.get(current, []):
			var neighbor_id: int = neighbor_data["node_id"]
			var alt: float = float(distances.get(current, INF)) + float(neighbor_data["cost"])
			if alt < distances.get(neighbor_id, INF):
				distances[neighbor_id] = alt
				previous[neighbor_id] = current
				if neighbor_id not in open:
					open.append(neighbor_id)

	if not previous.has(end_node_id):
		return []

	var path: Array[int] = [end_node_id]
	var step: int = end_node_id
	while previous.has(step):
		step = int(previous[step])
		path.push_front(step)
	return path

static func build_route_node_ids(layout, control_node_ids: Array[int], is_loop: bool) -> Array[int]:
	var result: Array[int] = []
	if layout == null or control_node_ids.is_empty():
		return result

	for index in range(control_node_ids.size() - 1):
		var segment: Array[int] = find_path_node_ids(layout, control_node_ids[index], control_node_ids[index + 1])
		if segment.is_empty():
			continue
		if result.is_empty():
			result.append_array(segment)
		else:
			result.append_array(segment.slice(1))

	if result.is_empty() and control_node_ids.size() == 1:
		result.append(control_node_ids[0])

	if is_loop and control_node_ids.size() > 2:
		var closing_segment: Array[int] = find_path_node_ids(layout, control_node_ids[-1], control_node_ids[0])
		if not closing_segment.is_empty():
			if result.is_empty():
				result.append_array(closing_segment)
			else:
				result.append_array(closing_segment.slice(1))

	return result

static func simplify_path_node_ids(layout, node_ids: Array[int], distance_threshold: float = 72.0, is_loop: bool = false) -> Array[int]:
	if layout == null or node_ids.size() <= 2:
		return node_ids.duplicate()

	var simplified: Array[int] = [node_ids[0]]
	var accumulated_distance := 0.0
	for index in range(1, node_ids.size() - 1):
		var previous_node_id: int = node_ids[index - 1]
		var current_node_id: int = node_ids[index]
		var next_node_id: int = node_ids[index + 1]
		var previous_position: Vector2 = layout.get_road_node_position(previous_node_id)
		var current_position: Vector2 = layout.get_road_node_position(current_node_id)
		accumulated_distance += previous_position.distance_to(current_position)

		var is_structural := _is_structural_node(layout, current_node_id)
		var class_changed := (
			get_node_primary_road_class(layout, previous_node_id) != get_node_primary_road_class(layout, current_node_id)
			or get_node_primary_road_class(layout, current_node_id) != get_node_primary_road_class(layout, next_node_id)
		)
		if is_structural or class_changed or accumulated_distance >= distance_threshold:
			simplified.append(current_node_id)
			accumulated_distance = 0.0

	simplified.append(node_ids[-1])

	if is_loop and simplified.size() > 2 and simplified[0] == simplified[-1]:
		simplified.pop_back()

	return _dedupe_node_ids(simplified)

static func build_positions_for_node_ids(layout, node_ids: Array[int], is_loop: bool = false) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	if layout == null:
		return positions

	for node_id in node_ids:
		var road_node = layout.get_road_node(node_id)
		if road_node == null:
			continue
		if positions.is_empty() or not positions[-1].is_equal_approx(road_node.position):
			positions.append(road_node.position)

	if is_loop and node_ids.size() > 2:
		var first_node = layout.get_road_node(node_ids[0])
		if first_node and (positions.is_empty() or not positions[-1].is_equal_approx(first_node.position)):
			positions.append(first_node.position)
	return positions

static func get_node_primary_road_class(layout, node_id: int) -> String:
	if layout == null:
		return "street"
	var best_rank := 999
	var best_class := "street"
	for road_edge in layout.get_road_edges_for_node(node_id):
		var rank := _get_road_class_rank(road_edge.road_class)
		if rank < best_rank:
			best_rank = rank
			best_class = road_edge.road_class
	return best_class

static func get_node_intersection_kind(layout, node_id: int) -> int:
	if layout == null:
		return CityRoadNodeDataScript.IntersectionKind.NONE
	var road_node = layout.get_road_node(node_id)
	if road_node == null:
		return CityRoadNodeDataScript.IntersectionKind.NONE
	return road_node.intersection_kind

static func _build_adjacency(layout) -> Dictionary:
	var adjacency := {}
	for road_edge in layout.road_edges:
		if road_edge == null:
			continue
		if not adjacency.has(road_edge.from_node_id):
			adjacency[road_edge.from_node_id] = []
		if not adjacency.has(road_edge.to_node_id):
			adjacency[road_edge.to_node_id] = []

		adjacency[road_edge.from_node_id].append({
			"node_id": road_edge.to_node_id,
			"cost": maxf(road_edge.length, 1.0) * _get_road_class_cost_multiplier(road_edge.road_class),
		})
		adjacency[road_edge.to_node_id].append({
			"node_id": road_edge.from_node_id,
			"cost": maxf(road_edge.length, 1.0) * _get_road_class_cost_multiplier(road_edge.road_class),
		})
	return adjacency

static func _is_structural_node(layout, node_id: int) -> bool:
	var road_node = layout.get_road_node(node_id)
	if road_node == null:
		return false
	var intersection_kind := get_node_intersection_kind(layout, node_id)
	if intersection_kind == CityRoadNodeDataScript.IntersectionKind.NONE:
		return road_node.connected_edge_ids.size() != 2
	return intersection_kind != CityRoadNodeDataScript.IntersectionKind.STRAIGHT

static func _dedupe_node_ids(node_ids: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for node_id in node_ids:
		if result.is_empty() or result[-1] != node_id:
			result.append(node_id)
	return result

static func _get_road_class_cost_multiplier(road_class: String) -> float:
	match road_class:
		"arterial":
			return 0.92
		"street":
			return 1.0
		"alley":
			return 1.12
		"trail":
			return 1.25
	return 1.0

static func _get_road_class_rank(road_class: String) -> int:
	match road_class:
		"arterial":
			return 0
		"street":
			return 1
		"alley":
			return 2
		"trail":
			return 3
	return 4

static func _pop_lowest_distance(open: Array[int], distances: Dictionary) -> int:
	var best_index := 0
	var best_node: int = open[0]
	var best_distance: float = float(distances.get(best_node, INF))
	for index in range(1, open.size()):
		var candidate: int = open[index]
		var candidate_distance: float = float(distances.get(candidate, INF))
		if candidate_distance < best_distance:
			best_distance = candidate_distance
			best_node = candidate
			best_index = index
	open.remove_at(best_index)
	return best_node
