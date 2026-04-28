extends Node

var training_slots: Dictionary = {}
const TRAINING_COST_PER_HOUR = 1
const TRAINING_DURATION = 8

func _ready() -> void:
	EventBus.hour_passed.connect(_on_hour_passed)

func start_training(guard_id: int, skill_name: String) -> bool:
	var guard: GuardData = GuardManager.get_guard(guard_id)
	if guard == null: return false
	
	if guard.status != GuardData.Status.HEALTHY:
		EventBus.notification_requested.emit("Стражник %s не может тренироваться" % guard.guard_name, "warning")
		return false
		
	if training_slots.has(guard_id):
		EventBus.notification_requested.emit("%s уже тренируется" % guard.guard_name, "warning")
		return false
		
	if SquadManager.is_guard_on_duty(guard_id):
		EventBus.notification_requested.emit("%s на дежурстве" % guard.guard_name, "warning")
		return false
		
	var total_cost = TRAINING_COST_PER_HOUR * TRAINING_DURATION
	if not EconomyManager.can_afford(total_cost):
		EventBus.notification_requested.emit("Недостаточно золота для тренировки", "warning")
		return false
		
	EconomyManager.spend_gold(total_cost, "Тренировка: %s" % guard.guard_name)
	
	training_slots[guard_id] = {
		"skill": skill_name,
		"hours_remaining": TRAINING_DURATION
	}
	guard.status = GuardData.Status.TRAINING
	
	# Small starting XP burst
	guard.add_skill_xp(skill_name, 5)
	return true

func _on_hour_passed(hour: int) -> void:
	var completed = []
	for guard_id in training_slots:
		var slot = training_slots[guard_id]
		slot["hours_remaining"] -= 1
		
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard:
			guard.add_skill_xp(slot["skill"], 4)
			# Small amount of regular XP as well
			if guard.add_xp(XPRewards.XP_TRAINING_PER_HOUR):
				EventBus.guard_leveled_up.emit(guard)
				EventBus.notification_requested.emit("⬆️ %s достиг уровня %d в казарме!" % [guard.guard_name, guard.level], "success")
			
			if slot["hours_remaining"] <= 0:
				completed.append(guard_id)
				if guard.status == GuardData.Status.TRAINING:
					guard.status = GuardData.Status.HEALTHY
				EventBus.notification_requested.emit("🏋️ %s завершил тренировку '%s'" % [guard.guard_name, slot["skill"]], "success")
				
	for id in completed:
		training_slots.erase(id)
