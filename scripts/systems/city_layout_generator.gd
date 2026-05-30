class_name CityLayoutGenerator
extends RefCounted
## Seeded procedural city generator inspired by Watabou-style settlements.

const CityLayoutDataScript := preload("res://scripts/data/city_layout_data.gd")
const CityDistrictLayoutDataScript := preload("res://scripts/data/city_district_layout_data.gd")
const CityBuildingLayoutDataScript := preload("res://scripts/data/city_building_layout_data.gd")

const GRID_STEP := 48.0
const DISTRICT_SPECS := [
	{
		"name": "Жилой квартал",
		"type": DistrictData.DistrictType.RESIDENTIAL,
		"population": 620,
		"wealth": 3,
		"crime": 0.25,
		"anchor_ratio": Vector2(0.28, 0.34),
	},
	{
		"name": "Торговый район",
		"type": DistrictData.DistrictType.COMMERCIAL,
		"population": 420,
		"wealth": 4,
		"crime": 0.35,
		"anchor_ratio": Vector2(0.66, 0.30),
	},
	{
		"name": "Трущобы",
		"type": DistrictData.DistrictType.SLUMS,
		"population": 360,
		"wealth": 1,
		"crime": 0.60,
		"anchor_ratio": Vector2(0.30, 0.74),
	},
	{
		"name": "Порт",
		"type": DistrictData.DistrictType.PORT,
		"population": 300,
		"wealth": 2,
		"crime": 0.45,
		"anchor_ratio": Vector2(0.75, 0.73),
	},
	{
		"name": "Храмовый квартал",
		"type": DistrictData.DistrictType.TEMPLE,
		"population": 220,
		"wealth": 4,
		"crime": 0.15,
		"anchor_ratio": Vector2(0.15, 0.58),
	},
	{
		"name": "Дворцовый квартал",
		"type": DistrictData.DistrictType.PALACE,
		"population": 160,
		"wealth": 5,
		"crime": 0.10,
		"anchor_ratio": Vector2(0.50, 0.13),
	},
]

const LANDMARK_SPECS := [
	{"id": "city_hall", "district_type": DistrictData.DistrictType.PALACE, "icon": "", "size": Vector2(24, 19)},
	{"id": "barracks", "district_type": DistrictData.DistrictType.PALACE, "icon": "res://assets/sprites/map/building_barracks.png", "size": Vector2(25, 20)},
	{"id": "prison", "district_type": DistrictData.DistrictType.PALACE, "icon": "res://assets/sprites/map/building_prison.png", "size": Vector2(21, 17)},
	{"id": "armory", "district_type": DistrictData.DistrictType.PALACE, "icon": ""},
	{"id": "court", "district_type": DistrictData.DistrictType.PALACE, "icon": ""},
	{"id": "library", "district_type": DistrictData.DistrictType.TEMPLE, "icon": ""},
	{"id": "temple_b", "district_type": DistrictData.DistrictType.TEMPLE, "icon": "", "size": Vector2(24, 19)},
	{"id": "archive", "district_type": DistrictData.DistrictType.TEMPLE, "icon": ""},
	{"id": "market", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": "res://assets/sprites/map/building_tavern.png", "size": Vector2(24, 19)},
	{"id": "warehouse", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": ""},
	{"id": "forge", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": ""},
	{"id": "alchemy", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": ""},
	{"id": "rookery", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": ""},
	{"id": "tavern", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": "res://assets/sprites/map/building_tavern.png"},
	{"id": "stables", "district_type": DistrictData.DistrictType.RESIDENTIAL, "icon": ""},
	{"id": "infirmary", "district_type": DistrictData.DistrictType.RESIDENTIAL, "icon": ""},
	{"id": "training", "district_type": DistrictData.DistrictType.RESIDENTIAL, "icon": ""},
	{"id": "watchtower", "district_type": DistrictData.DistrictType.PORT, "icon": ""},
	{"id": "wall", "district_type": DistrictData.DistrictType.PORT, "icon": ""},
	{"id": "arena", "district_type": DistrictData.DistrictType.SLUMS, "icon": ""},
]

var _rng := RandomNumberGenerator.new()

func generate(seed: int, settings: Dictionary):
	_rng.seed = seed
	var layout = CityLayoutDataScript.new()
	layout.seed = seed
	layout.generator_version = 2
	layout.city_size = settings.get("city_size", Vector2(960, 720))

	var city_margin: float = settings.get("city_margin", 64.0)
	var district_inset: float = settings.get("district_inset", 8.0)
	var building_density: float = settings.get("building_density", 1.0)
	var road_clearance: float = settings.get("road_clearance", 24.0)

	var city_center: Vector2 = layout.city_size / 2.0
	var anchors := _generate_anchors(layout.city_size, city_center)
	var district_cells := _assign_grid_cells(layout.city_size, city_margin, anchors)

	layout.district_layouts = _build_core_district_layouts(district_cells, anchors, district_inset)
	layout.secondary_district_layouts = _build_secondary_district_layouts(layout.district_layouts)
	layout.road_paths = _build_roads(layout.city_size, anchors, layout.district_layouts)
	layout.building_layouts = _build_buildings(layout, building_density, road_clearance)
	return layout

func _generate_anchors(city_size: Vector2, city_center: Vector2) -> Array[Dictionary]:
	var anchors: Array[Dictionary] = []
	for index in range(DISTRICT_SPECS.size()):
		var spec: Dictionary = DISTRICT_SPECS[index]
		var anchor := Vector2(
			city_size.x * spec["anchor_ratio"].x + _rng.randf_range(-42.0, 42.0),
			city_size.y * spec["anchor_ratio"].y + _rng.randf_range(-36.0, 36.0)
		)
		anchor = anchor.clamp(Vector2(72, 72), city_size - Vector2(72, 72))
		anchors.append({
			"id": index,
			"spec": spec,
			"position": anchor,
			"distance_to_center": anchor.distance_to(city_center),
		})
	return anchors

func _assign_grid_cells(city_size: Vector2, city_margin: float, anchors: Array[Dictionary]) -> Dictionary:
	var district_cells: Dictionary = {}
	for anchor in anchors:
		district_cells[anchor["id"]] = []

	var center := city_size / 2.0
	var radius_x := city_size.x * 0.44
	var radius_y := city_size.y * 0.42
	var y := city_margin
	while y <= city_size.y - city_margin:
		var x := city_margin
		while x <= city_size.x - city_margin:
			var point := Vector2(x, y)
			var ellipse_value := pow((point.x - center.x) / radius_x, 2.0) + pow((point.y - center.y) / radius_y, 2.0)
			if ellipse_value <= 1.0:
				var best_anchor_id := 0
				var best_score := INF
				for anchor in anchors:
					var spec: Dictionary = anchor["spec"]
					var score := point.distance_squared_to(anchor["position"])
					score += absf(anchor["distance_to_center"] - point.distance_to(center)) * 8.0
					match spec["type"]:
						DistrictData.DistrictType.PORT:
							score += point.y * -0.35
						DistrictData.DistrictType.PALACE:
							score += point.y * 0.55
						DistrictData.DistrictType.TEMPLE:
							score += point.x * 0.18
					if score < best_score:
						best_score = score
						best_anchor_id = anchor["id"]
				district_cells[best_anchor_id].append(point)
			x += GRID_STEP
		y += GRID_STEP
	return district_cells

func _build_core_district_layouts(district_cells: Dictionary, anchors: Array[Dictionary], district_inset: float) -> Array:
	var result: Array = []
	for anchor in anchors:
		var district_layout = CityDistrictLayoutDataScript.new()
		var spec: Dictionary = anchor["spec"]
		var cells: Array = district_cells.get(anchor["id"], [])
		district_layout.district_id = anchor["id"]
		district_layout.district_name = spec["name"]
		district_layout.district_type = spec["type"]
		district_layout.is_core = true
		district_layout.parent_core_id = anchor["id"]
		district_layout.population = spec["population"]
		district_layout.wealth_level = spec["wealth"]
		district_layout.base_crime_rate = spec["crime"]
		district_layout.current_crime_rate = spec["crime"]
		district_layout.center_position = anchor["position"]
		district_layout.boundary_points = _build_boundary_from_cells(cells, anchor["position"], district_inset)
		district_layout.waypoints = _build_waypoints(district_layout.boundary_points, anchor["position"])
		result.append(district_layout)
	return result

func _build_secondary_district_layouts(core_layouts: Array) -> Array:
	var result: Array = []
	for core_layout in core_layouts:
		if core_layout.boundary_points.size() < 4:
			continue

		var secondary = CityDistrictLayoutDataScript.new()
		secondary.district_id = 100 + core_layout.district_id
		secondary.district_name = "%s - внутренний квартал" % core_layout.district_name
		secondary.district_type = core_layout.district_type
		secondary.is_core = false
		secondary.parent_core_id = core_layout.district_id
		secondary.population = maxi(int(core_layout.population * 0.35), 60)
		secondary.wealth_level = core_layout.wealth_level
		secondary.base_crime_rate = core_layout.base_crime_rate
		secondary.current_crime_rate = core_layout.current_crime_rate
		secondary.center_position = core_layout.center_position
		for point in core_layout.boundary_points:
			secondary.boundary_points.append(core_layout.center_position.lerp(point, 0.55))
		secondary.waypoints = _build_waypoints(secondary.boundary_points, secondary.center_position)
		result.append(secondary)
	return result

func _build_roads(city_size: Vector2, anchors: Array[Dictionary], district_layouts: Array) -> Array[PackedVector2Array]:
	var roads: Array[PackedVector2Array] = []
	var center := city_size / 2.0
	var primary_ring := PackedVector2Array()

	for district_layout in district_layouts:
		primary_ring.append(district_layout.center_position)
		roads.append(_make_curved_path(district_layout.center_position, center, 2))

	for anchor in anchors:
		var spec: Dictionary = anchor["spec"]
		match spec["type"]:
			DistrictData.DistrictType.PORT:
				roads.append(_make_curved_path(anchor["position"], Vector2(city_size.x - 24.0, city_size.y * 0.72), 1))
			DistrictData.DistrictType.PALACE:
				roads.append(_make_curved_path(anchor["position"], Vector2(city_size.x * 0.50, 24.0), 1))

	if primary_ring.size() >= 3:
		primary_ring.append(primary_ring[0])
		roads.append(primary_ring)

	for district_layout in district_layouts:
		for waypoint in district_layout.waypoints:
			roads.append(_make_curved_path(district_layout.center_position, waypoint, 1))

	return roads

func _build_buildings(layout, building_density: float, road_clearance: float) -> Array:
	var buildings: Array = []
	var occupied_by_district: Dictionary = {}
	for district_layout in layout.district_layouts:
		occupied_by_district[district_layout.district_id] = []

	for spec in LANDMARK_SPECS:
		var district_layout = _find_core_district_by_type(layout.district_layouts, spec["district_type"])
		if district_layout == null:
			continue

		var bounds := _get_bounds(district_layout.boundary_points)
		var occupied_rects: Array = occupied_by_district.get(district_layout.district_id, [])
		var building = _build_landmark_with_fallback(spec, district_layout, bounds, layout.road_paths, road_clearance, occupied_rects)
		if building:
			buildings.append(building)
			occupied_rects.append(building.get_bounds())
			occupied_by_district[district_layout.district_id] = occupied_rects

	for district_layout in layout.district_layouts:
		var bounds := _get_bounds(district_layout.boundary_points)
		var occupied_rects: Array = occupied_by_district.get(district_layout.district_id, [])
		var generic_count := maxi(6, int((10 + district_layout.wealth_level * 2) * building_density))
		for _i in range(generic_count):
			var size := Vector2(
				_rng.randf_range(13.0, 22.0),
				_rng.randf_range(11.0, 19.0)
			)
			var building = _build_building_in_district("", "", district_layout, bounds, size, layout.road_paths, road_clearance, occupied_rects)
			if building:
				buildings.append(building)
				occupied_rects.append(building.get_bounds())
		occupied_by_district[district_layout.district_id] = occupied_rects

	return buildings

func _build_landmark_with_fallback(spec: Dictionary, district_layout, bounds: Rect2, road_paths: Array, road_clearance: float, occupied_rects: Array):
	var size: Vector2 = spec.get("size", Vector2(28, 22))
	var clearance_variants := [road_clearance + 6.0, road_clearance, maxf(road_clearance * 0.6, 10.0)]
	for clearance in clearance_variants:
		var building = _build_building_in_district(
			spec["id"],
			_resolve_building_name(spec["id"]),
			district_layout,
			bounds,
			size,
			road_paths,
			clearance,
			occupied_rects
		)
		if building:
			building.icon_path = spec["icon"]
			building.is_landmark = true
			return building
	return null

func _build_building_in_district(building_id: String, building_name: String, district_layout, bounds: Rect2, size: Vector2, road_paths: Array, road_clearance: float, occupied_rects: Array):
	var position := _find_buildable_point(district_layout.boundary_points, bounds, district_layout.center_position, size, road_paths, road_clearance, occupied_rects)
	if position == Vector2.INF:
		return null

	var building = CityBuildingLayoutDataScript.new()
	building.building_id = building_id
	building.building_name = building_name
	building.district_id = district_layout.district_id
	building.position = position
	building.footprint = _make_building_footprint(position, size)
	building.is_landmark = false
	return building

func _build_boundary_from_cells(cells: Array, fallback_center: Vector2, district_inset: float) -> Array[Vector2]:
	if cells.is_empty():
		return _make_building_footprint(fallback_center, Vector2(120, 90))

	var polygons: Array[PackedVector2Array] = []
	for cell in cells:
		var center: Vector2 = cell
		var square := PackedVector2Array([
			center + Vector2(-GRID_STEP * 0.5, -GRID_STEP * 0.5),
			center + Vector2(GRID_STEP * 0.5, -GRID_STEP * 0.5),
			center + Vector2(GRID_STEP * 0.5, GRID_STEP * 0.5),
			center + Vector2(-GRID_STEP * 0.5, GRID_STEP * 0.5),
		])
		polygons = _merge_square_into_polygons(polygons, square)

	var merged := _pick_largest_polygon(polygons)
	if merged.is_empty():
		return _make_building_footprint(fallback_center, Vector2(120, 90))

	var inset_result := Geometry2D.offset_polygon(merged, -district_inset)
	if not inset_result.is_empty():
		merged = _pick_largest_polygon(inset_result)
	return _packed_to_array(merged)

func _merge_square_into_polygons(polygons: Array[PackedVector2Array], square: PackedVector2Array) -> Array[PackedVector2Array]:
	if polygons.is_empty():
		return [square]

	var pending := square
	var remaining: Array[PackedVector2Array] = []
	var merged_any := true
	while merged_any:
		merged_any = false
		var next_remaining: Array[PackedVector2Array] = []
		for polygon in polygons:
			var merged := Geometry2D.merge_polygons(polygon, pending)
			if merged.size() == 1:
				pending = merged[0]
				merged_any = true
			else:
				next_remaining.append(polygon)
		polygons = next_remaining
	remaining = polygons
	remaining.append(pending)
	return remaining

func _pick_largest_polygon(polygons: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area := -1.0
	for polygon in polygons:
		var area := absf(_polygon_area(polygon))
		if area > best_area:
			best_area = area
			best = polygon
	return best

func _packed_to_array(points: PackedVector2Array) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point in points:
		result.append(point)
	return result

func _build_waypoints(boundary_points: Array[Vector2], center_position: Vector2) -> Array[Vector2]:
	var waypoints: Array[Vector2] = [center_position]
	if boundary_points.is_empty():
		return waypoints

	var step := maxi(1, int(boundary_points.size() / 4.0))
	for index in range(0, boundary_points.size(), step):
		var point: Vector2 = boundary_points[index]
		waypoints.append(center_position.lerp(point, 0.70))
		if waypoints.size() >= 5:
			break
	return waypoints

func _make_curved_path(from_point: Vector2, to_point: Vector2, jitter_steps: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	path.append(from_point)
	for step in range(1, jitter_steps + 1):
		var t := float(step) / float(jitter_steps + 1)
		var mid := from_point.lerp(to_point, t)
		var tangent := (to_point - from_point).normalized().orthogonal()
		mid += tangent * _rng.randf_range(-28.0, 28.0)
		path.append(mid)
	path.append(to_point)
	return path

func _make_building_footprint(center_position: Vector2, size: Vector2 = Vector2(18, 14)) -> Array[Vector2]:
	var half := size / 2.0
	return [
		center_position + Vector2(-half.x, -half.y),
		center_position + Vector2(half.x, -half.y),
		center_position + Vector2(half.x, half.y),
		center_position + Vector2(-half.x, half.y),
	]

func _find_buildable_point(polygon: Array[Vector2], bounds: Rect2, fallback_center: Vector2, size: Vector2, road_paths: Array, road_clearance: float, occupied_rects: Array) -> Vector2:
	if polygon.is_empty():
		return Vector2.INF

	for _i in range(96):
		var candidate := Vector2(
			_rng.randf_range(bounds.position.x + size.x, bounds.end.x - size.x),
			_rng.randf_range(bounds.position.y + size.y, bounds.end.y - size.y)
		)
		var footprint := _make_building_footprint(candidate, size)
		if _is_footprint_valid(footprint, polygon, road_paths, road_clearance, occupied_rects):
			return candidate

	var fallback_footprint := _make_building_footprint(fallback_center, size)
	if _is_footprint_valid(fallback_footprint, polygon, road_paths, road_clearance, occupied_rects):
		return fallback_center
	return Vector2.INF

func _is_footprint_valid(footprint: Array[Vector2], polygon: Array[Vector2], road_paths: Array, road_clearance: float, occupied_rects: Array) -> bool:
	var center := Vector2.ZERO
	for point in footprint:
		center += point
		if not Geometry2D.is_point_in_polygon(point, PackedVector2Array(polygon)):
			return false
	center /= float(footprint.size())
	if not Geometry2D.is_point_in_polygon(center, PackedVector2Array(polygon)):
		return false

	var bounds := _get_bounds(footprint).grow(4.0)
	for occupied_rect in occupied_rects:
		if occupied_rect.intersects(bounds):
			return false

	for road_path in road_paths:
		for point in footprint:
			if _distance_to_polyline(point, road_path) < road_clearance:
				return false
		if _distance_to_polyline(center, road_path) < road_clearance:
			return false

	return true

func _distance_to_polyline(point: Vector2, polyline: PackedVector2Array) -> float:
	if polyline.size() < 2:
		return INF

	var best := INF
	for index in range(polyline.size() - 1):
		best = minf(best, Geometry2D.get_closest_point_to_segment(point, polyline[index], polyline[index + 1]).distance_to(point))
	return best

func _find_core_district_by_type(core_layouts: Array, district_type: DistrictData.DistrictType):
	for district_layout in core_layouts:
		if district_layout.district_type == district_type:
			return district_layout
	return null

func _resolve_building_name(building_id: String) -> String:
	match building_id:
		"barracks":
			return "Казарма"
		"prison":
			return "Тюрьма"
		"armory":
			return "Оружейная"
		"infirmary":
			return "Лазарет"
		"training":
			return "Тренировочный плац"
		"watchtower":
			return "Сторожевая башня"
		"wall":
			return "Городская стена"
		"city_hall":
			return "Ратуша"
		"market":
			return "Рынок"
		"temple_b":
			return "Храм"
		"tavern":
			return "Таверна"
		"stables":
			return "Конюшня"
		"archive":
			return "Архив"
		"forge":
			return "Кузница"
		"warehouse":
			return "Склад"
		"library":
			return "Библиотека"
		"court":
			return "Суд"
		"alchemy":
			return "Алхимическая лаборатория"
		"rookery":
			return "Голубятня"
		"arena":
			return "Арена"
	return building_id.capitalize()

func _get_bounds(points: Array[Vector2]) -> Rect2:
	if points.is_empty():
		return Rect2(Vector2.ZERO, Vector2.ZERO)

	var min_x := points[0].x
	var min_y := points[0].y
	var max_x := points[0].x
	var max_y := points[0].y
	for point in points:
		min_x = minf(min_x, point.x)
		min_y = minf(min_y, point.y)
		max_x = maxf(max_x, point.x)
		max_y = maxf(max_y, point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))

func _convex_hull(points: Array[Vector2]) -> Array[Vector2]:
	var unique_points: Array[Vector2] = []
	for point in points:
		var duplicate := false
		for existing_point in unique_points:
			if existing_point.is_equal_approx(point):
				duplicate = true
				break
		if not duplicate:
			unique_points.append(point)

	unique_points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		if not is_equal_approx(a.x, b.x):
			return a.x < b.x
		return a.y < b.y
	)

	if unique_points.size() <= 3:
		return unique_points

	var lower: Array[Vector2] = []
	for point in unique_points:
		while lower.size() >= 2 and _cross(lower[lower.size() - 2], lower[lower.size() - 1], point) <= 0.0:
			lower.pop_back()
		lower.append(point)

	var upper: Array[Vector2] = []
	for index in range(unique_points.size() - 1, -1, -1):
		var point: Vector2 = unique_points[index]
		while upper.size() >= 2 and _cross(upper[upper.size() - 2], upper[upper.size() - 1], point) <= 0.0:
			upper.pop_back()
		upper.append(point)

	lower.pop_back()
	upper.pop_back()
	lower.append_array(upper)
	return lower

func _cross(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)

func _polygon_area(points: PackedVector2Array) -> float:
	if points.size() < 3:
		return 0.0
	var total := 0.0
	for index in range(points.size()):
		var next_index := (index + 1) % points.size()
		total += points[index].x * points[next_index].y - points[next_index].x * points[index].y
	return total * 0.5
