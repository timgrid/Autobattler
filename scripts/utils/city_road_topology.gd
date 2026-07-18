class_name CityRoadTopology
extends RefCounted
## Deterministic at-grade intersection normalization for generated road polylines.

const CityRoadNodeDataScript := preload("res://scripts/data/city_road_node_data.gd")

const POINT_EPSILON := 1.0
const INTERSECTION_EPSILON := 0.0001
const BEND_DEFLECTION_DEGREES := 30.0
const SPATIAL_BUCKET_SIZE := 96.0

static func split_at_grade_intersections(road_records: Array[Dictionary]) -> Array[Dictionary]:
	var normalized_records: Array[Dictionary] = []
	for road_record in road_records:
		normalized_records.append(road_record.duplicate(true))

	var segments: Array[Dictionary] = []
	var segment_lookup: Dictionary = {}
	for record_index in range(normalized_records.size()):
		var road_record := normalized_records[record_index]
		var points: PackedVector2Array = road_record.get("points", PackedVector2Array())
		if points.size() < 2:
			continue
		for point_index in range(points.size() - 1):
			var start: Vector2 = points[point_index]
			var end: Vector2 = points[point_index + 1]
			if start.distance_to(end) <= POINT_EPSILON:
				continue
			var segment_index := segments.size()
			segments.append({
				"record_index": record_index,
				"point_index": point_index,
				"start": start,
				"end": end,
				"is_bridge": bool(road_record.get("is_bridge", false)),
				"splits": [
					{"t": 0.0, "point": start},
					{"t": 1.0, "point": end},
				],
			})
			segment_lookup[_segment_key(record_index, point_index)] = segment_index

	var spatial_buckets: Dictionary = {}
	for second_index in range(segments.size()):
		var second_segment: Dictionary = segments[second_index]
		if bool(second_segment.get("is_bridge", false)):
			continue

		var bucket_keys := _get_segment_bucket_keys(second_segment)
		var candidate_indices: Array[int] = []
		for bucket_key in bucket_keys:
			for candidate_index in spatial_buckets.get(bucket_key, []):
				if candidate_index not in candidate_indices:
					candidate_indices.append(candidate_index)
		candidate_indices.sort()

		for first_index in candidate_indices:
			var first_segment: Dictionary = segments[first_index]
			if _are_adjacent_segments(first_segment, second_segment):
				continue

			var start_a: Vector2 = first_segment["start"]
			var end_a: Vector2 = first_segment["end"]
			var start_b: Vector2 = second_segment["start"]
			var end_b: Vector2 = second_segment["end"]
			var intersection := _get_non_collinear_intersection(start_a, end_a, start_b, end_b)
			if intersection.is_empty():
				continue

			var point: Vector2 = _canonicalize_point(intersection["point"])
			_append_split(first_segment["splits"], point, float(intersection["first_t"]))
			_append_split(second_segment["splits"], point, float(intersection["second_t"]))
			segments[first_index] = first_segment
			segments[second_index] = second_segment

		for bucket_key in bucket_keys:
			var bucket: Array = spatial_buckets.get(bucket_key, [])
			bucket.append(second_index)
			spatial_buckets[bucket_key] = bucket

	for record_index in range(normalized_records.size()):
		var road_record := normalized_records[record_index]
		var source_points: PackedVector2Array = road_record.get("points", PackedVector2Array())
		if source_points.size() < 2:
			continue

		var rebuilt_points := PackedVector2Array()
		for point_index in range(source_points.size() - 1):
			var lookup_key := _segment_key(record_index, point_index)
			if not segment_lookup.has(lookup_key):
				_append_distinct_point(rebuilt_points, source_points[point_index])
				_append_distinct_point(rebuilt_points, source_points[point_index + 1])
				continue

			var segment: Dictionary = segments[int(segment_lookup[lookup_key])]
			var splits: Array = segment["splits"]
			splits.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
				return float(left["t"]) < float(right["t"])
			)
			for split in splits:
				_append_distinct_point(rebuilt_points, split["point"])

		if rebuilt_points.size() >= 2:
			road_record["points"] = rebuilt_points
			normalized_records[record_index] = road_record

	return normalized_records

static func classify_intersections(road_nodes: Array, road_edges: Array) -> void:
	var nodes_by_id: Dictionary = {}
	var edges_by_id: Dictionary = {}
	for road_node in road_nodes:
		if road_node != null:
			nodes_by_id[road_node.node_id] = road_node
	for road_edge in road_edges:
		if road_edge != null:
			edges_by_id[road_edge.edge_id] = road_edge

	for road_node in road_nodes:
		if road_node == null:
			continue
		var directions: Array[Vector2] = []
		for edge_id in road_node.connected_edge_ids:
			var road_edge = edges_by_id.get(edge_id)
			if road_edge == null:
				continue
			var neighbor_id: int = road_edge.to_node_id if road_edge.from_node_id == road_node.node_id else road_edge.from_node_id
			var neighbor = nodes_by_id.get(neighbor_id)
			if neighbor == null:
				continue
			var direction: Vector2 = neighbor.position - road_node.position
			if direction.length() > POINT_EPSILON:
				directions.append(direction.normalized())
		road_node.intersection_kind = _classify_directions(directions)

static func _classify_directions(directions: Array[Vector2]) -> int:
	match directions.size():
		0:
			return CityRoadNodeDataScript.IntersectionKind.NONE
		1:
			return CityRoadNodeDataScript.IntersectionKind.END
		2:
			var angle_degrees := rad_to_deg(acos(clampf(directions[0].dot(directions[1]), -1.0, 1.0)))
			var deflection := absf(180.0 - angle_degrees)
			if deflection >= BEND_DEFLECTION_DEGREES:
				return CityRoadNodeDataScript.IntersectionKind.BEND
			return CityRoadNodeDataScript.IntersectionKind.STRAIGHT
		3:
			return CityRoadNodeDataScript.IntersectionKind.T_JUNCTION
		4:
			return CityRoadNodeDataScript.IntersectionKind.CROSSROAD
		_:
			return CityRoadNodeDataScript.IntersectionKind.MULTIWAY

static func _get_non_collinear_intersection(start_a: Vector2, end_a: Vector2, start_b: Vector2, end_b: Vector2) -> Dictionary:
	var direction_a := end_a - start_a
	var direction_b := end_b - start_b
	var denominator := _cross(direction_a, direction_b)
	if absf(denominator) <= INTERSECTION_EPSILON:
		return {}

	var offset := start_b - start_a
	var first_t := _cross(offset, direction_b) / denominator
	var second_t := _cross(offset, direction_a) / denominator
	if first_t < -INTERSECTION_EPSILON or first_t > 1.0 + INTERSECTION_EPSILON:
		return {}
	if second_t < -INTERSECTION_EPSILON or second_t > 1.0 + INTERSECTION_EPSILON:
		return {}

	return {
		"point": start_a.lerp(end_a, clampf(first_t, 0.0, 1.0)),
		"first_t": clampf(first_t, 0.0, 1.0),
		"second_t": clampf(second_t, 0.0, 1.0),
	}

static func _are_adjacent_segments(first_segment: Dictionary, second_segment: Dictionary) -> bool:
	if int(first_segment["record_index"]) != int(second_segment["record_index"]):
		return false
	if abs(int(first_segment["point_index"]) - int(second_segment["point_index"])) <= 1:
		return true

	var first_start: Vector2 = first_segment["start"]
	var first_end: Vector2 = first_segment["end"]
	var second_start: Vector2 = second_segment["start"]
	var second_end: Vector2 = second_segment["end"]
	return (
		first_start.distance_to(second_start) <= POINT_EPSILON
		or first_start.distance_to(second_end) <= POINT_EPSILON
		or first_end.distance_to(second_start) <= POINT_EPSILON
		or first_end.distance_to(second_end) <= POINT_EPSILON
	)

static func _append_split(splits: Array, point: Vector2, t: float) -> void:
	for split in splits:
		if Vector2(split["point"]).distance_to(point) <= POINT_EPSILON:
			return
	splits.append({"t": clampf(t, 0.0, 1.0), "point": point})

static func _append_distinct_point(points: PackedVector2Array, point: Vector2) -> void:
	if points.is_empty() or points[-1].distance_to(point) > POINT_EPSILON:
		points.append(point)

static func _get_segment_bucket_keys(segment: Dictionary) -> Array[String]:
	var start: Vector2 = segment["start"]
	var end: Vector2 = segment["end"]
	var min_x := floori((minf(start.x, end.x) - POINT_EPSILON) / SPATIAL_BUCKET_SIZE)
	var max_x := floori((maxf(start.x, end.x) + POINT_EPSILON) / SPATIAL_BUCKET_SIZE)
	var min_y := floori((minf(start.y, end.y) - POINT_EPSILON) / SPATIAL_BUCKET_SIZE)
	var max_y := floori((maxf(start.y, end.y) + POINT_EPSILON) / SPATIAL_BUCKET_SIZE)
	var keys: Array[String] = []
	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			keys.append("%d:%d" % [x, y])
	return keys

static func _canonicalize_point(point: Vector2) -> Vector2:
	return Vector2(snappedf(point.x, 0.001), snappedf(point.y, 0.001))

static func _cross(first: Vector2, second: Vector2) -> float:
	return first.x * second.y - first.y * second.x

static func _segment_key(record_index: int, point_index: int) -> String:
	return "%d:%d" % [record_index, point_index]
