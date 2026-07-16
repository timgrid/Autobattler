extends Node
## Manages scripted multi-step story chains.

var _chains: Array[Dictionary] = []
var _completed_ids: Array[String] = []
var _active_dilemma_id: String = ""
var _resume_after_resolution: bool = false

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)
	_setup_chains()

func _setup_chains() -> void:
	_chains = [
		{
			"id": "council_conspiracy",
			"title": "Заговор в Совете",
			"min_day": 10,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Анонимная записка",
					"description": "Вы нашли записку под дверью: 'Советник Гримальд планирует переворот. Будьте осторожны.'",
					"choices": [
						{"text": "Начать тайное расследование", "effects": {"council": -3, "morale": -2}},
						{"text": "Показать записку Совету", "effects": {"council": 5, "reputation": -3}},
						{"text": "Проигнорировать", "effects": {}},
					]
				},
				{
					"title": "Улики найдены",
					"description": "Ваши люди нашли тайные письма Гримальда. Он собирает наёмников.",
					"choices": [
						{"text": "Арестовать Гримальда (опасно)", "effects": {"council": 10, "reputation": 10, "morale": 5}},
						{"text": "Собрать больше доказательств", "effects": {"council": -5}},
					]
				},
				{
					"title": "Развязка: Заговор",
					"description": "Гримальд бежал ночью! Его наёмники атакуют казарму!",
					"choices": [
						{"text": "Оборонять казарму", "effects": {"morale": 10, "reputation": 15, "council": 15, "gold": -30}},
						{"text": "Эвакуировать и отступить", "effects": {"morale": -10, "reputation": -5}},
					]
				}
			]
		},
		{
			"id": "port_shadows",
			"title": "Тени порта",
			"min_day": 15,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Загадочные исчезновения",
					"description": "Трое докеров пропали за неделю. Их семьи умоляют о помощи.",
					"choices": [
						{"text": "Расследовать лично", "effects": {"reputation": 5, "morale": -3}},
						{"text": "Отправить отряд в порт", "effects": {"morale": -2}},
						{"text": "Это дело для магистрата", "effects": {"reputation": -5}},
					]
				},
				{
					"title": "Связь с Гильдией",
					"description": "Пропавшие — свидетели контрабанды Воровской Гильдии. Вам предлагают сделку.",
					"choices": [
						{"text": "Принять сделку: молчание за информацию", "effects": {"thieves": 15, "council": -10}},
						{"text": "Отклонить: закон есть закон", "effects": {"thieves": -10, "council": 5, "reputation": 5}},
					]
				},
				{
					"title": "Рейд на логово",
					"description": "Вы нашли подземный склад. Момент для удара.",
					"choices": [
						{"text": "Штурм! (40💰)", "effects": {"gold": -40, "thieves": -20, "reputation": 15, "council": 10}},
						{"text": "Сделка: улики в обмен на неприкосновенность", "effects": {"thieves": 10, "gang_intel": 3}},
					]
				}
			]
		},
		{
			"id": "temple_relic",
			"title": "Реликвия Храма",
			"min_day": 20,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Кража реликвии",
					"description": "Священный кристалл украден из Храма! Верховный жрец вне себя.",
					"choices": [
						{"text": "Немедленно начать розыск", "effects": {"church": 10, "morale": -3}},
						{"text": "Опросить свидетелей", "effects": {"church": 3}},
					]
				},
				{
					"title": "Улики ведут к Совету",
					"description": "Кристалл нашли в кабинете советника. Совет и Церковь на грани войны.",
					"choices": [
						{"text": "Арестовать советника", "effects": {"church": 15, "council": -15}},
						{"text": "Тайное расследование — может быть подставой", "effects": {"council": 3, "church": -5}},
					]
				},
				{
					"title": "Истина раскрыта",
					"description": "Кристалл подбросили воры, чтобы стравить Совет и Церковь!",
					"choices": [
						{"text": "Опубликовать правду", "effects": {"church": 10, "council": 10, "thieves": -15, "reputation": 10}},
						{"text": "Использовать знание для давления", "effects": {"thieves": 5, "council": 5, "reputation": -5}},
					]
				}
			]
		},
		{
			"id": "rat_king",
			"title": "Крысиный Король",
			"min_day": 12,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Таинственный лидер",
					"description": "Ходят слухи о новом лидере воров — «Крысином Короле». Его ещё никто не видел.",
					"choices": [
						{"text": "Назначить награду за информацию (30💰)", "effects": {"gold": -30, "thieves": -5, "gang_intel": 2}},
						{"text": "Усилить патрули в Трущобах", "effects": {"morale": -3}},
					]
				},
				{
					"title": "Ловушка",
					"description": "Информатор назначил встречу. Это может быть ловушка.",
					"choices": [
						{"text": "Пойти на встречу", "effects": {"thieves": -5, "gang_intel": 3}},
						{"text": "Отправить переодетого стражника", "effects": {"thieves": -3, "gang_intel": 1, "morale": -2}},
						{"text": "Проигнорировать — слишком рискованно", "effects": {}},
					]
				},
				{
					"title": "Крысиный Король раскрыт",
					"description": "Лидер воров — бывший стражник! Он знает все ваши маршруты.",
					"choices": [
						{"text": "Ночной рейд на логово (50💰)", "effects": {"gold": -50, "thieves": -20, "reputation": 10, "morale": 5}},
						{"text": "Предложить амнистию за сдачу", "effects": {"thieves": 5, "church": 5, "reputation": -5}},
					]
				}
			]
		},
		{
			"id": "lost_caravan",
			"title": "Пропавший караван",
			"min_day": 18,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Караван не прибыл",
					"description": "Богатый торговый караван должен был прибыть 3 дня назад. Гильдия бьёт тревогу.",
					"choices": [
						{"text": "Отправить поисковый отряд", "effects": {"guild": 10, "morale": -3}},
						{"text": "Подождать ещё день", "effects": {"guild": -5}},
					]
				},
				{
					"title": "Следы найдены",
					"description": "Караван разграблен в лесу. Охрана перебита. Это не обычные бандиты.",
					"choices": [
						{"text": "Преследовать грабителей", "effects": {"guild": 5, "morale": -5}},
						{"text": "Укрепить дороги (60💰)", "effects": {"gold": -60, "guild": 10, "reputation": 5}},
					]
				},
				{
					"title": "Наёмники Гримальда",
					"description": "Грабители — наёмники, нанятые кем-то из Совета. Гильдия в ярости.",
					"choices": [
						{"text": "Раскрыть заказчика", "effects": {"guild": 15, "council": -10, "reputation": 10}},
						{"text": "Замять — сохранить баланс", "effects": {"guild": -5, "council": 5}},
						{"text": "Потребовать компенсацию с Совета (100💰)", "effects": {"gold": 100, "council": -15, "guild": 10}},
					]
				}
			]
		},
		{
			"id": "black_plague",
			"title": "Чёрная чума",
			"min_day": 25,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Болезнь в Трущобах",
					"description": "Люди в Трущобах болеют странной лихорадкой. Церковь молится, Совет молчит.",
					"choices": [
						{"text": "Карантин Трущоб (50💰)", "effects": {"gold": -50, "church": 5, "reputation": 5}},
						{"text": "Вызвать королевских лекарей (80💰)", "effects": {"gold": -80, "council": 10, "church": 5}},
						{"text": "Обеспечить стражу масками", "effects": {"morale": -5}},
					]
				},
				{
					"title": "Отравление!",
					"description": "Это не чума — кто-то отравил колодцы! Нашли следы алхимических реагентов.",
					"choices": [
						{"text": "Обыскать все лаборатории", "effects": {"guild": -5, "council": 5}},
						{"text": "Проследить за поставщиками ядов", "effects": {"thieves": -5, "gang_intel": 2}},
					]
				},
				{
					"title": "Заговор раскрыт",
					"description": "Отравитель — агент другого города! Война или дипломатия?",
					"choices": [
						{"text": "Публичный суд — укрепить мораль", "effects": {"morale": 10, "reputation": 15, "council": 10}},
						{"text": "Тайный обмен на шпиона", "effects": {"council": 5, "thieves": 5, "reputation": -5}},
					]
				}
			]
		},
		{
			"id": "royal_tournament",
			"title": "Королевский турнир",
			"min_day": 30,
			"triggered": false,
			"current_step": 0,
			"steps": [
				{
					"title": "Приглашение на турнир",
					"description": "Король приглашает лучших воинов города на Королевский Турнир. Призы: золото и слава.",
					"choices": [
						{"text": "Отправить лучших бойцов", "effects": {"morale": 10, "council": 5}},
						{"text": "Отказаться — стража нужна городу", "effects": {"council": -5, "morale": -5}},
					]
				},
				{
					"title": "Первый раунд",
					"description": "Ваши стражники сражаются с королевскими рыцарями! Толпа ревёт.",
					"choices": [
						{"text": "Честный бой", "effects": {"morale": 5, "reputation": 5}},
						{"text": "Хитрая тактика", "effects": {"morale": 3, "council": -3, "reputation": 3}},
					]
				},
				{
					"title": "Финал!",
					"description": "Ваш боец в финале! Ставки высоки — честь всей стражи.",
					"choices": [
						{"text": "Победа! (честный бой)", "effects": {"gold": 150, "morale": 15, "reputation": 20, "council": 15}},
						{"text": "Поступиться честью ради гарантии (подкуп)", "effects": {"gold": 100, "morale": -10, "reputation": -10, "thieves": 5}},
					]
				}
			]
		},
	]

func _on_day_started(day: int) -> void:
	for chain in _chains:
		if chain.triggered and chain.current_step < chain.steps.size():
			# Already active — check if enough days passed since last step (every 3 days)
			if day % 3 == 0:
				_trigger_step(chain)
			return  # Only one chain active at a time
	# Try to trigger a new chain
	for chain in _chains:
		if not chain.triggered and chain.id not in _completed_ids:
			if day >= chain.min_day and randf() < 0.12:
				chain.triggered = true
				_trigger_step(chain)
				return

func _trigger_step(chain: Dictionary) -> void:
	var step_idx: int = chain.current_step
	if step_idx >= chain.steps.size():
		return
	var step: Dictionary = chain.steps[step_idx]
	var dilemma := {
		"id": "%s_step_%d" % [chain.id, step_idx],
		"title": "📜 %s: %s" % [chain.title, step.title],
		"description": step.description,
		"choices": step.choices,
	}
	# Listen for resolution
	if not EventBus.dilemma_resolved.is_connected(_on_story_resolved):
		EventBus.dilemma_resolved.connect(_on_story_resolved)
	_active_dilemma_id = dilemma.id
	_resume_after_resolution = GameManager.state == GameManager.GameState.SIMULATING and not TimeManager.is_paused
	TimeManager.pause_time()
	EventBus.dilemma_triggered.emit(dilemma)

func _on_story_resolved(dilemma_id: String, choice_index: int) -> void:
	if dilemma_id != _active_dilemma_id:
		return

	for chain in _chains:
		if not chain.triggered:
			continue
		var expected_id := "%s_step_%d" % [chain.id, chain.current_step]
		if dilemma_id != expected_id:
			continue
		# Apply effects
		var step: Dictionary = chain.steps[chain.current_step]
		var choices: Array = step.get("choices", [])
		if choice_index >= 0 and choice_index < choices.size():
			var effects: Dictionary = choices[choice_index].get("effects", {})
			_apply_story_effects(effects)
		chain.current_step += 1
		if chain.current_step >= chain.steps.size():
			_completed_ids.append(chain.id)
			chain.triggered = false
			EventBus.notification_requested.emit(
				"✅ Сюжетная цепочка завершена: %s" % chain.title, "success"
			)
		_finish_active_dilemma()
		return

func _finish_active_dilemma() -> void:
	var should_resume := _resume_after_resolution
	_active_dilemma_id = ""
	_resume_after_resolution = false
	if should_resume:
		GameManager.resume_simulation()

func _apply_story_effects(effects: Dictionary) -> void:
	var gold_change: int = int(effects.get("gold", 0))
	if gold_change > 0:
		EconomyManager.add_gold(gold_change, "Сюжет")
	elif gold_change < 0:
		EconomyManager.spend_gold(abs(gold_change), "Сюжет")
	for faction_id in ["council", "guild", "church", "thieves"]:
		var change: float = float(effects.get(faction_id, 0))
		if change != 0:
			FactionManager.change_standing(faction_id, change)
	var rep: float = float(effects.get("reputation", 0))
	if rep != 0:
		ReputationManager.change_reputation(rep)
	var morale_change: float = float(effects.get("morale", 0))
	if morale_change != 0:
		for guard in GuardManager.get_alive_guards():
			guard.morale = clampf(guard.morale + morale_change, 0.0, 100.0)
	var gang_intel: int = int(effects.get("gang_intel", 0))
	if gang_intel > 0:
		var known := GangManager.get_known_gangs()
		if not known.is_empty():
			var gang = known.pick_random()
			gang.intel_level = mini(gang.intel_level + gang_intel, 10)

func serialize_all() -> Dictionary:
	var chains_data: Array = []
	for c in _chains:
		chains_data.append({
			"id": c.id, "triggered": c.triggered, "current_step": c.current_step,
		})
	return {"chains": chains_data, "completed": _completed_ids.duplicate()}

func deserialize_all(data: Dictionary) -> void:
	_completed_ids.clear()
	_active_dilemma_id = ""
	_resume_after_resolution = false
	for chain in _chains:
		chain.triggered = false
		chain.current_step = 0
	for cid in data.get("completed", []):
		_completed_ids.append(cid)
	for saved in data.get("chains", []):
		for chain in _chains:
			if chain.id == saved.get("id", ""):
				chain.triggered = saved.get("triggered", false)
				chain.current_step = saved.get("current_step", 0)
