extends "res://tests/smoke/test_base.gd"

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[CombatCompatibilityTest] Starting v1/v2 persistence checks...")
	var snapshot := _build_v1_snapshot()
	var result := CombatSimulation.simulate(snapshot, 90125)
	_record_assertion(result != null and result.simulation_version == 1, "A saved v1 snapshot should use the frozen simulator.")
	_record_assertion(not result.action_log.is_empty(), "A v1 replay should remain available.")

	var legacy_data := {
		"id": 41,
		"source_type": CombatEncounter.SourceType.CRIME,
		"source_id": 7,
		"squad_id": 3,
		"arena_id": "alley",
		"seed": 90125,
		"state": CombatEncounter.State.AWAITING_ORDER,
		"tactic": CombatEncounter.Tactic.CORDON,
		"mandatory": true,
		"placements": {"1": {"x": 0, "y": 3}, "2": {"x": 0, "y": 4}},
		"snapshot": snapshot,
		"action_log": [],
		"applied": false,
	}
	var restored_data := CombatEncounter.from_dict(legacy_data)
	_record_assertion(
		restored_data.force_policy == CombatEncounter.ForcePolicy.PROPORTIONAL,
		"Missing v1 force policy should default to proportional force."
	)
	_record_assertion(
		restored_data.objective_type == CombatEncounter.ObjectiveType.CONTAIN,
		"Missing v1 objective should default to contain."
	)

	CombatManager.deserialize_all({
		"next_id": 43,
		"encounters": [legacy_data],
		"recent_ids": [],
	})
	_record_assertion(CombatManager.get_pending_encounters().size() == 1, "A valid pending v1 encounter should restore.")
	var serialized_pending := CombatManager.serialize_all()
	CombatManager.deserialize_all(serialized_pending)
	_record_assertion(CombatManager.get_pending_encounters().size() == 1, "Pending v1 combat should round-trip through schema 1.3.")

	legacy_data["state"] = CombatEncounter.State.APPLIED
	legacy_data["result"] = result.to_dict()
	legacy_data["action_log"] = result.action_log.duplicate(true)
	legacy_data["applied"] = true
	CombatManager.deserialize_all({
		"next_id": 43,
		"encounters": [legacy_data],
		"recent_ids": [41],
	})
	var recent := CombatManager.get_recent_encounters()
	_record_assertion(recent.size() == 1, "A recent v1 replay should restore under schema 1.3.")
	if not recent.is_empty():
		var same_result := CombatManager.resolve_encounter(recent[0].id)
		_record_assertion(
			same_result != null and JSON.stringify(same_result.to_dict()) == JSON.stringify(result.to_dict()),
			"Opening a restored v1 replay must return its stored result without recalculation."
		)
	CombatManager.deserialize_all({})
	_finish_test("CombatCompatibilityTest")

func _build_v1_snapshot() -> Dictionary:
	var arena := CombatArenaData.create_for_id(&"alley")
	return {
		"simulation_version": 1,
		"squad_id": 3,
		"crime_id": 7,
		"xp_reward": 20,
		"tactic": CombatEncounter.Tactic.CORDON,
		"blocked_cells": _serialize_cells(arena.blocked_cells),
		"guard_escape_cells": _serialize_cells(arena.guard_escape_cells),
		"enemy_escape_cells": _serialize_cells(arena.enemy_escape_cells),
		"actors": [
			_actor("guard:1", "guards", 1, Vector2i(0, 3), 75, 18, 6, 14, 9, 1, "guard"),
			_actor("guard:2", "guards", 2, Vector2i(0, 4), 70, 17, 5, 13, 9, 1, "guard"),
			_actor("enemy:1", "enemies", -1, Vector2i(13, 3), 48, 14, 4, 12, 10, 1, "robber"),
			_actor("enemy:2", "enemies", -2, Vector2i(13, 4), 44, 13, 3, 11, 10, 1, "thief"),
		],
		"max_ticks": 400,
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
	archetype: String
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
		"abilities": [],
		"morale": 70.0,
		"lethal": true,
	}

func _serialize_cells(cells: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for cell in cells:
		serialized.append({"x": cell.x, "y": cell.y})
	return serialized
