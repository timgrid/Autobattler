extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[MapFirstKeyboardTest] Verifying keyboard and confirmation flow...")
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)
	var hud: Node = game_world.get_node("HUD")
	var panel: Node = game_world.get_node("ManagementPanel")
	var host: Node = game_world.get_node("ModalHost")
	var guard: GuardData = GuardManager.get_alive_guards()[0]
	EventBus.notification_requested.emit("Проверка уведомления", "success")
	await get_tree().process_frame
	var notification_stack := hud.get("notification_stack") as VBoxContainer
	_assert_condition(notification_stack != null and notification_stack.get_child_count() >= 1, "Runtime feedback should appear as a non-blocking toast in addition to the journal.")
	if notification_stack and notification_stack.get_child_count() > 0:
		_assert_condition((notification_stack.get_child(0) as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "Toast feedback must never block map input.")

	hud.call("select_entity", &"guard", guard.id)
	hud.call("_unhandled_input", _key_event(KEY_ESCAPE))
	_assert_condition(hud.get("selected_kind") == &"", "Esc should clear context selection.")

	hud.call("_unhandled_input", _key_event(KEY_S, true))
	_assert_condition(hud.get("_modal") != null, "Ctrl+S should open the save slot dialog instead of saving silently.")
	hud.call("_unhandled_input", _key_event(KEY_ESCAPE))
	_assert_condition(hud.get("_modal") == null, "Esc should close the save slot dialog.")

	TimeManager.pause_time()
	hud.call("_unhandled_input", _key_event(KEY_SPACE))
	_assert_condition(not TimeManager.is_paused, "Space should resume paused map simulation.")
	hud.call("_unhandled_input", _key_event(KEY_SPACE))
	_assert_condition(TimeManager.is_paused, "Space should pause map simulation.")

	hud.call("_unhandled_input", _key_event(KEY_M))
	_assert_condition(panel.visible, "M should open ManagementScreen.")
	panel.call("close")
	_assert_condition(not panel.visible, "ManagementScreen close should return to the map.")

	hud.call("_show_save_dialog")
	hud.call("_request_save", 0, true)
	_assert_condition(host.call("is_open"), "Overwriting a save slot must require confirmation.")
	host.call("dismiss")
	hud.call("_close_modal")
	hud.call("_show_load_dialog")
	hud.call("_request_load", 0)
	_assert_condition(host.call("is_open"), "Loading a slot must require confirmation.")
	host.call("dismiss")
	hud.call("_close_modal")

	hud.call("_unhandled_input", _key_event(KEY_F1))
	var help_modal: Control = hud.get("_modal")
	_assert_condition(help_modal != null, "F1 should expose discoverable keyboard and navigation help.")
	if help_modal:
		var help_content := help_modal.find_child("Content", true, false)
		_assert_condition(help_content != null and help_content.get_child_count() >= 9, "Controls help should describe the primary map workflows.")
	hud.call("_unhandled_input", _key_event(KEY_ESCAPE))
	_assert_condition(hud.get("_modal") == null, "Esc should close controls help.")

	TimeManager.pause_time()
	_finish_test("MapFirstKeyboardTest")

func _key_event(keycode: Key, ctrl_pressed: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.ctrl_pressed = ctrl_pressed
	event.pressed = true
	return event

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
