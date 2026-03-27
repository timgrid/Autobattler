extends Node

const FATIGUE_PER_HOUR = 0.05
const REST_PER_HOUR = 0.10
const FATIGUE_CRITICAL = 0.9

func _ready() -> void:
	EventBus.hour_passed.connect(_on_hour_passed)

func _on_hour_passed(hour: int) -> void:
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.status == GuardData.Status.DEAD or guard.status == GuardData.Status.DESERTED:
			continue
			
		var is_on_duty = SquadManager.is_guard_on_duty(guard.id)
		
		# If on duty, increase fatigue
		if is_on_duty:
			var rate = FATIGUE_PER_HOUR
			# Enduring trait decreases fatigue rate
			if "enduring" in guard.traits:
				rate *= 0.7
				
			# Endurance stat provides small buffer
			rate *= (1.0 - guard.endurance * 0.03)
			
			guard.fatigue = minf(guard.fatigue + rate, 1.0)
			
			if guard.fatigue >= FATIGUE_CRITICAL and guard.status != GuardData.Status.EXHAUSTED:
				_handle_exhaustion(guard)
		
		# If resting, decrease fatigue
		elif guard.status == GuardData.Status.HEALTHY or guard.status == GuardData.Status.EXHAUSTED:
			guard.fatigue = maxf(guard.fatigue - REST_PER_HOUR, 0.0)
			if guard.fatigue < 0.2 and guard.status == GuardData.Status.EXHAUSTED:
				guard.status = GuardData.Status.HEALTHY
				EventBus.notification_requested.emit("💪 %s отдохнул и готов к службе." % guard.guard_name, "success")

func _handle_exhaustion(guard: GuardData) -> void:
	guard.morale = maxf(guard.morale - 10.0, 0.0)
	
	if randf() < 0.15:
		guard.status = GuardData.Status.EXHAUSTED
		EventBus.notification_requested.emit("⚠️ %s свалился от усталости!" % guard.guard_name, "warning")
		
		# Remove from duty
		SquadManager.remove_guard_from_squad(guard.id)

func apply_combat_fatigue(guard: GuardData) -> void:
	guard.fatigue = minf(guard.fatigue + 0.15, 1.0)
