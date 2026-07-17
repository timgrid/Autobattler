extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TAB_COUNTS := [4, 2, 3]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[ManagementPanelTabsTest] Verifying tab-controller routing...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)

	var panel: Node = game_world.get_node_or_null("ManagementPanel")
	_assert_condition(panel != null, "GameWorld should contain ManagementPanel.")
	if panel != null:
		_assert_controller_boundaries(panel)
		await _assert_all_tabs_render(panel)
		await _assert_roster_detail_handoff(panel)

	_finish_test("ManagementPanelTabsTest")

func _assert_controller_boundaries(panel: Node) -> void:
	for controller_name in [
		"_roster_squads_controller",
		"_investigations_world_controller",
		"_economy_buildings_controller",
	]:
		var controller: RefCounted = panel.get(controller_name)
		_assert_condition(controller != null, "ManagementPanel should initialize %s." % controller_name)
		if controller != null:
			_assert_condition(controller.has_method("refresh"), "%s should expose tab refresh routing." % controller_name)
	_assert_condition(
		not panel.has_method("_refresh_guards_list"),
		"ManagementPanel shell should not keep roster rendering methods."
	)
	_assert_condition(
		not panel.has_method("_refresh_investigations_list"),
		"ManagementPanel shell should not keep investigation rendering methods."
	)
	_assert_condition(
		not panel.has_method("_refresh_buildings_list"),
		"ManagementPanel shell should not keep city rendering methods."
	)

func _assert_all_tabs_render(panel: Node) -> void:
	var content: VBoxContainer = panel.get("content_container")
	for category in range(TAB_COUNTS.size()):
		for subtab in range(TAB_COUNTS[category]):
			panel.call("_switch_category", category)
			panel.call("_switch_subtab", subtab)
			await get_tree().process_frame
			_assert_condition(
				panel.get("current_category") == category and panel.get("current_subtab") == subtab,
				"ManagementPanel should keep the selected category/subtab."
			)
			_assert_condition(
				content.get_child_count() > 0,
				"Category %d subtab %d should render content." % [category, subtab]
			)

func _assert_roster_detail_handoff(panel: Node) -> void:
	var guards := GuardManager.get_alive_guards()
	_assert_condition(not guards.is_empty(), "Panel test requires an available guard.")
	if guards.is_empty():
		return
	panel.call("show_guard_detail_from_roster", guards[0].id)
	await get_tree().process_frame
	var detail_panel: Control = panel.get("detail_panel")
	_assert_condition(detail_panel.visible, "Roster selection should still open the guard detail modal.")
	_assert_condition(panel.get("current_category") == 0, "Roster selection should return to the guard category.")
	_assert_condition(panel.get("current_subtab") == 0, "Roster selection should return to the guard list.")

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
