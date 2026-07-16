extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

var _resolved_id := ""
var _resolved_choice := -1

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	EventBus.dilemma_resolved.connect(_on_dilemma_resolved)
	EventBus.dilemma_triggered.emit({
		"id": "smoke_dilemma",
		"title": "Smoke dilemma",
		"description": "Verify popup signal flow.",
		"choices": [
			{"text": "Resolve", "effects": {}},
		],
	})
	await get_tree().process_frame

	var popup = game_world.get_node_or_null("DilemmaPopup")
	_assert_condition(popup != null, "GameWorld should contain DilemmaPopup.")
	if popup:
		_assert_condition(popup.visible, "DilemmaPopup should become visible after dilemma_triggered.")
		popup._on_choice_pressed(0)

	_assert_condition(_resolved_id == "smoke_dilemma", "Dilemma choice should emit its dilemma id.")
	_assert_condition(_resolved_choice == 0, "Dilemma choice should emit its selected index.")
	if popup:
		await _check_random_dilemma_resume(popup)
		await _check_manual_pause_is_preserved(popup)
		await _check_load_dismisses_active_dilemma(popup)
		await _check_story_dilemma_resume(popup)
		await _check_story_state_serialization()

	GameManager.state = GameManager.GameState.PLANNING
	TimeManager.pause_time()
	_finish_test("DilemmaPopupTest")

func _check_random_dilemma_resume(popup: CanvasLayer) -> void:
	GameManager.state = GameManager.GameState.SIMULATING
	TimeManager.resume_time()
	DilemmaManager._trigger_random_dilemma()
	await get_tree().process_frame

	_assert_condition(TimeManager.is_paused, "A random dilemma should pause an active simulation.")
	_assert_condition(popup.visible, "A random dilemma should open DilemmaPopup.")
	popup._on_choice_pressed(0)
	_assert_condition(not TimeManager.is_paused, "Resolving a random dilemma should resume an active simulation.")

func _check_manual_pause_is_preserved(popup: CanvasLayer) -> void:
	GameManager.state = GameManager.GameState.SIMULATING
	TimeManager.pause_time()
	DilemmaManager._trigger_random_dilemma()
	await get_tree().process_frame

	popup._on_choice_pressed(0)
	_assert_condition(TimeManager.is_paused, "Resolving a dilemma must not override a pre-existing manual pause.")

func _check_load_dismisses_active_dilemma(popup: CanvasLayer) -> void:
	GameManager.state = GameManager.GameState.SIMULATING
	TimeManager.resume_time()
	DilemmaManager._trigger_random_dilemma()
	EventBus.game_loaded.emit(97)
	await get_tree().process_frame

	_assert_condition(not popup.visible, "A load should dismiss a queued dilemma popup.")
	_assert_condition(popup.current_dilemma_id.is_empty(), "A load should clear the popup dilemma ID.")
	_assert_condition(DilemmaManager._active_dilemma_id.is_empty(), "A load should clear the manager's active dilemma ID.")
	_assert_condition(TimeManager.is_paused, "A load should not resume time while dismissing a dilemma.")

func _check_story_dilemma_resume(popup: CanvasLayer) -> void:
	var chain: Dictionary = StoryManager._chains[0]
	chain.triggered = true
	chain.current_step = 0
	GameManager.state = GameManager.GameState.SIMULATING
	TimeManager.resume_time()
	StoryManager._trigger_step(chain)
	await get_tree().process_frame

	_assert_condition(TimeManager.is_paused, "A story dilemma should pause an active simulation.")
	_assert_condition(popup.visible, "A story dilemma should open DilemmaPopup.")
	popup._on_choice_pressed(0)
	_assert_condition(not TimeManager.is_paused, "Resolving a story dilemma should resume an active simulation.")
	_assert_condition(chain.current_step == 1, "Resolving a story dilemma should advance its story chain.")

	TimeManager.resume_time()
	StoryManager._trigger_step(chain)
	await get_tree().process_frame
	popup._on_choice_pressed(0)
	_assert_condition(not TimeManager.is_paused, "Resolving a later story step should resume an active simulation.")
	_assert_condition(chain.current_step == 2, "Resolving a later story dilemma should advance its story chain.")
	chain.triggered = false
	chain.current_step = 0

func _check_story_state_serialization() -> void:
	var chain: Dictionary = StoryManager._chains[0]
	chain.triggered = true
	chain.current_step = 2
	StoryManager._completed_ids.append("story_state_smoke")
	var saved_state := StoryManager.serialize_all()

	chain.triggered = false
	chain.current_step = 0
	StoryManager._completed_ids.clear()
	StoryManager.deserialize_all(saved_state)
	_assert_condition(chain.triggered, "Story serialization should restore an active chain.")
	_assert_condition(chain.current_step == 2, "Story serialization should restore the active step.")
	_assert_condition("story_state_smoke" in StoryManager._completed_ids, "Story serialization should restore completed IDs.")

	GameManager.start_new_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_condition(not chain.triggered, "A new campaign should reset active story chains.")
	_assert_condition(chain.current_step == 0, "A new campaign should reset story steps.")
	_assert_condition(StoryManager._completed_ids.is_empty(), "A new campaign should clear completed story IDs.")

func _on_dilemma_resolved(dilemma_id: String, choice_index: int) -> void:
	_resolved_id = dilemma_id
	_resolved_choice = choice_index

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
