extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const VIEWPORT_SIZES := [Vector2i(1024, 576), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1920, 1080)]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[MapFirstLayoutTest] Verifying responsive shell geometry...")
	for viewport_size in VIEWPORT_SIZES:
		var viewport := SubViewport.new()
		viewport.size = viewport_size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var game_world := GAME_WORLD_SCENE.instantiate()
		viewport.add_child(game_world)
		await _wait_for_frames(3)
		var hud: Node = game_world.get_node("HUD")
		await _assert_shell_at_size(hud, viewport_size)
		viewport.queue_free()
		await _wait_for_frames(2)
	_finish_test("MapFirstLayoutTest")

func _assert_shell_at_size(hud: Node, requested_size: Vector2i) -> void:
	var screen_size := hud.get_viewport().get_visible_rect().size
	_assert_condition(Vector2i(screen_size) == requested_size, "Viewport must actually resize to %s instead of only exercising breakpoint math." % requested_size)
	var top := hud.get_node("TopBar") as Control
	var rail := hud.get("rail_panel") as Control
	var drawer := hud.get("drawer_panel") as Control
	var dock := hud.get("dock_panel") as Control
	var last_event := hud.get_node("LastEventBar") as Control
	var controls := [top, rail, drawer, dock, last_event]
	for control in controls:
		_assert_condition(control.size.x >= 0.0 and control.size.y >= 0.0, "%s must not have negative size at %s." % [control.name, requested_size])
		_assert_condition(control.get_global_rect().position.x >= -1.0 and control.get_global_rect().position.y >= -1.0, "%s must stay on-screen at %s." % [control.name, requested_size])
		_assert_condition(control.get_global_rect().end.x <= screen_size.x + 1.0 and control.get_global_rect().end.y <= screen_size.y + 1.0, "%s must not overflow at %s." % [control.name, requested_size])
	_assert_condition(top.position.y + top.size.y <= rail.position.y + 1.0, "Top bar must not overlap map panels at %s." % requested_size)
	_assert_condition(rail.position.y + rail.size.y <= last_event.position.y + 1.0, "Event rail must stay above the last-event strip at %s." % requested_size)
	var expected_dock_height := 96.0 if requested_size.x < 1280 else 112.0
	_assert_condition(is_equal_approx(dock.offset_top, -expected_dock_height), "Dock offset must match its responsive height at %s." % requested_size)
	_assert_condition(is_equal_approx(last_event.offset_top, -(50.0 + expected_dock_height)) and is_equal_approx(last_event.offset_bottom, -expected_dock_height), "Last-event strip offsets must stay directly above dock at %s." % requested_size)
	var row := top.get_child(0).get_child(0) as HBoxContainer
	for child in row.get_children():
		if child is Control and child.visible:
			var child_control := child as Control
			_assert_condition(child_control.position.x >= -1.0 and child_control.position.x + child_control.size.x <= row.size.x + 1.0, "Top-bar item %s must not overflow at %s." % [child.name, requested_size])
	if requested_size.x < 1280:
		_assert_condition(is_equal_approx(rail.size.x, 52.0), "Rail must start collapsed at compact width %s." % requested_size)
		_assert_condition(is_equal_approx(dock.offset_top, -96.0), "Dock must use compact height at %s." % requested_size)
	else:
		_assert_condition(is_equal_approx(rail.size.x, 248.0), "Rail must use wide width at %s." % requested_size)
		_assert_condition(is_equal_approx(dock.offset_top, -112.0), "Dock must use wide height at %s." % requested_size)
	_assert_condition(not drawer.visible, "Drawer must be closed until an entity is selected at %s." % requested_size)
	hud.call("select_entity", &"district", DistrictManager.get_all_districts()[0].id)
	await get_tree().process_frame
	_assert_condition(drawer.visible, "Drawer must be available at %s." % requested_size)
	_assert_condition(drawer.get_global_rect().position.x >= rail.get_global_rect().end.x - 1.0, "Drawer must not overlap event rail at %s." % requested_size)
	hud.call("clear_selection")

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
