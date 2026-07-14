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
	_finish_test("DilemmaPopupTest")

func _on_dilemma_resolved(dilemma_id: String, choice_index: int) -> void:
	_resolved_id = dilemma_id
	_resolved_choice = choice_index

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
