extends Node
## Manages city districts and their state.

var _districts: Dictionary = {}  # id -> DistrictData
var _next_id: int = 0

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func get_district(id: int) -> DistrictData:
	return _districts.get(id)

func get_district_by_name(d_name: String) -> DistrictData:
	for d in _districts.values():
		if d.district_name == d_name:
			return d
	return null

func get_all_districts() -> Array[DistrictData]:
	var result: Array[DistrictData] = []
	for d in _districts.values():
		result.append(d)
	return result

func add_district(district: DistrictData) -> void:
	district.id = _districts.size()
	_districts[district.id] = district
	print("[DistrictManager] Added district: %s" % district.district_name)

func setup_default_districts() -> void:
	## Create the 4 MVP districts.
	var residential := DistrictData.new()
	residential.district_name = "Жилой квартал"
	residential.district_type = DistrictData.DistrictType.RESIDENTIAL
	residential.base_crime_rate = 0.25
	residential.current_crime_rate = 0.25
	residential.population = 600
	residential.wealth_level = 3
	residential.map_position = Vector2(100, 100)
	residential.map_size = Vector2(300, 250)
	add_district(residential)

	var commercial := DistrictData.new()
	commercial.district_name = "Торговый район"
	commercial.district_type = DistrictData.DistrictType.COMMERCIAL
	commercial.base_crime_rate = 0.35
	commercial.current_crime_rate = 0.35
	commercial.population = 400
	commercial.wealth_level = 4
	commercial.map_position = Vector2(450, 80)
	commercial.map_size = Vector2(250, 300)
	add_district(commercial)

	var slums := DistrictData.new()
	slums.district_name = "Трущобы"
	slums.district_type = DistrictData.DistrictType.SLUMS
	slums.base_crime_rate = 0.6
	slums.current_crime_rate = 0.6
	slums.population = 350
	slums.wealth_level = 1
	slums.map_position = Vector2(200, 400)
	slums.map_size = Vector2(350, 200)
	add_district(slums)

	var port := DistrictData.new()
	port.district_name = "Порт"
	port.district_type = DistrictData.DistrictType.PORT
	port.base_crime_rate = 0.45
	port.current_crime_rate = 0.45
	port.population = 300
	port.wealth_level = 2
	port.map_position = Vector2(500, 350)
	port.map_size = Vector2(250, 250)
	add_district(port)

	var temple := DistrictData.new()
	temple.district_name = "Храмовый квартал"
	temple.district_type = DistrictData.DistrictType.TEMPLE
	temple.base_crime_rate = 0.15
	temple.current_crime_rate = 0.15
	temple.population = 200
	temple.wealth_level = 4
	temple.map_position = Vector2(50, 350)
	temple.map_size = Vector2(200, 200)
	add_district(temple)

	var palace := DistrictData.new()
	palace.district_name = "Дворцовый квартал"
	palace.district_type = DistrictData.DistrictType.PALACE
	palace.base_crime_rate = 0.10
	palace.current_crime_rate = 0.10
	palace.population = 150
	palace.wealth_level = 5
	palace.map_position = Vector2(300, 0)
	palace.map_size = Vector2(200, 150)
	add_district(palace)

	# Generate waypoints for all districts
	for d in _districts.values():
		_generate_waypoints(d)

func _generate_waypoints(district: DistrictData) -> void:
	district.waypoints.clear()
	for i in range(4):
		district.waypoints.append(Vector2(
			district.map_position.x + randf() * district.map_size.x,
			district.map_position.y + randf() * district.map_size.y
		))

func _on_day_started(_day: int) -> void:
	_update_all_districts()

func _update_all_districts() -> void:
	for district: DistrictData in _districts.values():
		var has_patrol: bool = _check_patrol_in_district(district.id)
		district.update_daily(has_patrol)

func _check_patrol_in_district(district_id: int) -> bool:
	## Check if any active squad has a route covering this district.
	for squad: SquadData in SquadManager.get_active_squads():
		if squad.patrol_route_id >= 0:
			var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
			if route and district_id in route.covered_district_ids:
				return true
	return false

func get_total_crime_rate() -> float:
	var total: float = 0.0
	var count: int = 0
	for d: DistrictData in _districts.values():
		total += d.current_crime_rate
		count += 1
	return total / maxf(count, 1)

func boost_patrol_coverage(district_id: int, amount: float) -> void:
	var district: DistrictData = _districts.get(district_id)
	if district:
		district.patrol_coverage = minf(district.patrol_coverage + amount, 1.0)

func serialize_all() -> Array:
	var result: Array = []
	for d: DistrictData in _districts.values():
		result.append(d.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_districts.clear()
	_next_id = 0
	for d in data:
		var dd := DistrictData.from_dict(d)
		_districts[dd.id] = dd
		if dd.id >= _next_id:
			_next_id = dd.id + 1
