class_name CrimeEvent
extends Resource
## A single crime event in the city.

enum Severity { MINOR, MODERATE, SEVERE }
enum CrimeType { THEFT, BRAWL, ROBBERY, MURDER, KIDNAPPING, SMUGGLING, CONSPIRACY }
enum CrimeStatus { ACTIVE, DETECTED, IN_PROGRESS, RESOLVED, COLD_CASE, ESCAPED }

@export var id: int = -1
@export var crime_type: CrimeType = CrimeType.THEFT
@export var severity: Severity = Severity.MINOR
@export var status: CrimeStatus = CrimeStatus.ACTIVE
@export var district_id: int = -1
@export var location: Vector2 = Vector2.ZERO
@export var day_occurred: int = 0
@export var hour_occurred: int = 0
@export var responding_squad_id: int = -1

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

func to_dict() -> Dictionary:
	return {
		"id": id, "crime_type": crime_type, "severity": severity, "status": status,
		"district_id": district_id, "location_x": location.x, "location_y": location.y,
		"day_occurred": day_occurred, "hour_occurred": hour_occurred,
		"responding_squad_id": responding_squad_id,
		"detection_difficulty": detection_difficulty, "combat_difficulty": combat_difficulty,
		"perpetrator_strength": perpetrator_strength, "perpetrator_count": perpetrator_count,
		"reward_gold": reward_gold, "reward_reputation": reward_reputation,
		"reward_xp": reward_xp, "days_until_cold": days_until_cold, "days_active": days_active,
	}

static func from_dict(d: Dictionary) -> CrimeEvent:
	var c := CrimeEvent.new()
	c.id = d.get("id", -1)
	c.crime_type = d.get("crime_type", 0)
	c.severity = d.get("severity", 0)
	c.status = d.get("status", 0)
	c.district_id = d.get("district_id", -1)
	c.location = Vector2(d.get("location_x", 0.0), d.get("location_y", 0.0))
	c.day_occurred = d.get("day_occurred", 0)
	c.hour_occurred = d.get("hour_occurred", 0)
	c.responding_squad_id = d.get("responding_squad_id", -1)
	c.detection_difficulty = d.get("detection_difficulty", 0.5)
	c.combat_difficulty = d.get("combat_difficulty", 0.3)
	c.perpetrator_strength = d.get("perpetrator_strength", 3)
	c.perpetrator_count = d.get("perpetrator_count", 1)
	c.reward_gold = d.get("reward_gold", 10)
	c.reward_reputation = d.get("reward_reputation", 5.0)
	c.reward_xp = d.get("reward_xp", 15)
	c.days_until_cold = d.get("days_until_cold", -1)
	c.days_active = d.get("days_active", 0)
	return c
