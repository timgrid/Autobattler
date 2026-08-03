class_name CombatScenarioData
extends Resource
## Factory for immutable handcrafted combat scenario resources.

const SCENARIO_IDS: Array[StringName] = [
	&"theft_arrest",
	&"brawl_control",
	&"robbery_cordon",
	&"kidnapping_rescue",
	&"smuggling_evidence",
	&"murder_raid",
	&"conspiracy_raid",
]

class Scenario extends Resource:
	var scenario_id: StringName = &"theft_arrest"
	var display_name: String = "Задержание в переулке"
	var arena_id: StringName = &"alley"
	var objective_type: CombatEncounter.ObjectiveType = CombatEncounter.ObjectiveType.CONTAIN
	var objective_title: String = "Задержать подозреваемых"
	var objective_description: String = "Перекройте отход и не дайте основной группе скрыться."
	var mandatory: bool = false
	var civilian_count: int = 0
	var objective_hold_ticks: int = 20
	var dangerous_target: bool = false
	var default_force_policy: CombatEncounter.ForcePolicy = CombatEncounter.ForcePolicy.PROPORTIONAL

	func to_snapshot() -> Dictionary:
		return {
			"scenario_id": String(scenario_id),
			"objective_type": objective_type,
			"objective_title": objective_title,
			"objective_description": objective_description,
			"objective_hold_ticks": objective_hold_ticks,
			"civilian_count": civilian_count,
			"dangerous_target": dangerous_target,
		}

static func create_for_crime_type(crime_type: CrimeEvent.CrimeType) -> Scenario:
	match crime_type:
		CrimeEvent.CrimeType.BRAWL:
			return create_for_id(&"brawl_control")
		CrimeEvent.CrimeType.ROBBERY:
			return create_for_id(&"robbery_cordon")
		CrimeEvent.CrimeType.KIDNAPPING:
			return create_for_id(&"kidnapping_rescue")
		CrimeEvent.CrimeType.SMUGGLING:
			return create_for_id(&"smuggling_evidence")
		CrimeEvent.CrimeType.MURDER:
			return create_for_id(&"murder_raid")
		CrimeEvent.CrimeType.CONSPIRACY:
			return create_for_id(&"conspiracy_raid")
		_:
			return create_for_id(&"theft_arrest")

static func create_for_investigation(crime_type: String) -> Scenario:
	match crime_type.to_lower():
		"kidnapping":
			return create_for_id(&"kidnapping_rescue")
		"smuggling":
			return create_for_id(&"smuggling_evidence")
		"murder":
			return create_for_id(&"murder_raid")
		"conspiracy":
			return create_for_id(&"conspiracy_raid")
		_:
			return create_for_id(&"robbery_cordon")

static func create_for_id(id: StringName) -> Scenario:
	var scenario := Scenario.new()
	match id:
		&"brawl_control":
			scenario.scenario_id = id
			scenario.display_name = "Подавление драки"
			scenario.arena_id = &"tavern"
			scenario.objective_title = "Навести порядок"
			scenario.objective_description = "Подавите сопротивление и задержите участников драки."
			scenario.default_force_policy = CombatEncounter.ForcePolicy.ARREST_FIRST
		&"robbery_cordon":
			scenario.scenario_id = id
			scenario.display_name = "Перехват грабителей"
			scenario.arena_id = &"market"
			scenario.objective_title = "Замкнуть оцепление"
			scenario.objective_description = "Не дайте грабителям уйти через восточные выходы."
			scenario.mandatory = true
		&"kidnapping_rescue":
			scenario.scenario_id = id
			scenario.display_name = "Освобождение заложников"
			scenario.arena_id = &"courtyard"
			scenario.objective_type = CombatEncounter.ObjectiveType.PROTECT
			scenario.objective_title = "Защитить и вывести заложников"
			scenario.objective_description = "Не допустите гибели заложников и обеспечьте им выход."
			scenario.mandatory = true
			scenario.civilian_count = 2
		&"smuggling_evidence":
			scenario.scenario_id = id
			scenario.display_name = "Захват контрабанды"
			scenario.arena_id = &"warehouse"
			scenario.objective_type = CombatEncounter.ObjectiveType.SECURE
			scenario.objective_title = "Обеспечить сохранность улик"
			scenario.objective_description = "Удерживайте отмеченную зону, пока доказательства не будут изъяты."
			scenario.mandatory = true
			scenario.objective_hold_ticks = 24
		&"murder_raid":
			scenario.scenario_id = id
			scenario.display_name = "Рейд на убийцу"
			scenario.arena_id = &"gang_hideout"
			scenario.objective_type = CombatEncounter.ObjectiveType.NEUTRALIZE
			scenario.objective_title = "Остановить опасную цель"
			scenario.objective_description = "Главарь не должен покинуть поле боя. Задержание предпочтительно, но не обязательно."
			scenario.mandatory = true
			scenario.dangerous_target = true
		&"conspiracy_raid":
			scenario.scenario_id = id
			scenario.display_name = "Штурм логова банды"
			scenario.arena_id = &"gang_hideout"
			scenario.objective_type = CombatEncounter.ObjectiveType.NEUTRALIZE
			scenario.objective_title = "Нейтрализовать главаря"
			scenario.objective_description = "Сорвите операцию банды и не дайте главарю скрыться."
			scenario.mandatory = true
			scenario.dangerous_target = true
		_:
			scenario.scenario_id = &"theft_arrest"
	return scenario
