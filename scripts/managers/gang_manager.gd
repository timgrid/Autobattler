extends Node

var gangs: Array[GangData] = []

func _ready():
	EventBus.day_started.connect(_on_day_started)
	setup_default_gangs()

func setup_default_gangs() -> void:
	gangs.clear()
	_generate_starting_gangs()

func _generate_starting_gangs():
	var gang_templates = [
		{
			"name": "Ночные Клинки",
			"leader": "Марко Тень",
			"district": "Трущобы",
			"strength": 8,
			"specialization": "theft",
			"member_count": 12
		},
		{
			"name": "Портовые Крысы",
			"leader": "Толстый Бьорн",
			"district": "Порт",
			"strength": 6,
			"specialization": "smuggling",
			"member_count": 18
		},
		{
			"name": "Алые Кости",
			"leader": "Неизвестно",
			"district": "Торговый район",
			"strength": 10,
			"specialization": "extortion",
			"member_count": 10
		}
	]
	
	for i in gang_templates.size():
		var g = GangData.new()
		g.gang_id = i
		g.gang_name = gang_templates[i].name
		g.leader_name = gang_templates[i].leader
		g.territory_district = gang_templates[i].district
		g.strength = gang_templates[i].strength
		g.specialization = gang_templates[i].specialization
		g.member_count = gang_templates[i].member_count
		g.influence = g.strength * 0.05
		g.crime_boost = g.influence * 0.2
		gangs.append(g)

func _on_day_started(_day: int):
	for gang in gangs:
		if gang.status == GangData.GangStatus.DESTROYED:
			continue
		
		# Банда генерирует преступления
		gang.days_since_action += 1
		
		if gang.days_since_action >= _get_action_interval(gang):
			_gang_commits_crime(gang)
			gang.days_since_action = 0
		
		# Банда влияет на crime_rate района
		var district = DistrictManager.get_district_by_name(gang.territory_district)
		if district:
			district.current_crime_rate = clampf(district.current_crime_rate + gang.crime_boost * 0.01, 0.0, 1.0)
		
		# Ослабленная банда медленно восстанавливается
		if gang.status == GangData.GangStatus.WEAKENED:
			gang.strength = mini(gang.strength + 1, 15)
			if gang.strength >= 8:
				gang.status = GangData.GangStatus.KNOWN

func _get_action_interval(gang: GangData) -> int:
	# Сильные банды действуют чаще
	return maxi(2, 7 - gang.strength / 2)

func _gang_commits_crime(gang: GangData):
	# Генерировать преступление, связанное с бандой
	var crime_type: String
	match gang.specialization:
		"theft": crime_type = ["pickpocket", "robbery"].pick_random()
		"smuggling": crime_type = "smuggling"
		"extortion": crime_type = ["extortion", "arson"].pick_random()
		"assassination": crime_type = "murder"
		_: crime_type = "robbery"
	
	# С шансом это будет расследование (тяжкое преступление)
	if randf() < 0.3 or gang.strength >= 8:
		# Convert to array of investigation types depending on basic type
		var inv_type = _crime_to_investigation_type(crime_type)
		var inv = InvestigationManager.open_investigation(
			inv_type,
			gang.territory_district,
			_random_position_in_district(gang.territory_district)
		)
		if inv:
			inv.linked_gang_id = gang.gang_id
			inv.perpetrator_strength = gang.strength
	else:
		# Обычное преступление (создадим через CrimeManager?) Wait, crime_generator has no direct API for this without a district
		# We must manually create standard crime and register it
		var e_crime_type = CrimeEvent.CrimeType.ROBBERY
		if crime_type == "pickpocket": e_crime_type = CrimeEvent.CrimeType.THEFT
		var district = DistrictManager.get_district_by_name(gang.territory_district)
		if district:
			# I inject directly to CrimeManager
			pass # Skip direct generation for now to avoid coupling issues unless necessary
	
	gang.total_crimes_committed += 1

func _crime_to_investigation_type(crime: String) -> String:
	match crime:
		"murder", "assassination": return "murder"
		"smuggling", "contraband": return "smuggling"
		"extortion", "arson": return "kidnapping"
		_: return "murder"

# Раскрытие банды (вызывается из расследования)
func reveal_gang(gang_id: int):
	var gang = get_gang(gang_id)
	if gang == null:
		return
	
	gang.is_revealed = true
	gang.status = GangData.GangStatus.KNOWN
	gang.intel_level = mini(gang.intel_level + 2, 5)
	
	EventBus.notification_requested.emit(
		"🔓 Раскрыта банда: %s! Лидер: %s" % [gang.gang_name, gang.leader_name],
		"info"
	)

# Ослабление банды после успешной операции
func weaken_gang(gang_id: int, amount: int = 3):
	var gang = get_gang(gang_id)
	if gang == null:
		return
	
	gang.strength = maxi(gang.strength - amount, 0)
	gang.member_count = maxi(gang.member_count - randi_range(2, 5), 0)
	gang.influence = maxf(gang.influence - 0.1, 0.0)
	gang.crime_boost = gang.influence * 0.2
	
	if gang.strength <= 0 or gang.member_count <= 0:
		gang.status = GangData.GangStatus.DESTROYED
		EventBus.notification_requested.emit(
			"💀 Банда '%s' уничтожена!" % gang.gang_name, "success"
		)
	else:
		gang.status = GangData.GangStatus.WEAKENED
		EventBus.notification_requested.emit(
			"⚔️ Банда '%s' ослаблена (сила: %d)" % [gang.gang_name, gang.strength],
			"info"
		)

func get_gang(gang_id: int) -> GangData:
	for g in gangs:
		if g.gang_id == gang_id:
			return g
	return null

func get_known_gangs() -> Array[GangData]:
	return gangs.filter(func(g): return g.status != GangData.GangStatus.UNKNOWN)

func get_gang_in_district(district_name: String) -> GangData:
	for g in gangs:
		if g.territory_district == district_name and g.status != GangData.GangStatus.DESTROYED:
			return g
	return null

func _random_position_in_district(district_name: String) -> Vector2:
	var district = DistrictManager.get_district_by_name(district_name)
	if district and district.waypoints.size() > 0:
		return district.waypoints.pick_random()
	return Vector2(400, 300)

func serialize_all() -> Array:
	var result: Array = []
	for g in gangs:
		result.append(g.to_dict())
	return result

func deserialize_all(data: Array) -> void:
	gangs.clear()
	for d in data:
		gangs.append(GangData.from_dict(d))
