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
