class_name GangData
extends Resource

enum GangStatus { UNKNOWN, SUSPECTED, KNOWN, WEAKENED, DESTROYED }

@export var gang_id: int = -1
@export var gang_name: String = ""
@export var leader_name: String = ""
@export var status: GangStatus = GangStatus.UNKNOWN
@export var territory_district: String = ""
@export var strength: int = 10         # Общая сила (1-20)
@export var influence: float = 0.3     # Влияние на район (0-1)
@export var member_count: int = 15
@export var specialization: String = ""  # theft, smuggling, extortion, assassination

# Что известно страже
@export var intel_level: int = 0  # 0-5 (сколько мы знаем)
@export var known_members: int = 0
@export var known_hideouts: Array[Vector2] = []
@export var is_revealed: bool = false  # Полностью раскрыта

# Активность
@export var crime_boost: float = 0.1   # Добавка к crime_rate района
@export var days_since_action: int = 0
@export var total_crimes_committed: int = 0

func to_dict() -> Dictionary:
	var hideouts_arr: Array = []
	for h in known_hideouts:
		hideouts_arr.append({"x": h.x, "y": h.y})
	return {
		"gang_id": gang_id, "gang_name": gang_name, "leader_name": leader_name,
		"status": status, "territory_district": territory_district,
		"strength": strength, "influence": influence, "member_count": member_count,
		"specialization": specialization, "intel_level": intel_level,
		"known_members": known_members, "known_hideouts": hideouts_arr,
		"is_revealed": is_revealed, "crime_boost": crime_boost,
		"days_since_action": days_since_action, "total_crimes_committed": total_crimes_committed,
	}

static func from_dict(d: Dictionary) -> GangData:
	var g := GangData.new()
	g.gang_id = d.get("gang_id", -1)
	g.gang_name = d.get("gang_name", "")
	g.leader_name = d.get("leader_name", "")
	g.status = d.get("status", 0)
	g.territory_district = d.get("territory_district", "")
	g.strength = d.get("strength", 10)
	g.influence = d.get("influence", 0.3)
	g.member_count = d.get("member_count", 15)
	g.specialization = d.get("specialization", "")
	g.intel_level = d.get("intel_level", 0)
	g.known_members = d.get("known_members", 0)
	for h in d.get("known_hideouts", []):
		g.known_hideouts.append(Vector2(h.get("x", 0), h.get("y", 0)))
	g.is_revealed = d.get("is_revealed", false)
	g.crime_boost = d.get("crime_boost", 0.1)
	g.days_since_action = d.get("days_since_action", 0)
	g.total_crimes_committed = d.get("total_crimes_committed", 0)
	return g
