extends "res://tests/smoke/test_base.gd"

const GeneratorScript := preload("res://scripts/systems/city_layout_generator.gd")
const RepositoryScript := preload("res://scripts/utils/city_layout_repository.gd")

const REQUIRED_LANDMARK_IDS := [
	"barracks",
	"prison",
	"market",
	"tavern",
	"temple_b",
	"city_hall",
]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[CityLayoutGeneratorTest] Verifying deterministic generated layout...")

	var generator = GeneratorScript.new()
	var layout_a = generator.generate(642531, {})
	var layout_b = generator.generate(642531, {})
	var layout_c = generator.generate(642532, {})
	var default_layout = RepositoryScript.load_or_create_default()

	_assert(layout_a != null, "Generator should return a layout for a valid seed.")
	_assert(default_layout != null, "Repository should return a canonical layout.")
	_assert(layout_a.get_core_district_layouts().size() == 6, "Generated layout should contain six core districts.")
	_assert(_layouts_match(layout_a, layout_b), "Same seed should produce identical layout geometry.")
	_assert(not _layouts_match(layout_a, layout_c), "Different seeds should produce a materially different layout.")
	_assert(layout_a.road_paths.size() >= 6, "Generated layout should create a connected road network.")
	_assert(default_layout.get_core_district_layouts().size() == 6, "Default layout should expose six core districts.")

	_check_districts(layout_a)
	_check_landmarks(layout_a)
	_check_no_core_overlap(layout_a)
	_check_buildings_clear_roads(layout_a)
	_finish_test("CityLayoutGeneratorTest")

func _check_districts(layout) -> void:
	var seen_ids: Array[int] = []
	for district_layout in layout.get_core_district_layouts():
		_assert(district_layout.district_id not in seen_ids, "Core district ids should be unique.")
		seen_ids.append(district_layout.district_id)
		_assert(district_layout.boundary_points.size() >= 3, "Core district should have polygon geometry.")
		_assert(district_layout.waypoints.size() >= 2, "Core district should provide waypoints for patrol routing.")
		_assert(district_layout.population > 0, "Core district should define population.")

func _check_landmarks(layout) -> void:
	var landmark_ids: Array[String] = []
	for building_layout in layout.building_layouts:
		if not building_layout.is_landmark:
			continue
		landmark_ids.append(building_layout.building_id)
		_assert(building_layout.footprint.size() >= 3, "Landmark should include footprint geometry.")
		_assert(building_layout.district_id >= 0, "Landmark should be bound to a district.")

	for landmark_id in REQUIRED_LANDMARK_IDS:
		_assert(landmark_id in landmark_ids, "Required landmark missing from generated layout: %s" % landmark_id)

func _check_no_core_overlap(layout) -> void:
	var core_layouts: Array = layout.get_core_district_layouts()
	for first_index in range(core_layouts.size()):
		for second_index in range(first_index + 1, core_layouts.size()):
			var first_polygon := PackedVector2Array(core_layouts[first_index].boundary_points)
			var second_polygon := PackedVector2Array(core_layouts[second_index].boundary_points)
			var intersections := Geometry2D.intersect_polygons(first_polygon, second_polygon)
			var overlap_area := 0.0
			for polygon in intersections:
				overlap_area += absf(_polygon_area(polygon))
			_assert(overlap_area < 2.0, "Core districts should not overlap materially.")

func _check_buildings_clear_roads(layout) -> void:
	for building_layout in layout.building_layouts:
		for point in building_layout.footprint:
			for road_path in layout.road_paths:
				_assert(_distance_to_polyline(point, road_path) >= 10.0, "Building footprint should stay clear of roads.")

func _distance_to_polyline(point: Vector2, polyline: PackedVector2Array) -> float:
	if polyline.size() < 2:
		return INF

	var best := INF
	for index in range(polyline.size() - 1):
		var closest := Geometry2D.get_closest_point_to_segment(point, polyline[index], polyline[index + 1])
		best = minf(best, point.distance_to(closest))
	return best

func _polygon_area(points: PackedVector2Array) -> float:
	if points.size() < 3:
		return 0.0
	var total := 0.0
	for index in range(points.size()):
		var next_index := (index + 1) % points.size()
		total += points[index].x * points[next_index].y - points[next_index].x * points[index].y
	return total * 0.5

func _layouts_match(a, b) -> bool:
	if a == null or b == null:
		return false
	if a.get_core_district_layouts().size() != b.get_core_district_layouts().size():
		return false
	if a.road_paths.size() != b.road_paths.size():
		return false
	if a.building_layouts.size() != b.building_layouts.size():
		return false

	for index in range(a.get_core_district_layouts().size()):
		var a_layout = a.get_core_district_layouts()[index]
		var b_layout = b.get_core_district_layouts()[index]
		if a_layout.district_id != b_layout.district_id:
			return false
		if not a_layout.center_position.is_equal_approx(b_layout.center_position):
			return false
		if a_layout.boundary_points.size() != b_layout.boundary_points.size():
			return false
		for point_index in range(a_layout.boundary_points.size()):
			if not a_layout.boundary_points[point_index].is_equal_approx(b_layout.boundary_points[point_index]):
				return false

	for road_index in range(a.road_paths.size()):
		if a.road_paths[road_index].size() != b.road_paths[road_index].size():
			return false
		for point_index in range(a.road_paths[road_index].size()):
			if not a.road_paths[road_index][point_index].is_equal_approx(b.road_paths[road_index][point_index]):
				return false

	for building_index in range(a.building_layouts.size()):
		var a_building = a.building_layouts[building_index]
		var b_building = b.building_layouts[building_index]
		if a_building.building_id != b_building.building_id:
			return false
		if not a_building.position.is_equal_approx(b_building.position):
			return false

	return true

func _assert(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
