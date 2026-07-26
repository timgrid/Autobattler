extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TAB_COUNTS := [4, 2, 3, 2]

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
		await _assert_roster_tools(panel)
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
	var content_panel: Control = panel.get("content_panel")
	var detail_panel: Control = panel.get("detail_panel")
	detail_panel.visible = false
	await get_tree().process_frame
	_assert_condition(content_panel.offset_right == -12.0, "Management content should use the free inspector space when no detail is open.")

	var guards := GuardManager.get_alive_guards()
	_assert_condition(not guards.is_empty(), "Panel test requires an available guard.")
	if guards.is_empty():
		return
	panel.call("show_guard_detail_from_roster", guards[0].id)
	await get_tree().process_frame
	_assert_condition(detail_panel.visible, "Roster selection should still open the guard detail modal.")
	_assert_condition(content_panel.offset_right == -352.0, "Management content should reserve room only while the detail inspector is visible.")
	_assert_condition(
		detail_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"The full-screen detail layout must not block navigation outside the detail card."
	)
	var detail_card := detail_panel.get_node_or_null("DetailCard") as Control
	_assert_condition(detail_card != null, "Detail overlay should provide a dedicated input-owning card.")
	if detail_card != null:
		_assert_condition(
			detail_card.mouse_filter == Control.MOUSE_FILTER_STOP,
			"The visible detail card should retain input ownership for its controls."
		)
	_assert_condition(panel.get("current_category") == 0, "Roster selection should return to the guard category.")
	_assert_condition(panel.get("current_subtab") == 0, "Roster selection should return to the guard list.")

	var squad := SquadManager.create_squad("Handoff Squad")
	panel.call("open", &"garrison", squad.id, &"squad")
	await get_tree().process_frame
	_assert_condition(panel.get("current_category") == 0 and panel.get("current_subtab") == 1, "Squad handoff must open the squad tab even when its numeric ID collides with a guard ID.")
	_assert_condition(panel.get("selected_squad_id") == squad.id, "Squad handoff must open the requested squad detail by kind plus ID.")

	panel.call("open", &"equipment", guards[0].id, &"guard")
	await get_tree().process_frame
	_assert_condition(panel.get("current_category") == 1 and panel.get("current_subtab") == 1, "Equipment handoff must open the equipment subsection.")
	_assert_condition(panel.get("detail_panel").visible, "Equipment handoff must open the selected guard equipment detail.")

func _assert_roster_tools(panel: Node) -> void:
	panel.call("_switch_category", 0)
	panel.call("_switch_subtab", 0)
	await get_tree().process_frame
	var content: VBoxContainer = panel.get("content_container")
	var tools := content.find_child("RosterTools", true, false)
	_assert_condition(tools != null, "Guard roster should expose search, filter, and sort controls.")
	if tools == null:
		return
	_assert_condition(tools.get_node_or_null("GuardSearch") is LineEdit, "Guard roster should provide name search.")
	_assert_condition(tools.get_node_or_null("GuardFilter") is OptionButton, "Guard roster should provide assignment/readiness filters.")
	_assert_condition(tools.get_node_or_null("GuardSort") is OptionButton, "Guard roster should provide stable sorting.")

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
