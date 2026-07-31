extends "res://tests/smoke/test_base.gd"

const ACTOR_IDS := ["guard:1", "guard:2", "enemy:1", "enemy:2"]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[CombatSimulationTest] Starting deterministic combat checks...")
	_check_arena_contract()
	_check_repeatability()
	_check_replay_invariants()
	_check_serialization_roundtrip()
	_finish_test("CombatSimulationTest")

func _check_arena_contract() -> void:
	for arena_id in [&"alley", &"tavern", &"market"]:
		var arena := CombatArenaData.create_for_id(arena_id)
		_record_assertion(arena.arena_id == arena_id, "Arena should preserve its requested id.")
		_record_assertion(arena.get_default_guard_cells(6).size() == 6, "Arena should expose six guard deployment cells.")
		_record_assertion(arena.get_default_enemy_cells(6).size() == 6, "Arena should expose six enemy deployment cells.")
		for cell in arena.blocked_cells:
			_record_assertion(arena.is_in_bounds(cell), "Blocked arena cells must stay inside the 14x8 grid.")
			_record_assertion(not arena.is_guard_deployment_cell(cell), "Blocked cells cannot accept guards.")

func _check_repeatability() -> void:
	var snapshot := _build_snapshot(&"market")
	var first := CombatSimulation.simulate(snapshot, 424242)
	var second := CombatSimulation.simulate(snapshot, 424242)

	_record_assertion(
		JSON.stringify(first.to_dict()) == JSON.stringify(second.to_dict()),
		"The same snapshot and seed must produce byte-equivalent JSON results."
	)
	_record_assertion(first.elapsed_ticks > 0, "Combat should advance at least one tick.")
	_record_assertion(first.elapsed_ticks <= 400, "Combat must finish within the configured tick budget.")
	_record_assertion(not first.action_log.is_empty(), "Recorded combat must contain replay actions.")
	_record_assertion(first.participating_guard_ids == [1, 2], "Result should retain stable participating guard ids.")

func _check_replay_invariants() -> void:
	var snapshot := _build_snapshot(&"tavern")
	var result := CombatSimulation.simulate(snapshot, 77331)
	var arena := CombatArenaData.create_for_id(&"tavern")
	var positions: Dictionary = {}
	var active: Dictionary = {}
	var previous_tick := -1

	for actor in snapshot.actors:
		positions[String(actor.id)] = Vector2i(int(actor.position.x), int(actor.position.y))
		active[String(actor.id)] = true

	for frame in result.action_log:
		var tick := int(frame.get("tick", -1))
		_record_assertion(tick >= previous_tick, "Replay frames must be ordered by tick.")
		previous_tick = tick
		for action in frame.get("actions", []):
			var actor_id := String(action.get("actor_id", ""))
			_record_assertion(actor_id in ACTOR_IDS, "Every action must reference a snapshot actor.")
			if action.get("type") == "move":
				var to_data: Dictionary = action.get("to", {})
				var destination := Vector2i(int(to_data.get("x", -1)), int(to_data.get("y", -1)))
				_record_assertion(arena.is_in_bounds(destination), "Movement must stay inside the 14x8 arena.")
				_record_assertion(not arena.is_blocked(destination), "Movement must not enter a blocked cell.")
				for other_id in positions:
					if other_id == actor_id or not bool(active.get(other_id, false)):
						continue
					_record_assertion(
						positions[other_id] != destination,
						"Two active actors must not occupy the same cell after a movement action."
					)
				positions[actor_id] = destination
			elif action.get("type") in ["downed", "escape"]:
				active[actor_id] = false

func _check_serialization_roundtrip() -> void:
	var encounter := CombatEncounter.new()
	encounter.id = 17
	encounter.source_type = CombatEncounter.SourceType.INVESTIGATION
	encounter.source_id = 8
	encounter.squad_id = 3
	encounter.arena_id = &"alley"
	encounter.seed = 9988
	encounter.tactic = CombatEncounter.Tactic.AMBUSH
	encounter.intel_level = CombatEncounter.IntelLevel.HIGH
	encounter.mandatory = true
	encounter.placements = {"1": {"x": 1, "y": 2}}
	encounter.snapshot = _build_snapshot(&"alley")
	encounter.result = CombatSimulation.simulate(encounter.snapshot, encounter.seed)
	encounter.action_log = encounter.result.action_log.duplicate(true)

	var restored := CombatEncounter.from_dict(encounter.to_dict())
	_record_assertion(restored.id == encounter.id, "Encounter id should survive serialization.")
	_record_assertion(restored.source_type == encounter.source_type, "Encounter source should survive serialization.")
	_record_assertion(restored.tactic == encounter.tactic, "Encounter tactic should survive serialization.")
	_record_assertion(restored.placements == encounter.placements, "Manual placements should survive serialization.")
	_record_assertion(restored.result != null, "Combat result should survive serialization.")
	if restored.result:
		_record_assertion(
			JSON.stringify(restored.result.to_dict()) == JSON.stringify(encounter.result.to_dict()),
			"Combat result and replay log should survive serialization without drift."
		)

func _build_snapshot(arena_id: StringName) -> Dictionary:
	var arena := CombatArenaData.create_for_id(arena_id)
	var guards := arena.get_default_guard_cells(2)
	var enemies := arena.get_default_enemy_cells(2)
	return {
		"squad_id": 7,
		"crime_id": 42,
		"xp_reward": 12,
		"tactic": CombatEncounter.Tactic.CORDON,
		"blocked_cells": _serialize_cells(arena.blocked_cells),
		"guard_escape_cells": _serialize_cells(arena.guard_escape_cells),
		"enemy_escape_cells": _serialize_cells(arena.enemy_escape_cells),
		"actors": [
			_actor("guard:1", "guards", 1, guards[0], 84, 22, 8, 15, 8, 1, "guard"),
			_actor("guard:2", "guards", 2, guards[1], 72, 18, 6, 13, 9, 5, "guard", ["heal"]),
			_actor("enemy:1", "enemies", 101, enemies[0], 55, 16, 4, 12, 10, 1, "robber"),
			_actor("enemy:2", "enemies", 102, enemies[1], 45, 13, 3, 10, 11, 1, "thief"),
		],
	}

func _actor(
	actor_id: String,
	team: String,
	persistent_id: int,
	position: Vector2i,
	hp: int,
	attack: int,
	defense: int,
	initiative: int,
	action_interval: int,
	attack_range: int,
	archetype: String,
	abilities: Array = []
) -> Dictionary:
	return {
		"id": actor_id,
		"team": team,
		"persistent_id": persistent_id,
		"position": {"x": position.x, "y": position.y},
		"hp": hp,
		"max_hp": hp,
		"start_hp": hp,
		"attack": attack,
		"defense": defense,
		"initiative": initiative,
		"action_interval": action_interval,
		"attack_range": attack_range,
		"archetype": archetype,
		"abilities": abilities,
		"morale": 70.0,
		"lethal": true,
	}

func _serialize_cells(cells: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for cell in cells:
		serialized.append({"x": cell.x, "y": cell.y})
	return serialized
