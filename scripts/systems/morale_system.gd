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
		if "coward" in guard.traits:
			guard.morale = maxf(guard.morale - 10.0, 0.0)

func _on_payday(total_wages: int) -> void:
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.is_alive():
			guard.morale = minf(guard.morale + 3.0, 100.0)
			if "greedy" in guard.traits and guard.daily_wage < 6:
				guard.morale = maxf(guard.morale - 5.0, 0.0)

func on_salary_missed() -> void:
	# When economy manager fails to pay
	for guard: GuardData in GuardManager.get_all_guards():
		if guard.is_alive():
			guard.morale = maxf(guard.morale - 20.0, 0.0)
			_check_desertion(guard)

func _on_level_up(guard: GuardData) -> void:
	guard.morale = minf(guard.morale + 10.0, 100.0)

func daily_check(day: int) -> void:
	# Morale boost from equipment (applies to squad mates)
	for squad in SquadManager.get_all_squads():
		var has_boost := false
		for gid in squad.member_ids:
			var g = GuardManager.get_guard(gid)
			if g:
				for eq in [g.weapon, g.armor, g.accessory]:
					if eq and eq.special_ability == "morale_boost":
						has_boost = true
						break
			if has_boost:
				break
		if has_boost:
			for gid2 in squad.member_ids:
				var g2 = GuardManager.get_guard(gid2)
				if g2 and g2.is_alive():
					g2.morale = minf(g2.morale + 3.0, 100.0)

	for guard: GuardData in GuardManager.get_all_guards():
		if not guard.is_alive():
			continue

		# Corrupt trait: 5% chance to steal 5 gold
		if "corrupt" in guard.traits and randf() < 0.05:
			if EconomyManager.gold >= 5:
				EconomyManager.gold -= 5
				EventBus.notification_requested.emit("💰 %s украл 5 золотых!" % guard.guard_name, "warning")

		if guard.morale < 15.0:
			if randf() < _get_desertion_chance(guard):
				_desert(guard)

func _get_desertion_chance(guard: GuardData) -> float:
	if guard == null or guard.morale >= 15.0:
		return 0.0

	var desert_chance := (15.0 - guard.morale) * 0.005 # 7.5% max
	if "loyal" in guard.traits:
		desert_chance *= 0.1
	return desert_chance

func _check_desertion(guard: GuardData) -> void:
	if guard.morale < 10.0 and randf() < 0.2:
		_desert(guard)

func _desert(guard: GuardData) -> void:
	guard.status = GuardData.Status.DESERTED
	SquadManager.remove_guard_from_squad(guard.id)
	EventBus.notification_requested.emit("🚪 %s дезертировал из стражи!" % guard.guard_name, "danger")
