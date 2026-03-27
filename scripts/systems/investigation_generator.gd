class_name InvestigationGenerator
extends Node

var _next_id: int = 0

# Имена для генерации персонажей
var _first_names: Array[String] = ["Артур", "Борис", "Влад", "Грегор", "Дирк", "Мария", "Анна", "Клара", "Эльза", "Труди"]
var _last_names: Array[String] = ["Смит", "Крюгер", "Фокс", "Блэк", "Шнайдер", "Бауэр", "Кох", "Ланге", "Вульф", "Мюллер"]

const TEMPLATES = {
	"murder": {
		"titles": [
			"Убийство в %s",
			"Тело найдено в %s",
			"Кровавое дело в %s"
		],
		"descriptions": [
			"Обнаружено тело %s. Следы борьбы. Соседи ничего не видели.",
			"Тело %s найдено на рассвете. Рана от клинка. Ограбление?",
			"%s найден мёртвым в собственном доме. Замок не взломан."
		],
		"clues_required": 3,
		"days_limit": 10,
		"clue_difficulty": 0.35,
		"interrogation_difficulty": 0.5,
		"operation_difficulty": 0.6,
		"perpetrator_count": [1, 3],
		"perpetrator_strength": [5, 8],
		"reward_gold": [40, 80],
		"reward_reputation": [15.0, 30.0],
		"reward_xp": 80,
		"possible_clues": [
			"Окровавленный нож найден в канаве неподалёку",
			"Свидетель видел человека в тёмном плаще",
			"На теле обнаружена записка с символом",
			"Сосед слышал крики примерно в полночь",
			"Следы грязных сапог ведут к порту",
			"Найден обрывок ткани дорогого сукна",
			"Торговец узнал на жертве украденный медальон"
		]
	},
	"kidnapping": {
		"titles": [
			"Похищение в %s",
			"Пропавший без вести в %s",
			"Исчезновение в %s"
		],
		"descriptions": [
			"%s не вернулся домой три дня назад. Семья в отчаянии.",
			"Дочь торговца %s похищена. Оставлена записка с требованиями.",
			"%s исчез по дороге домой. Найдены следы борьбы."
		],
		"clues_required": 4,
		"days_limit": 7,  # Срочнее — жизнь под угрозой
		"clue_difficulty": 0.4,
		"interrogation_difficulty": 0.45,
		"operation_difficulty": 0.7,
		"perpetrator_count": [2, 5],
		"perpetrator_strength": [4, 7],
		"reward_gold": [60, 120],
		"reward_reputation": [20.0, 40.0],
		"reward_xp": 100,
		"possible_clues": [
			"Найден клочок мешковины с запахом рыбы — порт?",
			"Информатор видел подозрительный фургон",
			"Записка с требованиями написана левой рукой",
			"На месте найден необычный медный амулет",
			"Нищий у ворот видел, как жертву затолкали в повозку",
			"В таверне слышали разговор о 'посылке для босса'"
		]
	},
	"smuggling": {
		"titles": [
			"Контрабанда в %s",
			"Нелегальный товар в %s",
			"Подпольная торговля в %s"
		],
		"descriptions": [
			"Подозрительные ночные разгрузки у складов %s.",
			"Таможенный чиновник сообщил о подделанных документах в %s.",
			"В %s обнаружены следы запрещённых товаров."
		],
		"clues_required": 3,
		"days_limit": 14,
		"clue_difficulty": 0.45,
		"interrogation_difficulty": 0.4,
		"operation_difficulty": 0.5,
		"perpetrator_count": [3, 8],
		"perpetrator_strength": [3, 6],
		"reward_gold": [50, 100],
		"reward_reputation": [10.0, 25.0],
		"reward_xp": 70,
		"possible_clues": [
			"Поддельные печати на документах о грузах",
			"Охранник склада подозрительно разбогател",
			"Ночью видели лодку без опознавательных знаков",
			"Запах редких специй из запертого подвала",
			"Карта с пометками маршрутов найдена в таверне"
		]
	},
	"conspiracy": {
		"titles": [
			"Заговор в %s",
			"Тайные встречи в %s",
			"Тени над %s"
		],
		"descriptions": [
			"Анонимное письмо предупреждает о заговоре против стражи в %s.",
			"Несколько влиятельных людей %s замечены на тайных встречах.",
			"Странные символы появились на стенах %s. Кто-то готовит переворот."
		],
		"clues_required": 5,
		"days_limit": 21,
		"clue_difficulty": 0.5,
		"interrogation_difficulty": 0.6,
		"operation_difficulty": 0.8,
		"perpetrator_count": [5, 12],
		"perpetrator_strength": [5, 9],
		"reward_gold": [100, 200],
		"reward_reputation": [30.0, 50.0],
		"reward_xp": 150,
		"possible_clues": [
			"Шифрованное послание перехвачено у курьера",
			"Оружие скрытно завозится в город",
			"Заговорщик проговорился в пьяном виде",
			"Найден тайник с картами казарм стражи",
			"Информатор сообщил имя одного из участников",
			"Символ на стене совпадает с гербом опальной семьи"
		]
	}
}

func generate_name() -> String:
	return _first_names[randi() % _first_names.size()] + " " + _last_names[randi() % _last_names.size()]

func generate(crime_type: String, district_name: String) -> InvestigationData:
	var template = TEMPLATES.get(crime_type)
	if not template:
		return null
	
	var inv = InvestigationData.new()
	inv.investigation_id = _next_id
	_next_id += 1
	
	inv.crime_type = crime_type
	inv.district = district_name
	
	# Генерация имён персонажей
	inv.victim_name = generate_name()
	inv.suspect_name = generate_name()
	inv.witness_name = generate_name()
	
	# Заголовок и описание
	inv.title = template.titles.pick_random() % district_name
	inv.description = template.descriptions.pick_random() % inv.victim_name
	
	# Параметры
	inv.clues_required = template.clues_required
	inv.days_limit = template.days_limit
	inv.clue_difficulty = template.clue_difficulty
	inv.interrogation_difficulty = template.interrogation_difficulty
	inv.operation_difficulty = template.operation_difficulty
	
	# Рандомизированные диапазоны
	inv.perpetrator_count = randi_range(
		template.perpetrator_count[0], template.perpetrator_count[1])
	inv.perpetrator_strength = randi_range(
		template.perpetrator_strength[0], template.perpetrator_strength[1])
	inv.reward_gold = randi_range(
		template.reward_gold[0], template.reward_gold[1])
	inv.reward_reputation = randf_range(
		template.reward_reputation[0], template.reward_reputation[1])
	inv.reward_xp = template.reward_xp
	
	inv.day_opened = TimeManager.current_day
	
	# Генерация решений (развилок)
	inv.available_decisions = _generate_decisions(crime_type)
	
	return inv

func _generate_decisions(crime_type: String) -> Array[Dictionary]:
	var decisions: Array[Dictionary] = []
	
	match crime_type:
		"murder":
			decisions = [
				{
					"id": "arrest_suspect",
					"text": "⚔️ Арестовать подозреваемого",
					"description": "Немедленный арест. Быстро, но заказчик уйдёт.",
					"consequences": {
						"combat_difficulty_mult": 0.5,
						"reward_gold_mult": 0.6,
						"reward_reputation_mult": 0.7,
						"reveals_gang": false,
						"next_chain": false
					}
				},
				{
					"id": "shadow_suspect",
					"text": "🥷 Проследить за подозреваемым",
					"description": "Требует навык Скрытность. Может вывести на заказчика.",
					"consequences": {
						"requires_skill": "stealth",
						"requires_skill_level": 2,
						"combat_difficulty_mult": 1.0,
						"reward_gold_mult": 1.5,
						"reward_reputation_mult": 1.3,
						"reveals_gang": true,
						"next_chain": true
					}
				},
				{
					"id": "set_trap",
					"text": "🪤 Устроить засаду",
					"description": "Подставить ловушку. Рискованно, но эффективно.",
					"consequences": {
						"combat_difficulty_mult": 0.7,
						"surprise_bonus": 1.3,
						"reward_gold_mult": 1.2,
						"reward_reputation_mult": 1.1,
						"reveals_gang": true,
						"next_chain": false,
						"injury_risk_mult": 0.5
					}
				}
			]
		"kidnapping":
			decisions = [
				{
					"id": "storm_hideout",
					"text": "⚔️ Штурмовать укрытие",
					"description": "Быстрый рейд. Жертва может пострадать в хаосе.",
					"consequences": {
						"combat_difficulty_mult": 1.2,
						"victim_rescue_chance": 0.7,
						"reward_reputation_mult": 1.0,
						"reveals_gang": false
					}
				},
				{
					"id": "negotiate",
					"text": "🗣 Переговоры",
					"description": "Требует Харизму. Безопаснее для жертвы, но дороже.",
					"consequences": {
						"requires_attribute": "charisma",
						"requires_attribute_value": 7,
						"combat_difficulty_mult": 0.3,
						"victim_rescue_chance": 0.95,
						"gold_cost": 50,
						"reward_reputation_mult": 0.8,
						"reveals_gang": false
					}
				},
				{
					"id": "stealth_rescue",
					"text": "🥷 Тайное проникновение",
					"description": "Малый отряд проникает скрытно. Нужна Скрытность.",
					"consequences": {
						"requires_skill": "stealth",
						"requires_skill_level": 3,
						"max_squad_size": 3,
						"combat_difficulty_mult": 0.6,
						"victim_rescue_chance": 0.9,
						"reward_reputation_mult": 1.4,
						"reveals_gang": true,
						"next_chain": true
					}
				}
			]
		"smuggling":
			decisions = [
				{
					"id": "raid_warehouse",
					"text": "⚔️ Рейд на склад",
					"description": "Конфисковать товар. Контрабандисты могут сбежать.",
					"consequences": {
						"combat_difficulty_mult": 0.8,
						"reward_gold_mult": 1.5,  # Конфискация!
						"reward_reputation_mult": 1.0,
						"criminals_escape_chance": 0.4,
						"reveals_gang": false
					}
				},
				{
					"id": "follow_trail",
					"text": "🔍 Проследить цепочку поставок",
					"description": "Дольше, но раскроет всю сеть.",
					"consequences": {
						"extra_days": 5,
						"requires_skill": "investigation",
						"requires_skill_level": 2,
						"reward_gold_mult": 1.0,
						"reward_reputation_mult": 1.8,
						"reveals_gang": true,
						"next_chain": true
					}
				},
				{
					"id": "bribe_informant",
					"text": "💰 Купить информацию",
					"description": "Заплатить информатору. Быстро и надёжно, но дорого.",
					"consequences": {
						"gold_cost": 40,
						"skip_to_operation": true,
						"combat_difficulty_mult": 0.9,
						"reward_reputation_mult": 1.0,
						"reveals_gang": true
					}
				}
			]
		"conspiracy":
			decisions = [
				{
					"id": "mass_arrests",
					"text": "⚔️ Массовые аресты",
					"description": "Арестовать всех подозреваемых. Грубо, но эффективно.",
					"consequences": {
						"combat_difficulty_mult": 1.5,
						"requires_squads": 2,
						"reward_reputation_mult": 0.7,  # Народ недоволен
						"reputation_with_nobles": -15,
						"reveals_gang": true,
						"conspiracy_suppressed": true
					}
				},
				{
					"id": "infiltrate",
					"text": "🥷 Внедрить агента",
					"description": "Долго. Один стражник уходит 'под прикрытие' на 7 дней.",
					"consequences": {
						"requires_skill": "stealth",
						"requires_skill_level": 4,
						"agent_unavailable_days": 7,
						"agent_risk": 0.15,  # Шанс раскрытия → ранение
						"reward_reputation_mult": 2.0,
						"reveals_gang": true,
						"next_chain": true,
						"full_network_revealed": true
					}
				},
				{
					"id": "report_to_council",
					"text": "📜 Доложить городскому совету",
					"description": "Передать дело выше. Безопасно, но мало славы.",
					"consequences": {
						"combat_difficulty_mult": 0.0,  # Нет боя
						"reward_gold_mult": 0.3,
						"reward_reputation_mult": 0.5,
						"council_reputation": 20,
						"reveals_gang": false
					}
				}
			]
	
	return decisions
