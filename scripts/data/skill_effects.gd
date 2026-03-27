class_name SkillEffects
extends RefCounted

static func get_combat_bonus(guard: GuardData) -> float:
	var bonus := 0.0
	
	# Weapon skills (swordsmanship, archery)
	var weapon_skill = _get_weapon_skill_name(guard)
	bonus += guard.skills.get(weapon_skill, 0) * 3.0
	
	bonus += guard.strength * 1.5
	bonus += guard.perception * 0.5  # slight bonus for predicting moves
	
	return bonus

static func get_detection_bonus(guard: GuardData) -> float:
	var bonus := 0.0
	bonus += guard.skills.get("patrolling", 0) * 4.0
	bonus += guard.perception * 2.0
	
	if guard.accessory:
		bonus += guard.accessory.perception_bonus
		
	return bonus

static func get_investigation_bonus(guard: GuardData) -> float:
	return guard.skills.get("investigation", 0) * 5.0 + guard.perception * 2.0

static func get_interrogation_bonus(guard: GuardData) -> float:
	return guard.skills.get("interrogation", 0) * 5.0 + guard.strength * 1.5 + guard.perception * 1.0

static func _get_weapon_skill_name(guard: GuardData) -> String:
	# Simplified: MVP only supports swords/clubs
	# If bows exist, this would check weapon data.
	return "swordsmanship"
