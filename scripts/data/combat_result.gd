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

func is_success() -> bool:
	return outcome == Outcome.DECISIVE_VICTORY or outcome == Outcome.VICTORY or outcome == Outcome.PYRRHIC_VICTORY
