extends Node
## Tracks cumulative game statistics across the entire playthrough.

var total_crimes_occurred: int = 0
var total_crimes_resolved: int = 0
var total_crimes_cold: int = 0
var total_guards_hired: int = 0
var total_guards_lost: int = 0
var total_gold_earned: int = 0
var total_gold_spent: int = 0
var total_investigations_resolved: int = 0
var total_investigations_failed: int = 0
var total_gangs_destroyed: int = 0
var highest_reputation: float = 50.0
var lowest_reputation: float = 50.0
var days_played: int = 0

func _ready() -> void:
	EventBus.crime_occurred.connect(_on_crime_occurred)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	EventBus.crime_went_cold.connect(_on_crime_cold)
	EventBus.guard_hired.connect(_on_guard_hired)
	EventBus.guard_died.connect(_on_guard_died)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.reputation_changed.connect(_on_reputation_changed)
	EventBus.day_started.connect(_on_day_started)

func _on_crime_occurred(_crime: CrimeEvent) -> void:
	total_crimes_occurred += 1

func _on_crime_resolved(_crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		total_crimes_resolved += 1

func _on_crime_cold(_crime: CrimeEvent) -> void:
	total_crimes_cold += 1

func _on_guard_hired(_guard: GuardData) -> void:
	total_guards_hired += 1

func _on_guard_died(_guard: GuardData) -> void:
	total_guards_lost += 1

func _on_gold_changed(_new_amount: int, change: int) -> void:
	if change > 0:
		total_gold_earned += change
	else:
		total_gold_spent += abs(change)

func _on_reputation_changed(new_value: float, _change: float) -> void:
	highest_reputation = maxf(highest_reputation, new_value)
	lowest_reputation = minf(lowest_reputation, new_value)

func _on_day_started(_day: int) -> void:
	days_played += 1

func serialize_all() -> Dictionary:
	return {
		"total_crimes_occurred": total_crimes_occurred,
		"total_crimes_resolved": total_crimes_resolved,
		"total_crimes_cold": total_crimes_cold,
		"total_guards_hired": total_guards_hired,
		"total_guards_lost": total_guards_lost,
		"total_gold_earned": total_gold_earned,
		"total_gold_spent": total_gold_spent,
		"total_investigations_resolved": total_investigations_resolved,
		"total_investigations_failed": total_investigations_failed,
		"total_gangs_destroyed": total_gangs_destroyed,
		"highest_reputation": highest_reputation,
		"lowest_reputation": lowest_reputation,
		"days_played": days_played,
	}

func deserialize_all(data: Dictionary) -> void:
	total_crimes_occurred = data.get("total_crimes_occurred", 0)
	total_crimes_resolved = data.get("total_crimes_resolved", 0)
	total_crimes_cold = data.get("total_crimes_cold", 0)
	total_guards_hired = data.get("total_guards_hired", 0)
	total_guards_lost = data.get("total_guards_lost", 0)
	total_gold_earned = data.get("total_gold_earned", 0)
	total_gold_spent = data.get("total_gold_spent", 0)
	total_investigations_resolved = data.get("total_investigations_resolved", 0)
	total_investigations_failed = data.get("total_investigations_failed", 0)
	total_gangs_destroyed = data.get("total_gangs_destroyed", 0)
	highest_reputation = data.get("highest_reputation", 50.0)
	lowest_reputation = data.get("lowest_reputation", 50.0)
	days_played = data.get("days_played", 0)
