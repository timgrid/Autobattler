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

func to_dict() -> Dictionary:
	return {
		"investigation_id": investigation_id, "title": title, "description": description,
		"crime_type": crime_type, "district": district,
		"location_x": location.x, "location_y": location.y,
		"current_phase": current_phase, "clues_required": clues_required,
		"clues_found": clues_found, "clue_descriptions": clue_descriptions.duplicate(),
		"day_opened": day_opened, "days_limit": days_limit, "days_elapsed": days_elapsed,
		"assigned_squad_id": assigned_squad_id,
		"clue_difficulty": clue_difficulty, "interrogation_difficulty": interrogation_difficulty,
		"operation_difficulty": operation_difficulty, "perpetrator_count": perpetrator_count,
		"perpetrator_strength": perpetrator_strength,
		"linked_gang_id": linked_gang_id, "chain_id": chain_id,
		"chain_step": chain_step, "next_investigation_id": next_investigation_id,
		"available_decisions": available_decisions.duplicate(),
		"decision_made": decision_made,
		"reward_gold": reward_gold, "reward_reputation": reward_reputation,
		"reward_xp": reward_xp, "failure_reputation_penalty": failure_reputation_penalty,
		"suspect_name": suspect_name, "witness_name": witness_name, "victim_name": victim_name,
	}

static func from_dict(d: Dictionary) -> InvestigationData:
	var inv := InvestigationData.new()
	inv.investigation_id = d.get("investigation_id", -1)
	inv.title = d.get("title", "")
	inv.description = d.get("description", "")
	inv.crime_type = d.get("crime_type", "")
	inv.district = d.get("district", "")
	inv.location = Vector2(d.get("location_x", 0.0), d.get("location_y", 0.0))
	inv.current_phase = d.get("current_phase", 0)
	inv.clues_required = d.get("clues_required", 3)
	inv.clues_found = d.get("clues_found", 0)
	for cd in d.get("clue_descriptions", []):
		inv.clue_descriptions.append(cd)
	inv.day_opened = d.get("day_opened", 0)
	inv.days_limit = d.get("days_limit", 14)
	inv.days_elapsed = d.get("days_elapsed", 0)
	inv.assigned_squad_id = d.get("assigned_squad_id", -1)
	inv.clue_difficulty = d.get("clue_difficulty", 0.4)
	inv.interrogation_difficulty = d.get("interrogation_difficulty", 0.5)
	inv.operation_difficulty = d.get("operation_difficulty", 0.6)
	inv.perpetrator_count = d.get("perpetrator_count", 3)
	inv.perpetrator_strength = d.get("perpetrator_strength", 6)
	inv.linked_gang_id = d.get("linked_gang_id", -1)
	inv.chain_id = d.get("chain_id", -1)
	inv.chain_step = d.get("chain_step", 0)
	inv.next_investigation_id = d.get("next_investigation_id", -1)
	inv.available_decisions.clear()
	for decision in d.get("available_decisions", []):
		if decision is Dictionary:
			inv.available_decisions.append(decision.duplicate(true))
	inv.decision_made = d.get("decision_made", "")
	inv.reward_gold = d.get("reward_gold", 50)
	inv.reward_reputation = d.get("reward_reputation", 15.0)
	inv.reward_xp = d.get("reward_xp", 80)
	inv.failure_reputation_penalty = d.get("failure_reputation_penalty", -10.0)
	inv.suspect_name = d.get("suspect_name", "")
	inv.witness_name = d.get("witness_name", "")
	inv.victim_name = d.get("victim_name", "")
	return inv
