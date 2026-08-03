extends Node

const InvestigationGeneratorClass = preload("res://scripts/systems/investigation_generator.gd")

var active_investigations: Array[InvestigationData] = []
var closed_investigations: Array[InvestigationData] = []
var generator = InvestigationGeneratorClass.new()

signal investigation_opened(inv: InvestigationData)
signal investigation_updated(inv: InvestigationData)
signal clue_found(inv: InvestigationData, clue: String)
signal interrogation_available(inv: InvestigationData)
signal decision_required(inv: InvestigationData)
signal investigation_resolved(inv: InvestigationData, success: bool)

func _ready():
	EventBus.hour_passed.connect(_on_hour_passed)
	EventBus.day_started.connect(_on_day_started)

func get_investigation(inv_id: int) -> InvestigationData:
	return _get_investigation(inv_id)

# === Создание расследования ===

func open_investigation(crime_type: String, district: String, 
						location: Vector2) -> InvestigationData:
	var inv = generator.generate(crime_type, district)
	if inv == null:
		return null
	
	inv.location = location
	active_investigations.append(inv)
	
	TimeManager.pause_time()
	EventBus.notification_requested.emit(
		"🔍 Новое расследование: %s" % inv.title, "investigation"
	)
	investigation_opened.emit(inv)
	return inv

# === Назначение отряда на расследование ===

func assign_squad(inv_id: int, squad_id: int) -> bool:
	var inv = _get_investigation(inv_id)
	if inv == null:
		return false
	
	# Проверки
	var squad = SquadManager.get_squad(squad_id)
	if squad == null or squad.current_status != SquadData.SquadStatus.IDLE:
		EventBus.notification_requested.emit("Отряд недоступен", "error")
		return false
	
	if not SquadManager.dispatch_to_investigation(squad_id, inv_id, inv.location):
		EventBus.notification_requested.emit("Не удалось проложить маршрут до места расследования", "error")
		return false

	inv.assigned_squad_id = squad_id
	
	EventBus.notification_requested.emit(
		"🔍 Отряд %s выдвинулся к месту расследования: %s" % [squad.squad_name, inv.title],
		"investigation"
	)
	investigation_updated.emit(inv)
	return true

func on_squad_arrived(inv_id: int, squad_id: int) -> void:
	var inv = _get_investigation(inv_id)
	if inv == null or inv.assigned_squad_id != squad_id:
		return

	inv.current_phase = InvestigationData.InvestigationPhase.GATHERING_CLUES
	var squad = SquadManager.get_squad(squad_id)
	if squad:
		squad.current_status = SquadData.SquadStatus.ON_DUTY
		squad.assignment_type = SquadData.AssignmentType.INVESTIGATE

	EventBus.notification_requested.emit(
		"🕵 Отряд %s прибыл на место и начал сбор улик: %s" % [
			squad.squad_name if squad else str(squad_id),
			inv.title
		],
		"investigation"
	)
	investigation_updated.emit(inv)

func on_squad_recalled(squad_id: int) -> void:
	for inv in active_investigations:
		if inv.assigned_squad_id != squad_id:
			continue
		inv.assigned_squad_id = -1
		if inv.current_phase == InvestigationData.InvestigationPhase.GATHERING_CLUES:
			inv.current_phase = InvestigationData.InvestigationPhase.OPENED
		EventBus.notification_requested.emit(
			"↩️ Отряд отозван с расследования: %s" % inv.title,
			"warning"
		)
		investigation_updated.emit(inv)
		return

# === Ежечасная обработка — поиск улик ===

func _on_hour_passed(hour: int):
	for inv in active_investigations:
		if inv.current_phase != InvestigationData.InvestigationPhase.GATHERING_CLUES:
			continue
		if inv.assigned_squad_id < 0:
			continue
		
		_try_find_clue(inv)

func _try_find_clue(inv: InvestigationData):
	var squad = SquadManager.get_squad(inv.assigned_squad_id)
	if squad == null or squad.current_status != SquadData.SquadStatus.ON_DUTY:
		return
	
	# Рассчитать шанс нахождения улики
	var best_investigation_skill := 0.0
	for guard_id in squad.member_ids:
		var guard = GuardManager.get_guard(guard_id)
		if guard == null or guard.status != GuardData.Status.HEALTHY:
			continue
		var skill_val = SkillEffects.get_investigation_bonus(guard)
		best_investigation_skill = maxf(best_investigation_skill, skill_val)
	
	# Базовый шанс в час
	var chance = (best_investigation_skill / 30.0) * (1.0 - inv.clue_difficulty)
	chance = clampf(chance, 0.02, 0.25)  # 2-25% в час
	
	# Черта "Бдительный" у кого-то в отряде
	for guard_id in squad.member_ids:
		var guard = GuardManager.get_guard(guard_id)
		if guard and "vigilant" in guard.traits:
			chance *= 1.25
			break
	
	if randf() < chance:
		_find_clue(inv)

func _find_clue(inv: InvestigationData):
	inv.clues_found += 1
	
	# Выбрать описание улики из шаблона
	var template = InvestigationGeneratorClass.TEMPLATES.get(inv.crime_type, {})
	var possible_clues = template.get("possible_clues", ["Найдена улика"])
	var clue_index = mini(inv.clues_found - 1, possible_clues.size() - 1)
	var clue_text = possible_clues[clue_index]
	inv.clue_descriptions.append(clue_text)
	
	EventBus.notification_requested.emit(
		"🔎 Улика #%d: %s" % [inv.clues_found, clue_text], "clue"
	)
	clue_found.emit(inv, clue_text)
	
	# Дать XP за находку улики
	var squad = SquadManager.get_squad(inv.assigned_squad_id)
	if squad:
		for guard_id in squad.member_ids:
			var guard = GuardManager.get_guard(guard_id)
			if guard:
				guard.add_skill_xp("investigation", 5)
				guard.add_xp(10)
	
	# Проверить: достаточно ли улик для допроса?
	if inv.clues_found >= inv.clues_required:
		inv.current_phase = InvestigationData.InvestigationPhase.INTERROGATION
		EventBus.notification_requested.emit(
			"🗣 Расследование '%s': достаточно улик для допроса!" % inv.title,
			"investigation"
		)
		interrogation_available.emit(inv)

# === Ежедневная обработка ===

func _on_day_started(day: int):
	var to_remove: Array[InvestigationData] = []
	
	for inv in active_investigations:
		inv.days_elapsed += 1
		
		if inv.is_expired() and inv.current_phase != InvestigationData.InvestigationPhase.RESOLVED:
			inv.current_phase = InvestigationData.InvestigationPhase.COLD_CASE
			_release_assigned_squad(inv)
			EventBus.notification_requested.emit(
				"❄️ Расследование '%s' стало висяком!" % inv.title, "error"
			)
			ReputationManager.change_reputation(inv.failure_reputation_penalty)
			to_remove.append(inv)
	
	for inv in to_remove:
		active_investigations.erase(inv)
		closed_investigations.append(inv)
		investigation_resolved.emit(inv, false)

# === Допрос (вызывается из UI) ===

func conduct_interrogation(inv_id: int) -> Dictionary:
	var inv = _get_investigation(inv_id)
	if inv == null or inv.current_phase != InvestigationData.InvestigationPhase.INTERROGATION:
		return {"success": false, "text": "Допрос невозможен"}
	
	var squad = SquadManager.get_squad(inv.assigned_squad_id)
	if squad == null:
		return {"success": false, "text": "Нет назначенного отряда"}
	
	# Найти лучшего допросчика в отряде
	var best_interrogation := 0.0
	var best_guard_name := ""
	for guard_id in squad.member_ids:
		var guard = GuardManager.get_guard(guard_id)
		if guard == null:
			continue
		var val = SkillEffects.get_interrogation_bonus(guard)
		if val > best_interrogation:
			best_interrogation = val
			best_guard_name = guard.guard_name
	
	# Проверка успеха
	var success_chance = (best_interrogation / 25.0) * (1.0 - inv.interrogation_difficulty)
	success_chance = clampf(success_chance, 0.15, 0.90)
	
	var roll = randf()
	var result = {}
	
	if roll < success_chance:
		# Успех — переход к развилке решений
		inv.current_phase = InvestigationData.InvestigationPhase.DECISION_POINT
		
		result = {
			"success": true,
			"interrogator": best_guard_name,
			"text": "%s успешно допросил %s.\n%s раскололся и дал важную информацию!" % [
				best_guard_name, inv.suspect_name, inv.suspect_name
			],
			"leads_to_decision": true
		}
		
		# XP за допрос
		for guard_id in squad.member_ids:
			var guard = GuardManager.get_guard(guard_id)
			if guard:
				guard.add_skill_xp("interrogation", 8)
		
		decision_required.emit(inv)
		
	elif roll < success_chance + 0.3:
		# Частичный провал — можно попробовать ещё раз завтра
		result = {
			"success": false,
			"interrogator": best_guard_name,
			"text": "%s не смог разговорить %s.\nМожно попробовать снова завтра." % [
				best_guard_name, inv.suspect_name
			],
			"retry": true
		}
	else:
		# Полный провал — подозреваемый замолчал или сбежал
		result = {
			"success": false,
			"interrogator": best_guard_name,
			"text": "%s сбежал во время допроса!\nНужно искать другие зацепки." % [
				inv.suspect_name
			],
			"retry": false,
			"suspect_escaped": true
		}
		# Отступить на фазу назад — нужна ещё одна улика
		inv.clues_required += 1
		inv.current_phase = InvestigationData.InvestigationPhase.GATHERING_CLUES
	
	investigation_updated.emit(inv)
	return result

# === Принятие решения (вызывается из UI) ===

func make_decision(inv_id: int, decision_id: String) -> Dictionary:
	var inv = _get_investigation(inv_id)
	if inv == null or inv.current_phase != InvestigationData.InvestigationPhase.DECISION_POINT:
		return {"error": "Решение невозможно"}
	
	var decision: Dictionary = {}
	for d in inv.available_decisions:
		if d.id == decision_id:
			decision = d
			break
	
	if decision.is_empty():
		return {"error": "Решение не найдено"}
	
	var consequences = decision.get("consequences", {})
	
	# Проверка требований
	if consequences.has("requires_skill"):
		var required_skill = consequences.requires_skill
		var required_level = consequences.get("requires_skill_level", 1)
		if not _squad_has_skill(inv.assigned_squad_id, required_skill, required_level):
			return {"error": "В отряде нет стражника с навыком %s уровня %d" % [required_skill, required_level]}
	
	if consequences.has("requires_attribute"):
		var attr = consequences.requires_attribute
		var attr_val = consequences.get("requires_attribute_value", 5)
		if not _squad_has_attribute(inv.assigned_squad_id, attr, attr_val):
			return {"error": "В отряде нет стражника с %s ≥ %d" % [attr, attr_val]}
	
	if consequences.has("gold_cost"):
		if not EconomyManager.can_afford(consequences.gold_cost):
			return {"error": "Недостаточно золота (%d)" % consequences.gold_cost}
		EconomyManager.spend_gold(consequences.gold_cost, "Расследование: %s" % inv.title)
	
	# Применить решение
	inv.decision_made = decision_id
	
	if consequences.get("skip_to_operation", false):
		# Пропуск прямо к финальной операции
		inv.current_phase = InvestigationData.InvestigationPhase.OPERATION
	elif consequences.get("extra_days", 0) > 0:
		# Нужно ещё подождать
		inv.days_limit += consequences.extra_days
		inv.current_phase = InvestigationData.InvestigationPhase.OPERATION
	else:
		inv.current_phase = InvestigationData.InvestigationPhase.OPERATION
	
	# Модифицировать параметры операции на основе решения
	inv.operation_difficulty *= consequences.get("combat_difficulty_mult", 1.0)
	inv.reward_gold = int(inv.reward_gold * consequences.get("reward_gold_mult", 1.0))
	inv.reward_reputation *= consequences.get("reward_reputation_mult", 1.0)
	
	investigation_updated.emit(inv)
	
	return {
		"success": true,
		"decision": decision.text,
		"description": decision.description,
		"ready_for_operation": inv.current_phase == InvestigationData.InvestigationPhase.OPERATION
	}

# === Финальная операция ===

func execute_operation(inv_id: int, squad_id: int) -> Dictionary:
	var inv: InvestigationData = _get_investigation(inv_id)
	if inv == null or inv.current_phase != InvestigationData.InvestigationPhase.OPERATION:
		return {"error": "Операция невозможна"}

	var squad: SquadData = SquadManager.get_squad(squad_id)
	if squad == null or inv.assigned_squad_id != squad_id:
		return {"error": "Отряд не найден"}
	if squad.current_status != SquadData.SquadStatus.ON_DUTY:
		return {"error": "Отряд не готов к операции"}

	var encounter_id := CombatManager.begin_investigation_encounter(inv_id, squad_id)
	if encounter_id < 0:
		return {"error": "Не удалось подготовить боевую операцию"}
	investigation_updated.emit(inv)
	return {"success": true, "pending": true, "encounter_id": encounter_id}

func complete_operation(inv_id: int, combat_result: CombatResult) -> void:
	var inv: InvestigationData = _get_investigation(inv_id)
	if inv == null or inv.current_phase != InvestigationData.InvestigationPhase.OPERATION:
		return
	var consequences := _get_decision_consequences(inv)
	var success := combat_result != null and combat_result.is_success()

	if success:
		inv.current_phase = InvestigationData.InvestigationPhase.RESOLVED
		var reward_multiplier := combat_result.get_reward_multiplier()
		EconomyManager.add_gold(
			roundi(float(inv.reward_gold) * reward_multiplier),
			"Раскрыто: %s" % inv.title
		)
		ReputationManager.change_reputation(inv.reward_reputation * reward_multiplier)

		if combat_result.is_full_success() and consequences.get("reveals_gang", false) and inv.linked_gang_id >= 0:
			GangManager.reveal_gang(inv.linked_gang_id)
			GangManager.weaken_gang(inv.linked_gang_id, 3)

		if combat_result.is_full_success() and consequences.get("next_chain", false) and inv.chain_id >= 0:
			_trigger_next_chain_investigation(inv)

		var victim_rescued := true
		if combat_result.objective_type == CombatEncounter.ObjectiveType.PROTECT:
			victim_rescued = combat_result.civilians_rescued > 0
		elif consequences.has("victim_rescue_chance"):
			var rng := RandomNumberGenerator.new()
			rng.seed = combat_result.seed + inv.investigation_id * 65537
			victim_rescued = rng.randf() < float(consequences.get("victim_rescue_chance", 1.0))
		if not victim_rescued:
			EventBus.notification_requested.emit(
				"Дело раскрыто, но спасти жертву не удалось.",
				"warning"
			)
		var completion_text := (
			"Расследование '%s' завершено с частичным успехом." % inv.title
			if combat_result.is_partial_success()
			else "✅ Расследование '%s' раскрыто!" % inv.title
		)
		EventBus.notification_requested.emit(
			completion_text,
			"warning" if combat_result.is_partial_success() else "success"
		)
	else:
		inv.current_phase = InvestigationData.InvestigationPhase.FAILED
		ReputationManager.change_reputation(inv.failure_reputation_penalty)
		EventBus.notification_requested.emit(
			"❌ Операция '%s' провалена!" % inv.title, "danger"
		)

	active_investigations.erase(inv)
	closed_investigations.append(inv)
	investigation_resolved.emit(inv, success)

func _get_decision_consequences(inv: InvestigationData) -> Dictionary:
	for decision in inv.available_decisions:
		if decision.get("id", "") == inv.decision_made:
			var consequences = decision.get("consequences", {})
			if consequences is Dictionary:
				return consequences
	return {}

# === Утилиты ===

func _get_investigation(inv_id: int) -> InvestigationData:
	for inv in active_investigations:
		if inv.investigation_id == inv_id:
			return inv
	return null

func _squad_has_skill(squad_id: int, skill: String, level: int) -> bool:
	var squad = SquadManager.get_squad(squad_id)
	if squad == null:
		return false
	for guard_id in squad.member_ids:
		var guard = GuardManager.get_guard(guard_id)
		if guard and guard.skills.get(skill, 0) >= level:
			return true
	return false

func _squad_has_attribute(squad_id: int, attr: String, value: int) -> bool:
	var squad = SquadManager.get_squad(squad_id)
	if squad == null:
		return false
	for guard_id in squad.member_ids:
		var guard = GuardManager.get_guard(guard_id)
		if guard and guard.get(attr) >= value:
			return true
	return false

func _trigger_next_chain_investigation(inv: InvestigationData):
	var next_type = _get_escalation_type(inv.crime_type)
	var timer = get_tree().create_timer(2.0)
	await timer.timeout
	
	var next_inv = open_investigation(next_type, inv.district, inv.location)
	if next_inv:
		next_inv.chain_id = inv.chain_id if inv.chain_id >= 0 else inv.investigation_id
		next_inv.chain_step = inv.chain_step + 1
		next_inv.linked_gang_id = inv.linked_gang_id
		
		EventBus.notification_requested.emit(
			"🔗 Расследование '%s' вскрыло новое дело!" % inv.title,
			"info"
		)

func _get_escalation_type(current_type: String) -> String:
	match current_type:
		"murder": return ["smuggling", "conspiracy"].pick_random()
		"kidnapping": return ["murder", "conspiracy"].pick_random()
		"smuggling": return ["conspiracy", "kidnapping"].pick_random()
		"conspiracy": return "conspiracy"
	return "murder"

func _release_assigned_squad(inv: InvestigationData) -> void:
	if inv.assigned_squad_id < 0:
		return
	SquadManager.recall_squad(inv.assigned_squad_id)
	inv.assigned_squad_id = -1

func serialize_all() -> Dictionary:
	var active: Array = []
	for inv in active_investigations:
		active.append(inv.to_dict())
	var closed: Array = []
	for inv in closed_investigations:
		closed.append(inv.to_dict())
	return {"active": active, "closed": closed}

func deserialize_all(data: Dictionary) -> void:
	active_investigations.clear()
	closed_investigations.clear()
	for d in data.get("active", []):
		active_investigations.append(InvestigationData.from_dict(d))
	for d in data.get("closed", []):
		closed_investigations.append(InvestigationData.from_dict(d))
