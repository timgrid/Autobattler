extends Node
## Manages political factions and their relationship with the city guard.

var _factions: Dictionary = {}  # id -> FactionData

const QUEST_COOLDOWN: int = 5  # Days between quests
const QUEST_DURATION: int = 5  # Days to complete

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	EventBus.reputation_changed.connect(_on_reputation_changed)

func setup_default_factions() -> void:
	# 🏛 City Council
	var council := FactionData.new()
	council.id = "council"
	council.faction_name = "Городской Совет"
	council.faction_type = FactionData.FactionType.CITY_COUNCIL
	council.standing = 50.0
	council.description = "Управляющий орган города. Контролирует бюджет и законы."
	council.high_bonus_desc = "+20% к городскому бюджету"
	council.low_penalty_desc = "-30% к бюджету, заморозка найма"
	_factions["council"] = council

	# 🏪 Trade Guild
	var guild := FactionData.new()
	guild.id = "guild"
	guild.faction_name = "Торговая Гильдия"
	guild.faction_type = FactionData.FactionType.TRADE_GUILD
	guild.standing = 50.0
	guild.description = "Объединение купцов и ремесленников. Контролирует рынки."
	guild.high_bonus_desc = "Скидка 25% в магазине"
	guild.low_penalty_desc = "Цены ×1.5, караваны обходят город"
	_factions["guild"] = guild

	# ⛪ Church
	var church := FactionData.new()
	church.id = "church"
	church.faction_name = "Церковь Света"
	church.faction_type = FactionData.FactionType.CHURCH
	church.standing = 50.0
	church.description = "Духовная власть города. Лечит раненых, влияет на мораль."
	church.high_bonus_desc = "Бесплатное лечение, +5 мораль/3 дня"
	church.low_penalty_desc = "-5 мораль/день, отказ лечить"
	_factions["church"] = church

	# 🗡 Thieves Guild
	var thieves := FactionData.new()
	thieves.id = "thieves"
	thieves.faction_name = "Воровская Гильдия"
	thieves.faction_type = FactionData.FactionType.THIEVES_GUILD
	thieves.standing = 30.0  # Starts lower — they're criminals
	thieves.description = "Теневая организация. Может быть союзником... за цену."
	thieves.high_bonus_desc = "Информация о бандах, -15% преступности"
	thieves.low_penalty_desc = "+20% преступности, саботаж расследований"
	_factions["thieves"] = thieves

	print("[FactionManager] 4 factions initialized")

# === Public API ===

func get_faction(id: String) -> FactionData:
	return _factions.get(id, null)

func get_all_factions() -> Array[FactionData]:
	var result: Array[FactionData] = []
	for f in _factions.values():
		result.append(f)
	return result

func change_standing(faction_id: String, amount: float) -> void:
	var f := get_faction(faction_id)
	if f:
		var old_level := f.get_standing_level()
		f.change_standing(amount)
		var new_level := f.get_standing_level()
		if old_level != new_level:
			EventBus.notification_requested.emit(
				"🏛 %s: отношения → %s" % [f.faction_name, _translate_level(new_level)],
				"info" if amount > 0 else "warning"
			)
		EventBus.faction_standing_changed.emit(f, amount)

func get_standing_level(faction_id: String) -> String:
	var f := get_faction(faction_id)
	return f.get_standing_level() if f else "neutral"

# === Modifier getters ===

func get_budget_modifier() -> float:
	## Council bonus/penalty to city budget
	var council := get_faction("council")
	if not council:
		return 1.0
	if council.standing >= 70:
		return 1.2  # +20%
	elif council.standing < 30:
		return 0.7  # -30%
	return 1.0

func get_shop_discount() -> float:
	## Trade Guild discount (0.0 - 0.25)
	var guild := get_faction("guild")
	if not guild:
		return 0.0
	if guild.standing >= 70:
		return 0.25
	elif guild.standing >= 60:
		return 0.10
	return 0.0

func get_shop_price_multiplier() -> float:
	## Trade Guild price penalty
	var guild := get_faction("guild")
	if not guild:
		return 1.0
	if guild.standing < 30:
		return 1.5
	return 1.0

func get_healing_cost_modifier() -> float:
	## Church healing discount (0.0 = free, 1.0 = full price)
	var church := get_faction("church")
	if not church:
		return 1.0
	if church.standing >= 70:
		return 0.0  # Free healing
	elif church.standing >= 60:
		return 0.5
	elif church.standing < 30:
		return 1.5  # More expensive
	return 1.0

func get_crime_rate_modifier() -> float:
	## Thieves Guild effect on crime
	var thieves := get_faction("thieves")
	if not thieves:
		return 0.0
	if thieves.standing >= 70:
		return -0.05  # Less crime
	elif thieves.standing < 30:
		return 0.08  # More crime
	return 0.0

func is_hiring_frozen() -> bool:
	## Council can freeze hiring when hostile
	var council := get_faction("council")
	return council != null and council.standing < 20

func get_gang_intel_bonus() -> int:
	## Thieves Guild reveals gang info
	var thieves := get_faction("thieves")
	if thieves and thieves.standing >= 70:
		return 2  # +2 intel level
	return 0

# === Daily processing ===

func _on_day_started(day: int) -> void:
	_process_quests(day)
	_apply_daily_effects(day)
	_maybe_generate_quest(day)

func _process_quests(_day: int) -> void:
	for f in _factions.values():
		if f.quest_cooldown > 0:
			f.quest_cooldown -= 1
		if f.has_quest():
			f.active_quest["days_left"] = f.active_quest.get("days_left", 0) - 1
			if _check_quest_completion(f):
				var reward: float = f.active_quest.get("reward_standing", 10.0)
				f.change_standing(reward)
				EventBus.notification_requested.emit(
					"✅ Квест выполнен: %s (+%.0f)" % [f.active_quest.get("title", ""), reward],
					"success"
				)
				f.active_quest = {}
				f.quest_cooldown = QUEST_COOLDOWN
			elif f.active_quest.get("days_left", 0) <= 0:
				var penalty: float = f.active_quest.get("reward_standing", 10.0) * -0.5
				f.change_standing(penalty)
				EventBus.notification_requested.emit(
					"❌ Квест провален: %s (%.0f)" % [f.active_quest.get("title", ""), penalty],
					"danger"
				)
				f.active_quest = {}
				f.quest_cooldown = QUEST_COOLDOWN

func _check_quest_completion(f: FactionData) -> bool:
	var qt: String = f.active_quest.get("type", "")
	match qt:
		"secure_district":
			var target_name: String = f.active_quest.get("target", "")
			var d = DistrictManager.get_district_by_name(target_name)
			return d != null and d.current_crime_rate < 0.3
		"protect_district":
			var target_name2: String = f.active_quest.get("target", "")
			var d2 = DistrictManager.get_district_by_name(target_name2)
			return d2 != null and d2.patrol_coverage > 0.5
		"reduce_crime":
			var total_rate: float = 0.0
			for d3 in DistrictManager.get_all_districts():
				total_rate += d3.current_crime_rate
			return total_rate / max(1, DistrictManager.get_all_districts().size()) < 0.35
		_:
			return false

func _apply_daily_effects(day: int) -> void:
	# Church morale bonus every 3 days
	var church := get_faction("church")
	if church and church.standing >= 70 and day % 3 == 0:
		var pious_count := 0
		for guard in GuardManager.get_alive_guards():
			var morale_bonus := 5.0
			if "pious" in guard.traits:
				morale_bonus *= 2.0
				pious_count += 1
			guard.morale = minf(guard.morale + morale_bonus, 100.0)
		var notification := "⛪ Церковь благословляет стражу: +5 мораль"
		if pious_count > 0:
			notification += " (набожные: +10)"
		EventBus.notification_requested.emit(notification, "success")

	# Church penalty
	if church and church.standing < 30:
		for guard in GuardManager.get_alive_guards():
			guard.morale = maxf(guard.morale - 5.0, 0.0)

	# Thieves guild crime rate modifier
	var crime_mod := get_crime_rate_modifier()
	if crime_mod != 0.0:
		for d in DistrictManager.get_all_districts():
			d.current_crime_rate = clampf(d.current_crime_rate + crime_mod, 0.05, 1.0)

func _maybe_generate_quest(day: int) -> void:
	if day < 3:
		return
	for f in _factions.values():
		if f.has_quest() or f.quest_cooldown > 0:
			continue
		if randf() < 0.20:  # 20% per day per faction
			_generate_quest(f)

func _generate_quest(f: FactionData) -> void:
	var quest: Dictionary = {}
	match f.id:
		"council":
			var districts := DistrictManager.get_all_districts()
			var worst: DistrictData = null
			for d in districts:
				if worst == null or d.current_crime_rate > worst.current_crime_rate:
					worst = d
			if worst:
				quest = {
					"title": "Обеспечить безопасность: %s" % worst.district_name,
					"description": "Снизить уровень преступности в районе %s ниже 30%%." % worst.district_name,
					"type": "secure_district",
					"target": worst.district_name,
					"days_left": QUEST_DURATION,
					"reward_standing": 15.0,
				}
		"guild":
			var target_names := ["Торговый район", "Порт"]
			var target_name: String = target_names.pick_random()
			quest = {
				"title": "Защитить караван: %s" % target_name,
				"description": "Обеспечить патрульное покрытие >50%% в районе %s." % target_name,
				"type": "protect_district",
				"target": target_name,
				"days_left": QUEST_DURATION,
				"reward_standing": 12.0,
			}
		"church":
			quest = {
				"title": "Защитить Храмовый квартал",
				"description": "Снизить преступность в Храмовом квартале ниже 30%.",
				"type": "secure_district",
				"target": "Храмовый квартал",
				"days_left": QUEST_DURATION,
				"reward_standing": 12.0,
			}
		"thieves":
			quest = {
				"title": "Снизить общую преступность",
				"description": "Средний уровень преступности по городу ниже 35%.",
				"type": "reduce_crime",
				"target": "",
				"days_left": QUEST_DURATION + 2,
				"reward_standing": 10.0,
			}

	if not quest.is_empty():
		f.active_quest = quest
		EventBus.notification_requested.emit(
			"📜 Новый квест от %s: %s" % [f.faction_name, quest.title],
			"info"
		)

# === Event reactions ===

func _on_crime_resolved(crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		change_standing("council", 1.0)
		# Check district-specific factions
		var d := DistrictManager.get_district(crime.district_id)
		if d:
			if d.district_type == DistrictData.DistrictType.COMMERCIAL or d.district_type == DistrictData.DistrictType.PORT:
				change_standing("guild", 1.5)
			if d.district_type == DistrictData.DistrictType.TEMPLE:
				change_standing("church", 2.0)
		# Catching criminals upsets thieves
		change_standing("thieves", -0.5)
	else:
		change_standing("council", -1.0)

func _on_reputation_changed(_new_value: float, change: float) -> void:
	# Council tracks overall reputation
	if change > 0:
		change_standing("council", change * 0.3)
	else:
		change_standing("council", change * 0.5)

# === Serialization ===

func serialize_all() -> Array:
	var result: Array = []
	for f in _factions.values():
		result.append(f.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	_factions.clear()
	for d in data:
		var f := FactionData.from_dict(d)
		_factions[f.id] = f

# === Helpers ===

func _translate_level(level: String) -> String:
	match level:
		"allied": return "Союзник"
		"friendly": return "Дружелюбно"
		"neutral": return "Нейтрально"
		"displeased": return "Недовольство"
		"hostile": return "Враждебно"
	return level
