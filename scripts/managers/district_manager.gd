extends Node
## Manages city districts and their state.

const CityLayoutRepositoryScript := preload("res://scripts/utils/city_layout_repository.gd")
const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")
const CityLayoutAnnotationStateScript := preload("res://scripts/data/city_layout_annotation_state.gd")

var _districts: Dictionary = {}
var _next_id: int = 0
var _current_layout = null
var _layout_annotation_state = CityLayoutAnnotationStateScript.new()

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func get_district(id: int) -> DistrictData:
	return _districts.get(id)

func get_district_by_name(d_name: String) -> DistrictData:
	for district in _districts.values():
		if district.district_name == d_name:
			return district
	return null

func get_district_by_type(district_type: DistrictData.DistrictType) -> DistrictData:
	for district in _districts.values():
		if district.district_type == district_type:
			return district
	return null

func get_all_districts() -> Array[DistrictData]:
	var result: Array[DistrictData] = []
	for district in _districts.values():
		result.append(district)
	return result

func get_current_layout():
	return _current_layout

func get_layout_identity() -> Dictionary:
	if _current_layout == null:
		return {}
	return {
		"generator_version": int(_current_layout.generator_version),
		"seed": int(_current_layout.seed),
		"preset_id": String(_current_layout.preset_id),
		"water_archetype": String(_current_layout.water_archetype),
		"density_profile": String(_current_layout.density_profile),
		"fragment_mode": String(_current_layout.fragment_mode),
		"enclosure_mode": String(_current_layout.enclosure_mode),
	}

func matches_layout_identity(saved_identity: Dictionary) -> bool:
	if saved_identity.is_empty() or _current_layout == null:
		return false
	var current_identity := get_layout_identity()
	for key in current_identity:
		if not saved_identity.has(key) or saved_identity[key] != current_identity[key]:
			return false
	return true

func get_layout_annotation_state():
	return _layout_annotation_state

func clear_layout_annotations() -> void:
	_layout_annotation_state.clear()

func mark_layout_district(district_id: int, note: String = "") -> void:
	_layout_annotation_state.mark_district(district_id, note)

func mark_layout_landmark(landmark_key: String, note: String = "") -> void:
	_layout_annotation_state.mark_landmark(landmark_key, note)

func set_layout_probe_nodes(node_ids: Array[int]) -> void:
	_layout_annotation_state.set_probe_nodes(node_ids)

func preview_default_patrol_annotations(district_id: int) -> void:
	clear_layout_annotations()
	var district: DistrictData = get_district(district_id)
	if district == null:
		return

	mark_layout_district(district.id, "patrol")
	var node_ids: Array[int] = []
	for node_id in district.primary_entry_node_ids:
		if node_id not in node_ids:
			node_ids.append(node_id)
	for node_id in district.patrol_hotspot_node_ids:
		if node_id not in node_ids:
			node_ids.append(node_id)
	for node_id in build_default_patrol_nodes(district):
		if node_id not in node_ids:
			node_ids.append(node_id)
	set_layout_probe_nodes(node_ids)

func add_district(district: DistrictData) -> void:
	district.id = _districts.size()
	_districts[district.id] = district
	print("[DistrictManager] Added district: %s" % district.district_name)

func setup_default_districts() -> void:
	_districts.clear()
	_next_id = 0
	_current_layout = CityLayoutRepositoryScript.load_or_create_default()
	_layout_annotation_state = CityLayoutAnnotationStateScript.new()

	for district_layout in _current_layout.get_core_district_layouts():
		var district := DistrictData.new()
		var bounds: Rect2 = district_layout.get_bounds()
		district.id = district_layout.district_id
		district.district_name = district_layout.district_name
		district.district_type = district_layout.district_type
		district.base_crime_rate = district_layout.base_crime_rate
		district.current_crime_rate = district_layout.current_crime_rate
		district.population = district_layout.population
		district.wealth_level = district_layout.wealth_level
		district.map_position = bounds.position
		district.map_size = bounds.size
		district.boundary_points = district_layout.boundary_points.duplicate()
		district.entry_node_ids = district_layout.entry_node_ids.duplicate()
		district.primary_entry_node_ids = district_layout.primary_entry_node_ids.duplicate()
		district.secondary_entry_node_ids = district_layout.secondary_entry_node_ids.duplicate()
		district.patrol_node_ids = district_layout.patrol_node_ids.duplicate()
		district.patrol_hotspot_node_ids = district_layout.patrol_hotspot_node_ids.duplicate()
		district.waypoints = district_layout.waypoints.duplicate()
		_districts[district.id] = district
		_next_id = maxi(_next_id, district.id + 1)
		print("[DistrictManager] Added district: %s" % district.district_name)

func regenerate_waypoints() -> void:
	for district in _districts.values():
		_generate_waypoints(district)

func _generate_waypoints(district: DistrictData) -> void:
	district.waypoints.clear()
	for _i in range(4):
		district.waypoints.append(district.get_random_point())

func _on_day_started(_day: int) -> void:
	_update_all_districts()

func _update_all_districts() -> void:
	for district: DistrictData in _districts.values():
		var has_patrol: bool = _check_patrol_in_district(district.id)
		district.update_daily(has_patrol)

func _check_patrol_in_district(district_id: int) -> bool:
	for squad: SquadData in SquadManager.get_active_squads():
		if squad.patrol_route_id >= 0:
			var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
			if route and district_id in route.covered_district_ids:
				return true
	return false

func get_total_crime_rate() -> float:
	var total: float = 0.0
	var count: int = 0
	for district: DistrictData in _districts.values():
		total += district.current_crime_rate
		count += 1
	return total / maxf(count, 1)

func boost_patrol_coverage(district_id: int, amount: float) -> void:
	var district: DistrictData = _districts.get(district_id)
	if district:
		district.patrol_coverage = minf(district.patrol_coverage + amount, 1.0)

func get_patrol_preference_profile(district: DistrictData) -> Dictionary:
	if district == null:
		return {
			"arterial_weight": 1.0,
			"street_weight": 1.0,
			"alley_weight": 0.2,
			"hotspot_target": 1,
			"probe_budget": 0,
		}
	return district.get_patrol_preference_profile()

func build_default_patrol_nodes(district: DistrictData) -> Array[int]:
	if district == null:
		return []

	var profile := get_patrol_preference_profile(district)
	var nodes: Array[int] = []

	var primary_entries := _sort_nodes_for_role(district, district.primary_entry_node_ids, profile, "entry")
	var secondary_entries := _sort_nodes_for_role(district, district.secondary_entry_node_ids, profile, "entry")
	var hotspots := _sort_nodes_for_role(district, district.patrol_hotspot_node_ids, profile, "hotspot")
	var patrol_nodes := _sort_nodes_for_role(district, district.patrol_node_ids, profile, "coverage")

	if not primary_entries.is_empty():
		nodes.append(primary_entries[0])
		if primary_entries.size() > 1 and profile["arterial_weight"] >= 1.15 and district.current_crime_rate < 0.65:
			nodes.append(primary_entries[1])
	elif not district.entry_node_ids.is_empty():
		nodes.append(district.entry_node_ids[0])

	var hotspot_target: int = int(profile["hotspot_target"])
	for node_id in hotspots:
		if node_id not in nodes:
			nodes.append(node_id)
		if _count_local_nodes(district, nodes) >= hotspot_target:
			break

	var probe_budget: int = int(profile["probe_budget"])
	if probe_budget > 0:
		var alley_candidates := _collect_probe_candidates(district, secondary_entries + patrol_nodes, profile)
		for node_id in alley_candidates:
			if node_id not in nodes:
				nodes.append(node_id)
				probe_budget -= 1
			if probe_budget <= 0:
				break

	if district.current_crime_rate >= 0.60:
		for node_id in secondary_entries:
			if node_id not in nodes:
				nodes.append(node_id)
				break

	return nodes

func get_patrol_coverage_boost(district_id: int, route: PatrolRoute) -> float:
	var district: DistrictData = get_district(district_id)
	if district == null or route == null:
		return 0.02

	var profile := get_patrol_preference_profile(district)
	var route_node_ids: Array[int] = []
	for node_id in route.node_ids:
		if node_id in district.entry_node_ids or node_id in district.patrol_node_ids:
			if node_id not in route_node_ids:
				route_node_ids.append(node_id)

	if route_node_ids.is_empty():
		return 0.012

	var arterial_hits := 0
	var street_hits := 0
	var alley_hits := 0
	for node_id in route_node_ids:
		match CityNavigationScript.get_node_primary_road_class(_current_layout, node_id):
			"arterial":
				arterial_hits += 1
			"street":
				street_hits += 1
			"alley":
				alley_hits += 1

	var boost := 0.010
	boost += minf(float(arterial_hits), 2.0) * 0.003 * float(profile["arterial_weight"])
	boost += minf(float(street_hits), 3.0) * 0.002 * float(profile["street_weight"])
	boost += minf(float(alley_hits), maxf(float(profile["probe_budget"]), 1.0)) * 0.0025 * float(profile["alley_weight"])
	return clampf(boost, 0.012, 0.040)

func serialize_all() -> Array:
	var result: Array = []
	for district: DistrictData in _districts.values():
		result.append(district.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_districts.clear()
	_next_id = 0
	_current_layout = CityLayoutRepositoryScript.load_or_create_default()
	_layout_annotation_state = CityLayoutAnnotationStateScript.new()
	for district_dict in data:
		var district := DistrictData.from_dict(district_dict)
		_districts[district.id] = district
		if district.id >= _next_id:
			_next_id = district.id + 1

func _sort_nodes_for_role(district: DistrictData, node_ids: Array[int], profile: Dictionary, role: String) -> Array[int]:
	var scored: Array[Dictionary] = []
	for node_id in node_ids:
		if node_id < 0:
			continue
		scored.append({
			"node_id": node_id,
			"score": _score_node_for_role(district, node_id, profile, role),
		})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["score"] > b["score"]
	)

	var result: Array[int] = []
	for entry in scored:
		var node_id: int = entry["node_id"]
		if node_id not in result:
			result.append(node_id)
	return result

func _score_node_for_role(district: DistrictData, node_id: int, profile: Dictionary, role: String) -> float:
	if _current_layout == null:
		return 0.0

	var road_node = _current_layout.get_road_node(node_id)
	if road_node == null:
		return 0.0

	var road_class: String = CityNavigationScript.get_node_primary_road_class(_current_layout, node_id)
	var score := _get_road_class_weight(profile, road_class)
	var degree: int = road_node.connected_edge_ids.size()
	var center_distance: float = road_node.position.distance_to(district.get_center())

	match role:
		"entry":
			score += 0.40 if node_id in district.primary_entry_node_ids else 0.15
			score += minf(float(degree), 4.0) * 0.04
			score += minf(center_distance / 240.0, 0.25)
		"hotspot":
			score += 0.30 if node_id in district.patrol_hotspot_node_ids else 0.12
			score += 0.20 - minf(center_distance / 420.0, 0.20)
			score += minf(float(degree), 3.0) * 0.03
		"coverage":
			score += 0.10
			score += minf(float(degree), 3.0) * 0.02

	return score

func _get_road_class_weight(profile: Dictionary, road_class: String) -> float:
	match road_class:
		"arterial":
			return float(profile["arterial_weight"])
		"street":
			return float(profile["street_weight"])
		"alley":
			return float(profile["alley_weight"])
	return 0.1

func _collect_probe_candidates(district: DistrictData, node_ids: Array[int], profile: Dictionary) -> Array[int]:
	var alley_candidates: Array[int] = []
	var fallback_candidates: Array[int] = []
	for node_id in _sort_nodes_for_role(district, node_ids, profile, "coverage"):
		var road_class: String = CityNavigationScript.get_node_primary_road_class(_current_layout, node_id)
		if road_class == "alley":
			alley_candidates.append(node_id)
		else:
			fallback_candidates.append(node_id)
	alley_candidates.append_array(fallback_candidates)
	return alley_candidates

func _count_local_nodes(district: DistrictData, node_ids: Array[int]) -> int:
	var total := 0
	for node_id in node_ids:
		if node_id in district.patrol_hotspot_node_ids or node_id in district.patrol_node_ids:
			total += 1
	return total
