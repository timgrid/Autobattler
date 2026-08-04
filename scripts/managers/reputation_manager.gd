extends Node
## Tracks overall and per-district reputation.

var overall_reputation: float = 50.0  # 0-100

func _ready() -> void:
	EventBus.crime_resolved.connect(_on_crime_resolved)
	EventBus.crime_went_cold.connect(_on_crime_went_cold)
	EventBus.guard_died.connect(_on_guard_died)

func change_reputation(amount: float) -> void:
	var old: float = overall_reputation
	# Inspection triples negative reputation changes
	if amount < 0 and EventManager.has_active_event("inspection"):
		amount *= 3.0
	overall_reputation = clampf(overall_reputation + amount, 0.0, 100.0)
	if absf(amount) > 0.01:
		EventBus.reputation_changed.emit(overall_reputation, amount)

func get_reputation_level() -> String:
	if overall_reputation >= 80:
		return "excellent"
	elif overall_reputation >= 60:
		return "good"
	elif overall_reputation >= 40:
		return "average"
	elif overall_reputation >= 20:
		return "poor"
	else:
		return "terrible"

func get_recruit_modifier() -> float:
	## Higher reputation = more/better recruits.
	return overall_reputation / 50.0  # 0.0 - 2.0

func get_budget_modifier() -> float:
	## Higher reputation = bigger city budget.
	return 0.5 + (overall_reputation / 100.0)  # 0.5 - 1.5

func _on_crime_resolved(crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		var rep_gain: float = (
			crime.reward_reputation
			* result.get_reward_multiplier()
			* BuildingManager.get_court_reputation_mult()
		)
		change_reputation(rep_gain)
	else:
		change_reputation(-crime.reward_reputation * 0.5)

func _on_crime_went_cold(crime: CrimeEvent) -> void:
	change_reputation(-crime.reward_reputation * 0.3)

func _on_guard_died(_guard: GuardData) -> void:
	change_reputation(-5.0)
