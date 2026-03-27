class_name CrimeEvent
extends Resource
## A single crime event in the city.

enum Severity { MINOR, MODERATE, SEVERE }
enum CrimeType { THEFT, BRAWL, ROBBERY, MURDER, KIDNAPPING, SMUGGLING, CONSPIRACY }
enum CrimeStatus { ACTIVE, DETECTED, IN_PROGRESS, RESOLVED, COLD_CASE }

@export var id: int = -1
@export var crime_type: CrimeType = CrimeType.THEFT
@export var severity: Severity = Severity.MINOR
@export var status: CrimeStatus = CrimeStatus.ACTIVE
@export var district_id: int = -1
@export var location: Vector2 = Vector2.ZERO
@export var day_occurred: int = 0
@export var hour_occurred: int = 0

# Difficulty
@export var detection_difficulty: float = 0.5  # 0-1, higher = harder to detect
@export var combat_difficulty: float = 0.3
@export var perpetrator_strength: int = 3
@export var perpetrator_count: int = 1

# Rewards
@export var reward_gold: int = 10
@export var reward_reputation: float = 5.0
@export var reward_xp: int = 15

# Time limit
@export var days_until_cold: int = -1  # -1 = no limit
@export var days_active: int = 0

func is_expired() -> bool:
	return days_until_cold > 0 and days_active >= days_until_cold

func get_total_threat() -> float:
	return perpetrator_strength * perpetrator_count * combat_difficulty
