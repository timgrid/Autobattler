class_name RandomEvent
extends Resource

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var duration_days: int = 1
@export var days_active: int = 0

# Эффекты
@export var effect_crime_rate: float = 0.0          # +0.2 ко всем районам
@export var effect_economy_mult: float = 1.0        # Налоги * 0.5
@export var effect_morale: float = 0.0              # -10 к морали каждый день
@export var effect_combat_difficulty: float = 1.0   # Бои сложнее (1.5x)
@export var target_district: String = ""            # Или "" для всего города

func is_expired() -> bool:
	return days_active >= duration_days

func to_dict() -> Dictionary:
	return {
		"id": id, "title": title, "description": description,
		"duration_days": duration_days, "days_active": days_active,
		"effect_crime_rate": effect_crime_rate, "effect_economy_mult": effect_economy_mult,
		"effect_morale": effect_morale, "effect_combat_difficulty": effect_combat_difficulty,
		"target_district": target_district,
	}

static func from_dict(d: Dictionary) -> RandomEvent:
	var e := RandomEvent.new()
	e.id = d.get("id", "")
	e.title = d.get("title", "")
	e.description = d.get("description", "")
	e.duration_days = d.get("duration_days", 1)
	e.days_active = d.get("days_active", 0)
	e.effect_crime_rate = d.get("effect_crime_rate", 0.0)
	e.effect_economy_mult = d.get("effect_economy_mult", 1.0)
	e.effect_morale = d.get("effect_morale", 0.0)
	e.effect_combat_difficulty = d.get("effect_combat_difficulty", 1.0)
	e.target_district = d.get("target_district", "")
	return e
