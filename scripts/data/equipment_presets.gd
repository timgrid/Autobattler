class_name EquipmentPresets
extends Node
## Provides preset equipment items and a shop inventory.

# --- Weapon presets ---
static func club() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Дубинка"
	item.slot = EquipmentData.Slot.MAIN_WEAPON
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 5
	item.attack_bonus = 2
	item.is_lethal = false
	item.combat_profile_id = &"club"
	return item

static func short_sword() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Короткий меч"
	item.slot = EquipmentData.Slot.MAIN_WEAPON
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 20
	item.attack_bonus = 5
	item.is_lethal = true
	item.combat_profile_id = &"sword"
	return item

static func long_sword() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Длинный меч"
	item.slot = EquipmentData.Slot.MAIN_WEAPON
	item.quality = EquipmentData.Quality.GOOD
	item.cost = 50
	item.attack_bonus = 8
	item.is_lethal = true
	item.combat_profile_id = &"sword"
	return item

static func spear() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Копьё"
	item.slot = EquipmentData.Slot.MAIN_WEAPON
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 15
	item.attack_bonus = 4
	item.is_lethal = true
	item.speed_modifier = 0.9
	item.combat_profile_id = &"spear"
	return item

static func crossbow() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Арбалет"
	item.slot = EquipmentData.Slot.MAIN_WEAPON
	item.quality = EquipmentData.Quality.GOOD
	item.cost = 60
	item.attack_bonus = 7
	item.perception_bonus = 2
	item.is_lethal = true
	item.speed_modifier = 0.85
	item.special_ability = "crossbow"
	item.combat_profile_id = &"crossbow"
	return item

# --- Armor presets ---
static func padded_armor() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Стёганка"
	item.slot = EquipmentData.Slot.ARMOR
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 10
	item.defense_bonus = 2
	return item

static func leather_armor() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Кожаный доспех"
	item.slot = EquipmentData.Slot.ARMOR
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 30
	item.defense_bonus = 5
	item.speed_modifier = 0.95
	return item

static func chainmail() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Кольчуга"
	item.slot = EquipmentData.Slot.ARMOR
	item.quality = EquipmentData.Quality.GOOD
	item.cost = 80
	item.defense_bonus = 9
	item.speed_modifier = 0.85
	return item

# --- Accessory presets ---
static func lantern() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Фонарь"
	item.slot = EquipmentData.Slot.ACCESSORY
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 8
	item.perception_bonus = 3
	item.special_ability = "night_vision"
	return item

static func whistle() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Свисток"
	item.slot = EquipmentData.Slot.ACCESSORY
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 5
	item.special_ability = "call_backup"
	return item

static func handcuffs() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Наручники"
	item.slot = EquipmentData.Slot.ACCESSORY
	item.quality = EquipmentData.Quality.COMMON
	item.cost = 12
	item.special_ability = "arrest_bonus"
	return item

static func healing_potion() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Лечебное зелье"
	item.slot = EquipmentData.Slot.ACCESSORY
	item.quality = EquipmentData.Quality.GOOD
	item.cost = 25
	item.special_ability = "heal"
	return item

static func spyglass() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Подзорная труба"
	item.slot = EquipmentData.Slot.ACCESSORY
	item.quality = EquipmentData.Quality.GOOD
	item.cost = 35
	item.perception_bonus = 5
	return item

static func guard_sword() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Гвардейский меч"
	item.slot = EquipmentData.Slot.MAIN_WEAPON
	item.quality = EquipmentData.Quality.EXCELLENT
	item.cost = 100
	item.attack_bonus = 12
	item.is_lethal = true
	item.special_ability = "morale_boost"
	item.combat_profile_id = &"sword"
	return item

static func heavy_armor() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Тяжёлый доспех"
	item.slot = EquipmentData.Slot.ARMOR
	item.quality = EquipmentData.Quality.EXCELLENT
	item.cost = 120
	item.defense_bonus = 12
	item.speed_modifier = 0.75
	return item

static func holy_symbol() -> EquipmentData:
	var item := EquipmentData.new()
	item.item_name = "Священный символ"
	item.slot = EquipmentData.Slot.ACCESSORY
	item.quality = EquipmentData.Quality.GOOD
	item.cost = 40
	item.perception_bonus = 2
	item.special_ability = "holy_protection"
	return item

# --- Shop ---
static func get_shop_weapons() -> Array[EquipmentData]:
	return [club(), short_sword(), long_sword(), spear(), crossbow(), guard_sword()]

static func get_shop_armor() -> Array[EquipmentData]:
	return [padded_armor(), leather_armor(), chainmail(), heavy_armor()]

static func get_shop_accessories() -> Array[EquipmentData]:
	return [lantern(), whistle(), handcuffs(), healing_potion(), spyglass(), holy_symbol()]
