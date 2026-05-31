extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[DataInvariantsTest] Starting invariant checks...")

	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var districts = DistrictManager.get_all_districts()
	_assert_condition(districts.size() >= 6, "Expected at least 6 districts on fresh boot.")
	var district_names: Dictionary = {}
	for district in districts:
		_assert_condition(not district_names.has(district.district_name), "District names should be unique: %s." % district.district_name)
		district_names[district.district_name] = true
		_assert_condition(district.current_crime_rate >= 0.0 and district.current_crime_rate <= 1.0,
			"District %s crime rate should stay within 0..1." % district.district_name)
		_assert_condition(district.map_size.x > 0.0 and district.map_size.y > 0.0,
			"District %s should have positive map size." % district.district_name)
		_assert_condition(district.waypoints.size() >= 4, "District %s should generate at least 4 waypoints." % district.district_name)
		_assert_condition(district.patrol_node_ids.size() >= 2, "District %s should expose patrol road nodes." % district.district_name)
		_assert_condition(district.primary_entry_node_ids.size() >= 1, "District %s should expose primary entry nodes." % district.district_name)
		_assert_condition(district.secondary_entry_node_ids.size() >= 1, "District %s should expose secondary entry nodes." % district.district_name)
		_assert_condition(district.patrol_hotspot_node_ids.size() >= 2, "District %s should expose patrol hotspots." % district.district_name)

	var buildings = BuildingManager.get_all_buildings()
	_assert_condition(buildings.size() == 20, "Expected 20 default buildings, got %d." % buildings.size())
	for building in buildings:
		_assert_condition(building.upgrade_costs.size() >= 3, "Building %s should expose 3 upgrade cost tiers." % building.building_name)

	var factions = FactionManager.get_all_factions()
	_assert_condition(factions.size() == 4, "Expected 4 default factions, got %d." % factions.size())
	for faction in factions:
		_assert_condition(faction.standing >= 0.0 and faction.standing <= 100.0,
			"Faction %s standing should stay within 0..100." % faction.faction_name)

	var routes = RouteManager.get_all_routes()
	_assert_condition(routes.size() >= 1, "Expected at least one default patrol route.")
	for route in routes:
		_assert_condition(route.waypoints.size() >= 2, "Route %s should have at least 2 waypoints." % route.route_name)
		_assert_condition(route.node_ids.size() >= 2, "Route %s should have at least 2 road nodes." % route.route_name)
		_assert_condition(route.covered_district_ids.size() >= 1, "Route %s should cover at least one district." % route.route_name)

	_assert_condition(GuardManager.get_guard_count() == Constants.STARTING_GUARDS,
		"Expected %d live guards after boot, got %d." % [Constants.STARTING_GUARDS, GuardManager.get_guard_count()])
	_assert_condition(CrimeManager.get_active_crimes().size() > 0, "Fresh boot should create active crimes.")

	_finish_test("DataInvariantsTest")

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
