class_name CombatEncounter
extends Resource
## Serializable campaign-owned combat lifecycle. Runtime objects are referenced by IDs only.

enum SourceType { CRIME, INVESTIGATION }
enum State { AWAITING_ORDER, SIMULATED, APPLIED, PRESENTED }
enum Tactic { ASSAULT, CORDON, AMBUSH, CAUTIOUS }
enum IntelLevel { LOW, MEDIUM, HIGH }
enum ForcePolicy { ARREST_FIRST, PROPORTIONAL, LETHAL }
enum ObjectiveType { CONTAIN, PROTECT, SECURE, NEUTRALIZE }

@export var id: int = -1
@export var source_type: SourceType = SourceType.CRIME
@export var source_id: int = -1
@export var squad_id: int = -1
@export var scenario_id: StringName = &"theft_arrest"
@export var arena_id: StringName = &"alley"
@export var seed: int = 0
@export var state: State = State.AWAITING_ORDER
@export var tactic: Tactic = Tactic.CORDON
@export var force_policy: ForcePolicy = ForcePolicy.PROPORTIONAL
@export var objective_type: ObjectiveType = ObjectiveType.CONTAIN
@export var intel_level: IntelLevel = IntelLevel.LOW
@export var mandatory: bool = false
@export var resume_patrol: bool = false
@export var created_day: int = 1
@export var created_hour: int = 0
@export var placements: Dictionary = {}
@export var snapshot: Dictionary = {}
@export var result: CombatResult
@export var action_log: Array = []
@export var applied: bool = false

func to_dict() -> Dictionary:
	var serialized_result: Variant = null
	if result:
		var result_data := result.to_dict()
		result_data.erase("action_log")
		serialized_result = result_data
	return {
		"id": id,
		"source_type": source_type,
		"source_id": source_id,
		"squad_id": squad_id,
		"scenario_id": String(scenario_id),
		"arena_id": String(arena_id),
		"seed": seed,
		"state": state,
		"tactic": tactic,
		"force_policy": force_policy,
		"objective_type": objective_type,
		"intel_level": intel_level,
		"mandatory": mandatory,
		"resume_patrol": resume_patrol,
		"created_day": created_day,
		"created_hour": created_hour,
		"placements": placements.duplicate(true),
		"snapshot": snapshot.duplicate(true),
		"result": serialized_result,
		"action_log": action_log.duplicate(true),
		"applied": applied,
	}

static func from_dict(data: Dictionary) -> CombatEncounter:
	var encounter := CombatEncounter.new()
	encounter.id = int(data.get("id", -1))
	encounter.source_type = clampi(
		int(data.get("source_type", SourceType.CRIME)),
		SourceType.CRIME,
		SourceType.INVESTIGATION
	) as SourceType
	encounter.source_id = int(data.get("source_id", -1))
	encounter.squad_id = int(data.get("squad_id", -1))
	encounter.scenario_id = StringName(data.get("scenario_id", "theft_arrest"))
	encounter.arena_id = StringName(data.get("arena_id", "alley"))
	encounter.seed = int(data.get("seed", 0))
	encounter.state = clampi(
		int(data.get("state", State.AWAITING_ORDER)),
		State.AWAITING_ORDER,
		State.PRESENTED
	) as State
	encounter.tactic = clampi(
		int(data.get("tactic", Tactic.CORDON)),
		Tactic.ASSAULT,
		Tactic.CAUTIOUS
	) as Tactic
	encounter.force_policy = clampi(
		int(data.get("force_policy", ForcePolicy.PROPORTIONAL)),
		ForcePolicy.ARREST_FIRST,
		ForcePolicy.LETHAL
	) as ForcePolicy
	encounter.objective_type = clampi(
		int(data.get("objective_type", ObjectiveType.CONTAIN)),
		ObjectiveType.CONTAIN,
		ObjectiveType.NEUTRALIZE
	) as ObjectiveType
	encounter.intel_level = clampi(
		int(data.get("intel_level", IntelLevel.LOW)),
		IntelLevel.LOW,
		IntelLevel.HIGH
	) as IntelLevel
	encounter.mandatory = bool(data.get("mandatory", false))
	encounter.resume_patrol = bool(data.get("resume_patrol", false))
	encounter.created_day = int(data.get("created_day", 1))
	encounter.created_hour = int(data.get("created_hour", 0))
	var raw_placements = data.get("placements", {})
	if raw_placements is Dictionary:
		encounter.placements = raw_placements.duplicate(true)
	var raw_snapshot = data.get("snapshot", {})
	if raw_snapshot is Dictionary:
		encounter.snapshot = raw_snapshot.duplicate(true)
	var raw_result = data.get("result")
	if raw_result is Dictionary:
		encounter.result = CombatResult.from_dict(raw_result)
	var raw_log = data.get("action_log", [])
	if raw_log is Array:
		encounter.action_log = raw_log.duplicate(true)
	if encounter.result:
		encounter.result.action_log = encounter.action_log.duplicate(true)
	encounter.applied = bool(data.get("applied", false))
	return encounter
