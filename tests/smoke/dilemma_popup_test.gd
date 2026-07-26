extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const TEST_SAVE_SLOT := 96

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
	_assert_condition(DilemmaManager.request_dilemma({
		"id": "smoke_dilemma",
		"title": "Smoke dilemma",
		"description": "Verify popup signal flow.",
		"choices": [
			{"text": "Resolve", "effects": {}},
		],
	}), "DilemmaManager should accept a runtime dilemma.")
	await get_tree().process_frame

	var popup = game_world.get_node_or_null("DilemmaPopup")
	var hud: Node = game_world.get_node("HUD")
	_assert_condition(popup != null, "GameWorld should contain DilemmaPopup.")
	if popup:
		_assert_condition(popup.visible, "DilemmaPopup should become visible after dilemma_triggered.")
		_assert_condition(hud.get("flow").has_blocker(), "A visible dilemma should block map-first UI input without taking over its pause policy.")
		popup._on_choice_pressed(0)
		_assert_condition(not hud.get("flow").has_blocker(), "Resolving the final dilemma should release its passive UI blocker.")

	_assert_condition(_resolved_id == "smoke_dilemma", "Dilemma choice should emit its dilemma id.")
	_assert_condition(_resolved_choice == 0, "Dilemma choice should emit its selected index.")
	if popup:
		await _check_random_dilemma_resume(popup)
		await _check_manual_pause_is_preserved(popup)
		await _check_load_dismisses_active_dilemma(popup)
		await _check_story_dilemma_resume(popup)
		await _check_simultaneous_dilemmas_are_queued(popup)
		await _check_story_choice_effects_and_save_load(popup)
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
	var hud: Node = get_tree().root.find_child("HUD", true, false)
	_assert_condition(hud != null and hud.get("flow").has_blocker(), "Dilemma should block map-first actions while preserving manager-owned time control.")
	popup._on_choice_pressed(0)
	_assert_condition(not TimeManager.is_paused, "Resolving a random dilemma should resume an active simulation.")
	_assert_condition(hud != null and not hud.get("flow").has_blocker(), "Closing a dilemma should release the map-first passive blocker.")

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

func _check_simultaneous_dilemmas_are_queued(popup: CanvasLayer) -> void:
	var chain: Dictionary = StoryManager._chains[0]
	chain.triggered = true
	chain.current_step = 0
	GameManager.state = GameManager.GameState.SIMULATING
	TimeManager.resume_time()

	DilemmaManager._trigger_random_dilemma()
	var random_dilemma_id := DilemmaManager._active_dilemma_id
	StoryManager._trigger_step(chain)
	await _wait_for_frames(2)

	_assert_condition(not random_dilemma_id.is_empty(), "Random dilemma should become the active queue item.")
	_assert_condition(DilemmaManager._queued_dilemmas.size() == 1, "Story dilemma should queue behind the active random dilemma.")
	_assert_condition(popup.visible and popup.current_dilemma_id == random_dilemma_id, "The first queued dilemma should stay visible until resolved.")
	popup._on_choice_pressed(0)
	await _wait_for_frames(2)

	var story_dilemma_id := "%s_step_%d" % [chain.id, 0]
	_assert_condition(TimeManager.is_paused, "Time should stay paused while a queued dilemma is presented.")
	_assert_condition(popup.visible and popup.current_dilemma_id == story_dilemma_id, "The queued story dilemma should be shown after the random dilemma resolves.")
	popup._on_choice_pressed(0)

	_assert_condition(not TimeManager.is_paused, "Resolving the final queued dilemma should resume the active simulation.")
	_assert_condition(chain.current_step == 1, "Queued story dilemma should still advance its story chain.")
	_assert_condition(DilemmaManager._active_dilemma_id.is_empty() and DilemmaManager._queued_dilemmas.is_empty(), "Dilemma queue should drain after both choices resolve.")
	chain.triggered = false
	chain.current_step = 0

func _check_story_choice_effects_and_save_load(popup: CanvasLayer) -> void:
	var test_chain := {
		"id": "narrative_effects_smoke",
		"title": "Narrative effects smoke",
		"min_day": 1,
		"triggered": true,
		"current_step": 0,
		"steps": [
			{
				"title": "Visible choice",
				"description": "This choice verifies player-visible narrative effects.",
				"choices": [
					{
						"text": "Apply every effect",
						"effects": {"gold": 25, "council": 4, "reputation": 3, "morale": 2, "gang_intel": 2},
					},
				],
			},
			{
				"title": "Follow-up",
				"description": "Saved story state should resume here.",
				"choices": [{"text": "Continue", "effects": {}}],
			},
		],
	}
	StoryManager._chains.append(test_chain)

	var council := FactionManager.get_faction("council")
	var guards := GuardManager.get_alive_guards()
	_assert_condition(council != null and not guards.is_empty(), "Narrative effects test requires Council and a guard.")
	_assert_condition(not GangManager.gangs.is_empty(), "Narrative effects test requires a gang.")
	if council == null or guards.is_empty() or GangManager.gangs.is_empty():
		StoryManager._chains.erase(test_chain)
		return

	var gang: GangData = GangManager.gangs[0]
	gang.status = GangData.GangStatus.KNOWN
	gang.intel_level = 0
	var guard: GuardData = guards[0]
	guard.morale = 50.0
	EconomyManager.gold = 100
	var gold_before := EconomyManager.gold
	var council_before := council.standing
	var reputation_before := ReputationManager.overall_reputation
	var morale_before := guard.morale
	var intel_before := gang.intel_level
	var expected_council := council_before + 4.0 + 3.0 * 0.3

	var active_event := RandomEvent.new()
	active_event.id = "narrative_effects_event"
	active_event.title = "Narrative effects event"
	active_event.duration_days = 2
	active_event.days_active = 1
	active_event.effect_morale = 1.0
	EventManager.active_events.clear()
	EventManager.active_events.append(active_event)

	GameManager.state = GameManager.GameState.SIMULATING
	TimeManager.resume_time()
	StoryManager._trigger_step(test_chain)
	await _wait_for_frames(2)
	_assert_condition(popup.visible, "Story choice should open DilemmaPopup.")
	_assert_visible_story_choice(popup, test_chain)
	popup._on_choice_pressed(0)
	await get_tree().process_frame

	_assert_condition(EconomyManager.gold == gold_before + 25, "Story choice should apply its gold effect.")
	_assert_condition(is_equal_approx(council.standing, expected_council), "Story choice should apply its faction effect and reputation side effect.")
	_assert_condition(is_equal_approx(ReputationManager.overall_reputation, reputation_before + 3.0), "Story choice should apply its reputation effect.")
	_assert_condition(is_equal_approx(guard.morale, morale_before + 2.0), "Story choice should apply its morale effect.")
	_assert_condition(gang.intel_level == intel_before + 2, "Story choice should apply its gang intelligence effect.")
	_assert_condition(test_chain.triggered and test_chain.current_step == 1, "Story choice should retain the next story step.")

	_assert_condition(SaveManager.save_game(TEST_SAVE_SLOT), "Narrative state should save successfully.")
	EconomyManager.gold = 1
	council.standing = 1.0
	ReputationManager.overall_reputation = 1.0
	gang.intel_level = 0
	test_chain.triggered = false
	test_chain.current_step = 0
	EventManager.active_events.clear()

	_assert_condition(GameManager.load_saved_game(TEST_SAVE_SLOT), "Narrative state should load through GameManager.")
	await _wait_for_frames(2)
	var restored_council := FactionManager.get_faction("council")
	var restored_guard: GuardData = GuardManager.get_guard(guard.id)
	var restored_gang := GangManager.get_gang(gang.gang_id)
	_assert_condition(GameManager.state == GameManager.GameState.PLANNING and TimeManager.is_paused, "Narrative load should return to paused planning.")
	_assert_condition(EconomyManager.gold == gold_before + 25, "Narrative load should restore gold.")
	_assert_condition(restored_council != null and is_equal_approx(restored_council.standing, expected_council), "Narrative load should restore faction state.")
	_assert_condition(is_equal_approx(ReputationManager.overall_reputation, reputation_before + 3.0), "Narrative load should restore reputation.")
	_assert_condition(restored_guard != null and is_equal_approx(restored_guard.morale, morale_before + 2.0), "Narrative load should restore guard morale.")
	_assert_condition(restored_gang != null and restored_gang.intel_level == intel_before + 2, "Narrative load should restore gang intelligence.")
	_assert_condition(EventManager.has_active_event("narrative_effects_event"), "Narrative load should restore active events.")
	_assert_condition(test_chain.triggered and test_chain.current_step == 1, "Narrative load should restore the next story step.")
	_assert_condition(not popup.visible and popup.current_dilemma_id.is_empty(), "Narrative load should not restore a stale popup.")

	GameManager.run_full_day()
	_assert_condition(GameManager.state == GameManager.GameState.DAY_REPORT and TimeManager.is_paused, "Narrative state should not block the day loop after load.")
	GameManager.proceed_to_planning()
	SaveManager.delete_save(TEST_SAVE_SLOT)
	EventManager.active_events.clear()
	StoryManager._chains.erase(test_chain)

func _assert_visible_story_choice(popup: CanvasLayer, chain: Dictionary) -> void:
	_assert_condition(popup.content.get_child_count() >= 6, "DilemmaPopup should build title, description, and choice controls.")
	if popup.content.get_child_count() < 6:
		return
	var title := popup.content.get_child(0) as Label
	_assert_condition(title != null and title.text.contains(chain.title), "DilemmaPopup should show the story title.")
	var description := popup.content.get_child(2) as RichTextLabel
	_assert_condition(description != null and description.text.contains("player-visible narrative effects"), "DilemmaPopup should show the story description.")
	var buttons: Array[Button] = []
	for child in popup.content.get_children():
		if child is Button:
			buttons.append(child)
	_assert_condition(buttons.size() == 1, "DilemmaPopup should render one button for the story choice.")
	if buttons.is_empty():
		return
	_assert_condition(buttons[0].text == "Apply every effect", "DilemmaPopup should show the exact story choice text.")
	_assert_condition(not buttons[0].tooltip_text.is_empty(), "DilemmaPopup should expose an effects preview for the story choice.")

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

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
