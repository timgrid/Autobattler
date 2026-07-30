class_name CombatResult
extends Resource
## Result of a combat encounter between a squad and criminals.

enum Outcome { DECISIVE_VICTORY, VICTORY, PYRRHIC_VICTORY, DEFEAT, RETREAT }

@export var outcome: Outcome = Outcome.VICTORY
@export var squad_id: int = -1
@export var crime_id: int = -1
@export var participating_guard_ids: Array[int] = []
@export var guard_casualties_ids: Array[int] = []  # IDs of injured/killed guards
@export var guards_killed: int = 0
@export var guards_injured: int = 0
@export var criminals_caught: int = 0
@export var criminals_escaped: int = 0
@export var gold_looted: int = 0
@export var xp_earned: int = 0
@export var seed: int = 0
@export var simulation_version: int = 1
@export var elapsed_ticks: int = 0
@export var termination_reason: StringName = &"elimination"
@export var guard_outcomes: Array[Dictionary] = []
@export var criminals_neutralized: int = 0
@export var action_log: Array = []

func is_success() -> bool:
	return outcome == Outcome.DECISIVE_VICTORY or outcome == Outcome.VICTORY or outcome == Outcome.PYRRHIC_VICTORY

func to_dict() -> Dictionary:
	return {
		"outcome": outcome,
		"squad_id": squad_id,
		"crime_id": crime_id,
		"participating_guard_ids": participating_guard_ids.duplicate(),
		"guard_casualties_ids": guard_casualties_ids.duplicate(),
		"guards_killed": guards_killed,
		"guards_injured": guards_injured,
		"criminals_caught": criminals_caught,
		"criminals_escaped": criminals_escaped,
		"criminals_neutralized": criminals_neutralized,
		"gold_looted": gold_looted,
		"xp_earned": xp_earned,
		"seed": seed,
		"simulation_version": simulation_version,
		"elapsed_ticks": elapsed_ticks,
		"termination_reason": String(termination_reason),
		"guard_outcomes": guard_outcomes.duplicate(true),
		"action_log": action_log.duplicate(true),
	}

static func from_dict(data: Dictionary) -> CombatResult:
	var result := CombatResult.new()
	result.outcome = int(data.get("outcome", Outcome.VICTORY)) as Outcome
	result.squad_id = int(data.get("squad_id", -1))
	result.crime_id = int(data.get("crime_id", -1))
	for guard_id in data.get("participating_guard_ids", []):
		result.participating_guard_ids.append(int(guard_id))
	for guard_id in data.get("guard_casualties_ids", []):
		result.guard_casualties_ids.append(int(guard_id))
	result.guards_killed = int(data.get("guards_killed", 0))
	result.guards_injured = int(data.get("guards_injured", 0))
	result.criminals_caught = int(data.get("criminals_caught", 0))
	result.criminals_escaped = int(data.get("criminals_escaped", 0))
	result.criminals_neutralized = int(data.get("criminals_neutralized", 0))
	result.gold_looted = int(data.get("gold_looted", 0))
	result.xp_earned = int(data.get("xp_earned", 0))
	result.seed = int(data.get("seed", 0))
	result.simulation_version = int(data.get("simulation_version", 1))
	result.elapsed_ticks = int(data.get("elapsed_ticks", 0))
	result.termination_reason = StringName(data.get("termination_reason", "elimination"))
	var raw_outcomes = data.get("guard_outcomes", [])
	if raw_outcomes is Array:
		result.guard_outcomes.assign(raw_outcomes)
	var raw_log = data.get("action_log", [])
	if raw_log is Array:
		result.action_log = raw_log.duplicate(true)
	return result
