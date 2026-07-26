extends Node
## Manages text-based dilemma events that require player choices.

const DILEMMA_CHANCE_PER_DAY: float = 0.08  # 8% per day

var _active_dilemma_id: String = ""
var _active_dilemma: Dictionary = {}
var _queued_dilemmas: Array[Dictionary] = []
var _resume_after_resolution: bool = false
var _templates: Array[Dictionary] = [
	{
		"id": "bribe_merchant",
		"title": "Торговец предлагает взятку",
		"description": "К вам подошёл богатый купец и предложил 30 золотых за то, чтобы вы 'не заметили' его контрабанду.",
		"choices": [
			{"text": "Принять деньги", "effects": {"gold": 30, "council": -10, "guild": 5, "reputation": -3}},
			{"text": "Отказать с достоинством", "effects": {"council": 5, "morale": 3, "reputation": 2}},
		]
	},
	{
		"id": "wounded_thief",
		"title": "Раненый вор просит убежища",
		"description": "Израненный юноша с воровскими метками умоляет укрыть его от бандитов. Церковь поддержала бы милосердие.",
		"choices": [
			{"text": "Укрыть в казарме", "effects": {"church": 10, "council": -5, "thieves": 5}},
			{"text": "Арестовать", "effects": {"council": 5, "church": -5, "thieves": -3}},
			{"text": "Отпустить", "effects": {"thieves": 3}},
		]
	},
	{
		"id": "noble_demands",
		"title": "Аристократ требует освободить заключённого",
		"description": "Влиятельный лорд настаивает на освобождении своего сына, задержанного за пьяную драку.",
		"choices": [
			{"text": "Выполнить требование", "effects": {"council": 10, "reputation": -5, "morale": -3}},
			{"text": "Отказать", "effects": {"council": -10, "reputation": 3, "morale": 5}},
		]
	},
	{
		"id": "patrol_complaint",
		"title": "Жители жалуются на грубость патруля",
		"description": "Делегация горожан пришла с жалобой: стражники Жилого квартала ведут себя вызывающе.",
		"choices": [
			{"text": "Извиниться и наказать виновных", "effects": {"morale": -5, "reputation": 5, "church": 3}},
			{"text": "Проигнорировать", "effects": {"reputation": -3, "council": -2}},
			{"text": "Расследовать жалобу", "effects": {"morale": -2, "reputation": 3, "council": 3}},
		]
	},
	{
		"id": "temple_ceremony",
		"title": "Храм просит стражу для церемонии",
		"description": "Верховный жрец просит выделить отряд для охраны священной процессии на 2 дня.",
		"choices": [
			{"text": "Выделить стражу", "effects": {"church": 15, "morale": 3}},
			{"text": "Отказать — нет людей", "effects": {"church": -10}},
		]
	},
	{
		"id": "smuggler_info",
		"title": "Контрабандист предлагает информацию",
		"description": "Пойманный контрабандист готов сдать схрон банды за свободу и 50 золотых.",
		"choices": [
			{"text": "Купить информацию (50💰)", "effects": {"gold": -50, "thieves": 5, "gang_intel": 2}},
			{"text": "Отклонить предложение", "effects": {}},
			{"text": "Арестовать и допросить", "effects": {"guild": -5, "council": 5, "thieves": -5}},
		]
	},
	{
		"id": "guild_protection",
		"title": "Гильдия просит усилить охрану рынка",
		"description": "Глава Торговой Гильдии жалуется на участившиеся кражи и просит удвоить патрули на рынке.",
		"choices": [
			{"text": "Усилить патрули", "effects": {"guild": 10, "morale": -3}},
			{"text": "Отказать — ресурсов нет", "effects": {"guild": -8}},
			{"text": "Предложить нанять частную охрану", "effects": {"guild": -3, "council": 2}},
		]
	},
	{
		"id": "corrupt_guard",
		"title": "Стражник пойман на воровстве",
		"description": "Один из ваших стражников был замечен за кражей товаров с рынка. Торговцы требуют справедливости.",
		"choices": [
			{"text": "Уволить и компенсировать (20💰)", "effects": {"gold": -20, "guild": 8, "reputation": 3, "morale": -5}},
			{"text": "Замять дело", "effects": {"guild": -10, "reputation": -5, "thieves": 3}},
			{"text": "Публичное наказание", "effects": {"guild": 5, "reputation": 5, "morale": -8, "council": 3}},
		]
	},
	{
		"id": "thieves_offer",
		"title": "Послание от Воровской Гильдии",
		"description": "Анонимная записка: 'Мы можем снизить преступность в обмен на... невмешательство в дела Порта.'",
		"choices": [
			{"text": "Принять сделку", "effects": {"thieves": 15, "council": -10, "reputation": -5, "crime_reduction": true}},
			{"text": "Отклонить", "effects": {"thieves": -5}},
			{"text": "Устроить засаду на посланника", "effects": {"thieves": -15, "council": 5, "reputation": 3}},
		]
	},
	{
		"id": "royal_donation",
		"title": "Пожертвование от анонимного дворянина",
		"description": "Таинственный благодетель предлагает 80 золотых на 'укрепление стражи'. Без условий... на первый взгляд.",
		"choices": [
			{"text": "Принять с благодарностью", "effects": {"gold": 80, "council": -3}},
			{"text": "Отказаться — подозрительно", "effects": {"reputation": 2, "council": 3}},
			{"text": "Принять и расследовать источник", "effects": {"gold": 80, "council": 2, "morale": -2}},
		]
	},
	{
		"id": "deserter_spotted",
		"title": "Дезертир замечен в таверне",
		"description": "Бывший стражник, сбежавший месяц назад, пьёт в портовой таверне. У него могут быть ценные сведения.",
		"choices": [
			{"text": "Арестовать немедленно", "effects": {"morale": 3, "council": 3, "reputation": 2}},
			{"text": "Подослать шпиона — выведать информацию", "effects": {"thieves": 3, "gang_intel": 1, "morale": -2}},
			{"text": "Простить и вернуть в строй", "effects": {"morale": -5, "church": 5}},
		]
	},
	{
		"id": "plague_rumor",
		"title": "Слухи о чуме в Трущобах",
		"description": "Ходят слухи о больных крысах в Трущобах. Паника нарастает, но подтверждения нет.",
		"choices": [
			{"text": "Объявить карантин (30💰)", "effects": {"gold": -30, "church": 5, "reputation": 5, "council": 3}},
			{"text": "Отправить лекаря проверить", "effects": {"church": 3, "reputation": 2}},
			{"text": "Игнорировать — слухи есть слухи", "effects": {"reputation": -5, "church": -5}},
		]
	},
	{
		"id": "foreign_spy",
		"title": "Подозрительный иностранец",
		"description": "Странный человек рисует планы укреплений города. Торговец или шпион?",
		"choices": [
			{"text": "Арестовать для допроса", "effects": {"council": 5, "guild": -5, "reputation": 2}},
			{"text": "Установить слежку", "effects": {"council": 3, "thieves": 3, "morale": -2}},
			{"text": "Не вмешиваться — нет доказательств", "effects": {"guild": 2}},
		]
	},
	{
		"id": "orphan_thieves",
		"title": "Банда малолетних воришек",
		"description": "Группа сирот ворует еду на рынке. Торговцы требуют наказания, церковь — милосердия.",
		"choices": [
			{"text": "Отправить в приют (25💰)", "effects": {"gold": -25, "church": 10, "guild": 3, "reputation": 5}},
			{"text": "Арестовать как обычных воров", "effects": {"guild": 5, "church": -10, "reputation": -3}},
			{"text": "Нанять как информаторов", "effects": {"thieves": 8, "council": -5, "gang_intel": 1}},
		]
	},
	{
		"id": "guard_duel",
		"title": "Стражники требуют дуэль",
		"description": "Двое стражников поссорились из-за женщины и хотят решить спор поединком.",
		"choices": [
			{"text": "Разрешить дуэль на кулаках", "effects": {"morale": 5, "church": -3}},
			{"text": "Запретить и наказать обоих", "effects": {"morale": -8, "council": 3}},
			{"text": "Перевести в разные отряды", "effects": {"morale": -2}},
		]
	},
	{
		"id": "merchant_caravan",
		"title": "Караван просит эскорт",
		"description": "Богатый караван предлагает 60 золотых за охрану через опасный участок. Но это отвлечёт отряд на 2 дня.",
		"choices": [
			{"text": "Принять контракт (60💰)", "effects": {"gold": 60, "guild": 10, "morale": -3}},
			{"text": "Отказать — своих дел хватает", "effects": {"guild": -5}},
			{"text": "Запросить двойную плату", "effects": {"gold": 120, "guild": -3, "morale": -3}},
		]
	},
	{
		"id": "sacred_relic",
		"title": "Спор о священной реликвии",
		"description": "Церковь утверждает, что украденная статуэтка — священная реликвия. Торговец — что это его товар.",
		"choices": [
			{"text": "Вернуть Церкви", "effects": {"church": 12, "guild": -8}},
			{"text": "Вернуть торговцу", "effects": {"guild": 8, "church": -12}},
			{"text": "Конфисковать до выяснения", "effects": {"council": 5, "church": -3, "guild": -3}},
		]
	},
	{
		"id": "night_attack",
		"title": "Ночная атака на казарму",
		"description": "Неизвестные забросали казарму камнями ночью. Пострадавших нет, но стража в ярости.",
		"choices": [
			{"text": "Ввести комендантский час", "effects": {"morale": 5, "reputation": -5, "council": 3}},
			{"text": "Усилить ночные патрули", "effects": {"morale": 3, "reputation": 2}},
			{"text": "Начать розыск виновных (20💰)", "effects": {"gold": -20, "morale": 5, "council": 5, "reputation": 3}},
		]
	},
	{
		"id": "tax_collector",
		"title": "Сборщик налогов просит помощь",
		"description": "Королевский сборщик налогов не может войти в Трущобы без охраны. Жители его ненавидят.",
		"choices": [
			{"text": "Предоставить охрану", "effects": {"council": 10, "reputation": -8, "thieves": -5}},
			{"text": "Отказать — не наша забота", "effects": {"council": -8}},
			{"text": "Собрать налоги самим (бонус 15💰)", "effects": {"gold": 15, "council": 5, "reputation": -3}},
		]
	},
	{
		"id": "poison_well",
		"title": "Отравленный колодец",
		"description": "В Жилом квартале нашли отравленный колодец. Это диверсия или случайность?",
		"choices": [
			{"text": "Расследовать и очистить (40💰)", "effects": {"gold": -40, "reputation": 8, "church": 5, "council": 5}},
			{"text": "Перекрыть колодец, не расследуя", "effects": {"reputation": 2, "council": -3}},
			{"text": "Обвинить Воровскую Гильдию", "effects": {"thieves": -15, "council": 5, "reputation": -3}},
		]
	},
]

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)
	EventBus.dilemma_resolved.connect(_on_dilemma_resolved)
	EventBus.new_game_requested.connect(_clear_active_dilemma)
	EventBus.game_loaded.connect(_on_game_loaded)

func _on_game_loaded(_slot: int) -> void:
	_clear_active_dilemma()

func _on_day_started(day: int) -> void:
	if day < 5:
		return  # No dilemmas in first 5 days
	if randf() < DILEMMA_CHANCE_PER_DAY:
		_trigger_random_dilemma()

func _trigger_random_dilemma() -> void:
	var template: Dictionary = _templates.pick_random().duplicate(true)
	# Check gold requirements
	for choice in template.get("choices", []):
		var gold_cost: int = choice.get("effects", {}).get("gold", 0)
		if gold_cost < 0 and not EconomyManager.can_afford(abs(gold_cost)):
			choice["disabled"] = true
		else:
			choice["disabled"] = false

	request_dilemma(template)

func request_dilemma(dilemma: Dictionary) -> bool:
	## Serializes every runtime dilemma into one presentation flow.
	var dilemma_id := String(dilemma.get("id", ""))
	var choices: Array = dilemma.get("choices", [])
	if dilemma_id.is_empty() or choices.is_empty() or _has_dilemma_id(dilemma_id):
		return false

	var queued_dilemma: Dictionary = dilemma.duplicate(true)
	if not _active_dilemma_id.is_empty() or not _queued_dilemmas.is_empty():
		_queued_dilemmas.append(queued_dilemma)
		return true

	_resume_after_resolution = GameManager.state == GameManager.GameState.SIMULATING and not TimeManager.is_paused
	TimeManager.pause_time()
	_present_dilemma(queued_dilemma)
	return true

func _has_dilemma_id(dilemma_id: String) -> bool:
	if dilemma_id == _active_dilemma_id:
		return true
	for queued_dilemma in _queued_dilemmas:
		if String(queued_dilemma.get("id", "")) == dilemma_id:
			return true
	return false

func has_pending_dilemma() -> bool:
	return not _active_dilemma_id.is_empty() or not _queued_dilemmas.is_empty()

func _present_dilemma(dilemma: Dictionary) -> void:
	_active_dilemma = dilemma
	_active_dilemma_id = String(dilemma.get("id", ""))
	EventBus.dilemma_triggered.emit(dilemma)

func _on_dilemma_resolved(dilemma_id: String, choice_index: int) -> void:
	if dilemma_id != _active_dilemma_id:
		return

	var choices: Array = _active_dilemma.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return

	var template: Dictionary = {}
	for t in _templates:
		if t.id == dilemma_id:
			template = t
			break
	if not template.is_empty():
		var template_choices: Array = template.get("choices", [])
		var effects: Dictionary = template_choices[choice_index].get("effects", {})
		_apply_effects(effects)
	_finish_active_dilemma()

func _finish_active_dilemma() -> void:
	_active_dilemma_id = ""
	_active_dilemma.clear()
	if not _queued_dilemmas.is_empty():
		# Let every owner process dilemma_resolved before the next popup is emitted.
		call_deferred("_present_next_queued_dilemma")
		return

	var should_resume := _resume_after_resolution
	_resume_after_resolution = false
	if should_resume:
		GameManager.resume_simulation()

func _present_next_queued_dilemma() -> void:
	if not _active_dilemma_id.is_empty() or _queued_dilemmas.is_empty():
		return
	_present_dilemma(_queued_dilemmas.pop_front())

func _clear_active_dilemma() -> void:
	_active_dilemma_id = ""
	_active_dilemma.clear()
	_queued_dilemmas.clear()
	_resume_after_resolution = false

func _apply_effects(effects: Dictionary) -> void:
	# Gold
	var gold_change: int = int(effects.get("gold", 0))
	if gold_change > 0:
		EconomyManager.add_gold(gold_change, "Дилемма")
	elif gold_change < 0:
		EconomyManager.spend_gold(abs(gold_change), "Дилемма")

	# Faction standing
	for faction_id in ["council", "guild", "church", "thieves"]:
		var change: float = float(effects.get(faction_id, 0))
		if change != 0:
			FactionManager.change_standing(faction_id, change)

	# Reputation
	var rep: float = float(effects.get("reputation", 0))
	if rep != 0:
		ReputationManager.change_reputation(rep)

	# Morale
	var morale_change: float = float(effects.get("morale", 0))
	if morale_change != 0:
		for guard in GuardManager.get_alive_guards():
			guard.morale = clampf(guard.morale + morale_change, 0.0, 100.0)

	# Gang intel boost
	var gang_intel: int = int(effects.get("gang_intel", 0))
	if gang_intel > 0:
		var known := GangManager.get_known_gangs()
		if not known.is_empty():
			var gang = known.pick_random()
			gang.intel_level = mini(gang.intel_level + gang_intel, 10)
			EventBus.notification_requested.emit(
				"🕵 Получена информация о банде: %s" % gang.gang_name, "info"
			)

	# Crime reduction (thieves guild deal)
	if effects.get("crime_reduction", false):
		for d in DistrictManager.get_all_districts():
			d.current_crime_rate = clampf(d.current_crime_rate - 0.1, 0.05, 1.0)
		EventBus.notification_requested.emit("📉 Преступность временно снизилась", "success")
