extends Node
## Resolves combat encounters between squads and criminals (auto-calculation).

func resolve(squad_id: int, crime: CrimeEvent) -> CombatResult:
	var result := CombatResult.new()
	result.squad_id = squad_id
	result.crime_id = crime.id

	var guard_power: float = SquadManager.get_squad_combat_power(squad_id)

	# Leader trait: +15% if commander has it
	var squad_check: SquadData = SquadManager.get_squad(squad_id)
	if squad_check and squad_check.commander_id >= 0:
		var commander = GuardManager.get_guard(squad_check.commander_id)
		if commander and "leader" in commander.traits:
			guard_power *= 1.15
	
	var difficulty_mult: float = 1.0
	var district: DistrictData = DistrictManager.get_district(crime.district_id)
	if district:
		difficulty_mult = EventManager.get_combat_difficulty_multiplier(district.district_name)
		
	var crime_power: float = crime.get_total_threat() * difficulty_mult

	var ratio: float = guard_power / maxf(crime_power, 0.1)
	
	var squad: SquadData = SquadManager.get_squad(squad_id)
	var squad_size: int = squad.get_size() if squad else 1
	if squad:
		result.participating_guard_ids = squad.member_ids.duplicate()
	
	# Equipment special abilities
	if squad and _squad_has_ability(squad, "call_backup"):
		guard_power *= 1.10  # Whistle: +10% effective power
		ratio = guard_power / maxf(crime_power, 0.1)
	if squad and _squad_has_ability(squad, "arrest_bonus"):
		ratio *= 1.15  # Handcuffs: +15% arrest effectiveness
	
	var roll: float = randf()

	if ratio > 2.0:
		# Decisive victory
		result.outcome = CombatResult.Outcome.DECISIVE_VICTORY
		result.criminals_caught = crime.perpetrator_count
		result.xp_earned = _get_xp_for_severity(crime.severity) + 10
	elif ratio > 1.2:
		# Victory with possible light casualties
		result.outcome = CombatResult.Outcome.VICTORY
		result.criminals_caught = crime.perpetrator_count
		if roll < 0.3:
			result.guards_injured = 1
			_apply_injury(squad, false)
		result.xp_earned = _get_xp_for_severity(crime.severity)
	elif ratio > 0.8:
		# Could go either way
		if roll < 0.5:
			result.outcome = CombatResult.Outcome.PYRRHIC_VICTORY
			result.criminals_caught = maxi(1, crime.perpetrator_count - randi_range(0, 1))
			result.criminals_escaped = crime.perpetrator_count - result.criminals_caught
			result.guards_injured = randi_range(1, maxi(1, int(squad_size / 2.0)))
			_apply_injuries(squad, result.guards_injured)
			result.xp_earned = _get_xp_for_severity(crime.severity) - 5
		else:
			result.outcome = CombatResult.Outcome.DEFEAT
			result.criminals_escaped = crime.perpetrator_count
			result.guards_injured = randi_range(1, squad_size)
			_apply_injuries(squad, result.guards_injured)
	else:
		# Outmatched
		if roll < 0.2:
			result.outcome = CombatResult.Outcome.RETREAT
			result.criminals_escaped = crime.perpetrator_count
			result.guards_injured = randi_range(0, 1)
			_apply_injuries(squad, result.guards_injured)
		else:
			result.outcome = CombatResult.Outcome.DEFEAT
			result.criminals_escaped = crime.perpetrator_count
			result.guards_injured = randi_range(1, squad_size)
			var kill_roll: float = randf()
			if kill_roll < 0.15 and ratio < 0.5:
				result.guards_killed = 1
				_apply_death(squad)
			_apply_injuries(squad, result.guards_injured)

	result.xp_earned = maxi(result.xp_earned, 5)
	_distribute_xp(squad, result.xp_earned)
	_apply_equipment_damage(squad)

	print("[Combat] %s vs %s: %s (power ratio %.1f)" % [
		squad.squad_name if squad else "???",
		CrimeEvent.CrimeType.keys()[crime.crime_type],
		CombatResult.Outcome.keys()[result.outcome],
		ratio
	])

	return result

func _get_xp_for_severity(severity: CrimeEvent.Severity) -> int:
	match severity:
		CrimeEvent.Severity.MINOR: return XPRewards.XP_CRIME_MINOR_WIN
		CrimeEvent.Severity.MODERATE: return XPRewards.XP_CRIME_MODERATE_WIN
		CrimeEvent.Severity.SEVERE: return XPRewards.XP_CRIME_SEVERE_WIN
	return XPRewards.XP_CRIME_MINOR_WIN

func _apply_injury(squad: SquadData, heavy: bool) -> void:
	if squad == null or squad.member_ids.is_empty():
		return
	var target_id: int = squad.member_ids[randi() % squad.member_ids.size()]
	var guard = GuardManager.get_guard(target_id)
	# C3: Healing potion can prevent injury
	if guard and guard.accessory and guard.accessory.special_ability == "heal":
		if randf() < 0.4:
			guard.accessory.damage_equipment(30)
			EventBus.notification_requested.emit("🧪 %s использовал лечебное зелье!" % guard.guard_name, "success")
			return
	GuardManager.injure_guard(target_id, heavy)

func _apply_injuries(squad: SquadData, count: int) -> void:
	for i in range(mini(count, squad.get_size())):
		_apply_injury(squad, randf() < 0.2)

func _apply_death(squad: SquadData) -> void:
	if squad == null or squad.member_ids.is_empty():
		return
	var target_id: int = squad.member_ids[randi() % squad.member_ids.size()]
	var guard = GuardManager.get_guard(target_id)
	# Holy protection: 20% chance to survive as heavy injury
	if guard:
		for eq in [guard.weapon, guard.armor, guard.accessory]:
			if eq and eq.special_ability == "holy_protection" and randf() < 0.20:
				GuardManager.injure_guard(target_id, true)
				EventBus.notification_requested.emit("✨ Священный символ спас %s от гибели!" % guard.guard_name, "success")
				return
	GuardManager.kill_guard(target_id)

func _apply_equipment_damage(squad: SquadData) -> void:
	if squad == null: return
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard and guard.is_alive():
			if guard.weapon: guard.weapon.damage_equipment(randi_range(2, 6))
			if guard.armor: guard.armor.damage_equipment(randi_range(3, 8))
			if guard.accessory: guard.accessory.damage_equipment(randi_range(1, 3))
			# Warn on critically damaged equipment
			for eq in [guard.weapon, guard.armor, guard.accessory]:
				if eq and eq.max_durability > 0:
					var pct: float = float(eq.durability) / float(eq.max_durability)
					if pct <= 0.1 and pct > 0.0:
						EventBus.notification_requested.emit(
							"⚠️ У %s вот-вот сломается %s! (%.0f%%)" % [guard.guard_name, eq.item_name, pct * 100],
							"warning"
						)

func _distribute_xp(squad: SquadData, total_xp: int) -> void:
	if squad == null:
		return
	var base_xp: int = maxi(1, total_xp / maxi(1, squad.get_size()))
	for member_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(member_id)
		if guard and guard.is_alive():
			var personal_xp: int = base_xp
			
			if squad.commander_id == member_id:
				personal_xp = int(personal_xp * XPRewards.XP_COMMANDER_BONUS)
				
			if "fast_learner" in guard.traits:
				personal_xp = int(personal_xp * 1.2)

			# Library bonus
			var lib_bonus := BuildingManager.get_library_xp_bonus()
			if lib_bonus > 0:
				personal_xp = int(personal_xp * (1.0 + lib_bonus))

			# Mentorship bonus
			personal_xp = int(personal_xp * MentorshipSystem.get_xp_multiplier(member_id))
				
			var weapon_skill = "swordsmanship" # Default for MVP
			if guard.weapon and guard.weapon.special_ability in ["bow", "crossbow"]:
				weapon_skill = "archery"
			guard.add_skill_xp(weapon_skill, 5)
			
			# Chance to reveal hidden trait
			if randf() < 0.1:
				guard.reveal_random_trait()
				
			if guard.add_xp(personal_xp):
				EventBus.guard_leveled_up.emit(guard)
				EventBus.notification_requested.emit("⬆️ %s достиг уровня %d!" % [guard.guard_name, guard.level], "success")

func _squad_has_ability(squad: SquadData, ability: String) -> bool:
	for gid in squad.member_ids:
		var g = GuardManager.get_guard(gid)
		if g and g.accessory and g.accessory.special_ability == ability:
			return true
	return false
