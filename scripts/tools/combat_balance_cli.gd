extends Node
## Optional long-running balance report. Not part of the mandatory smoke gate.

const SCENARIOS = preload("res://scripts/data/combat_scenario_data.gd")
const BALANCE_LAB = preload("res://scripts/systems/combat_balance_lab.gd")

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var sample_count := _get_sample_count()
	print("[CombatBalanceCLI] Running %d seeds per scenario..." % sample_count)
	for scenario_id in SCENARIOS.SCENARIO_IDS:
		var scenario = SCENARIOS.create_for_id(scenario_id)
		var snapshot := _build_snapshot(scenario)
		var metrics := BALANCE_LAB.run_batch(snapshot, 700_001, sample_count)
		print("[CombatBalanceCLI] %s %s" % [scenario_id, JSON.stringify(metrics)])
	get_tree().quit(0)

func _get_sample_count() -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--combat-balance-samples="):
			return clampi(int(argument.trim_prefix("--combat-balance-samples=")), 1, 10_000)
	return 1000

func _build_snapshot(scenario: Resource) -> Dictionary:
	var arena := CombatArenaData.create_for_id(scenario.arena_id)
	var guards := arena.get_default_guard_cells(3)
	var enemies := arena.get_default_enemy_cells(3)
	var actors: Array[Dictionary] = [
		_actor("guard:1", "guards", guards[0], 76, 18, 6, 14, 9, 1, false),
		_actor("guard:2", "guards", guards[1], 72, 17, 6, 13, 9, 2, false),
		_actor("guard:3", "guards", guards[2], 66, 16, 5, 15, 10, 6, false),
		_actor("enemy:1", "enemies", enemies[0], 58, 15, 5, 13, 10, 1, scenario.dangerous_target),
		_actor("enemy:2", "enemies", enemies[1], 52, 14, 4, 12, 10, 1, false),
		_actor("enemy:3", "enemies", enemies[2], 62, 16, 6, 11, 11, 1, false),
	]
	for index in range(mini(scenario.civilian_count, arena.civilian_spawn_cells.size())):
		actors.append(_civilian(index, arena.civilian_spawn_cells[index]))
	var snapshot: Dictionary = scenario.to_snapshot()
	snapshot.merge({
		"simulation_version": CombatSimulation.SIMULATION_VERSION,
		"squad_id": 1,
		"crime_id": 1,
		"xp_reward": 20,
		"tactic": CombatEncounter.Tactic.CORDON,
		"force_policy": CombatEncounter.ForcePolicy.PROPORTIONAL,
		"intel_level": CombatEncounter.IntelLevel.MEDIUM,
		"blocked_cells": _serialize_cells(arena.blocked_cells),
		"half_cover_cells": _serialize_cells(arena.half_cover_cells),
		"difficult_cells": _serialize_cells(arena.difficult_cells),
		"objective_cells": _serialize_cells(arena.objective_cells),
		"guard_escape_cells": _serialize_cells(arena.guard_escape_cells),
		"enemy_escape_cells": _serialize_cells(arena.enemy_escape_cells),
		"actors": actors,
		"max_ticks": 400,
	}, true)
	return snapshot

func _actor(
	actor_id: String,
	team: String,
	position: Vector2i,
	hp: int,
	attack: int,
	defense: int,
	initiative: int,
	action_interval: int,
	attack_range: int,
	dangerous: bool
) -> Dictionary:
	return {
		"id": actor_id,
		"team": team,
		"persistent_id": actor_id.get_slice(":", 1).to_int(),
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
		"role": "leader" if dangerous else "vanguard",
		"abilities": [],
		"morale": 70.0,
		"morale_damage_multiplier": 1.0,
		"control_power": 2 if team == "guards" else 0,
		"lethal": true,
		"dangerous": dangerous,
		"escape_tick": 45,
	}

func _civilian(index: int, position: Vector2i) -> Dictionary:
	return {
		"id": "civilian:%d" % (index + 1),
		"team": "civilians",
		"persistent_id": -(index + 1),
		"position": {"x": position.x, "y": position.y},
		"hp": 32,
		"max_hp": 32,
		"start_hp": 32,
		"attack": 0,
		"defense": 1,
		"initiative": 8,
		"action_interval": 11,
		"attack_range": 0,
		"archetype": "civilian",
		"role": "protected",
		"abilities": [],
		"morale": 55.0,
		"lethal": false,
	}

func _serialize_cells(cells: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for cell in cells:
		serialized.append({"x": cell.x, "y": cell.y})
	return serialized
