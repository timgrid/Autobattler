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
			
		var is_on_duty = SquadManager.is_guard_on_duty(guard.id) and _is_guard_on_schedule(guard)
		
		# If on duty, increase fatigue
		if is_on_duty:
			var rate = FATIGUE_PER_HOUR
			# Enduring trait decreases fatigue rate
			if "enduring" in guard.traits:
				rate *= 0.7
			# Lazy trait increases fatigue rate
			if "lazy" in guard.traits:
				rate *= 1.3
				
			# Endurance stat provides small buffer
			rate *= (1.0 - guard.endurance * 0.03)

			# FULL schedule penalty
			if guard.squad_id >= 0:
				var sq = SquadManager.get_squad(guard.squad_id)
				if sq and sq.schedule == SquadData.Schedule.FULL:
					rate *= 1.3

			guard.fatigue = minf(guard.fatigue + rate, 1.0)
			
			if guard.fatigue >= FATIGUE_CRITICAL and guard.status != GuardData.Status.EXHAUSTED:
				_handle_exhaustion(guard)
		
		# If resting, decrease fatigue
		elif guard.status == GuardData.Status.HEALTHY or guard.status == GuardData.Status.EXHAUSTED:
			var rest_rate := REST_PER_HOUR
			# Off-schedule guards rest faster (in barracks)
			if guard.squad_id >= 0 and not _is_guard_on_schedule(guard):
				rest_rate *= 1.5
			# Tavern bonus
			var tavern_bonus: float = BuildingManager.get_tavern_fatigue_recovery() - 5.0
			if tavern_bonus > 0:
				rest_rate += tavern_bonus * 0.01
			guard.fatigue = maxf(guard.fatigue - rest_rate, 0.0)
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

func _is_guard_on_schedule(guard: GuardData) -> bool:
	if guard.squad_id < 0:
		return false
	var squad = SquadManager.get_squad(guard.squad_id)
	if squad == null:
		return false
	match squad.schedule:
		SquadData.Schedule.FULL:
			return true
		SquadData.Schedule.DAY:
			return TimeManager.current_phase in [TimeManager.Phase.MORNING, TimeManager.Phase.DAY]
		SquadData.Schedule.NIGHT:
			return TimeManager.current_phase in [TimeManager.Phase.EVENING, TimeManager.Phase.NIGHT]
	return true
