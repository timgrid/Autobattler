extends "res://tests/smoke/test_base.gd"

const BALANCE_LAB = preload("res://scripts/systems/combat_balance_lab.gd")
const SAMPLE_COUNT := 48

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[CombatBalanceTest] Starting deterministic policy batch...")
	var snapshot := _build_snapshot()
	var comparison := BALANCE_LAB.run_force_policy_comparison(snapshot, 50_001, SAMPLE_COUNT)
	var arrest: Dictionary = comparison[CombatEncounter.ForcePolicy.ARREST_FIRST]
	var proportional: Dictionary = comparison[CombatEncounter.ForcePolicy.PROPORTIONAL]
	var lethal: Dictionary = comparison[CombatEncounter.ForcePolicy.LETHAL]
	print("[CombatBalanceTest] arrest=%s" % JSON.stringify(arrest))
	print("[CombatBalanceTest] proportional=%s" % JSON.stringify(proportional))
	print("[CombatBalanceTest] lethal=%s" % JSON.stringify(lethal))

	for metrics in [arrest, proportional, lethal]:
		_record_assertion(
			int(metrics.full_successes) + int(metrics.partial_successes) + int(metrics.failures) == SAMPLE_COUNT,
			"Every balance seed should produce one objective status."
		)
		_record_assertion(
			metrics.has("guards_downed") and int(metrics.guards_downed) >= 0,
			"Balance metrics should report pure-simulation guard attrition without labelling it as deaths."
		)
	_record_assertion(int(arrest.criminals_killed) == 0, "Arrest-first guards should not kill suspects in simulation.")
	_record_assertion(
		int(arrest.criminals_caught) > int(lethal.criminals_caught),
		"Arrest-first policy should produce more arrests than lethal force."
	)
	_record_assertion(
		int(lethal.criminals_killed) > int(proportional.criminals_killed),
		"Lethal force should produce more suspect deaths than proportional force."
	)
	var repeated := BALANCE_LAB.run_batch(
		_snapshot_with_policy(snapshot, CombatEncounter.ForcePolicy.ARREST_FIRST),
		50_001,
		SAMPLE_COUNT
	)
	_record_assertion(
		JSON.stringify(arrest) == JSON.stringify(repeated),
		"The balance lab should be deterministic for the same seed range."
	)
	_finish_test("CombatBalanceTest")

func _build_snapshot() -> Dictionary:
	var arena := CombatArenaData.create_for_id(&"market")
	var guards := arena.get_default_guard_cells(3)
	var enemies := arena.get_default_enemy_cells(3)
	return {
		"simulation_version": CombatSimulation.SIMULATION_VERSION,
		"squad_id": 1,
		"crime_id": 1,
		"xp_reward": 20,
		"tactic": CombatEncounter.Tactic.CORDON,
		"force_policy": CombatEncounter.ForcePolicy.PROPORTIONAL,
		"objective_type": CombatEncounter.ObjectiveType.CONTAIN,
		"intel_level": CombatEncounter.IntelLevel.MEDIUM,
		"blocked_cells": _serialize_cells(arena.blocked_cells),
		"half_cover_cells": _serialize_cells(arena.half_cover_cells),
		"difficult_cells": _serialize_cells(arena.difficult_cells),
		"objective_cells": _serialize_cells(arena.objective_cells),
		"guard_escape_cells": _serialize_cells(arena.guard_escape_cells),
		"enemy_escape_cells": _serialize_cells(arena.enemy_escape_cells),
		"actors": [
			_actor("guard:1", "guards", 1, guards[0], 78, 18, 6, 14, 9, 1, "vanguard"),
			_actor("guard:2", "guards", 2, guards[1], 74, 17, 6, 13, 9, 2, "controller"),
			_actor("guard:3", "guards", 3, guards[2], 66, 16, 5, 15, 10, 6, "marksman"),
			_actor("enemy:1", "enemies", -1, enemies[0], 58, 15, 5, 13, 10, 1, "vanguard"),
			_actor("enemy:2", "enemies", -2, enemies[1], 52, 14, 4, 12, 10, 1, "skirmisher"),
			_actor("enemy:3", "enemies", -3, enemies[2], 62, 16, 6, 11, 11, 1, "brute"),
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
	role: String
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
		"archetype": "robber" if team == "enemies" else "guard",
		"role": role,
		"abilities": [],
		"morale": 70.0,
		"morale_damage_multiplier": 1.0,
		"control_power": 2 if role == "controller" else 0,
		"lethal": true,
		"escape_tick": 45,
	}

func _snapshot_with_policy(snapshot: Dictionary, policy: int) -> Dictionary:
	var copy := snapshot.duplicate(true)
	copy["force_policy"] = policy
	return copy

func _serialize_cells(cells: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for cell in cells:
		serialized.append({"x": cell.x, "y": cell.y})
	return serialized
