extends Node

func _ready() -> void:
	EventBus.guard_leveled_up.connect(_on_level_up)
	EventBus.guard_died.connect(_on_guard_died)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	EventBus.payday_processed.connect(_on_payday)
	EventBus.day_started.connect(daily_check)

func _on_crime_resolved(_crime: CrimeEvent, result: CombatResult) -> void:
	# Affects only participating guards depending on the outcome
	var morale_change: float = 0.0
	match result.outcome:
		CombatResult.Outcome.DECISIVE_VICTORY: morale_change = 10.0
		CombatResult.Outcome.VICTORY: morale_change = 5.0
		CombatResult.Outcome.DEFEAT: morale_change = -10.0
		CombatResult.Outcome.PYRRHIC_VICTORY: morale_change = -3.0
		CombatResult.Outcome.RETREAT: morale_change = -8.0
		
	for guard_id in result.participating_guard_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard and guard.is_alive():
			guard.morale = clampf(guard.morale + morale_change, 0.0, 100.0)

func _on_guard_died(dead_guard: GuardData) -> void:
	# Hits all guards whenever someone dies
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.id == dead_guard.id or not guard.is_alive():
			continue
		guard.morale = maxf(guard.morale - 15.0, 0.0)
		
		# Trait logic
		if "brave" in guard.traits:
			guard.morale = minf(guard.morale + 7.0, 100.0)

func _on_payday(total_wages: int) -> void:
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.is_alive():
			guard.morale = minf(guard.morale + 3.0, 100.0)

func on_salary_missed() -> void:
	# When economy manager fails to pay
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.is_alive():
			guard.morale = maxf(guard.morale - 20.0, 0.0)
			_check_desertion(guard)

func _on_level_up(guard: GuardData) -> void:
	guard.morale = minf(guard.morale + 10.0, 100.0)

func daily_check(day: int) -> void:
	for guard: GuardData in GuardManager.get_all_guards():
		if not guard.is_alive():
			continue
			
		if guard.morale < 15.0:
			var desert_chance = (15.0 - guard.morale) * 0.005 # 7.5% max
			
			if "loyal" in guard.traits:
				desert_chance *= 0.1
				
			if randf() < desert_chance:
				_desert(guard)

func _check_desertion(guard: GuardData) -> void:
	if guard.morale < 10.0 and randf() < 0.2:
		_desert(guard)

func _desert(guard: GuardData) -> void:
	guard.status = GuardData.Status.DESERTED
	SquadManager.remove_guard_from_squad(guard.id)
	EventBus.notification_requested.emit("🚪 %s дезертировал из стражи!" % guard.guard_name, "danger")
