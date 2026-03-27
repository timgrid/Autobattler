class_name DistrictData
extends Resource
## Data for a city district.

enum DistrictType { RESIDENTIAL, COMMERCIAL, SLUMS }

@export var id: int = -1
@export var district_name: String = ""
@export var district_type: DistrictType = DistrictType.RESIDENTIAL
@export var base_crime_rate: float = 0.3  # 0.0 - 1.0
@export var current_crime_rate: float = 0.3
@export var population: int = 500
@export var wealth_level: int = 3  # 1-5
@export var patrol_coverage: float = 0.0  # 0.0 - 1.0
@export var reputation: float = 50.0  # local reputation with district residents
@export var map_position: Vector2 = Vector2.ZERO
@export var map_size: Vector2 = Vector2(200, 200)

func update_daily(patrol_was_present: bool) -> void:
	# Crime rate grows naturally, suppressed by patrols
	var growth: float = base_crime_rate * 0.02
	var suppression: float = patrol_coverage * 0.03
	current_crime_rate = clampf(current_crime_rate + growth - suppression, 0.05, 1.0)

	# Patrol coverage decays daily
	if not patrol_was_present:
		patrol_coverage = maxf(patrol_coverage - 0.1, 0.0)

func get_danger_level() -> String:
	if current_crime_rate < 0.2:
		return "low"
	elif current_crime_rate < 0.5:
		return "medium"
	elif current_crime_rate < 0.8:
		return "high"
	else:
		return "critical"
