class_name CombatResult
extends Resource
## Result of a combat encounter between a squad and criminals.

enum Outcome { DECISIVE_VICTORY, VICTORY, PYRRHIC_VICTORY, DEFEAT, RETREAT }
enum ObjectiveStatus { FULL, PARTIAL, FAILED }

@export var outcome: Outcome = Outcome.VICTORY
@export var squad_id: int = -1
@export var crime_id: int = -1
@export var participating_guard_ids: Array[int] = []
@export var guard_casualties_ids: Array[int] = []  # IDs of injured/killed guards
@export var guards_killed: int = 0
@export var guards_injured: int = 0
@export var criminals_caught: int = 0
@export var criminals_escaped: int = 0
@export var criminals_killed: int = 0
@export var gold_looted: int = 0
@export var xp_earned: int = 0
@export var seed: int = 0
@export var simulation_version: int = 1
@export var elapsed_ticks: int = 0
@export var termination_reason: StringName = &"elimination"
@export var guard_outcomes: Array[Dictionary] = []
@export var criminals_neutralized: int = 0
@export var force_policy: int = CombatEncounter.ForcePolicy.PROPORTIONAL
@export var objective_type: int = CombatEncounter.ObjectiveType.CONTAIN
@export var objective_status: ObjectiveStatus = ObjectiveStatus.FAILED
@export var objective_score: float = 0.0
@export var civilians_total: int = 0
@export var civilians_rescued: int = 0
@export var civilians_injured: int = 0
@export var civilians_killed: int = 0
@export var evidence_secured: bool = false
@export var evidence_lost: bool = false
@export var dangerous_target_captured: bool = false
@export var dangerous_target_neutralized: bool = false
@export var reputation_delta: float = 0.0
@export var action_log: Array = []

func is_success() -> bool:
	if simulation_version >= 2:
		return objective_status != ObjectiveStatus.FAILED
	return outcome == Outcome.DECISIVE_VICTORY or outcome == Outcome.VICTORY or outcome == Outcome.PYRRHIC_VICTORY

func is_full_success() -> bool:
	if simulation_version >= 2:
		return objective_status == ObjectiveStatus.FULL
	return outcome == Outcome.DECISIVE_VICTORY or outcome == Outcome.VICTORY

func is_partial_success() -> bool:
	if simulation_version >= 2:
		return objective_status == ObjectiveStatus.PARTIAL
	return outcome == Outcome.PYRRHIC_VICTORY

func get_reward_multiplier() -> float:
	if simulation_version < 2:
		return 1.0 if is_success() else 0.0
	match objective_status:
		ObjectiveStatus.FULL:
			return 1.0
		ObjectiveStatus.PARTIAL:
			return 0.5
		_:
			return 0.0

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
		"criminals_killed": criminals_killed,
		"criminals_neutralized": criminals_neutralized,
		"gold_looted": gold_looted,
		"xp_earned": xp_earned,
		"seed": seed,
		"simulation_version": simulation_version,
		"elapsed_ticks": elapsed_ticks,
		"termination_reason": String(termination_reason),
		"guard_outcomes": guard_outcomes.duplicate(true),
		"force_policy": force_policy,
		"objective_type": objective_type,
		"objective_status": objective_status,
		"objective_score": objective_score,
		"civilians_total": civilians_total,
		"civilians_rescued": civilians_rescued,
		"civilians_injured": civilians_injured,
		"civilians_killed": civilians_killed,
		"evidence_secured": evidence_secured,
		"evidence_lost": evidence_lost,
		"dangerous_target_captured": dangerous_target_captured,
		"dangerous_target_neutralized": dangerous_target_neutralized,
		"reputation_delta": reputation_delta,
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
	result.criminals_killed = int(data.get("criminals_killed", 0))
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
	result.force_policy = clampi(
		int(data.get("force_policy", CombatEncounter.ForcePolicy.PROPORTIONAL)),
		CombatEncounter.ForcePolicy.ARREST_FIRST,
		CombatEncounter.ForcePolicy.LETHAL
	)
	result.objective_type = clampi(
		int(data.get("objective_type", CombatEncounter.ObjectiveType.CONTAIN)),
		CombatEncounter.ObjectiveType.CONTAIN,
		CombatEncounter.ObjectiveType.NEUTRALIZE
	)
	if data.has("objective_status"):
		result.objective_status = clampi(
			int(data.get("objective_status", ObjectiveStatus.FAILED)),
			ObjectiveStatus.FULL,
			ObjectiveStatus.FAILED
		) as ObjectiveStatus
	else:
		result.objective_status = ObjectiveStatus.FULL if result.is_success() else ObjectiveStatus.FAILED
	result.objective_score = clampf(float(data.get("objective_score", 0.0)), 0.0, 1.0)
	result.civilians_total = maxi(0, int(data.get("civilians_total", 0)))
	result.civilians_rescued = maxi(0, int(data.get("civilians_rescued", 0)))
	result.civilians_injured = maxi(0, int(data.get("civilians_injured", 0)))
	result.civilians_killed = maxi(0, int(data.get("civilians_killed", 0)))
	result.evidence_secured = bool(data.get("evidence_secured", false))
	result.evidence_lost = bool(data.get("evidence_lost", false))
	result.dangerous_target_captured = bool(data.get("dangerous_target_captured", false))
	result.dangerous_target_neutralized = bool(data.get("dangerous_target_neutralized", false))
	result.reputation_delta = float(data.get("reputation_delta", 0.0))
	var raw_log = data.get("action_log", [])
	if raw_log is Array:
		result.action_log = raw_log.duplicate(true)
	return result
