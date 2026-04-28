extends Node
## Manages city buildings, upgrades, and their gameplay effects.

var _buildings: Dictionary = {}  # id -> BuildingData

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func setup_default_buildings() -> void:
	_add("barracks", "Казарма", BuildingData.BuildingType.BARRACKS, "🏠",
		"Определяет лимит стражников.", [0, 50, 150])
	_add("prison", "Тюрьма", BuildingData.BuildingType.PRISON, "🔒",
		"Пассивный доход от заключённых.", [0, 60, 180])
	_add("armory", "Оружейная", BuildingData.BuildingType.ARMORY, "⚔",
		"Определяет доступное качество снаряжения.", [0, 40, 120])
	_add("infirmary", "Лазарет", BuildingData.BuildingType.INFIRMARY, "🏥",
		"Снижает стоимость и время лечения.", [0, 50, 150])
	_add("training", "Тренировочный плац", BuildingData.BuildingType.TRAINING, "🎯",
		"Снижает стоимость обучения, увеличивает XP.", [0, 60, 180])
	_add("watchtower", "Сторожевая башня", BuildingData.BuildingType.WATCHTOWER, "🗼",
		"Повышает шанс обнаружения преступлений.", [0, 40, 120])
	_add("wall", "Городская стена", BuildingData.BuildingType.WALL, "🧱",
		"Снижает уровень преступности.", [0, 80, 200])
	_add("city_hall", "Ратуша", BuildingData.BuildingType.CITY_HALL, "🏛",
		"Улучшает отношения с Городским Советом.", [0, 70, 200])
	_add("market", "Рынок", BuildingData.BuildingType.MARKET, "🏪",
		"Дополнительный ежедневный доход.", [0, 80, 220])
	_add("temple_b", "Храм", BuildingData.BuildingType.TEMPLE_B, "⛪",
		"Улучшает отношения с Церковью и мораль.", [0, 60, 180])
	_add("tavern", "Таверна", BuildingData.BuildingType.TAVERN, "🍺",
		"Ускоряет восстановление усталости.", [0, 40, 100])
	_add("stables", "Конюшня", BuildingData.BuildingType.STABLES, "🐴",
		"Ускоряет перемещение патрулей.", [0, 50, 140])
	_add("archive", "Архив", BuildingData.BuildingType.ARCHIVE, "📜",
		"Ускоряет поиск улик в расследованиях.", [0, 50, 140])
	_add("forge", "Кузница", BuildingData.BuildingType.FORGE, "🔨",
		"Снижает стоимость ремонта снаряжения.", [0, 40, 120])
	_add("warehouse", "Склад", BuildingData.BuildingType.WAREHOUSE, "📦",
		"Дополнительные слоты хранения снаряжения.", [0, 40, 100])
	_add("library", "Библиотека", BuildingData.BuildingType.LIBRARY, "📚",
		"Бонус к опыту для всех стражников.", [0, 60, 160])
	_add("court", "Суд", BuildingData.BuildingType.COURT, "⚖",
		"Увеличивает награду репутации за раскрытие дел.", [0, 70, 180])
	_add("alchemy", "Алхимическая лаборатория", BuildingData.BuildingType.ALCHEMY, "🧪",
		"Удешевляет зелья и создаёт бонусные.", [0, 50, 150])
	_add("rookery", "Голубятня", BuildingData.BuildingType.ROOKERY, "🕊",
		"Ускоряет получение информации.", [0, 30, 80])
	_add("arena", "Арена", BuildingData.BuildingType.ARENA, "🏟",
		"Тренировочные бои и турниры.", [0, 60, 160])
	print("[BuildingManager] 20 buildings initialized")

func _add(id: String, bname: String, btype: BuildingData.BuildingType, icon: String, desc: String, costs: Array) -> void:
	var b := BuildingData.new()
	b.id = id
	b.building_name = bname
	b.building_type = btype
	b.icon = icon
	b.description = desc
	b.upgrade_costs.clear()
	for c in costs:
		b.upgrade_costs.append(int(c))
	_buildings[id] = b

# === Public API ===

func get_building(id: String) -> BuildingData:
	return _buildings.get(id, null)

func get_all_buildings() -> Array[BuildingData]:
	var result: Array[BuildingData] = []
	for b in _buildings.values():
		result.append(b)
	return result

func upgrade_building(id: String) -> bool:
	var b := get_building(id)
	if b == null or not b.can_upgrade():
		return false
	var cost := b.get_upgrade_cost()
	if not EconomyManager.spend_gold(cost, "Улучшение: %s" % b.building_name):
		return false
	b.start_upgrade()
	EventBus.notification_requested.emit(
		"🔨 Начато улучшение: %s (уровень %d → %d)" % [b.building_name, b.level, b.level + 1], "info"
	)
	return true

# === Modifier getters ===

func get_guard_limit() -> int:
	var b := get_building("barracks")
	if not b: return 8
	match b.level:
		1: return 8
		2: return 12
		3: return 16
	return 8

func get_prison_income() -> int:
	var b := get_building("prison")
	if not b: return 2
	match b.level:
		1: return 2
		2: return 4
		3: return 6
	return 2

func get_shop_quality_tier() -> int:
	## 1=Common, 2=+Good, 3=+Excellent
	var b := get_building("armory")
	if not b: return 1
	return b.level

func get_healing_modifier() -> Dictionary:
	## {cost_mult, speed_mult}
	var b := get_building("infirmary")
	if not b: return {"cost_mult": 1.0, "speed_mult": 1.0}
	match b.level:
		2: return {"cost_mult": 0.67, "speed_mult": 1.0}
		3: return {"cost_mult": 0.33, "speed_mult": 2.0}
	return {"cost_mult": 1.0, "speed_mult": 1.0}

func get_training_modifier() -> Dictionary:
	## {cost_mult, xp_mult}
	var b := get_building("training")
	if not b: return {"cost_mult": 1.0, "xp_mult": 1.0}
	match b.level:
		2: return {"cost_mult": 0.75, "xp_mult": 1.25}
		3: return {"cost_mult": 0.5, "xp_mult": 1.5}
	return {"cost_mult": 1.0, "xp_mult": 1.0}

func get_detection_bonus() -> float:
	var b := get_building("watchtower")
	if not b: return 0.0
	match b.level:
		2: return 0.10
		3: return 0.20
	return 0.0

func get_wall_crime_reduction() -> float:
	var b := get_building("wall")
	if not b: return 0.0
	match b.level:
		2: return 0.10
		3: return 0.20
	return 0.0

func get_market_income() -> int:
	var b := get_building("market")
	if not b: return 0
	match b.level:
		2: return 10
		3: return 20
	return 0

func get_tavern_fatigue_recovery() -> float:
	var b := get_building("tavern")
	if not b: return 5.0
	match b.level:
		1: return 5.0
		2: return 8.0
		3: return 12.0
	return 5.0

func get_tavern_morale_bonus() -> float:
	var b := get_building("tavern")
	if not b: return 0.0
	if b.level >= 3: return 2.0
	return 0.0

func get_stables_speed_mult() -> float:
	var b := get_building("stables")
	if not b: return 1.0
	match b.level:
		2: return 1.15
		3: return 1.30
	return 1.0

func get_archive_clue_bonus() -> float:
	var b := get_building("archive")
	if not b: return 0.0
	match b.level:
		2: return 0.15
		3: return 0.30
	return 0.0

func get_forge_repair_discount() -> float:
	var b := get_building("forge")
	if not b: return 0.0
	match b.level:
		2: return 0.25
		3: return 0.50
	return 0.0

func get_library_xp_bonus() -> float:
	var b := get_building("library")
	if not b: return 0.0
	match b.level:
		2: return 0.10
		3: return 0.20
	return 0.0

func get_court_reputation_mult() -> float:
	var b := get_building("court")
	if not b: return 1.0
	match b.level:
		2: return 1.20
		3: return 1.40
	return 1.0

func get_alchemy_potion_discount() -> float:
	var b := get_building("alchemy")
	if not b: return 0.0
	if b.level >= 2: return 0.30
	return 0.0

func get_arena_daily_xp() -> int:
	var b := get_building("arena")
	if not b: return 0
	if b.level >= 2: return 5
	return 0

func get_arena_morale_bonus() -> float:
	var b := get_building("arena")
	if not b: return 0.0
	if b.level >= 3: return 5.0
	return 0.0

# === Daily processing ===

func _on_day_started(day: int) -> void:
	for b in _buildings.values():
		if b.process_day():
			EventBus.notification_requested.emit(
				"✅ %s улучшена до уровня %d!" % [b.building_name, b.level], "success"
			)

	# Prison income
	var prison_income := get_prison_income()
	if prison_income > 0:
		EconomyManager.add_gold(prison_income, "Тюрьма")

	# Market income
	var market_income := get_market_income()
	if market_income > 0:
		EconomyManager.add_gold(market_income, "Рынок")

	# City Hall: council standing
	var ch := get_building("city_hall")
	if ch and ch.level >= 2:
		var bonus: float = 2.0 if ch.level == 2 else 4.0
		FactionManager.change_standing("council", bonus)

	# Temple: church standing + morale
	var tb := get_building("temple_b")
	if tb and tb.level >= 2:
		var bonus2: float = 2.0 if tb.level == 2 else 4.0
		FactionManager.change_standing("church", bonus2)

	# Wall: crime reduction
	var wall_reduction := get_wall_crime_reduction()
	if wall_reduction > 0:
		for d in DistrictManager.get_all_districts():
			d.current_crime_rate = clampf(d.current_crime_rate - wall_reduction * 0.1, 0.05, 1.0)

	# Tavern: morale
	var tavern_morale := get_tavern_morale_bonus()
	if tavern_morale > 0:
		for guard in GuardManager.get_alive_guards():
			guard.morale = minf(guard.morale + tavern_morale, 100.0)

	# Arena: daily XP
	var arena_xp := get_arena_daily_xp()
	if arena_xp > 0:
		for guard in GuardManager.get_alive_guards():
			if guard.status == GuardData.Status.HEALTHY:
				guard.add_xp(arena_xp)

	# Arena: morale tournament every 3 days
	if get_arena_morale_bonus() > 0 and day % 3 == 0:
		for guard in GuardManager.get_alive_guards():
			guard.morale = minf(guard.morale + 5.0, 100.0)
		EventBus.notification_requested.emit("🏟 Турнир на арене! Мораль стражи растёт.", "success")

# === Serialization ===

func serialize_all() -> Array:
	var result: Array = []
	for b in _buildings.values():
		result.append(b.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_buildings.clear()
	for d in data:
		var b := BuildingData.from_dict(d)
		_buildings[b.id] = b
