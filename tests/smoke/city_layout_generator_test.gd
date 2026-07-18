extends "res://tests/smoke/test_base.gd"

const CityLayoutGeneratorScript := preload("res://scripts/systems/city_layout_generator.gd")
const RepositoryScript := preload("res://scripts/utils/city_layout_repository.gd")
const CityLayoutDataScript := preload("res://scripts/data/city_layout_data.gd")
const CityRoadNodeDataScript := preload("res://scripts/data/city_road_node_data.gd")
const CityRoadTopologyScript := preload("res://scripts/utils/city_road_topology.gd")
const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")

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

	var generator = CityLayoutGeneratorScript.new()
	var layout_a = generator.generate(642531, {})
	var layout_b = generator.generate(642531, {})
	var layout_c = generator.generate(642532, {})
	var layout_inland_override = generator.generate(642531, {"preset_id": "compact_port_city", "water_archetype": "inland"})
	var layout_river_crossing_override = generator.generate(642531, {"preset_id": "compact_port_city", "water_archetype": "river_crossing"})
	var layout_estuary_override = generator.generate(642531, {"preset_id": "compact_port_city", "water_archetype": "estuary"})
	var layout_confluence_override = generator.generate(642531, {"preset_id": "compact_port_city", "water_archetype": "confluence"})
	var layout_district_fragment = generator.generate(642531, {"preset_id": "compact_port_city", "fragment_mode": "district_fragment"})
	var layout_riverfront_fragment = generator.generate(642531, {"preset_id": "compact_port_city", "fragment_mode": "riverfront_fragment"})
	var layout_ruined_fringe = generator.generate(642531, {"preset_id": "compact_port_city", "fragment_mode": "ruined_fringe"})
	var layout_density_override = generator.generate(642531, {"preset_id": "compact_port_city", "density_profile": "structured"})
	var walled_preset_layout = generator.generate(642531, {"preset_id": "walled_market_town"})
	var walled_coast_override = generator.generate(642531, {"preset_id": "walled_market_town", "water_archetype": "coast"})
	var walled_river_override = generator.generate(642531, {"preset_id": "walled_market_town", "water_archetype": "river_bank"})
	var walled_estuary_override = generator.generate(642531, {"preset_id": "walled_market_town", "water_archetype": "estuary"})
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
	_assert(layout_a.water_archetype == "coast", "Default generation should expose the compact port site's water archetype.")
	_assert(layout_a.density_profile == "waterfront_pressure", "Default generation should expose the compact port density profile.")
	_assert(layout_a.focal_space_type == "harbor_square", "Default compact port layout should expose a harbor-square focal space.")
	_assert(layout_inland_override.water_archetype == "inland", "Explicit water-archetype overrides should persist in the layout resource.")
	_assert(layout_river_crossing_override.water_archetype == "river_crossing", "River-crossing override should persist in the layout resource.")
	_assert(layout_estuary_override.water_archetype == "estuary", "Estuary override should persist in the layout resource.")
	_assert(layout_confluence_override.water_archetype == "confluence", "Confluence override should persist in the layout resource.")
	_assert(layout_confluence_override.focal_space_type == "confluence_focus", "Confluence override should expose a confluence-focused focal space.")
	_assert(layout_district_fragment.fragment_mode == "district_fragment", "District fragment override should persist in the layout resource.")
	_assert(layout_riverfront_fragment.fragment_mode == "riverfront_fragment", "Riverfront fragment override should persist in the layout resource.")
	_assert(layout_ruined_fringe.fragment_mode == "ruined_fringe", "Ruined fringe override should persist in the layout resource.")
	_assert(layout_density_override.density_profile == "structured", "Explicit density-profile overrides should persist in the layout resource.")
	_assert(walled_preset_layout.preset_id == "walled_market_town", "Preset generation should persist preset_id.")
	_assert(temple_preset_layout.preset_id == "temple_civic_city", "Preset generation should persist preset_id.")
	_assert(slum_preset_layout.preset_id == "slum_heavy_river_city", "Preset generation should persist preset_id.")
	_assert(walled_preset_layout.water_archetype == "inland", "Walled preset should persist the inland water archetype.")
	_assert(temple_preset_layout.water_archetype == "inland", "Temple preset should persist the inland water archetype.")
	_assert(slum_preset_layout.water_archetype == "river_bank", "Slum-heavy preset should persist the river-bank water archetype.")
	_assert(walled_preset_layout.density_profile == "structured", "Walled preset should persist the structured density profile.")
	_assert(temple_preset_layout.density_profile == "ceremonial", "Temple preset should persist the ceremonial density profile.")
	_assert(slum_preset_layout.density_profile == "river_sprawl", "Slum-heavy preset should persist the river-sprawl density profile.")
	_assert(walled_preset_layout.enclosure_mode == "palisade", "Walled preset should persist the palisade enclosure mode.")
	_assert(walled_coast_override.enclosure_mode == "palisade", "Walled coastal override should keep palisade enclosure mode.")
	_assert(walled_river_override.enclosure_mode == "palisade", "Walled river override should keep palisade enclosure mode.")
	_assert(walled_estuary_override.enclosure_mode == "palisade", "Walled estuary override should keep palisade enclosure mode.")
	_assert(walled_preset_layout.focal_space_type == "gate_square", "Walled preset should expose a gate-square focal space.")
	_assert(temple_preset_layout.focal_space_type == "civic_square", "Temple preset should expose a civic-square focal space.")
	_assert(slum_preset_layout.focal_space_type == "bridge_focus", "Slum-heavy preset should expose a bridge-focused focal space.")
	_assert(_layouts_match(layout_a, layout_b), "Same seed should produce identical layout geometry.")
	_assert(not _layouts_match(layout_a, layout_c), "Different seeds should produce a materially different layout.")
	_assert(not _layouts_match(layout_a, layout_inland_override), "Changing the water archetype should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(layout_a, layout_river_crossing_override), "River-crossing archetype should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(layout_a, layout_estuary_override), "Estuary archetype should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(layout_a, layout_confluence_override), "Confluence archetype should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(walled_preset_layout, walled_coast_override), "Walled coastal override should materially change the layout relative to inland walled preset.")
	_assert(not _layouts_match(walled_preset_layout, walled_river_override), "Walled river override should materially change the layout relative to inland walled preset.")
	_assert(not _layouts_match(walled_preset_layout, walled_estuary_override), "Walled estuary override should materially change the layout relative to inland walled preset.")
	_assert(not _layouts_match(layout_a, layout_district_fragment), "District fragment mode should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(layout_a, layout_riverfront_fragment), "Riverfront fragment mode should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(layout_a, layout_ruined_fringe), "Ruined fringe mode should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(layout_a, layout_density_override), "Changing the density profile should materially change the generated layout for the same preset and seed.")
	_assert(not _layouts_match(temple_preset_layout, slum_preset_layout), "Different presets should produce materially different layouts for the same seed.")
	_assert(not _road_fabric_matches(layout_a, temple_preset_layout), "Temple preset should differ from the default preset in road fabric.")
	_assert(not _road_fabric_matches(layout_a, slum_preset_layout), "Slum preset should differ from the default preset in road fabric.")
	_assert(layout_a.road_paths.size() >= 6, "Generated layout should create a connected road network.")
	_assert(default_layout.get_core_district_layouts().size() == 6, "Default layout should expose six core districts.")

	_check_districts(layout_a)
	_check_road_graph(layout_a)
	_check_at_grade_intersection_semantics()
	_check_landmarks(layout_a)
	_check_no_core_overlap(layout_a)
	_check_arterial_backbone(layout_a)
	_check_periphery_approaches(layout_a)
	_check_periphery_character(layout_a)
	_check_layout_repairs(layout_a)
	_check_focal_space(layout_a)
	_check_water_geometry(layout_a)
	_check_bridge_hierarchy(layout_a)
	_check_local_road_hierarchy(layout_a)
	_check_minor_road_cleanup(layout_a)
	_check_enclosure(layout_a)
	_check_water_geometry(layout_inland_override)
	_check_bridge_hierarchy(layout_inland_override)
	_check_enclosure(layout_inland_override)
	_check_focal_space(layout_river_crossing_override)
	_check_water_geometry(layout_river_crossing_override)
	_check_bridge_hierarchy(layout_river_crossing_override)
	_check_crossing_cleanup(layout_river_crossing_override)
	_check_focal_space(layout_estuary_override)
	_check_water_geometry(layout_estuary_override)
	_check_bridge_hierarchy(layout_estuary_override)
	_check_crossing_cleanup(layout_estuary_override)
	_check_focal_space(layout_confluence_override)
	_check_water_geometry(layout_confluence_override)
	_check_bridge_hierarchy(layout_confluence_override)
	_check_crossing_cleanup(layout_confluence_override)
	_check_fragment_mode(layout_district_fragment)
	_check_fragment_mode(layout_riverfront_fragment)
	_check_fragment_mode(layout_ruined_fringe)
	_check_gate_and_wall_semantics(walled_preset_layout)
	_check_enclosure(walled_preset_layout)
	_check_water_geometry(walled_coast_override)
	_check_water_geometry(walled_river_override)
	_check_water_geometry(walled_estuary_override)
	_check_enclosure(walled_coast_override)
	_check_enclosure(walled_river_override)
	_check_enclosure(walled_estuary_override)
	_check_gate_and_wall_semantics(walled_coast_override)
	_check_gate_and_wall_semantics(walled_river_override)
	_check_gate_and_wall_semantics(walled_estuary_override)
	_check_periphery_character(slum_preset_layout)
	_check_layout_repairs(slum_preset_layout)
	_check_focal_space(walled_preset_layout)
	_check_focal_space(temple_preset_layout)
	_check_focal_space(slum_preset_layout)
	_check_water_geometry(walled_preset_layout)
	_check_water_geometry(temple_preset_layout)
	_check_water_geometry(slum_preset_layout)
	_check_bridge_hierarchy(walled_preset_layout)
	_check_bridge_hierarchy(temple_preset_layout)
	_check_bridge_hierarchy(slum_preset_layout)
	_check_enclosure(temple_preset_layout)
	_check_enclosure(slum_preset_layout)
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
	_check_layout_repairs(default_layout)
	_check_focal_space(default_layout)
	_check_water_geometry(default_layout)
	_check_bridge_hierarchy(default_layout)
	_check_local_road_hierarchy(default_layout)
	_check_minor_road_cleanup(default_layout)
	_check_enclosure(default_layout)
	_check_buildings_do_not_overlap(default_layout)
	_check_buildings_clear_roads(default_layout)
	_check_buildings_in_districts(default_layout)
	_check_building_frontage(default_layout)
	_check_smoothed_roads(default_layout)
	_check_annotation_state_split(default_layout)
	_finish_test("CityLayoutGeneratorTest")

func _check_districts(layout) -> void:
	var seen_ids: Array[int] = []
	for district_layout in layout.get_core_district_layouts():
		_assert(district_layout.district_id not in seen_ids, "Core district ids should be unique.")
		seen_ids.append(district_layout.district_id)
		_assert(district_layout.boundary_points.size() >= 3, "Core district should have polygon geometry.")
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

func _check_at_grade_intersection_semantics() -> void:
	var cross_layout = _build_topology_test_layout([
		_make_test_road(Vector2(0, 50), Vector2(100, 50)),
		_make_test_road(Vector2(50, 0), Vector2(50, 100)),
	])
	var cross_node = _find_node_at(cross_layout, Vector2(50, 50))
	_assert(cross_node != null, "At-grade X crossing should insert a shared road node.")
	if cross_node:
		_assert(cross_node.intersection_kind == CityRoadNodeDataScript.IntersectionKind.CROSSROAD, "At-grade X crossing should classify as CROSSROAD.")
		_assert(cross_node.connected_edge_ids.size() == 4, "At-grade X crossing should expose four incident edges.")
	var left_node = _find_node_at(cross_layout, Vector2(0, 50))
	var top_node = _find_node_at(cross_layout, Vector2(50, 0))
	if left_node and top_node and cross_node:
		var cross_path: Array[int] = CityNavigationScript.find_path_node_ids(cross_layout, left_node.node_id, top_node.node_id)
		_assert(cross_node.node_id in cross_path, "Navigation should traverse the shared X-crossing node.")
	_assert_topology_edges(cross_layout)

	var tee_layout = _build_topology_test_layout([
		_make_test_road(Vector2(0, 50), Vector2(100, 50)),
		_make_test_road(Vector2(50, 50), Vector2(50, 0)),
	])
	var tee_node = _find_node_at(tee_layout, Vector2(50, 50))
	_assert(tee_node != null, "Road endpoint touching a segment should become a shared node.")
	if tee_node:
		_assert(tee_node.intersection_kind == CityRoadNodeDataScript.IntersectionKind.T_JUNCTION, "Endpoint-on-segment crossing should classify as T_JUNCTION.")
		_assert(tee_node.connected_edge_ids.size() == 3, "T junction should expose three incident edges.")
	_assert_topology_edges(tee_layout)

	var bend_layout = _build_topology_test_layout([
		{
			"points": PackedVector2Array([Vector2(0, 0), Vector2(50, 0), Vector2(50, 50)]),
			"road_class": "street",
			"role": "test",
		},
	])
	var bend_node = _find_node_at(bend_layout, Vector2(50, 0))
	var end_node = _find_node_at(bend_layout, Vector2(0, 0))
	_assert(bend_node != null and bend_node.intersection_kind == CityRoadNodeDataScript.IntersectionKind.BEND, "Sharp degree-two turn should classify as BEND.")
	_assert(end_node != null and end_node.intersection_kind == CityRoadNodeDataScript.IntersectionKind.END, "Degree-one road node should classify as END.")

	var bridge_layout = _build_topology_test_layout([
		_make_test_road(Vector2(0, 50), Vector2(100, 50)),
		{
			"points": PackedVector2Array([Vector2(50, 0), Vector2(50, 100)]),
			"road_class": "arterial",
			"role": "test_bridge",
			"is_bridge": true,
			"bridge_tier": "major",
		},
	])
	_assert(_find_node_at(bridge_layout, Vector2(50, 50)) == null, "Bridge-over-road crossing should not create an at-grade node.")
	var bridge_left = _find_node_at(bridge_layout, Vector2(0, 50))
	var bridge_top = _find_node_at(bridge_layout, Vector2(50, 0))
	if bridge_left and bridge_top:
		_assert(CityNavigationScript.find_path_node_ids(bridge_layout, bridge_left.node_id, bridge_top.node_id).is_empty(), "Bridge-over-road crossing should remain disconnected in the graph.")
	_assert_topology_edges(bridge_layout)

func _build_topology_test_layout(records: Array[Dictionary]):
	var normalized_records := CityRoadTopologyScript.split_at_grade_intersections(records)
	var generator := CityLayoutGeneratorScript.new()
	var graph_data := generator._build_road_graph(normalized_records)
	var layout = CityLayoutDataScript.new()
	layout.road_nodes = graph_data.get("nodes", [])
	layout.road_edges = graph_data.get("edges", [])
	CityRoadTopologyScript.classify_intersections(layout.road_nodes, layout.road_edges)
	return layout

func _make_test_road(start: Vector2, end: Vector2) -> Dictionary:
	return {
		"points": PackedVector2Array([start, end]),
		"road_class": "street",
		"role": "test",
	}

func _find_node_at(layout, position: Vector2, tolerance: float = 0.1):
	for road_node in layout.road_nodes:
		if road_node and road_node.position.distance_to(position) <= tolerance:
			return road_node
	return null

func _assert_topology_edges(layout) -> void:
	var seen_pairs: Array[String] = []
	for road_edge in layout.road_edges:
		_assert(road_edge.length > 0.0, "Topology normalization should not create zero-length edges.")
		var pair_key := _ordered_edge_pair_key(road_edge.from_node_id, road_edge.to_node_id)
		_assert(pair_key not in seen_pairs, "Topology normalization should not create duplicate endpoint pairs.")
		seen_pairs.append(pair_key)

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
		var first_rect: Rect2 = first_building.get_bounds()
		for second_index in range(first_index + 1, layout.building_layouts.size()):
			var second_building = layout.building_layouts[second_index]
			var second_rect: Rect2 = second_building.get_bounds()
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
	_assert(layout.generator_version >= RepositoryScript.MIN_LAYOUT_VERSION, "Canonical layout should persist the current topology generator version.")
	_assert(layout.preset_id == "compact_port_city", "Canonical layout should remain aligned with the default compact_port_city preset.")
	_assert(layout.water_archetype == "coast", "Canonical layout should persist the default compact port water archetype.")
	_assert(layout.density_profile == "waterfront_pressure", "Canonical layout should persist the default compact port density profile.")
	_assert(layout.focal_space_type == "harbor_square", "Canonical layout should persist the default compact port focal-space type.")
	_assert(layout.water_polygons.size() >= 1, "Canonical layout should persist coastal water geometry.")
	_assert(layout.periphery_layouts.size() >= 5, "Canonical layout should persist the expanded periphery shell.")
	var has_side_street_fabric := false
	var has_svg_landmark_icon := false
	for road_edge in layout.road_edges:
		if road_edge.road_role == "local_side_street":
			has_side_street_fabric = true
			break
	for building_layout in layout.building_layouts:
		if building_layout.icon_path.ends_with(".svg"):
			has_svg_landmark_icon = true
			break
	_assert(has_side_street_fabric, "Canonical layout should persist the newer side-street road fabric.")
	_assert(has_svg_landmark_icon, "Canonical layout should persist SVG landmark icon paths.")
	var has_far_gardens := false
	for periphery_layout in layout.periphery_layouts:
		if periphery_layout.district_id == 206 and periphery_layout.district_name == "far_gardens":
			has_far_gardens = true
			break
	_assert(has_far_gardens, "Canonical layout should persist the farmland fringe pocket.")

func _check_layout_repairs(layout) -> void:
	for road_edge in layout.road_edges:
		if road_edge.road_class in ["street", "alley", "trail"]:
			var from_node = layout.get_road_node(road_edge.from_node_id)
			var to_node = layout.get_road_node(road_edge.to_node_id)
			var touches_intersection: bool = (
				from_node != null and from_node.connected_edge_ids.size() >= 3
				or to_node != null and to_node.connected_edge_ids.size() >= 3
			)
			_assert(road_edge.length >= 24.0 or touches_intersection, "Minor roads may be short only when split by a real intersection.")

	for periphery_layout in layout.periphery_layouts:
		if periphery_layout.boundary_points.size() < 3:
			continue
		for point_index in range(periphery_layout.boundary_points.size()):
			var next_index: int = (point_index + 1) % periphery_layout.boundary_points.size()
			var segment_length: float = periphery_layout.boundary_points[point_index].distance_to(periphery_layout.boundary_points[next_index])
			_assert(segment_length >= 10.0, "Repair pass should prune cramped periphery boundary segments.")

func _check_focal_space(layout) -> void:
	_assert(layout.focal_space_type != "none", "Generated layout should expose a focal-space type.")
	_assert(
		layout.focal_space_type in [
			"market_square",
			"civic_square",
			"bridge_focus",
			"harbor_square",
			"gate_square",
			"confluence_focus",
		],
		"Generated layout should expose a supported focal-space family."
	)
	_assert(layout.focal_space_radius >= 24.0, "Generated layout should expose a meaningful focal-space radius.")
	_assert(
		layout.focal_space_position.x >= 72.0
		and layout.focal_space_position.y >= 72.0
		and layout.focal_space_position.x <= layout.city_size.x - 72.0
		and layout.focal_space_position.y <= layout.city_size.y - 72.0,
		"Focal space should stay within the city frame."
	)

func _check_water_geometry(layout) -> void:
	match layout.water_archetype:
		"inland":
			_assert(layout.water_polygons.is_empty(), "Inland layouts should not expose water polygons.")
		"coast", "river_bank", "river_crossing", "estuary", "confluence":
			_assert(layout.water_polygons.size() >= 1, "Water archetype '%s' should expose spatial water geometry." % layout.water_archetype)
			for polygon in layout.water_polygons:
				_assert(polygon.size() >= 4, "Water polygon should contain a readable boundary.")
				_assert(absf(_polygon_area(polygon)) >= 8000.0, "Water polygon should occupy meaningful map area.")

func _check_bridge_hierarchy(layout) -> void:
	var bridge_count := 0
	for road_edge in layout.road_edges:
		var crosses_water := false
		for index in range(road_edge.path_points.size() - 1):
			if _segment_crosses_water(road_edge.path_points[index], road_edge.path_points[index + 1], layout.water_polygons):
				crosses_water = true
				break

		if layout.water_archetype == "inland":
			_assert(not road_edge.is_bridge, "Inland layout should not mark bridge edges.")
			continue

		if crosses_water:
			_assert(road_edge.is_bridge, "Water-crossing road edges should be marked as bridges.")
		if road_edge.is_bridge:
			bridge_count += 1
			if road_edge.road_class == "arterial":
				_assert(road_edge.bridge_tier == "major", "Arterial bridge should be tagged as major.")
			else:
				_assert(road_edge.bridge_tier == "minor", "Non-arterial bridge should be tagged as minor.")

	if layout.water_archetype in ["river_bank", "river_crossing", "estuary", "confluence"]:
		_assert(bridge_count >= 1, "River-bank layouts should expose at least one bridge edge.")

func _check_local_road_hierarchy(layout) -> void:
	var local_spine_edge_count := 0
	var local_side_street_edge_count := 0
	var local_alley_edge_count := 0
	for road_edge in layout.road_edges:
		if road_edge.road_role == "local_spine":
			local_spine_edge_count += 1
		elif road_edge.road_role == "local_side_street":
			local_side_street_edge_count += 1
		elif road_edge.road_role == "local_alley":
			local_alley_edge_count += 1
	_assert(local_spine_edge_count >= 6, "Generated layout should preserve a readable set of local spines.")
	_assert(local_side_street_edge_count >= 3, "District-specific road templates should expose side-street fabric.")
	_assert(local_alley_edge_count <= local_spine_edge_count + local_side_street_edge_count, "Local alley fabric should stay subordinate to spines and side streets.")

func _check_minor_road_cleanup(layout) -> void:
	var seen_minor_pairs: Array[String] = []
	for road_edge in layout.road_edges:
		if road_edge.road_class == "arterial":
			continue
		var pair_key := _ordered_edge_pair_key(road_edge.from_node_id, road_edge.to_node_id)
		_assert(pair_key not in seen_minor_pairs, "Minor-road cleanup should prevent duplicate endpoint pairs in the road graph.")
		seen_minor_pairs.append(pair_key)

func _check_crossing_cleanup(layout) -> void:
	var crossing_edges: Array = []
	for road_edge in layout.road_edges:
		if road_edge.road_role in [
			"crossing_main",
			"crossing_minor",
			"confluence_main",
			"confluence_branch",
			"confluence_bank",
			"estuary_port",
			"estuary_bank",
		]:
			crossing_edges.append(road_edge)
			_assert(road_edge.length >= CityLayoutGeneratorScript.GRID_STEP * 0.45, "Crossing cleanup should prune tiny crossing-role edge fragments.")

	var seen_pairs: Array[String] = []
	for road_edge in crossing_edges:
		var pair_key := _ordered_edge_pair_key(road_edge.from_node_id, road_edge.to_node_id)
		_assert(pair_key not in seen_pairs, "Crossing cleanup should avoid duplicate crossing-role node pairs.")
		seen_pairs.append(pair_key)

	if layout.water_archetype in ["river_crossing", "estuary", "confluence"]:
		var major_crossing_count := 0
		for road_edge in crossing_edges:
			if road_edge.road_class == "arterial":
				major_crossing_count += 1
		_assert(major_crossing_count >= 1, "Complex water archetypes should preserve at least one major crossing-role connection.")

func _check_fragment_mode(layout) -> void:
	match layout.fragment_mode:
		"district_fragment":
			_assert(layout.secondary_district_layouts.is_empty(), "District fragment should remove secondary district tissue.")
			_assert(layout.periphery_layouts.is_empty(), "District fragment should remove periphery tissue.")
		"riverfront_fragment":
			_assert(layout.secondary_district_layouts.size() <= 4, "Riverfront fragment should trim secondary district scope.")
			for periphery_layout in layout.periphery_layouts:
				_assert(
					periphery_layout.district_type in [DistrictData.DistrictType.PORT, DistrictData.DistrictType.RESIDENTIAL, DistrictData.DistrictType.SLUMS],
					"Riverfront fragment should keep only waterfront-compatible periphery tissue."
				)
		"ruined_fringe":
			_assert(layout.secondary_district_layouts.is_empty(), "Ruined fringe should remove secondary district tissue.")
			var ruin_count := 0
			for building_layout in layout.building_layouts:
				if building_layout.building_id.begins_with("ruin_"):
					ruin_count += 1
			_assert(ruin_count >= 4, "Ruined fringe should expose visible ruined building tissue.")

func _check_enclosure(layout) -> void:
	match layout.enclosure_mode:
		"none":
			_assert(layout.enclosure_points.is_empty(), "Layouts without enclosure mode should not persist enclosure geometry.")
			_assert(layout.enclosure_gate_positions.is_empty(), "Layouts without enclosure mode should not persist enclosure gates.")
			_assert(layout.enclosure_watergate_positions.is_empty(), "Layouts without enclosure mode should not persist enclosure watergates.")
			_assert(layout.enclosure_watergate_types.is_empty(), "Layouts without enclosure mode should not persist enclosure watergate types.")
		"palisade":
			_assert(layout.enclosure_points.size() >= 6, "Palisade enclosure should expose a readable ring.")
			_assert(layout.enclosure_gate_positions.size() >= 2, "Palisade enclosure should expose at least two gate positions.")
			_assert(layout.enclosure_watergate_types.size() == layout.enclosure_watergate_positions.size(), "Watergate types should stay aligned with persisted watergate positions.")
			var ring := PackedVector2Array(layout.enclosure_points)
			for gate_point in layout.enclosure_gate_positions:
				_assert(not _point_in_any_water_polygon(gate_point, layout.water_polygons), "Enclosure gates should stay out of water.")
				var nearest_ring_distance := INF
				for index in range(layout.enclosure_points.size()):
					var next_index: int = (index + 1) % layout.enclosure_points.size()
					nearest_ring_distance = minf(
						nearest_ring_distance,
						Geometry2D.get_closest_point_to_segment(gate_point, layout.enclosure_points[index], layout.enclosure_points[next_index]).distance_to(gate_point)
				)
				_assert(nearest_ring_distance < 22.0, "Enclosure gates should stay attached to the enclosure ring.")
			for watergate_point in layout.enclosure_watergate_positions:
				_assert(not _point_in_any_water_polygon(watergate_point, layout.water_polygons), "Enclosure watergates should stay out of water.")
				var nearest_watergate_ring_distance := INF
				for index in range(layout.enclosure_points.size()):
					var next_index: int = (index + 1) % layout.enclosure_points.size()
					nearest_watergate_ring_distance = minf(
						nearest_watergate_ring_distance,
						Geometry2D.get_closest_point_to_segment(watergate_point, layout.enclosure_points[index], layout.enclosure_points[next_index]).distance_to(watergate_point)
					)
				_assert(nearest_watergate_ring_distance < 22.0, "Enclosure watergates should stay attached to the enclosure ring.")
				var nearest_water_distance := INF
				for water_polygon in layout.water_polygons:
					for index in range(water_polygon.size()):
						var next_index: int = (index + 1) % water_polygon.size()
						nearest_water_distance = minf(
							nearest_water_distance,
							Geometry2D.get_closest_point_to_segment(watergate_point, water_polygon[index], water_polygon[next_index]).distance_to(watergate_point)
						)
				_assert(nearest_water_distance < 96.0, "Enclosure watergates should stay close to waterfront access.")
			for watergate_type in layout.enclosure_watergate_types:
				_assert(watergate_type in ["dock_gate", "waterfront_gate"], "Persisted watergate types should stay within supported families.")
			var enclosed_core_count := 0
			for district_layout in layout.get_core_district_layouts():
				if Geometry2D.is_point_in_polygon(district_layout.center_position, ring):
					enclosed_core_count += 1
			_assert(enclosed_core_count >= 3, "Palisade enclosure should contain a meaningful portion of core districts.")

func _check_gate_and_wall_semantics(layout) -> void:
	var gatehouse_count := 0
	var wall_segment_count := 0
	var watergate_count := 0
	var dock_gate_count := 0
	for building_layout in layout.building_layouts:
		if building_layout.building_id.begins_with("gatehouse_"):
			gatehouse_count += 1
			_assert(building_layout.access_node_id >= 0, "Gatehouse landmark should resolve to an access node.")
			var ring_distance := INF
			for index in range(layout.enclosure_points.size()):
				var next_index: int = (index + 1) % layout.enclosure_points.size()
				ring_distance = minf(
					ring_distance,
					Geometry2D.get_closest_point_to_segment(building_layout.position, layout.enclosure_points[index], layout.enclosure_points[next_index]).distance_to(building_layout.position)
				)
			_assert(ring_distance < 28.0, "Gatehouse landmark should stay attached to the enclosure ring.")
		elif building_layout.building_id.begins_with("wall_segment_"):
			wall_segment_count += 1
			_assert(building_layout.access_node_id >= 0, "Wall segment should resolve to a nearby road node.")
			var wall_ring_distance := INF
			for index in range(layout.enclosure_points.size()):
				var next_index: int = (index + 1) % layout.enclosure_points.size()
				wall_ring_distance = minf(
					wall_ring_distance,
					Geometry2D.get_closest_point_to_segment(building_layout.position, layout.enclosure_points[index], layout.enclosure_points[next_index]).distance_to(building_layout.position)
				)
			_assert(wall_ring_distance < 32.0, "Wall segments should stay attached to the enclosure ring.")
		elif building_layout.building_id.begins_with("waterfront_gate_") or building_layout.building_id.begins_with("dock_gate_"):
			watergate_count += 1
			_assert(building_layout.access_node_id >= 0, "Watergate landmark should resolve to an access node.")
			if building_layout.building_id.begins_with("dock_gate_"):
				dock_gate_count += 1

	_assert(gatehouse_count >= 2, "Walled preset should generate at least two gatehouse landmarks.")
	_assert(wall_segment_count >= 2, "Walled preset should generate wall segments near gate approaches.")
	if layout.water_archetype in ["coast", "river_bank", "estuary", "river_crossing", "confluence"] and layout.enclosure_mode == "palisade":
		_assert(watergate_count == layout.enclosure_watergate_positions.size(), "Waterfront enclosures should materialize persisted watergates as landmarks.")
		if layout.water_archetype in ["coast", "estuary"]:
			_assert(dock_gate_count >= 1, "Coastal and estuary enclosures should materialize at least one dock-facing gate.")

func _check_smoothed_roads(layout) -> void:
	var max_points := 0
	for road_path in layout.road_paths:
		max_points = maxi(max_points, road_path.size())
	_assert(max_points >= 6, "Road smoothing should produce richer multi-point arterial polylines.")

func _check_annotation_state_split(layout) -> void:
	var layout_property_names: Array[String] = []
	for property_data in layout.get_property_list():
		layout_property_names.append(String(property_data.get("name", "")))
	_assert("highlighted_district_ids" not in layout_property_names, "Canonical layout resource should not embed annotation state.")
	DistrictManager.setup_default_districts()
	var annotation_state = DistrictManager.get_layout_annotation_state()
	_assert(annotation_state != null, "DistrictManager should expose transient layout annotation state.")
	_assert(annotation_state.highlighted_district_ids.is_empty(), "Fresh annotation state should start empty.")
	_assert(annotation_state.highlighted_landmark_keys.is_empty(), "Fresh annotation state should start without landmark marks.")
	_assert(annotation_state.highlighted_node_ids.is_empty(), "Fresh annotation state should start without probe nodes.")

	var first_district = DistrictManager.get_all_districts()[0]
	DistrictManager.mark_layout_district(first_district.id, "focus")
	DistrictManager.mark_layout_landmark("market", "inspect")
	DistrictManager.set_layout_probe_nodes([0, 1, 2])
	_assert(DistrictManager.get_layout_annotation_state().highlighted_district_ids.size() == 1, "Transient annotation state should accept district marks.")
	_assert(DistrictManager.get_layout_annotation_state().highlighted_landmark_keys.size() == 1, "Transient annotation state should accept landmark marks.")
	_assert(DistrictManager.get_layout_annotation_state().highlighted_node_ids.size() == 3, "Transient annotation state should accept probe nodes.")

	DistrictManager.preview_default_patrol_annotations(first_district.id)
	var patrol_preview_state = DistrictManager.get_layout_annotation_state()
	_assert(first_district.id in patrol_preview_state.highlighted_district_ids, "Patrol preview should mark the hovered district in transient annotation state.")
	_assert(not patrol_preview_state.highlighted_node_ids.is_empty(), "Patrol preview should expose probe nodes in transient annotation state.")

	DistrictManager.setup_default_districts()
	var refreshed_annotation_state = DistrictManager.get_layout_annotation_state()
	_assert(refreshed_annotation_state.highlighted_district_ids.is_empty(), "Reloading the canonical layout should reset transient district marks.")
	_assert(refreshed_annotation_state.highlighted_landmark_keys.is_empty(), "Reloading the canonical layout should reset transient landmark marks.")
	_assert(refreshed_annotation_state.highlighted_node_ids.is_empty(), "Reloading the canonical layout should reset transient probe nodes.")

func _distance_to_polyline(point: Vector2, polyline: PackedVector2Array) -> float:
	if polyline.size() < 2:
		return INF

	var best := INF
	for index in range(polyline.size() - 1):
		var closest := Geometry2D.get_closest_point_to_segment(point, polyline[index], polyline[index + 1])
		best = minf(best, point.distance_to(closest))
	return best

func _ordered_edge_pair_key(from_node_id: int, to_node_id: int) -> String:
	var a := mini(from_node_id, to_node_id)
	var b := maxi(from_node_id, to_node_id)
	return "%d:%d" % [a, b]

func _segment_crosses_water(from_point: Vector2, to_point: Vector2, water_polygons: Array) -> bool:
	if _point_in_any_water_polygon(from_point, water_polygons) or _point_in_any_water_polygon(to_point, water_polygons):
		return true
	for sample_index in range(1, 8):
		var t := float(sample_index) / 8.0
		if _point_in_any_water_polygon(from_point.lerp(to_point, t), water_polygons):
			return true
	return false

func _point_in_any_water_polygon(point: Vector2, water_polygons: Array) -> bool:
	for polygon in water_polygons:
		if polygon.size() >= 3 and Geometry2D.is_point_in_polygon(point, polygon):
			return true
	return false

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
	if a.enclosure_mode != b.enclosure_mode:
		return false
	if a.road_paths.size() != b.road_paths.size():
		return false
	if a.building_layouts.size() != b.building_layouts.size():
		return false
	if a.water_polygons.size() != b.water_polygons.size():
		return false
	if a.enclosure_points.size() != b.enclosure_points.size():
		return false
	if a.enclosure_gate_positions.size() != b.enclosure_gate_positions.size():
		return false
	if a.enclosure_watergate_positions.size() != b.enclosure_watergate_positions.size():
		return false
	if a.enclosure_watergate_types.size() != b.enclosure_watergate_types.size():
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

	for polygon_index in range(a.water_polygons.size()):
		if a.water_polygons[polygon_index].size() != b.water_polygons[polygon_index].size():
			return false
		for point_index in range(a.water_polygons[polygon_index].size()):
			if not a.water_polygons[polygon_index][point_index].is_equal_approx(b.water_polygons[polygon_index][point_index]):
				return false

	for point_index in range(a.enclosure_points.size()):
		if not a.enclosure_points[point_index].is_equal_approx(b.enclosure_points[point_index]):
			return false

	for gate_index in range(a.enclosure_gate_positions.size()):
		if not a.enclosure_gate_positions[gate_index].is_equal_approx(b.enclosure_gate_positions[gate_index]):
			return false

	for watergate_index in range(a.enclosure_watergate_positions.size()):
		if not a.enclosure_watergate_positions[watergate_index].is_equal_approx(b.enclosure_watergate_positions[watergate_index]):
			return false

	for watergate_type_index in range(a.enclosure_watergate_types.size()):
		if a.enclosure_watergate_types[watergate_type_index] != b.enclosure_watergate_types[watergate_type_index]:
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
