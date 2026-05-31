extends Node
## Manages city districts and their state.

const CityLayoutRepositoryScript := preload("res://scripts/utils/city_layout_repository.gd")

var _districts: Dictionary = {}
var _next_id: int = 0
var _current_layout = null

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

func add_district(district: DistrictData) -> void:
	district.id = _districts.size()
	_districts[district.id] = district
	print("[DistrictManager] Added district: %s" % district.district_name)

func setup_default_districts() -> void:
	_districts.clear()
	_next_id = 0
	_current_layout = CityLayoutRepositoryScript.load_or_create_default()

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
		district.patrol_node_ids = district_layout.patrol_node_ids.duplicate()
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

func serialize_all() -> Array:
	var result: Array = []
	for district: DistrictData in _districts.values():
		result.append(district.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_districts.clear()
	_next_id = 0
	_current_layout = CityLayoutRepositoryScript.load_or_create_default()
	for district_dict in data:
		var district := DistrictData.from_dict(district_dict)
		_districts[district.id] = district
		if district.id >= _next_id:
			_next_id = district.id + 1
