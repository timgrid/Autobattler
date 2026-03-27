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
