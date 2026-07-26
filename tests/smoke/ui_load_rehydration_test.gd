extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TEST_SAVE_SLOT := 96

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[UiLoadRehydrationTest] Starting UI load checks...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)

	var fixture := _build_save_fixture()
	if fixture.is_empty():
		SaveManager.delete_save(TEST_SAVE_SLOT)
		_finish_test("UiLoadRehydrationTest")
		return
	_prepare_ui_state(game_world, fixture)
	var snapshot := _snapshot_campaign_state()
	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "UI rehydration fixture should save.")

	_mutate_runtime_state(fixture)
	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "UI rehydration should load through GameManager.")
	await _wait_for_frames(2)

	_assert_condition(GameManager.state == GameManager.GameState.PLANNING, "Loaded UI scenario should return to PLANNING.")
	_assert_condition(TimeManager.is_paused, "Loaded UI scenario should keep time paused.")
	_assert_campaign_state(snapshot)
	_assert_map_rehydrated(game_world, snapshot)
	_assert_hud_and_roster_rehydrated(game_world, snapshot)
	_assert_map_first_ui_rehydrated(game_world)
	await _assert_day_report_snapshot(game_world)
	await _assert_new_campaign_clears_transient_ui(game_world)

	SaveManager.delete_save(TEST_SAVE_SLOT)
	_finish_test("UiLoadRehydrationTest")

func _build_save_fixture() -> Dictionary:
	var routes := RouteManager.get_all_routes()
	var districts := DistrictManager.get_all_districts()
	_assert_condition(not routes.is_empty() and not districts.is_empty(), "UI fixture requires a route and district.")
	if routes.is_empty() or districts.is_empty():
		return {}

	var patrol := _create_squad_with_guards("UI Patrol", 0)
	var investigators := _create_squad_with_guards("UI Investigators", Constants.MIN_SQUAD_SIZE)
	if patrol == null or investigators == null:
		return {}
	_assert_condition(SquadManager.assign_patrol(patrol.id, routes[0].id), "UI fixture should assign a patrol.")

	var district: DistrictData = districts[0]
	var location := district.waypoints[0] if not district.waypoints.is_empty() else district.get_center()
	var crime := CrimeEvent.new()
	crime.crime_type = CrimeEvent.CrimeType.THEFT
	crime.severity = CrimeEvent.Severity.MINOR
	crime.district_id = district.id
	crime.location = location
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = TimeManager.current_hour
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1
	CrimeManager.register_crime(crime)
	_assert_condition(CrimeManager.assign_patrol_intercept(crime.id, patrol.id), "UI fixture should dispatch a patrol intercept.")

	var investigation := InvestigationManager.open_investigation("murder", district.district_name, location)
	_assert_condition(investigation != null, "UI fixture should create an investigation.")
	if investigation == null:
		return {}
	_assert_condition(InvestigationManager.assign_squad(investigation.investigation_id, investigators.id), "UI fixture should dispatch investigators.")
	return {
		"patrol_id": patrol.id,
		"investigator_id": investigators.id,
		"guard_id": GuardManager.get_all_guards()[0].id,
	}

func _create_squad_with_guards(squad_name: String, guard_offset: int) -> SquadData:
	var squad := SquadManager.create_squad(squad_name)
	var guards := GuardManager.get_all_guards()
	for index in range(guard_offset, mini(guard_offset + Constants.MIN_SQUAD_SIZE, guards.size())):
		SquadManager.add_member(squad.id, guards[index].id)
	if not squad.can_deploy() or not SquadManager.set_commander(squad.id, squad.member_ids[0]):
		_assert_condition(false, "%s should have enough guards to deploy." % squad_name)
		return null
	return squad

func _prepare_ui_state(game_world: Node, fixture: Dictionary) -> void:
	var hud: Node = game_world.get_node("HUD")
	hud.call("select_entity", &"guard", fixture.guard_id)
	var roster: Node = game_world.get_node("GuardRosterBar")
	roster.set("selected_guard_id", 99999)
	var panel: Node = game_world.get_node("ManagementPanel")
	panel.call("_switch_category", 1)
	panel.set("selected_guard_id", fixture.guard_id)
	panel.set("selected_squad_id", fixture.patrol_id)
	panel.call("_toggle_collapse")
	var detail_panel: Control = panel.get("detail_panel")
	detail_panel.visible = true
	panel.call("open", &"garrison", fixture.guard_id)
	var editor: Node = game_world.get_node("CityMap/RouteEditor")
	editor.call("start_editing")
	var tooltip: Node = game_world.get_node("MapTooltip")
	tooltip.call("show_district_info", DistrictManager.get_all_districts()[0], Vector2(80, 80))
	var modal_host: Node = game_world.get_node("ModalHost")
	modal_host.call("show_confirmation", "Smoke", "Transient UI should close on load.", Callable())

func _snapshot_campaign_state() -> Dictionary:
	return {
		"districts": DistrictManager.get_all_districts().size(),
		"factions": FactionManager.get_all_factions().size(),
		"buildings": BuildingManager.get_all_buildings().size(),
		"guards": GuardManager.get_guard_count(),
		"routes": RouteManager.get_all_routes().size(),
		"crimes": CrimeManager.get_active_crimes().size(),
		"investigations": InvestigationManager.active_investigations.size(),
		"active_squads": SquadManager.get_active_squads().size(),
		"day": TimeManager.current_day,
		"gold": EconomyManager.gold,
	}

func _mutate_runtime_state(fixture: Dictionary) -> void:
	TimeManager.current_day += 7
	EconomyManager.gold = 1
	InvestigationManager.active_investigations.clear()
	var patrol: SquadData = SquadManager.get_squad(fixture.patrol_id)
	if patrol:
		patrol.travel_node_ids.clear()
		patrol.target_crime_id = -1

func _assert_campaign_state(snapshot: Dictionary) -> void:
	_assert_condition(DistrictManager.get_all_districts().size() == snapshot.districts, "UI load must not create extra districts.")
	_assert_condition(FactionManager.get_all_factions().size() == snapshot.factions, "UI load must not create extra factions.")
	_assert_condition(BuildingManager.get_all_buildings().size() == snapshot.buildings, "UI load must not create extra buildings.")
	_assert_condition(GuardManager.get_guard_count() == snapshot.guards, "UI load should restore guards.")
	_assert_condition(RouteManager.get_all_routes().size() == snapshot.routes, "UI load should restore routes.")
	_assert_condition(CrimeManager.get_active_crimes().size() == snapshot.crimes, "UI load should restore active crimes.")
	_assert_condition(InvestigationManager.active_investigations.size() == snapshot.investigations, "UI load should restore investigations.")
	_assert_condition(TimeManager.current_day == snapshot.day, "UI load should restore day.")
	_assert_condition(EconomyManager.gold == snapshot.gold, "UI load should restore gold.")

func _assert_map_rehydrated(game_world: Node, snapshot: Dictionary) -> void:
	var city_map: Node = game_world.get_node("CityMap")
	var roads: Node = city_map.get_node("Districts/GeneratedRoads")
	var patrol_routes: Node = city_map.get_node("PatrolRoutes")
	var crime_markers: Node = city_map.get_node("CrimeMarkers")
	_assert_condition(roads.get_child_count() > 0, "CityMap should rebuild road visuals after load.")
	_assert_condition(patrol_routes.get_child_count() >= snapshot.active_squads, "CityMap should rebuild active squad markers after load.")
	var expected_incident_markers: int = snapshot.crimes + snapshot.investigations
	_assert_condition(crime_markers.get_child_count() == expected_incident_markers, "CityMap should rebuild crime and investigation markers after load.")
	city_map.set("debug_overlay_enabled", true)
	city_map.call("_refresh_debug_overlay")
	var debug_overlay: Node = city_map.get_node("Districts/DebugOverlay")
	_assert_condition(debug_overlay.get_child_count() > 0, "F3 debug overlay should render graph semantics after load.")
	_assert_condition(_node_contains_one_of(debug_overlay, ["E", "B", "T", "X", "M"]), "F3 debug overlay should expose an intersection semantic label.")
	city_map.set("debug_overlay_enabled", false)
	city_map.call("_refresh_debug_overlay")

func _assert_hud_and_roster_rehydrated(game_world: Node, snapshot: Dictionary) -> void:
	var hud: Node = game_world.get_node("HUD")
	var day_label: Label = hud.get("day_label")
	var gold_label: Label = hud.get("gold_label")
	var guard_count_label: Label = hud.get("guard_count_label")
	_assert_condition(day_label.text == TimeManager.get_day_string(), "HUD should show restored day after load.")
	_assert_condition(gold_label.text.ends_with(str(snapshot.gold)), "HUD should show restored gold after load.")
	_assert_condition(guard_count_label.text.ends_with(str(snapshot.guards)), "HUD should show restored guard count after load.")

	var roster: Node = game_world.get_node("GuardRosterBar")
	var guard_cards: Dictionary = roster.get("_guard_cards")
	_assert_condition(guard_cards.size() == snapshot.guards, "Roster should rebuild saved guard cards.")
	_assert_condition(roster.get("selected_guard_id") == -1, "Roster should clear a stale guard selection after load.")

func _assert_map_first_ui_rehydrated(game_world: Node) -> void:
	var hud: Node = game_world.get_node("HUD")
	_assert_condition(hud.get("selected_kind") == &"", "Map-first HUD should clear a stale selection after load.")
	var drawer: Control = hud.get("drawer_panel")
	_assert_condition(not drawer.visible, "Map-first HUD should close the context drawer after load.")
	var panel: Node = game_world.get_node("ManagementPanel")
	var detail_panel: Control = panel.get("detail_panel")
	_assert_condition(not panel.visible, "Management screen should close after load.")
	_assert_condition(not detail_panel.visible, "Management screen should close stale detail content after load.")
	var route_editor: Node = game_world.get_node("CityMap/RouteEditor")
	_assert_condition(not route_editor.call("is_active"), "Load should cancel RouteEditor and return map controls to idle.")
	var tooltip: Node = game_world.get_node("MapTooltip")
	var tooltip_panel: Control = tooltip.get("tooltip_panel")
	_assert_condition(not tooltip_panel.visible, "Load should close a stale map tooltip.")
	var modal_host: Node = game_world.get_node("ModalHost")
	_assert_condition(not modal_host.call("is_open"), "Load should dismiss a blocking confirmation.")
	var flow: Node = hud.get("flow")
	_assert_condition(flow.mode == 0 and not flow.has_blocker(), "Load should leave the UI coordinator in an unblocked MAP mode.")

func _assert_day_report_snapshot(game_world: Node) -> void:
	var day_report: Node = game_world.get_node("DayReport")
	var report := {
		"day": 77,
		"guard_count": 3,
		"total_guard_wages": 42,
		"total_guards_lost": 2,
		"injured_count": 1,
		"damaged_equip_count": 0,
		"total_repair_cost": 0,
		"crime_stats": {"occurred": 4, "resolved": 3, "active": 2, "cold": 1},
		"active_investigations": 0,
		"gangs_known": 0,
		"active_events": 0,
		"gold": 777,
		"income": 18,
		"expenses": 9,
		"daily_balance": 9,
		"avg_morale": 55.0,
		"avg_fatigue": 0.25,
		"overall_reputation": 66.0,
		"reputation_level": "good",
		"districts": [],
	}
	EventBus.day_report_ready.emit(report)
	EconomyManager.gold = 1
	await _wait_for_frames(2)
	_assert_condition(day_report.get("visible"), "DayReport should open when a report is emitted.")
	_assert_condition(_node_contains_text(day_report, "777"), "DayReport should render the report snapshot instead of mutated manager gold.")

func _assert_new_campaign_clears_transient_ui(game_world: Node) -> void:
	var hud: Node = game_world.get_node("HUD")
	var guard: GuardData = GuardManager.get_alive_guards()[0]
	hud.call("select_entity", &"guard", guard.id)
	var panel: Node = game_world.get_node("ManagementPanel")
	panel.call("open", &"garrison", guard.id)
	var editor: Node = game_world.get_node("CityMap/RouteEditor")
	editor.call("start_editing")
	var tooltip: Node = game_world.get_node("MapTooltip")
	tooltip.call("show_district_info", DistrictManager.get_all_districts()[0], Vector2(80, 80))
	var modal_host: Node = game_world.get_node("ModalHost")
	modal_host.call("show_confirmation", "Smoke", "Transient UI should close on new campaign.", Callable())
	GameManager.start_new_game()
	await _wait_for_frames(2)
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING and TimeManager.is_paused, "New campaign should return to paused planning.")
	_assert_condition(hud.get("selected_kind") == &"", "New campaign should clear map-first selection.")
	_assert_condition(not panel.visible, "New campaign should close ManagementScreen.")
	_assert_condition(not editor.call("is_active"), "New campaign should cancel RouteEditor.")
	_assert_condition(not (tooltip.get("tooltip_panel") as Control).visible, "New campaign should hide map tooltip.")
	_assert_condition(not modal_host.call("is_open"), "New campaign should dismiss confirmation UI.")
	_assert_condition(not (game_world.get_node("DayReport") as CanvasLayer).visible, "New campaign should dismiss an open day report.")

func _node_contains_text(node: Node, expected_text: String) -> bool:
	if node is Label and (node as Label).text.contains(expected_text):
		return true
	for child in node.get_children():
		if _node_contains_text(child, expected_text):
			return true
	return false

func _node_contains_one_of(node: Node, expected_texts: Array[String]) -> bool:
	if node is Label and (node as Label).text in expected_texts:
		return true
	for child in node.get_children():
		if _node_contains_one_of(child, expected_texts):
			return true
	return false

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
