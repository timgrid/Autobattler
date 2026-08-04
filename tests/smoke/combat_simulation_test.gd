extends "res://tests/smoke/test_base.gd"

const ACTOR_IDS := ["guard:1", "guard:2", "enemy:1", "enemy:2"]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[CombatSimulationTest] Starting deterministic combat checks...")
	_check_arena_contract()
	_check_scenario_contract()
	_check_equipment_profiles()
	_check_repeatability()
	_check_v1_dispatch()
	_check_objective_contracts()
	_check_replay_invariants()
	_check_serialization_roundtrip()
	_finish_test("CombatSimulationTest")

func _check_arena_contract() -> void:
	for arena_id in CombatArenaData.ARENA_IDS:
		var arena := CombatArenaData.create_for_id(arena_id)
		_record_assertion(arena.arena_id == arena_id, "Arena should preserve its requested id.")
		_record_assertion(arena.get_default_guard_cells(6).size() == 6, "Arena should expose six guard deployment cells.")
		_record_assertion(arena.get_default_enemy_cells(6).size() == 6, "Arena should expose six enemy deployment cells.")
		for cell in arena.blocked_cells:
			_record_assertion(arena.is_in_bounds(cell), "Blocked arena cells must stay inside the 14x8 grid.")
			_record_assertion(not arena.is_guard_deployment_cell(cell), "Blocked cells cannot accept guards.")
		_record_assertion(arena.validate().is_empty(), "Every handcrafted arena must satisfy its semantic contract.")

func _check_scenario_contract() -> void:
	var scenario_script = load("res://scripts/data/combat_scenario_data.gd")
	var seen_objectives: Dictionary = {}
	for crime_type in range(CrimeEvent.CrimeType.size()):
		var scenario = scenario_script.create_for_crime_type(crime_type as CrimeEvent.CrimeType)
		_record_assertion(scenario != null, "Every crime type should resolve to a combat scenario.")
		_record_assertion(scenario.arena_id in CombatArenaData.ARENA_IDS, "Scenario arena should be handcrafted.")
		seen_objectives[scenario.objective_type] = true
	_record_assertion(seen_objectives.size() == 4, "Crime scenarios should cover all four objective types.")

func _check_equipment_profiles() -> void:
	_record_assertion(EquipmentPresets.club().combat_profile_id == &"club", "Club should expose a stable control profile.")
	_record_assertion(EquipmentPresets.spear().combat_profile_id == &"spear", "Spear should expose a stable reach profile.")
	_record_assertion(EquipmentPresets.crossbow().combat_profile_id == &"crossbow", "Crossbow should expose a stable ranged profile.")
	var legacy_spear := EquipmentData.from_dict({
		"slot": EquipmentData.Slot.MAIN_WEAPON,
		"attack_bonus": 4,
		"speed_modifier": 0.9,
		"is_lethal": true,
	})
	_record_assertion(legacy_spear.combat_profile_id == &"spear", "Legacy equipment should migrate its combat profile once on load.")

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
	_record_assertion(first.simulation_version == 2, "Current snapshots should resolve through simulation v2.")

func _check_v1_dispatch() -> void:
	var snapshot := _build_snapshot(&"alley")
	snapshot["simulation_version"] = 1
	var first := CombatSimulation.simulate(snapshot, 1977)
	var second := CombatSimulation.simulate(snapshot, 1977)
	_record_assertion(first != null and first.simulation_version == 1, "Version 1 snapshots should use the frozen simulator.")
	_record_assertion(
		JSON.stringify(first.to_dict()) == JSON.stringify(second.to_dict()),
		"Frozen v1 simulation should remain deterministic."
	)

func _check_objective_contracts() -> void:
	var secure := _build_snapshot(&"warehouse")
	var guard_cell: Dictionary = secure.actors[0].position
	secure["objective_type"] = CombatEncounter.ObjectiveType.SECURE
	secure["objective_cells"] = [guard_cell.duplicate(true)]
	secure["objective_hold_ticks"] = 1
	var secure_result := CombatSimulation.simulate(secure, 8801)
	_record_assertion(secure_result.evidence_secured, "A held evidence cell should complete the secure objective.")
	_record_assertion(
		secure_result.objective_status == CombatResult.ObjectiveStatus.FULL,
		"Secured evidence should produce a full objective result."
	)

	var protect := _build_snapshot(&"courtyard")
	protect["objective_type"] = CombatEncounter.ObjectiveType.PROTECT
	protect.actors.append(_actor("civilian:1", "civilians", -100, Vector2i(8, 3), 32, 0, 1, 8, 11, 0, "civilian"))
	var protect_result := CombatSimulation.simulate(protect, 8802)
	_record_assertion(protect_result.civilians_total == 1, "Protect objectives should report every civilian snapshot actor.")
	_record_assertion(
		protect_result.objective_status in [
			CombatResult.ObjectiveStatus.FULL,
			CombatResult.ObjectiveStatus.PARTIAL,
			CombatResult.ObjectiveStatus.FAILED,
		],
		"Protect objectives should always produce an explicit status."
	)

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
			elif action.get("type") == "restrain":
				active[String(action.get("target_id", ""))] = false
			elif action.get("type") == "objective" and action.get("status") == "rescued":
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
	encounter.force_policy = CombatEncounter.ForcePolicy.ARREST_FIRST
	encounter.objective_type = CombatEncounter.ObjectiveType.SECURE
	encounter.scenario_id = &"smuggling_evidence"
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
	_record_assertion(restored.force_policy == encounter.force_policy, "Force policy should survive serialization.")
	_record_assertion(restored.objective_type == encounter.objective_type, "Objective type should survive serialization.")
	_record_assertion(restored.scenario_id == encounter.scenario_id, "Scenario id should survive serialization.")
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
		"simulation_version": CombatSimulation.SIMULATION_VERSION,
		"squad_id": 7,
		"crime_id": 42,
		"xp_reward": 12,
		"tactic": CombatEncounter.Tactic.CORDON,
		"force_policy": CombatEncounter.ForcePolicy.PROPORTIONAL,
		"objective_type": CombatEncounter.ObjectiveType.CONTAIN,
		"blocked_cells": _serialize_cells(arena.blocked_cells),
		"half_cover_cells": _serialize_cells(arena.half_cover_cells),
		"difficult_cells": _serialize_cells(arena.difficult_cells),
		"objective_cells": _serialize_cells(arena.objective_cells),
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
