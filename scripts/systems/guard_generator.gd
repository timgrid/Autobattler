extends Node
## Generates random guard names for a fantasy setting.

var _first_names: Array[String] = [
	"Генрих", "Вальтер", "Отто", "Фридрих", "Карл",
	"Ганс", "Вильгельм", "Эрих", "Рихард", "Курт",
	"Марта", "Хельга", "Гретхен", "Эльза", "Ингрид",
	"Бруно", "Зигфрид", "Альбрехт", "Конрад", "Людвиг",
	"Ульрих", "Рудольф", "Леонард", "Дитрих", "Арнольд",
	"Хильда", "Берта", "Герда", "Фрида", "Лизбет",
	"Томас", "Якоб", "Мартин", "Петер", "Андреас",
	"Себастьян", "Клаус", "Вернер", "Гюнтер", "Хорст",
]

var _last_names: Array[String] = [
	"Штерн", "Вольф", "Мюллер", "Шмидт", "Фишер",
	"Вагнер", "Беккер", "Хоффман", "Шульц", "Кох",
	"Рихтер", "Кляйн", "Шрёдер", "Нойман", "Шварц",
	"Циммерман", "Браун", "Хартман", "Крюгер", "Ланге",
	"Вернер", "Майер", "Бауэр", "Петерс", "Альбрехт",
	"Франке", "Зоммер", "Грюнвальд", "Айзен", "Штайн",
]

var _backgrounds: Array[String] = [
	"peasant", "soldier", "hunter", "criminal", "noble"
]

func generate_guard(base_quality: float = 1.0) -> GuardData:
	## Generate a random guard. base_quality 0.5-2.0 affects stats.
	var guard := GuardData.new()
	guard.guard_name = _random_name()
	guard.age = randi_range(18, 45)
	guard.portrait_id = randi_range(0, 20)
	guard.background = _backgrounds[randi() % _backgrounds.size()]

	# Base stats modified by quality and background
	var base: int = roundi(4.0 * base_quality)
	guard.strength = base + randi_range(0, 4)
	guard.perception = base + randi_range(0, 4)
	guard.endurance = base + randi_range(0, 4)

	_apply_background_bonus(guard)

	# HP based on endurance
	guard.max_hp = 60 + guard.endurance * 8
	guard.current_hp = guard.max_hp

	# Wage based on total stats
	var stat_total: int = guard.strength + guard.perception + guard.endurance
	guard.daily_wage = clampi(stat_total / 4, Constants.RECRUIT_BASE_WAGE, Constants.VETERAN_MAX_WAGE)

	# Morale
	guard.morale = randf_range(60.0, 90.0)

	# Starting equipment
	guard.weapon = EquipmentPresets.club()
	guard.armor = EquipmentPresets.padded_armor()

	# Traits (1 known trait)
	if randf() < 0.6:
		var trait_id = TraitsDictionary.get_random_trait(randf() < 0.6)
		if trait_id != "":
			guard.traits.append(trait_id)
			
	# Hidden Trait (1 hidden trait, revealed later)
	if randf() < 0.8:
		var hidden = TraitsDictionary.get_random_trait(false, guard.traits)
		if hidden != "":
			guard.hidden_traits.append(hidden)

	return guard

func _random_name() -> String:
	var first: String = _first_names[randi() % _first_names.size()]
	var last: String = _last_names[randi() % _last_names.size()]
	return first + " " + last

func _apply_background_bonus(guard: GuardData) -> void:
	match guard.background:
		"soldier":
			guard.strength += 2
			guard.endurance += 1
		"hunter":
			guard.perception += 3
		"criminal":
			guard.perception += 1
			guard.strength += 1
			guard.morale = maxf(guard.morale - 10.0, 30.0)
		"noble":
			guard.daily_wage += 3
		"peasant":
			guard.endurance += 1
