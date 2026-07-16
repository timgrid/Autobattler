extends Node
## Generates random crime events based on district crime rates.

var _templates: Dictionary = {
	CrimeEvent.CrimeType.THEFT: {
		"severity": CrimeEvent.Severity.MINOR,
		"detection_difficulty": 0.6,
		"combat_difficulty": 0.15,
		"reward_gold": 8,
		"reward_reputation": 3.0,
		"reward_xp": Constants.XP_MINOR_CRIME,
		"perpetrator_strength": 2,
		"perpetrator_count": 1,
		"days_until_cold": -1,
	},
	CrimeEvent.CrimeType.BRAWL: {
		"severity": CrimeEvent.Severity.MINOR,
		"detection_difficulty": 0.2,
		"combat_difficulty": 0.3,
		"reward_gold": 5,
		"reward_reputation": 2.0,
		"reward_xp": Constants.XP_MINOR_CRIME,
		"perpetrator_strength": 3,
		"perpetrator_count": 2,
		"days_until_cold": 1,
	},
	CrimeEvent.CrimeType.ROBBERY: {
		"severity": CrimeEvent.Severity.MODERATE,
		"detection_difficulty": 0.35,
		"combat_difficulty": 0.5,
		"reward_gold": 25,
		"reward_reputation": 10.0,
		"reward_xp": Constants.XP_MODERATE_CRIME,
		"perpetrator_strength": 5,
		"perpetrator_count": 2,
		"days_until_cold": 5,
	},
}

var _district_weights: Dictionary = {
	DistrictData.DistrictType.RESIDENTIAL: {
		CrimeEvent.CrimeType.THEFT: 3,
		CrimeEvent.CrimeType.BRAWL: 2,
		CrimeEvent.CrimeType.ROBBERY: 1,
	},
	DistrictData.DistrictType.COMMERCIAL: {
		CrimeEvent.CrimeType.THEFT: 5,
		CrimeEvent.CrimeType.BRAWL: 1,
		CrimeEvent.CrimeType.ROBBERY: 3,
	},
	DistrictData.DistrictType.SLUMS: {
		CrimeEvent.CrimeType.THEFT: 2,
		CrimeEvent.CrimeType.BRAWL: 4,
		CrimeEvent.CrimeType.ROBBERY: 4,
	},
	DistrictData.DistrictType.PORT: {
		CrimeEvent.CrimeType.THEFT: 2,
		CrimeEvent.CrimeType.BRAWL: 3,
		CrimeEvent.CrimeType.ROBBERY: 5,
	},
	DistrictData.DistrictType.TEMPLE: {
		CrimeEvent.CrimeType.THEFT: 2,
		CrimeEvent.CrimeType.ROBBERY: 1,
	},
	DistrictData.DistrictType.PALACE: {
		CrimeEvent.CrimeType.THEFT: 1,
		CrimeEvent.CrimeType.ROBBERY: 1,
	},
}

func generate_daily_crimes() -> Array[CrimeEvent]:
	var all_crimes: Array[CrimeEvent] = []
	for district: DistrictData in DistrictManager.get_all_districts():
		all_crimes.append_array(_generate_for_district(district))
	return all_crimes

func generate_initial_crimes() -> Array[CrimeEvent]:
	## A fresh campaign must provide at least one actionable crime when districts exist.
	var initial_crimes := generate_daily_crimes()
	if not initial_crimes.is_empty():
		return initial_crimes

	var districts := DistrictManager.get_all_districts()
	if districts.is_empty():
		return initial_crimes

	var fallback_district: DistrictData = districts.pick_random()
	initial_crimes.append(_create_crime(CrimeEvent.CrimeType.THEFT, fallback_district))
	return initial_crimes

func _generate_for_district(district: DistrictData) -> Array[CrimeEvent]:
	var crimes: Array[CrimeEvent] = []
	var expected: float = district.current_crime_rate * (district.population / 200.0)
	var count: int = maxi(0, roundi(expected + randf_range(-0.5, 0.5)))

	for _i in range(count):
		if randf() < 0.15:
			var inv_type = ["murder", "kidnapping", "smuggling", "conspiracy"].pick_random()
			var inv_location: Vector2 = district.waypoints.pick_random() if not district.waypoints.is_empty() else district.get_random_point()
			InvestigationManager.open_investigation(
				inv_type,
				district.district_name,
				inv_location
			)
			continue

		var crime_type: CrimeEvent.CrimeType = _pick_crime_type(district)
		crimes.append(_create_crime(crime_type, district))

	return crimes

func _pick_crime_type(district: DistrictData) -> CrimeEvent.CrimeType:
	var weights: Dictionary = _district_weights.get(district.district_type, {})
	var total_weight: int = 0
	for weight in weights.values():
		total_weight += weight

	var roll: int = randi() % maxi(total_weight, 1)
	var accumulated: int = 0
	for crime_type: CrimeEvent.CrimeType in weights.keys():
		accumulated += weights[crime_type]
		if roll < accumulated:
			return crime_type

	return CrimeEvent.CrimeType.THEFT

func _create_crime(crime_type: CrimeEvent.CrimeType, district: DistrictData) -> CrimeEvent:
	var template: Dictionary = _templates[crime_type]
	var crime := CrimeEvent.new()
	crime.crime_type = crime_type
	crime.severity = template["severity"]
	crime.district_id = district.id
	crime.day_occurred = TimeManager.current_day
	crime.hour_occurred = randi_range(0, 23)
	crime.detection_difficulty = template["detection_difficulty"]
	crime.combat_difficulty = template["combat_difficulty"]
	crime.reward_gold = template["reward_gold"]
	crime.reward_reputation = template["reward_reputation"]
	crime.reward_xp = template["reward_xp"]
	crime.perpetrator_strength = template["perpetrator_strength"]
	crime.perpetrator_count = template["perpetrator_count"]
	crime.days_until_cold = template["days_until_cold"]
	var crime_location: Vector2 = district.waypoints.pick_random() if not district.waypoints.is_empty() else district.get_random_point()
	crime.location = crime_location
	return crime
