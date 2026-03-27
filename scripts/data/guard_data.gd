class_name GuardData
extends Resource
## Data for a single city guard unit.

enum Status { HEALTHY, INJURED_LIGHT, INJURED_HEAVY, DEAD, DESERTED, EXHAUSTED, TRAINING }

# --- Identity ---
@export var id: int = -1
@export var guard_name: String = ""
@export var age: int = 20
@export var portrait_id: int = 0
@export var background: String = ""  # "peasant", "soldier", "hunter", "criminal", "noble"

# --- Attributes (MVP: 3 core attributes) ---
@export var strength: int = 5      # melee damage, carry capacity
@export var perception: int = 5    # detection, ranged combat
@export var endurance: int = 5     # HP, fatigue resistance

# --- State ---
@export var current_hp: int = 100
@export var max_hp: int = 100
@export var fatigue: float = 0.0
@export var morale: float = 75.0
@export var xp: int = 0
@export var level: int = 1
@export var skill_points: int = 0  # нераспределённые

# Формула XP до следующего уровня
func xp_to_next_level() -> int:
	return level * 100 + (level - 1) * 50  # 100, 150, 250...

func current_level_progress() -> float:
	return float(xp) / float(xp_to_next_level())

func can_level_up() -> bool:
	return xp >= xp_to_next_level()

func add_xp(amount: int) -> bool:
	if status == Status.DEAD or status == Status.DESERTED:
		return false
		
	xp += amount
	var leveled_up := false
	
	while can_level_up():
		xp -= xp_to_next_level()
		level += 1
		skill_points += 2
		
		# MVP attribute growth
		var stats: Array[String] = ["strength", "perception", "endurance"]
		var chosen_stat: String = stats.pick_random()
		set(chosen_stat, get(chosen_stat) + 1)
		
		leveled_up = true
		
	return leveled_up

@export var status: Status = Status.HEALTHY
@export var heal_days_remaining: int = 0

# --- Equipment (simplified for MVP) ---
@export var weapon: EquipmentData = null
@export var armor: EquipmentData = null
@export var accessory: EquipmentData = null

# --- Skills ---
@export var skills: Dictionary = {
	"swordsmanship": 0, "archery": 0, "patrolling": 0, "investigation": 0,
	"interrogation": 0, "first_aid": 0, "command": 0, "stealth": 0
}

@export var skill_experience: Dictionary = {}
const SKILL_XP_PER_LEVEL = 50

func add_skill_xp(skill_name: String, amount: int) -> void:
	if not skill_experience.has(skill_name):
		skill_experience[skill_name] = 0
	skill_experience[skill_name] += amount
	
	var current_level = skills.get(skill_name, 0)
	var threshold = SKILL_XP_PER_LEVEL * (current_level + 1)
	
	# Only allow leveling up to 10
	while skill_experience[skill_name] >= threshold and current_level < 10:
		skill_experience[skill_name] -= threshold
		skills[skill_name] = current_level + 1
		current_level = skills[skill_name]
		threshold = SKILL_XP_PER_LEVEL * (current_level + 1)
		EventBus.notification_requested.emit("📘 %s улучшил навык: %s → %d" % [guard_name, skill_name, current_level], "info")

# --- Traits ---
@export var traits: Array[String] = []
@export var hidden_traits: Array[String] = []

func reveal_random_trait() -> bool:
	if hidden_traits.is_empty():
		return false
	var t = hidden_traits.pop_front()
	traits.append(t)
	EventBus.notification_requested.emit("👁 %s раскрыл свою черту: %s!" % [guard_name, t], "info")
	return true

# --- Economy ---
@export var daily_wage: int = 3

# --- Assignment ---
@export var squad_id: int = -1  # -1 = unassigned

func get_combat_power() -> float:
	var power: float = SkillEffects.get_combat_bonus(self)
	
	if weapon:
		power += weapon.get_effective_attack()
	if armor:
		power += armor.get_effective_defense()
		
	# Morale and fatigue modifiers
	power *= (morale / 100.0)
	power *= (1.0 - fatigue / 200.0)  # fatigue reduces power up to 50%
	return maxf(power, 1.0)

func get_detection_power() -> float:
	var det: float = SkillEffects.get_detection_bonus(self)
	det *= (1.0 - fatigue / 200.0)
	return maxf(det, 1.0)

func is_available() -> bool:
	return status == Status.HEALTHY and squad_id == -1

func is_alive() -> bool:
	return status != Status.DEAD and status != Status.DESERTED
