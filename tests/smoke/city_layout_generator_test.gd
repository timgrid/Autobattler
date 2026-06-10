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
	var walled_preset_layout = generator.generate(642531, {"preset_id": "walled_market_town"})
	var temple_preset_layout = generator.generate(642531, {"preset_id": "temple_civic_city"})
	var slum_preset_layout = generator.generate(642531, {"preset_id": "slum_heavy_river_city"})
	var canonical_layout = load(RepositoryScript.DEFAULT_LAYOUT_PATH)
	var default_layout = RepositoryScript.load_or_create_default()

	_assert(layout_a != null, "Generator should return a layout for a valid seed.")
	_assert(ResourceLoader.exists(RepositoryScript.DEFAULT_LAYOUT_PATH), "Canonical layout resource should exist on disk.")
	_assert(canonical_layout != null, "Canonical layout resource should load directly.")
	_assert(default_layout != null, "Repository should return a canonical layout.")
	_assert(layout_a.get_core_district_layouts().size() == 6, "Generated layout should contain six core districts.")
	_assert(layout_a.periphery_layouts.size() >= 3, "Generated layout should contain lightweight periphery zones.")
	_assert(layout_a.preset_id == "compact_port_city", "Default generation should use the compact_port_city preset.")
	_assert(walled_preset_layout.preset_id == "walled_market_town", "Preset generation should persist preset_id.")
	_assert(temple_preset_layout.preset_id == "temple_civic_city", "Preset generation should persist preset_id.")
	_assert(slum_preset_layout.preset_id == "slum_heavy_river_city", "Preset generation should persist preset_id.")
	_assert(_layouts_match(layout_a, layout_b), "Same seed should produce identical layout geometry.")
	_assert(not _layouts_match(layout_a, layout_c), "Different seeds should produce a materially different layout.")
	_assert(not _layouts_match(temple_preset_layout, slum_preset_layout), "Different presets should produce materially different layouts for the same seed.")
	_assert(not _road_fabric_matches(layout_a, temple_preset_layout), "Temple preset should differ from the default preset in road fabric.")
	_assert(not _road_fabric_matches(layout_a, slum_preset_layout), "Slum preset should differ from the default preset in road fabric.")
	_assert(layout_a.road_paths.size() >= 6, "Generated layout should create a connected road network.")
	_assert(default_layout.get_core_district_layouts().size() == 6, "Default layout should expose six core districts.")

	_check_districts(layout_a)
	_check_road_graph(layout_a)
	_check_landmarks(layout_a)
	_check_no_core_overlap(layout_a)
	_check_arterial_backbone(layout_a)
	_check_periphery_approaches(layout_a)
	_check_periphery_character(layout_a)
	_check_gate_and_wall_semantics(walled_preset_layout)
	_check_periphery_character(slum_preset_layout)
	_check_buildings_do_not_overlap(layout_a)
	_check_buildings_clear_roads(layout_a)
	_check_buildings_in_districts(layout_a)
	_check_building_frontage(layout_a)
	_check_smoothed_roads(layout_a)

	_check_canonical_layout_resource(canonical_layout)
	_check_districts(default_layout)
	_check_road_graph(default_layout)
	_check_landmarks(default_layout)
	_check_no_core_overlap(default_layout)
	_check_arterial_backbone(default_layout)
	_check_periphery_approaches(default_layout)
	_check_periphery_character(default_layout)
	_check_buildings_do_not_overlap(default_layout)
	_check_buildings_clear_roads(default_layout)
	_check_buildings_in_districts(default_layout)
	_check_building_frontage(default_layout)
	_check_smoothed_roads(default_layout)
	_finish_test("CityLayoutGeneratorTest")

func _check_districts(layout) -> void:
	var seen_ids: Array[int] = []
	for district_layout in layout.get_core_district_layouts():
		_assert(district_layout.district_id not in seen_ids, "Core district ids should be unique.")
		seen_ids.append(district_layout.district_id)
		_assert(district_layout.boundary_points.size() >= 3, "Core district should have polygon geometry.")
		_assert(district_layout.waypoints.size() >= 2, "Core district should provide waypoints for patrol routing.")
		_assert(district_layout.patrol_node_ids.size() >= 2, "Core district should expose patrol road nodes.")
		_assert(district_layout.entry_node_ids.size() >= 1, "Core district should expose entry road nodes.")
		_assert(district_layout.primary_entry_node_ids.size() >= 1, "Core district should expose primary entry road nodes.")
		_assert(district_layout.secondary_entry_node_ids.size() >= 1, "Core district should expose secondary entry road nodes.")
		_assert(district_layout.patrol_hotspot_node_ids.size() >= 2, "Core district should expose patrol hotspot road nodes.")
		_assert(district_layout.population > 0, "Core district should define population.")

func _check_road_graph(layout) -> void:
	_assert(layout.road_nodes.size() >= 8, "Generated layout should expose a road graph.")
	_assert(layout.road_edges.size() >= 8, "Generated layout should expose connected road edges.")
	var seen_road_classes: Array[String] = []
	var arterial_count := 0
	for road_edge in layout.road_edges:
		_assert(layout.get_road_node(road_edge.from_node_id) != null, "Road edge should reference a valid from-node.")
		_assert(layout.get_road_node(road_edge.to_node_id) != null, "Road edge should reference a valid to-node.")
		_assert(road_edge.length > 0.0, "Road edge length should be positive.")
		_assert(road_edge.road_class != "", "Road edge should declare a road class.")
		if road_edge.road_class == "arterial":
			arterial_count += 1
		if road_edge.road_class not in seen_road_classes:
			seen_road_classes.append(road_edge.road_class)
	for required_class in ["arterial", "street", "alley"]:
		_assert(required_class in seen_road_classes, "Generated layout should include road class '%s'." % required_class)
	_assert(arterial_count >= 8, "Generated layout should expose a meaningful arterial backbone.")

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

func _check_buildings_do_not_overlap(layout) -> void:
	for first_index in range(layout.building_layouts.size()):
		var first_building = layout.building_layouts[first_index]
		var first_rect := first_building.get_bounds()
		for second_index in range(first_index + 1, layout.building_layouts.size()):
			var second_building = layout.building_layouts[second_index]
			var second_rect := second_building.get_bounds()
			_assert(
				not first_rect.intersects(second_rect),
				"Generated buildings should not overlap: %s vs %s" % [
					_describe_building(first_building),
					_describe_building(second_building),
				]
			)

func _check_buildings_in_districts(layout) -> void:
	var districts_by_id := {}
	for district_layout in layout.get_core_district_layouts():
		districts_by_id[district_layout.district_id] = PackedVector2Array(district_layout.boundary_points)
	for periphery_layout in layout.periphery_layouts:
		districts_by_id[periphery_layout.district_id] = PackedVector2Array(periphery_layout.boundary_points)

	for building_layout in layout.building_layouts:
		var polygon: PackedVector2Array = districts_by_id.get(building_layout.district_id, PackedVector2Array())
		_assert(not polygon.is_empty(), "Building should reference a valid core district.")
		for point in building_layout.footprint:
			_assert(
				Geometry2D.is_point_in_polygon(point, polygon),
				"Building footprint should stay inside its district: %s" % _describe_building(building_layout)
			)

func _check_arterial_backbone(layout) -> void:
	var district_centers: Array[Vector2] = []
	for district_layout in layout.get_core_district_layouts():
		district_centers.append(district_layout.center_position)

	for center in district_centers:
		var nearest_arterial := INF
		for road_edge in layout.road_edges:
			if road_edge.road_class != "arterial":
				continue
			nearest_arterial = minf(nearest_arterial, _distance_to_polyline(center, PackedVector2Array(road_edge.path_points)))
		_assert(nearest_arterial < 180.0, "Each district center should stay near the arterial skeleton.")

func _check_building_frontage(layout) -> void:
	var frontage_hits := 0
	var generic_total := 0
	for building_layout in layout.building_layouts:
		if building_layout.is_landmark:
			continue
		generic_total += 1
		var nearest_road := INF
		for road_edge in layout.road_edges:
			nearest_road = minf(nearest_road, _distance_to_polyline(building_layout.position, PackedVector2Array(road_edge.path_points)))
		if nearest_road <= 54.0:
			frontage_hits += 1

	_assert(generic_total > 0, "Generated layout should include generic buildings.")
	_assert(
		float(frontage_hits) / maxf(float(generic_total), 1.0) >= 0.65,
		"Most generic buildings should sit near a street-facing frontage band."
	)

func _check_periphery_approaches(layout) -> void:
	var city_margin := 36.0
	var has_outer_arterial := false
	for road_edge in layout.road_edges:
		if road_edge.road_class != "arterial":
			continue
		for point in road_edge.path_points:
			if point.x <= city_margin or point.y <= city_margin or point.x >= layout.city_size.x - city_margin or point.y >= layout.city_size.y - city_margin:
				has_outer_arterial = true
				break
		if has_outer_arterial:
			break
	_assert(has_outer_arterial, "Generated layout should expose arterial approaches that reach the city edge.")

func _check_periphery_character(layout) -> void:
	var residential_periphery_count := 0
	var slum_periphery_count := 0
	var expressive_polygon_count := 0
	for periphery_layout in layout.periphery_layouts:
		if periphery_layout.district_type == DistrictData.DistrictType.RESIDENTIAL:
			residential_periphery_count += 1
		elif periphery_layout.district_type == DistrictData.DistrictType.SLUMS:
			slum_periphery_count += 1
		if periphery_layout.boundary_points.size() >= 5:
			expressive_polygon_count += 1

	_assert(residential_periphery_count >= 2, "Generated layout should preserve multiple residential fringe pockets.")
	_assert(expressive_polygon_count >= 2, "Generated layout should include richer irregular periphery silhouettes.")
	if layout.preset_id == "slum_heavy_river_city":
		_assert(slum_periphery_count >= 2, "Slum-heavy preset should expose multiple outer slum pockets.")

func _check_canonical_layout_resource(layout) -> void:
	_assert(layout.preset_id == "compact_port_city", "Canonical layout should remain aligned with the default compact_port_city preset.")
	_assert(layout.periphery_layouts.size() >= 5, "Canonical layout should persist the expanded periphery shell.")
	var has_far_gardens := false
	for periphery_layout in layout.periphery_layouts:
		if periphery_layout.district_id == 206 and periphery_layout.district_name == "far_gardens":
			has_far_gardens = true
			break
	_assert(has_far_gardens, "Canonical layout should persist the farmland fringe pocket.")

func _check_gate_and_wall_semantics(layout) -> void:
	var gatehouse_count := 0
	var wall_segment_count := 0
	for building_layout in layout.building_layouts:
		if building_layout.building_id.begins_with("gatehouse_"):
			gatehouse_count += 1
			_assert(building_layout.access_node_id >= 0, "Gatehouse landmark should resolve to an access node.")
			var near_edge := building_layout.position.x <= 180.0 \
				or building_layout.position.y <= 180.0 \
				or building_layout.position.x >= layout.city_size.x - 180.0 \
				or building_layout.position.y >= layout.city_size.y - 180.0
			_assert(near_edge, "Gatehouse landmark should stay near the city edge.")
		elif building_layout.building_id.begins_with("wall_segment_"):
			wall_segment_count += 1
			_assert(building_layout.access_node_id >= 0, "Wall segment should resolve to a nearby road node.")

	_assert(gatehouse_count >= 2, "Walled preset should generate at least two gatehouse landmarks.")
	_assert(wall_segment_count >= 2, "Walled preset should generate wall segments near gate approaches.")

func _check_smoothed_roads(layout) -> void:
	var max_points := 0
	for road_path in layout.road_paths:
		max_points = maxi(max_points, road_path.size())
	_assert(max_points >= 6, "Road smoothing should produce richer multi-point arterial polylines.")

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

func _road_fabric_matches(a, b) -> bool:
	if a == null or b == null:
		return false
	if a.road_edges.size() != b.road_edges.size():
		return false

	var arterial_a := 0
	var arterial_b := 0
	var long_paths_a := 0
	var long_paths_b := 0
	for edge in a.road_edges:
		if edge.road_class == "arterial":
			arterial_a += 1
		if edge.path_points.size() >= 4:
			long_paths_a += 1
	for edge in b.road_edges:
		if edge.road_class == "arterial":
			arterial_b += 1
		if edge.path_points.size() >= 4:
			long_paths_b += 1

	if arterial_a != arterial_b or long_paths_a != long_paths_b:
		return false

	var sample_count := mini(a.road_edges.size(), 12)
	for index in range(sample_count):
		var a_edge = a.road_edges[index]
		var b_edge = b.road_edges[index]
		if a_edge.road_class != b_edge.road_class:
			return false
		if a_edge.path_points.size() != b_edge.path_points.size():
			return false
		if not a_edge.path_points[0].is_equal_approx(b_edge.path_points[0]):
			return false
		if not a_edge.path_points[-1].is_equal_approx(b_edge.path_points[-1]):
			return false

	return true

func _describe_building(building_layout) -> String:
	if building_layout.building_id != "":
		return "%s[district=%d]" % [building_layout.building_id, building_layout.district_id]
	return "generic@%s[district=%d]" % [building_layout.position, building_layout.district_id]

func _assert(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
