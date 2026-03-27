class_name EventManagerScript
extends Node

var active_events: Array[RandomEvent] = []

const EVENT_CHANCE_PER_DAY: float = 0.15

var EVENT_TEMPLATES: Array[Dictionary] = [
	{
		"id": "festival",
		"title": "Праздник урожая",
		"description": "Город гуляет. Преступность падает, но стражники отвлекаются.",
		"duration": 3,
		"effects": {
			"morale": 5.0,
			"economy_mult": 1.2,
			"crime_rate": -0.1
		}
	},
	{
		"id": "riot",
		"title": "Бунт в Трущобах",
		"description": "Люди недовольны пайками. Количество драк и грабежей зашкаливает.",
		"duration": 2,
		"target_district": "Трущобы",
		"effects": {
			"crime_rate": 0.3,
			"combat_difficulty": 1.2,
			"morale": -5.0
		}
	},
	{
		"id": "plague_scare",
		"title": "Угроза чумы",
		"description": "Найдены крысы с признаками скверны. Город замер в страхе.",
		"duration": 5,
		"effects": {
			"economy_mult": 0.5,
			"morale": -10.0
		}
	},
	{
		"id": "inspection",
		"title": "Инспекция Короны",
		"description": "В город прибыл королевский ревизор. Штрафы за провалы утроены.",
		"duration": 3,
		"effects": {
			# We can use checks against EventManager.has_active_event("inspection") 
			# in other managers
		}
	}
]

func _ready():
	EventBus.day_started.connect(_on_day_started)

func _on_day_started(_day: int):
	# Проверка истекших событий
	var to_remove = []
	for e in active_events:
		e.days_active += 1
		_apply_daily_effect(e)
		
		if e.is_expired():
			to_remove.append(e)
	
	for e in to_remove:
		active_events.erase(e)
		EventBus.notification_requested.emit("Событие завершилось: " + e.title, "info")
	
	# Шанс нового события
	if active_events.is_empty() and randf() < EVENT_CHANCE_PER_DAY:
		_trigger_random_event()

func _trigger_random_event():
	var template = EVENT_TEMPLATES.pick_random()
	
	var ev = RandomEvent.new()
	ev.id = template.id
	ev.title = template.title
	ev.description = template.description
	ev.duration_days = template.duration
	
	if template.has("target_district"):
		ev.target_district = template.target_district
		
	if template.has("effects"):
		ev.effect_morale = template.effects.get("morale", 0.0)
		ev.effect_economy_mult = template.effects.get("economy_mult", 1.0)
		ev.effect_crime_rate = template.effects.get("crime_rate", 0.0)
		ev.effect_combat_difficulty = template.effects.get("combat_difficulty", 1.0)
	
	active_events.append(ev)
	TimeManager.pause_time()
	EventBus.notification_requested.emit("⚠️ СОБЫТИЕ: " + ev.title + "\n" + ev.description, "warning")

func _apply_daily_effect(ev: RandomEvent):
	# Мораль
	if ev.effect_morale != 0:
		for guard in GuardManager.get_all_guards():
			if guard.status == GuardData.Status.HEALTHY:
				guard.morale = clampf(guard.morale + ev.effect_morale, 0.0, 100.0)
	
	# Преступность (влияет мгновенно на сегодняшний генератор, если применяем перед CrimeManager)
	if ev.effect_crime_rate != 0:
		if ev.target_district:
			var d = DistrictManager.get_district_by_name(ev.target_district)
			if d:
				d.current_crime_rate = clampf(d.current_crime_rate + ev.effect_crime_rate, 0.0, 1.0)
		else:
			for d in DistrictManager.get_all_districts():
				d.current_crime_rate = clampf(d.current_crime_rate + ev.effect_crime_rate, 0.0, 1.0)

# Глобальные геттеры для других систем
func get_economy_multiplier() -> float:
	var mult = 1.0
	for e in active_events:
		mult *= e.effect_economy_mult
	return mult

func get_combat_difficulty_multiplier(district_name: String) -> float:
	var mult = 1.0
	for e in active_events:
		if e.target_district == "" or e.target_district == district_name:
			mult *= e.effect_combat_difficulty
	return mult

func has_active_event(event_id: String) -> bool:
	for e in active_events:
		if e.id == event_id:
			return true
	return false
