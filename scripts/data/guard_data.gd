class_name GuardData
extends Resource
## Data for a single city guard unit.

enum Status { HEALTHY, INJURED_LIGHT, INJURED_HEAVY, DEAD, DESERTED, EXHAUSTED, TRAINING }
enum Specialization { NONE, FIGHTER, SCOUT, OFFICER, SPECIALIST }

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
@export var specialization: Specialization = Specialization.NONE
@export var mentor_id: int = -1       # id наставника (-1 = нет)
@export var mentorship_days: int = 0  # дней осталось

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
	if "fast_learner" in traits:
		xp += int(amount * 0.2)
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
		
	# Specialization bonus
	if specialization == Specialization.FIGHTER:
		power *= 1.25
		power += 2.0
	
	# Morale and fatigue modifiers
	power *= (morale / 100.0)
	power *= (1.0 - fatigue / 200.0)  # fatigue reduces power up to 50%
	return maxf(power, 1.0)

func get_detection_power() -> float:
	var det: float = SkillEffects.get_detection_bonus(self)
	# Scout specialization
	if specialization == Specialization.SCOUT:
		det *= 1.30
		det += 2.0
	det *= (1.0 - fatigue / 200.0)
	return maxf(det, 1.0)

func can_choose_specialization() -> bool:
	return level >= 3 and specialization == Specialization.NONE

func set_specialization(spec: Specialization) -> void:
	if not can_choose_specialization():
		return
	specialization = spec
	EventBus.notification_requested.emit("⚔ %s выбрал специализацию: %s" % [guard_name, get_spec_name()], "success")

func get_spec_name() -> String:
	match specialization:
		Specialization.FIGHTER: return "Боец"
		Specialization.SCOUT: return "Следопыт"
		Specialization.OFFICER: return "Офицер"
		Specialization.SPECIALIST: return "Специалист"
		_: return "Нет"

func is_available() -> bool:
	return status == Status.HEALTHY and squad_id == -1

func is_alive() -> bool:
	return status != Status.DEAD and status != Status.DESERTED

func to_dict() -> Dictionary:
	return {
		"id": id, "guard_name": guard_name, "age": age, "portrait_id": portrait_id,
		"background": background, "strength": strength, "perception": perception,
		"endurance": endurance, "current_hp": current_hp, "max_hp": max_hp,
		"fatigue": fatigue, "morale": morale, "xp": xp, "level": level,
		"skill_points": skill_points, "specialization": specialization,
		"mentor_id": mentor_id, "mentorship_days": mentorship_days,
		"status": status, "heal_days_remaining": heal_days_remaining,
		"weapon": (weapon.to_dict() if weapon else null) as Variant,
		"armor": (armor.to_dict() if armor else null) as Variant,
		"accessory": (accessory.to_dict() if accessory else null) as Variant,
		"skills": skills.duplicate(), "skill_experience": skill_experience.duplicate(),
		"traits": traits.duplicate(), "hidden_traits": hidden_traits.duplicate(),
		"daily_wage": daily_wage, "squad_id": squad_id,
	}

static func from_dict(d: Dictionary) -> GuardData:
	var g := GuardData.new()
	g.id = d.get("id", -1)
	g.guard_name = d.get("guard_name", "")
	g.age = d.get("age", 20)
	g.portrait_id = d.get("portrait_id", 0)
	g.background = d.get("background", "")
	g.strength = d.get("strength", 5)
	g.perception = d.get("perception", 5)
	g.endurance = d.get("endurance", 5)
	g.current_hp = d.get("current_hp", 100)
	g.max_hp = d.get("max_hp", 100)
	g.fatigue = d.get("fatigue", 0.0)
	g.morale = d.get("morale", 75.0)
	g.xp = d.get("xp", 0)
	g.level = d.get("level", 1)
	g.skill_points = d.get("skill_points", 0)
	g.specialization = d.get("specialization", 0)
	g.mentor_id = d.get("mentor_id", -1)
	g.mentorship_days = d.get("mentorship_days", 0)
	g.status = d.get("status", 0)
	g.heal_days_remaining = d.get("heal_days_remaining", 0)
	if d.get("weapon") != null:
		g.weapon = EquipmentData.from_dict(d.weapon)
	if d.get("armor") != null:
		g.armor = EquipmentData.from_dict(d.armor)
	if d.get("accessory") != null:
		g.accessory = EquipmentData.from_dict(d.accessory)
	var sk = d.get("skills", {})
	for key in sk:
		g.skills[key] = sk[key]
	var skx = d.get("skill_experience", {})
	for key in skx:
		g.skill_experience[key] = skx[key]
	for t in d.get("traits", []):
		g.traits.append(t)
	for t in d.get("hidden_traits", []):
		g.hidden_traits.append(t)
	g.daily_wage = d.get("daily_wage", 3)
	g.squad_id = d.get("squad_id", -1)
	return g
