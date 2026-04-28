class_name BuildingData
extends Resource
## Data for an upgradeable city building.

enum BuildingType {
	BARRACKS, PRISON, ARMORY, INFIRMARY, TRAINING, WATCHTOWER,
	WALL, CITY_HALL, MARKET, TEMPLE_B, TAVERN, STABLES,
	ARCHIVE, FORGE, WAREHOUSE, LIBRARY, COURT, ALCHEMY,
	ROOKERY, ARENA
}

@export var id: String = ""
@export var building_name: String = ""
@export var building_type: BuildingType
@export var level: int = 1                        # 1-3
@export var max_level: int = 3
@export var upgrade_costs: Array[int] = [0, 50, 150]  # Cost for level 2 and 3
@export var upgrade_days_left: int = 0
@export var is_upgrading: bool = false
@export var icon: String = ""
@export var description: String = ""

func get_upgrade_cost() -> int:
	if level >= max_level:
		return -1
	return upgrade_costs[level]

func can_upgrade() -> bool:
	return level < max_level and not is_upgrading

func start_upgrade() -> void:
	is_upgrading = true
	upgrade_days_left = level + 1  # 2 days for lvl2, 3 days for lvl3

func process_day() -> bool:
	## Returns true if upgrade completed this day.
	if not is_upgrading:
		return false
	upgrade_days_left -= 1
	if upgrade_days_left <= 0:
		is_upgrading = false
		level += 1
		return true
	return false

func to_dict() -> Dictionary:
	return {
		"id": id, "building_name": building_name, "building_type": building_type,
		"level": level, "max_level": max_level, "upgrade_costs": upgrade_costs,
		"upgrade_days_left": upgrade_days_left, "is_upgrading": is_upgrading,
		"icon": icon, "description": description,
	}

static func from_dict(d: Dictionary) -> BuildingData:
	var b := BuildingData.new()
	b.id = d.get("id", "")
	b.building_name = d.get("building_name", "")
	b.building_type = d.get("building_type", 0)
	b.level = d.get("level", 1)
	b.max_level = d.get("max_level", 3)
	var costs = d.get("upgrade_costs", [0, 50, 150])
	b.upgrade_costs.clear()
	for c in costs:
		b.upgrade_costs.append(int(c))
	b.upgrade_days_left = d.get("upgrade_days_left", 0)
	b.is_upgrading = d.get("is_upgrading", false)
	b.icon = d.get("icon", "")
	b.description = d.get("description", "")
	return b
