class_name EquipmentData
extends Resource
## A piece of equipment that can be assigned to a guard.

enum Slot { MAIN_WEAPON, ARMOR, ACCESSORY }
enum Quality { COMMON, GOOD, EXCELLENT, MASTERWORK }

@export var item_name: String = ""
@export var slot: Slot = Slot.MAIN_WEAPON
@export var quality: Quality = Quality.COMMON
@export var cost: int = 10

# Stat bonuses
@export var attack_bonus: int = 0
@export var defense_bonus: int = 0
@export var perception_bonus: int = 0
@export var speed_modifier: float = 1.0
@export var is_lethal: bool = true
@export var combat_profile_id: StringName = &""

# Durability
@export var max_durability: int = 100
@export var durability: int = 100

# Special
@export var special_ability: String = ""  # "night_vision", "arrest_bonus", "call_backup"

func get_effectiveness() -> float:
	if max_durability == 0: return 1.0 # Indestructible?
	var pct = float(durability) / float(max_durability)
	if pct <= 0.0: return 0.0 # Broken
	if pct <= 0.25: return 0.5 # Severely damaged
	if pct <= 0.5: return 0.8 # Damaged
	return 1.0

func get_effective_attack() -> int:
	return int(attack_bonus * get_effectiveness())

func get_effective_defense() -> int:
	return int(defense_bonus * get_effectiveness())

func damage_equipment(amount: int) -> void:
	durability = max(0, durability - amount)

func repair_equipment() -> void:
	durability = max_durability

func to_dict() -> Dictionary:
	return {
		"item_name": item_name, "slot": slot, "quality": quality, "cost": cost,
		"attack_bonus": attack_bonus, "defense_bonus": defense_bonus,
		"perception_bonus": perception_bonus, "speed_modifier": speed_modifier,
		"is_lethal": is_lethal, "combat_profile_id": String(combat_profile_id),
		"max_durability": max_durability,
		"durability": durability, "special_ability": special_ability,
	}

static func from_dict(d: Dictionary) -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = d.get("item_name", "")
	item.slot = d.get("slot", 0)
	item.quality = d.get("quality", 0)
	item.cost = d.get("cost", 10)
	item.attack_bonus = d.get("attack_bonus", 0)
	item.defense_bonus = d.get("defense_bonus", 0)
	item.perception_bonus = d.get("perception_bonus", 0)
	item.speed_modifier = d.get("speed_modifier", 1.0)
	item.is_lethal = d.get("is_lethal", true)
	item.special_ability = d.get("special_ability", "")
	item.combat_profile_id = StringName(d.get("combat_profile_id", ""))
	if item.slot == Slot.MAIN_WEAPON and item.combat_profile_id.is_empty():
		item.combat_profile_id = _infer_legacy_combat_profile(item)
	item.max_durability = d.get("max_durability", 100)
	item.durability = d.get("durability", 100)
	return item

static func _infer_legacy_combat_profile(item: EquipmentData) -> StringName:
	if item.special_ability == "crossbow":
		return &"crossbow"
	if not item.is_lethal:
		return &"club"
	if item.attack_bonus == 4 and is_equal_approx(item.speed_modifier, 0.9):
		return &"spear"
	return &"sword"
