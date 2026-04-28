class_name FactionData
extends Resource
## Data for a political faction in the city.

enum FactionType { CITY_COUNCIL, TRADE_GUILD, CHURCH, THIEVES_GUILD }

@export var id: String = ""                    # "council", "guild", "church", "thieves"
@export var faction_name: String = ""
@export var faction_type: FactionType
@export var standing: float = 50.0             # 0-100
@export var description: String = ""

# Bonuses and penalties
@export var high_bonus_desc: String = ""
@export var low_penalty_desc: String = ""

# Quest system
@export var active_quest: Dictionary = {}      # {title, description, type, target, days_left, reward_standing}
@export var quest_cooldown: int = 0            # Days until next quest

func get_standing_level() -> String:
	if standing >= 80:
		return "allied"
	elif standing >= 60:
		return "friendly"
	elif standing >= 40:
		return "neutral"
	elif standing >= 20:
		return "displeased"
	else:
		return "hostile"

func change_standing(amount: float) -> void:
	standing = clampf(standing + amount, 0.0, 100.0)

func has_quest() -> bool:
	return not active_quest.is_empty()

func to_dict() -> Dictionary:
	return {
		"id": id, "faction_name": faction_name, "faction_type": faction_type,
		"standing": standing, "description": description,
		"high_bonus_desc": high_bonus_desc, "low_penalty_desc": low_penalty_desc,
		"active_quest": active_quest, "quest_cooldown": quest_cooldown,
	}

static func from_dict(d: Dictionary) -> FactionData:
	var f := FactionData.new()
	f.id = d.get("id", "")
	f.faction_name = d.get("faction_name", "")
	f.faction_type = d.get("faction_type", 0)
	f.standing = d.get("standing", 50.0)
	f.description = d.get("description", "")
	f.high_bonus_desc = d.get("high_bonus_desc", "")
	f.low_penalty_desc = d.get("low_penalty_desc", "")
	f.active_quest = d.get("active_quest", {})
	f.quest_cooldown = d.get("quest_cooldown", 0)
	return f
