class_name InvestigationData
extends Resource

enum InvestigationPhase { 
	OPENED,           # Только открыто
	GATHERING_CLUES,  # Отряд ищет улики
	CLUE_FOUND,       # Улика найдена, ждёт анализа
	INTERROGATION,    # Допрос свидетеля/подозреваемого
	DECISION_POINT,   # Игрок должен принять решение
	OPERATION,        # Финальная операция (рейд/засада)
	RESOLVED,         # Раскрыто
	FAILED,           # Провалено
	COLD_CASE         # Висяк
}

@export var investigation_id: int = -1
@export var title: String = ""
@export var description: String = ""
@export var crime_type: String = ""  # murder, kidnapping, smuggling, conspiracy
@export var district: String = ""
@export var location: Vector2 = Vector2.ZERO

# Прогресс
@export var current_phase: InvestigationPhase = InvestigationPhase.OPENED
@export var clues_required: int = 3
@export var clues_found: int = 0
@export var clue_descriptions: Array[String] = []

# Сроки
@export var day_opened: int = 0
@export var days_limit: int = 14  # Дней до висяка
@export var days_elapsed: int = 0

# Назначенный отряд
@export var assigned_squad_id: int = -1

# Сложность
@export var clue_difficulty: float = 0.4      # Порог для нахождения улики
@export var interrogation_difficulty: float = 0.5
@export var operation_difficulty: float = 0.6   # Боевая сложность финала
@export var perpetrator_count: int = 3
@export var perpetrator_strength: int = 6

# Связи
@export var linked_gang_id: int = -1          # Связано с бандой?
@export var chain_id: int = -1                # Часть цепочки?
@export var chain_step: int = 0               # Шаг в цепочке
@export var next_investigation_id: int = -1   # Следующее дело в цепочке

# Решения
@export var available_decisions: Array[Dictionary] = []
@export var decision_made: String = ""

# Награды
@export var reward_gold: int = 50
@export var reward_reputation: float = 15.0
@export var reward_xp: int = 80
@export var failure_reputation_penalty: float = -10.0

# Персонажи
@export var suspect_name: String = ""
@export var witness_name: String = ""
@export var victim_name: String = ""

func get_days_remaining() -> int:
	return maxi(days_limit - days_elapsed, 0)

func is_expired() -> bool:
	return days_elapsed >= days_limit and current_phase != InvestigationPhase.RESOLVED
