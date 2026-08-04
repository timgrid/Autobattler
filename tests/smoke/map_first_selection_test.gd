extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[MapFirstSelectionTest] Verifying ID-based context selection...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)

	var hud: Node = game_world.get_node("HUD")
	var city_map: Node = game_world.get_node("CityMap")
	var crimes := CrimeManager.get_active_crimes()
	var districts := DistrictManager.get_all_districts()
	var routes := RouteManager.get_all_routes()
	var guards := GuardManager.get_alive_guards()
	_assert_condition(not crimes.is_empty() and not districts.is_empty() and not routes.is_empty() and not guards.is_empty(), "Selection fixture requires default campaign data.")
	if crimes.is_empty() or districts.is_empty() or routes.is_empty() or guards.is_empty():
		_finish_test("MapFirstSelectionTest")
		return
	_assert_map_layer_controls(hud, city_map)
	await _assert_guard_dock_equipment_access(game_world, hud, guards[0])

	await _assert_empty_squad_assignment(hud, guards[0])
	var squad := SquadManager.create_squad("Selection Squad")
	for guard_index in range(mini(Constants.MIN_SQUAD_SIZE, guards.size())):
		SquadManager.add_member(squad.id, guards[guard_index].id)
	var investigation := InvestigationManager.open_investigation("murder", districts[0].district_name, districts[0].get_center())
	var building_key := _get_building_key()

	for selection in [
		{ "kind": &"crime", "id": crimes[0].id },
		{ "kind": &"investigation", "id": investigation.investigation_id },
		{ "kind": &"district", "id": districts[0].id },
		{ "kind": &"building", "id": building_key },
		{ "kind": &"guard", "id": guards[0].id },
		{ "kind": &"squad", "id": squad.id },
		{ "kind": &"route", "id": routes[0].id },
	]:
		hud.call("select_entity", selection.kind, selection.id)
		await get_tree().process_frame
		var drawer: Control = hud.get("drawer_panel")
		_assert_condition(drawer.visible, "Drawer should open for %s." % selection.kind)
		_assert_condition(hud.get("selected_kind") == selection.kind, "HUD should keep only selected %s kind." % selection.kind)
		_assert_condition(city_map.get("_selected_kind") == selection.kind, "CityMap should mirror selected %s by ID for visual emphasis." % selection.kind)
	hud.call("select_entity", &"building", building_key)
	await get_tree().process_frame
	var building_drawer: VBoxContainer = hud.get("drawer_content")
	var building_layout = hud.call("_find_building_layout", building_key)
	var building: BuildingData = BuildingManager.get_building(building_layout.building_id) if building_layout else null
	if building and building.can_upgrade():
		var upgrade_button := building_drawer.find_child("UpgradeBuilding", true, false) as Button
		_assert_condition(upgrade_button != null, "Upgradeable building context should expose its primary action without forcing a management-screen detour.")
		if upgrade_button:
			_assert_condition(upgrade_button.disabled == not EconomyManager.can_afford(building.get_upgrade_cost()), "Building action should explain affordability through its enabled state.")
	hud.call("select_entity", &"guard", guards[0].id)
	await get_tree().process_frame
	var guard_drawer: VBoxContainer = hud.get("drawer_content")
	for slot_name in ["weapon", "armor", "accessory"]:
		_assert_condition(guard_drawer.find_child("EquipmentSlot_%s" % slot_name, true, false) != null, "Guard context must expose clickable %s equipment." % slot_name)

	await _assert_guard_assignment_drag(hud, guards[0], squad)
	await _assert_squad_order_drag(hud, guards, routes[0])

	hud.call("clear_selection")
	await get_tree().process_frame
	_assert_condition(not (hud.get("drawer_panel") as Control).visible, "Drawer should close after selection clear.")
	_assert_condition(city_map.get("_selected_kind") == &"", "CityMap should clear transient visual selection with the drawer.")
	_assert_map_label_visibility(game_world, city_map, districts[0])
	await _assert_recruitment_dock(game_world, hud)
	await _assert_level_up_deferral(hud, guards[0])
	_finish_test("MapFirstSelectionTest")

func _assert_map_layer_controls(hud: Node, city_map: Node) -> void:
	var panel := hud.get_node_or_null("MapLayers") as Control
	_assert_condition(panel != null, "Map shell should expose compact semantic layer controls.")
	if panel == null:
		return
	var crimes_button := panel.get_node_or_null("Row/Crimes") as Button
	_assert_condition(crimes_button != null, "Map layers should independently control active crimes.")
	if crimes_button:
		crimes_button.set_pressed_no_signal(false)
		crimes_button.toggled.emit(false)
		_assert_condition(not city_map.call("is_layer_visible", &"crimes"), "Crime layer toggle must update CityMap state.")
		for marker: Sprite2D in city_map.get("_crime_markers_map").values():
			_assert_condition(not marker.visible, "Hidden crime layer must hide existing crime markers.")
		crimes_button.set_pressed_no_signal(true)
		crimes_button.toggled.emit(true)
	_assert_condition(city_map.has_method("set_layer_visibility"), "CityMap should expose stable layer visibility controls.")
	hud.call("_on_route_editing_state_changed", true)
	_assert_condition(not panel.visible, "Map layer controls should yield the workspace to route editing.")
	hud.call("_on_route_editing_state_changed", false)
	_assert_condition(panel.visible, "Map layer controls should return after route editing.")

func _assert_empty_squad_assignment(hud: Node, guard: GuardData) -> void:
	hud.call("_set_dock_mode", &"squads")
	await _wait_for_frames(2)
	var cards: HBoxContainer = hud.get("dock_cards")
	_assert_condition(cards.get_node_or_null("CreateSquadCard") != null, "The empty squad dock must expose a persistent create action.")
	hud.call("_on_guard_drag_started", guard.id)
	await get_tree().process_frame
	var drawer_content: VBoxContainer = hud.get("drawer_content")
	var create_target: Control = drawer_content.find_child("CreateSquadDropTarget", true, false) as Control
	_assert_condition(create_target != null, "Dragging with no squads must expose a create-and-assign drop target.")
	if create_target:
		var payload := {"kind": &"guard_assignment", "guard_id": guard.id}
		_assert_condition(create_target.call("_can_drop_data", Vector2.ZERO, payload), "Create squad target must accept an eligible guard.")
		create_target.call("_drop_data", Vector2.ZERO, payload)
		await _wait_for_frames(2)
		var created_squad: SquadData = SquadManager.get_squad(guard.squad_id)
		_assert_condition(created_squad != null and guard.id in created_squad.member_ids, "Create target must create one squad and assign the dropped guard.")
		if created_squad:
			SquadManager.disband_squad(created_squad.id)
	await _wait_for_frames(2)
	cards = hud.get("dock_cards")
	var create_button := cards.get_node_or_null("CreateSquadCard") as Button
	_assert_condition(create_button != null, "Squad creation action should remain available after assignment cleanup.")
	if create_button:
		var squad_count_before := SquadManager.get_all_squads().size()
		# Emit through the real Button signal: the source Control is locked for the
		# duration of this callback, so dock rebuilding must be deferred.
		create_button.pressed.emit()
		await _wait_for_frames(2)
		var created_squads := SquadManager.get_all_squads()
		_assert_condition(created_squads.size() == squad_count_before + 1, "Create squad button should complete while its source card remains locked by signal emission.")
		if created_squads.size() > squad_count_before:
			SquadManager.disband_squad(created_squads[-1].id)
	await _wait_for_frames(2)

func _assert_recruitment_dock(game_world: Node, hud: Node) -> void:
	hud.call("_set_dock_mode", &"guards")
	await get_tree().process_frame
	var cards: HBoxContainer = hud.get("dock_cards")
	_assert_condition(cards.get_node_or_null("RecruitGuardCard") != null, "Guard dock should end with a visible recruit card.")
	var assigned_guard: GuardData = null
	var free_guard: GuardData = null
	for guard: GuardData in GuardManager.get_alive_guards():
		if guard.squad_id >= 0 and assigned_guard == null:
			assigned_guard = guard
		elif guard.squad_id < 0 and free_guard == null:
			free_guard = guard
	var assigned_card: Control = cards.get_node_or_null("GuardCard_%d" % assigned_guard.id) as Control if assigned_guard else null
	var free_card: Control = cards.get_node_or_null("GuardCard_%d" % free_guard.id) as Control if free_guard else null
	var assigned_icon: TextureRect = assigned_card.find_child("AssignmentStatusIcon", true, false) as TextureRect if assigned_card else null
	var free_icon: TextureRect = free_card.find_child("AssignmentStatusIcon", true, false) as TextureRect if free_card else null
	var health_bar: ProgressBar = assigned_card.find_child("HealthBar", true, false) as ProgressBar if assigned_card else null
	_assert_condition(assigned_icon != null and free_icon != null, "Guard cards should expose a visible SVG status icon.")
	_assert_condition(health_bar != null and not health_bar.show_percentage, "Guard cards should expose HP as a horizontal progress bar.")
	if assigned_icon and free_icon:
		_assert_condition(assigned_icon.texture != free_icon.texture, "Assigned and free guards should use different status icons.")
	hud.call("_show_recruitment")
	await get_tree().process_frame
	var modal: Control = hud.get("_modal")
	_assert_condition(modal != null, "Recruit card should open the recruitment window.")
	if modal == null:
		return
	var candidates_box := modal.get_node_or_null("Panel/Content/CandidatesScroll/RecruitCandidates") as VBoxContainer
	_assert_condition(candidates_box != null and candidates_box.get_child_count() > 0, "Recruitment window should render available candidates.")
	var management: Node = game_world.get_node("ManagementPanel")
	var candidates: Array = management.call("get_recruitment_candidates")
	var guard_count_before := GuardManager.get_guard_count()
	if not candidates.is_empty():
		hud.call("_hire_recruitment_candidate", candidates[0])
		await get_tree().process_frame
		_assert_condition(GuardManager.get_guard_count() == guard_count_before + 1, "Hiring from the dock should add the selected recruit to the garrison.")
	hud.call("_close_modal")

func _assert_guard_dock_equipment_access(game_world: Node, hud: Node, guard: GuardData) -> void:
	hud.call("_set_dock_mode", &"guards")
	await _wait_for_frames(2)
	var cards: HBoxContainer = hud.get("dock_cards")
	var card := cards.get_node_or_null("GuardCard_%d" % guard.id) as Button
	_assert_condition(card != null, "Guard dock should expose the selected guard card.")
	if card == null:
		return
	card.pressed.emit()
	await _wait_for_frames(2)
	_assert_condition(
		hud.get("selected_kind") == &"guard" and int(hud.get("selected_id")) == guard.id,
		"Clicking a guard portrait card should open its ID-based context."
	)
	var drawer_content: VBoxContainer = hud.get("drawer_content")
	_assert_condition(
		drawer_content.find_child("EquipmentSlot_weapon", true, false) != null,
		"Guard portrait context should retain the equipment-slot path."
	)

	card = cards.get_node_or_null("GuardCard_%d" % guard.id) as Button
	var equipment_button := card.find_child("EquipmentQuickAction", true, false) as Button if card else null
	_assert_condition(equipment_button != null, "Every guard portrait card should expose an explicit equipment quick action.")
	if equipment_button == null:
		return
	equipment_button.pressed.emit()
	await _wait_for_frames(2)
	var management: CanvasLayer = game_world.get_node("ManagementPanel") as CanvasLayer
	_assert_condition(management.visible, "Guard dock equipment action should open ManagementScreen.")
	_assert_condition(
		management.get("current_category") == 1 and management.get("current_subtab") == 1,
		"Guard dock equipment action should open the equipment subsection."
	)
	_assert_condition(
		(management.get("detail_panel") as Control).visible,
		"Guard dock equipment action should open the selected guard's equipment detail."
	)
	management.call("close")
	await get_tree().process_frame

func _assert_guard_assignment_drag(hud: Node, guard: GuardData, source_squad: SquadData) -> void:
	var target_squad := SquadManager.create_squad("Drag Target")
	source_squad.commander_id = guard.id
	_assert_condition(SquadManager.can_move_guard_to_squad(guard.id, target_squad.id), "An idle guard should be transferable into an idle squad with space.")
	_assert_condition(SquadManager.move_guard_to_squad(guard.id, target_squad.id), "Guard transfer should complete atomically.")
	_assert_condition(guard.squad_id == target_squad.id and guard.id in target_squad.member_ids, "Target squad should own the transferred guard.")
	_assert_condition(guard.id not in source_squad.member_ids and source_squad.commander_id == -1, "Transfer should remove the guard from the source and clear only its commander role.")
	_assert_condition(SquadManager.can_move_guard_to_reserve(guard.id), "An idle squad member should be eligible for reserve.")
	_assert_condition(SquadManager.move_guard_to_reserve(guard.id), "Moving a guard to reserve should succeed.")
	_assert_condition(guard.squad_id == -1 and guard.id not in target_squad.member_ids, "Reserve move should leave no stale squad membership.")
	target_squad.current_status = SquadData.SquadStatus.ON_DUTY
	_assert_condition(not SquadManager.can_move_guard_to_squad(guard.id, target_squad.id), "A squad on duty must not accept drag assignments.")
	target_squad.current_status = SquadData.SquadStatus.IDLE

	var preserved_kind: StringName = hud.get("selected_kind")
	var preserved_id: Variant = hud.get("selected_id")
	hud.call("_set_dock_mode", &"guards")
	await _wait_for_frames(2)
	var cards: HBoxContainer = hud.get("dock_cards")
	var source_card: Control = cards.get_node_or_null("GuardCard_%d" % guard.id) as Control
	_assert_condition(source_card != null, "Pointer drag requires a visible guard card source.")
	if source_card == null:
		return
	await _begin_gui_drag(source_card, guard.id)
	var drawer_content: VBoxContainer = hud.get("drawer_content")
	var targets: Node = drawer_content.find_child("GuardAssignmentTargets", true, false)
	_assert_condition(targets != null, "Starting a guard drag should replace the drawer with assignment targets.")
	if targets:
		var drop_target: Control = targets.get_node_or_null("SquadDropTarget_%d" % target_squad.id) as Control
		_assert_condition(drop_target != null, "Assignment drawer should expose every squad as a drop target.")
		if drop_target:
			var payload := {"kind": &"guard_assignment", "guard_id": guard.id}
			_assert_condition(get_viewport().gui_is_dragging(), "Godot GUI must keep the forced assignment drag active.")
			_assert_condition(drop_target.call("_can_drop_data", Vector2.ZERO, payload), "Idle squad target should accept the active guard payload.")
			drop_target.call("_drop_data", Vector2.ZERO, payload)
			await _finish_gui_drag()
			_assert_condition(guard.squad_id == target_squad.id and target_squad.get_size() == 1, "Successful drag target drop must update the squad membership instead of only its notification.")
	await get_tree().process_frame
	_assert_condition(hud.get("selected_kind") == preserved_kind and hud.get("selected_id") == preserved_id, "Ending a drag should restore the prior map selection by ID.")
	_assert_condition((hud.get("drawer_panel") as Control).visible, "Ending a drag should restore the prior context drawer.")
	var cancel_source := cards.get_node_or_null("GuardCard_%d" % guard.id) as Control
	_assert_condition(cancel_source != null, "Dock should rebuild the guard source after a completed drag.")
	if cancel_source:
		await _begin_gui_drag(cancel_source, guard.id)
		hud.call("_cancel_guard_assignment_drag")
		await _wait_for_frames(3)
		_assert_condition(hud.get("_dragging_guard_id") == -1, "Cancelling a GUI drag should finish after the source Control unlocks.")

func _assert_squad_order_drag(hud: Node, guards: Array[GuardData], route: PatrolRoute) -> void:
	if guards.size() < Constants.MIN_SQUAD_SIZE + 2:
		_assert_condition(false, "Squad order fixture requires enough reserve guards.")
		return
	var order_squad := SquadManager.create_squad("Order Drag Squad")
	for index in range(Constants.MIN_SQUAD_SIZE):
		SquadManager.add_member(order_squad.id, guards[guards.size() - 1 - index].id)
	_assert_condition(order_squad.can_deploy(), "Squad order source must be deployable.")
	hud.call("_set_dock_mode", &"squads")
	await _wait_for_frames(2)
	var cards: HBoxContainer = hud.get("dock_cards")
	var source_card: Control = cards.get_node_or_null("SquadCard_%d" % order_squad.id) as Control
	_assert_condition(source_card != null, "Squad dock must expose a draggable card for the ready squad.")
	if source_card == null:
		return
	source_card.emit_signal("order_drag_started", order_squad.id)
	await _wait_for_frames(2)
	var preview := Label.new()
	preview.text = "Отряд"
	source_card.force_drag({"kind": &"squad_order", "squad_id": order_squad.id}, preview)
	await get_tree().process_frame
	var drawer_content: VBoxContainer = hud.get("drawer_content")
	var targets: Node = drawer_content.find_child("SquadOrderTargets", true, false)
	_assert_condition(targets != null, "Squad drag must expose crime, investigation, and route targets.")
	if targets:
		var route_target: Control = targets.get_node_or_null("RouteDropTarget_%d" % route.id) as Control
		_assert_condition(route_target != null, "Squad order drawer must expose the patrol route.")
		if route_target:
			var payload := {"kind": &"squad_order", "squad_id": order_squad.id}
			_assert_condition(route_target.call("_can_drop_data", Vector2.ZERO, payload), "Ready squad must be accepted by the route target.")
			route_target.call("_drop_data", Vector2.ZERO, payload)
			await _finish_gui_drag()
			_assert_condition(order_squad.current_status == SquadData.SquadStatus.ON_DUTY and order_squad.patrol_route_id == route.id, "Route drop must dispatch the squad onto patrol.")
	SquadManager.disband_squad(order_squad.id)
	await _wait_for_frames(2)

func _begin_gui_drag(source: Control, guard_id: int) -> void:
	# Headless Windows does not synthesize the native drag threshold reliably.
	# `force_drag` still exercises Godot's real GUI target routing and lifecycle.
	source.emit_signal("assignment_drag_started", guard_id)
	await _wait_for_frames(2)
	var preview := Label.new()
	preview.text = "Стражник"
	source.force_drag({"kind": &"guard_assignment", "guard_id": guard_id}, preview)
	await get_tree().process_frame

func _finish_gui_drag() -> void:
	var finish := Vector2.ZERO
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = finish
	release.global_position = finish
	Input.parse_input_event(release)
	await _wait_for_frames(3)

func _assert_level_up_deferral(hud: Node, guard: GuardData) -> void:
	var skills_before: Dictionary = guard.skills.duplicate(true)
	guard.skill_points = 1
	EventBus.guard_leveled_up.emit(guard)
	await get_tree().process_frame
	var overlay: Control = hud.get("_level_up_overlay")
	_assert_condition(overlay != null, "Level-up queue should open a presentation overlay.")
	if overlay == null:
		return
	var popup: LevelUpPopup = null
	for child in overlay.get_children():
		if child is LevelUpPopup:
			popup = child
			break
	if popup and popup.has_method("_defer_distribution"):
		popup.call("_defer_distribution")
	await get_tree().process_frame
	_assert_condition(guard.skill_points == 1, "Deferring level-up must preserve skill points.")
	_assert_condition(guard.skills == skills_before, "Deferring level-up must restore unconfirmed skill changes.")
	_assert_condition(guard.id in hud.get("_level_up_queue"), "Deferred guard should remain addressable by ID.")
	hud.call("_clear_level_up_queue")
	_assert_condition((hud.get("_level_up_queue") as Array).is_empty(), "Load/new-campaign cleanup should clear level-up IDs.")

func _get_building_key() -> String:
	var layout = DistrictManager.get_current_layout()
	for building_layout in layout.building_layouts:
		if not building_layout.is_landmark:
			continue
		if building_layout.building_id != "":
			return building_layout.building_id
		return "%d:%s:%d:%d" % [building_layout.district_id, building_layout.building_name, roundi(building_layout.position.x), roundi(building_layout.position.y)]
	return ""

func _assert_map_label_visibility(game_world: Node, city_map: Node, district: DistrictData) -> void:
	var camera := game_world.get_node("Camera2D") as Camera2D
	camera.zoom = Vector2(0.8, 0.8)
	city_map.set("_hovered_district_id", -1)
	city_map.call("clear_context_selection")
	city_map.call("_update_label_detail_level")
	var labels: Dictionary = city_map.get("_district_labels")
	var selected_label: Label = labels[district.id]
	_assert_condition(not selected_label.visible, "Secondary district labels should hide at distant zoom without focus.")
	city_map.call("set_context_selection", &"district", district.id)
	_assert_condition(selected_label.visible, "Selected district label should remain visible at distant zoom.")
	city_map.call("clear_context_selection")
	camera.zoom = Vector2(1.2, 1.2)
	city_map.call("_update_label_detail_level")
	_assert_condition(selected_label.visible, "District labels should return at close zoom.")

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
