extends Node
## Owns serializable combat encounters and applies pure simulation results once.

const RECENT_ENCOUNTER_LIMIT := 5
const MAX_ENEMY_COUNT := 8
const COMBAT_SCENARIO_DATA = preload("res://scripts/data/combat_scenario_data.gd")

var _encounters: Dictionary = {}
var _recent_ids: Array[int] = []
var _next_id: int = 1
var _last_presentation_request_id: int = -1
var _forecast_cache: Dictionary = {}

func begin_crime_encounter(crime_id: int, squad_id: int, resume_patrol: bool) -> int:
	var crime: CrimeEvent = CrimeManager.get_crime(crime_id)
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if (
		crime == null
		or squad == null
		or crime.status != CrimeEvent.CrimeStatus.IN_PROGRESS
		or crime.responding_squad_id != squad_id
		or not _has_combat_ready_guard(squad)
	):
		return -1
	if has_pending_for_source(CombatEncounter.SourceType.CRIME, crime_id):
		return -1
	if not SquadManager.enter_combat(squad_id):
		return -1

	var scenario = COMBAT_SCENARIO_DATA.create_for_crime_type(crime.crime_type)
	var arena := CombatArenaData.create_for_id(scenario.arena_id)
	var encounter := _create_encounter(
		CombatEncounter.SourceType.CRIME,
		crime.id,
		squad,
		scenario,
		arena,
		crime.detection_difficulty,
		resume_patrol
	)
	var difficulty := crime.combat_difficulty
	var district: DistrictData = DistrictManager.get_district(crime.district_id)
	if district:
		difficulty *= EventManager.get_combat_difficulty_multiplier(district.district_name)
	encounter.snapshot = _build_snapshot(
		encounter,
		squad,
		scenario,
		arena,
		crime.perpetrator_count,
		crime.perpetrator_strength,
		difficulty,
		crime.crime_type,
		crime.reward_xp,
		crime.id,
		_crime_display_name(crime.crime_type)
	)
	_register_encounter(encounter)
	EventBus.squad_engaged_combat.emit(squad, crime)

	if encounter.mandatory:
		EventBus.notification_requested.emit(
			"Отряд %s вступил в важный бой. Требуется ваш приказ." % squad.squad_name,
			"warning"
		)
		_request_presentation(encounter.id)
	else:
		resolve_encounter(encounter.id)
	return encounter.id

func begin_investigation_encounter(investigation_id: int, squad_id: int) -> int:
	var investigation: InvestigationData = InvestigationManager.get_investigation(investigation_id)
	var squad: SquadData = SquadManager.get_squad(squad_id)
	if (
		investigation == null
		or squad == null
		or investigation.current_phase != InvestigationData.InvestigationPhase.OPERATION
		or investigation.assigned_squad_id != squad_id
		or not _has_combat_ready_guard(squad)
	):
		return -1
	if has_pending_for_source(CombatEncounter.SourceType.INVESTIGATION, investigation_id):
		return -1
	if not SquadManager.enter_combat(squad_id):
		return -1

	var crime_type := _crime_type_from_string(investigation.crime_type)
	var scenario = COMBAT_SCENARIO_DATA.create_for_investigation(investigation.crime_type)
	var arena := CombatArenaData.create_for_id(scenario.arena_id)
	var encounter := _create_encounter(
		CombatEncounter.SourceType.INVESTIGATION,
		investigation.investigation_id,
		squad,
		scenario,
		arena,
		investigation.clue_difficulty,
		false
	)
	encounter.snapshot = _build_snapshot(
		encounter,
		squad,
		scenario,
		arena,
		investigation.perpetrator_count,
		investigation.perpetrator_strength,
		investigation.operation_difficulty,
		crime_type,
		investigation.reward_xp,
		-1,
		investigation.title
	)
	_register_encounter(encounter)
	EventBus.notification_requested.emit(
		"Финальная операция «%s» готова. Расставьте отряд." % investigation.title,
		"warning"
	)
	_request_presentation(encounter.id)
	return encounter.id

func get_encounter(encounter_id: int) -> CombatEncounter:
	return _encounters.get(encounter_id)

func get_pending_encounters() -> Array[CombatEncounter]:
	var pending: Array[CombatEncounter] = []
	for encounter: CombatEncounter in _encounters.values():
		if encounter.state == CombatEncounter.State.AWAITING_ORDER:
			pending.append(encounter)
	pending.sort_custom(func(a: CombatEncounter, b: CombatEncounter) -> bool: return a.id < b.id)
	return pending

func get_recent_encounters() -> Array[CombatEncounter]:
	var recent: Array[CombatEncounter] = []
	for encounter_id in _recent_ids:
		var encounter: CombatEncounter = _encounters.get(encounter_id)
		if encounter:
			recent.append(encounter)
	return recent

func has_pending_mandatory() -> bool:
	for encounter: CombatEncounter in _encounters.values():
		if encounter.state == CombatEncounter.State.AWAITING_ORDER and encounter.mandatory:
			return true
	return false

func has_pending_for_squad(squad_id: int) -> bool:
	for encounter: CombatEncounter in _encounters.values():
		if encounter.squad_id == squad_id and encounter.state == CombatEncounter.State.AWAITING_ORDER:
			return true
	return false

func has_pending_for_source(source_type: int, source_id: int) -> bool:
	for encounter: CombatEncounter in _encounters.values():
		if (
			encounter.source_type == source_type
			and encounter.source_id == source_id
			and encounter.state == CombatEncounter.State.AWAITING_ORDER
		):
			return true
	return false

func request_pending_presentation() -> bool:
	var pending := get_pending_encounters()
	if pending.is_empty():
		return false
	_request_presentation(pending[0].id)
	return true

func set_plan(
	encounter_id: int,
	tactic: int,
	placements: Dictionary,
	force_policy: int = CombatEncounter.ForcePolicy.PROPORTIONAL
) -> bool:
	var encounter: CombatEncounter = _encounters.get(encounter_id)
	if encounter == null or encounter.state != CombatEncounter.State.AWAITING_ORDER:
		return false
	if tactic < CombatEncounter.Tactic.ASSAULT or tactic > CombatEncounter.Tactic.CAUTIOUS:
		return false
	if (
		force_policy < CombatEncounter.ForcePolicy.ARREST_FIRST
		or force_policy > CombatEncounter.ForcePolicy.LETHAL
	):
		return false

	var normalized := _normalize_placements(encounter, placements)
	if normalized.is_empty():
		return false

	encounter.tactic = tactic as CombatEncounter.Tactic
	encounter.force_policy = force_policy as CombatEncounter.ForcePolicy
	encounter.placements = normalized
	encounter.snapshot["tactic"] = tactic
	encounter.snapshot["force_policy"] = force_policy
	_apply_placements_to_snapshot(encounter.snapshot, normalized)
	_invalidate_forecast(encounter.id)

	var squad: SquadData = SquadManager.get_squad(encounter.squad_id)
	if squad:
		squad.combat_tactic = tactic
		squad.combat_force_policy = force_policy
		squad.combat_placements = normalized.duplicate(true)
	return true

func get_risk_forecast(
	encounter_id: int,
	tactic: int,
	placements: Dictionary,
	force_policy: int,
	sample_count: int = 24
) -> Dictionary:
	var encounter: CombatEncounter = _encounters.get(encounter_id)
	if encounter == null or encounter.state != CombatEncounter.State.AWAITING_ORDER:
		return _unknown_forecast()
	if not CombatSimulation.supports_version(int(encounter.snapshot.get("simulation_version", -1))):
		return _unknown_forecast()
	var normalized := _normalize_placements(encounter, placements)
	if normalized.is_empty():
		return _unknown_forecast()
	if tactic < CombatEncounter.Tactic.ASSAULT or tactic > CombatEncounter.Tactic.CAUTIOUS:
		return _unknown_forecast()
	if force_policy < CombatEncounter.ForcePolicy.ARREST_FIRST or force_policy > CombatEncounter.ForcePolicy.LETHAL:
		return _unknown_forecast()

	var samples := clampi(sample_count, 4, 128)
	var cache_key := "%d|%d|%d|%d|%s" % [
		encounter.id,
		tactic,
		force_policy,
		samples,
		JSON.stringify(normalized),
	]
	if _forecast_cache.has(cache_key):
		return _forecast_cache[cache_key].duplicate(true)

	var snapshot := encounter.snapshot.duplicate(true)
	snapshot["tactic"] = tactic
	snapshot["force_policy"] = force_policy
	_apply_placements_to_snapshot(snapshot, normalized)
	var failures := 0
	var guard_injury_runs := 0
	var civilian_harm_runs := 0
	var escape_runs := 0
	for index in range(samples):
		var derived_seed := encounter.seed + (index + 1) * 7919
		var result := CombatSimulation.simulate(snapshot, derived_seed, false)
		if result == null:
			return _unknown_forecast()
		if not result.is_success():
			failures += 1
		if result.guards_injured > 0:
			guard_injury_runs += 1
		if result.civilians_injured > 0 or result.civilians_killed > 0:
			civilian_harm_runs += 1
		if result.criminals_escaped > 0:
			escape_runs += 1

	var forecast := {
		"available": true,
		"outcome_risk": String(_risk_band(float(failures) / float(samples))),
		"guard_risk": String(_risk_band(float(guard_injury_runs) / float(samples))),
		"civilian_risk": String(_risk_band(float(civilian_harm_runs) / float(samples))),
		"escape_risk": String(_risk_band(float(escape_runs) / float(samples))),
	}
	_forecast_cache[cache_key] = forecast.duplicate(true)
	return forecast

func resolve_encounter(encounter_id: int) -> CombatResult:
	var encounter: CombatEncounter = _encounters.get(encounter_id)
	if encounter == null:
		return null
	if encounter.applied:
		if encounter.state < CombatEncounter.State.APPLIED:
			encounter.state = CombatEncounter.State.APPLIED
		return encounter.result
	if encounter.state != CombatEncounter.State.AWAITING_ORDER:
		return encounter.result
	if not set_plan(encounter.id, encounter.tactic, encounter.placements, encounter.force_policy):
		return null

	var result := CombatSimulation.simulate(encounter.snapshot, encounter.seed)
	if result == null:
		return null
	encounter.result = result
	encounter.action_log = result.action_log.duplicate(true)
	encounter.state = CombatEncounter.State.SIMULATED
	_apply_campaign_result(encounter)
	encounter.applied = true
	encounter.state = CombatEncounter.State.APPLIED
	if _last_presentation_request_id == encounter.id:
		_last_presentation_request_id = -1
	_complete_source(encounter)
	_add_recent(encounter.id)
	EventBus.combat_resolved.emit(encounter.id, result)
	EventBus.combat_replay_available.emit(encounter.id)
	return result

func mark_presented(encounter_id: int) -> void:
	var encounter: CombatEncounter = _encounters.get(encounter_id)
	if encounter and encounter.state == CombatEncounter.State.APPLIED:
		encounter.state = CombatEncounter.State.PRESENTED

func serialize_all() -> Dictionary:
	var serialized: Array = []
	var ids: Array[int] = []
	for encounter_id in _encounters:
		ids.append(int(encounter_id))
	ids.sort()
	for encounter_id in ids:
		var encounter: CombatEncounter = _encounters.get(encounter_id)
		if encounter == null:
			continue
		if encounter.state == CombatEncounter.State.AWAITING_ORDER or encounter_id in _recent_ids:
			serialized.append(encounter.to_dict())
	return {
		"next_id": _next_id,
		"encounters": serialized,
		"recent_ids": _recent_ids.duplicate(),
	}

func deserialize_all(data: Dictionary) -> void:
	_encounters.clear()
	_recent_ids.clear()
	_forecast_cache.clear()
	_last_presentation_request_id = -1
	_next_id = maxi(1, int(data.get("next_id", 1)))

	var raw_encounters = data.get("encounters", [])
	if raw_encounters is Array:
		for raw_encounter in raw_encounters:
			if not raw_encounter is Dictionary:
				continue
			var encounter := CombatEncounter.from_dict(raw_encounter)
			if not _is_restorable_encounter(encounter):
				continue
			_encounters[encounter.id] = encounter
			_next_id = maxi(_next_id, encounter.id + 1)

	var raw_recent_ids = data.get("recent_ids", [])
	if raw_recent_ids is Array:
		for raw_id in raw_recent_ids:
			var encounter_id := int(raw_id)
			if _encounters.has(encounter_id) and encounter_id not in _recent_ids:
				_recent_ids.append(encounter_id)
	while _recent_ids.size() > RECENT_ENCOUNTER_LIMIT:
		_recent_ids.pop_front()
	_prune_encounters()

func reconcile_loaded_state() -> void:
	var invalid_ids: Array[int] = []
	for encounter: CombatEncounter in get_pending_encounters():
		var squad: SquadData = SquadManager.get_squad(encounter.squad_id)
		if squad == null or not _source_is_valid(encounter):
			invalid_ids.append(encounter.id)
			if squad and squad.current_status == SquadData.SquadStatus.IN_COMBAT:
				SquadManager.finish_combat(squad.id, false)
			continue
		squad.current_status = SquadData.SquadStatus.IN_COMBAT
	for encounter_id in invalid_ids:
		_encounters.erase(encounter_id)
	_prune_encounters()

func _create_encounter(
	source_type: CombatEncounter.SourceType,
	source_id: int,
	squad: SquadData,
	scenario: Resource,
	arena: CombatArenaData,
	detection_difficulty: float,
	resume_patrol: bool
) -> CombatEncounter:
	var encounter := CombatEncounter.new()
	encounter.id = _next_id
	_next_id += 1
	encounter.source_type = source_type
	encounter.source_id = source_id
	encounter.squad_id = squad.id
	encounter.scenario_id = scenario.scenario_id
	encounter.arena_id = arena.arena_id
	encounter.seed = _build_seed(source_type, source_id, squad.id, encounter.id)
	encounter.tactic = clampi(
		squad.combat_tactic,
		CombatEncounter.Tactic.ASSAULT,
		CombatEncounter.Tactic.CAUTIOUS
	) as CombatEncounter.Tactic
	var remembered_force_policy: int = int(
		squad.combat_force_policy
		if scenario.mandatory
		else scenario.default_force_policy
	)
	encounter.force_policy = clampi(
		remembered_force_policy,
		CombatEncounter.ForcePolicy.ARREST_FIRST,
		CombatEncounter.ForcePolicy.LETHAL
	) as CombatEncounter.ForcePolicy
	encounter.objective_type = scenario.objective_type
	encounter.intel_level = _calculate_intel_level(squad, detection_difficulty)
	encounter.mandatory = scenario.mandatory
	encounter.resume_patrol = resume_patrol
	encounter.created_day = TimeManager.current_day
	encounter.created_hour = TimeManager.current_hour
	encounter.placements = _build_default_placements(squad, arena)
	return encounter

func _register_encounter(encounter: CombatEncounter) -> void:
	_encounters[encounter.id] = encounter
	_invalidate_forecast(encounter.id)

func _request_presentation(encounter_id: int) -> void:
	if _last_presentation_request_id == encounter_id:
		return
	_last_presentation_request_id = encounter_id
	EventBus.combat_encounter_requested.emit(encounter_id)

func _build_snapshot(
	encounter: CombatEncounter,
	squad: SquadData,
	scenario: Resource,
	arena: CombatArenaData,
	raw_enemy_count: int,
	raw_enemy_strength: int,
	difficulty: float,
	crime_type: CrimeEvent.CrimeType,
	xp_reward: int,
	crime_id: int,
	source_title: String
) -> Dictionary:
	var actors: Array[Dictionary] = []
	var has_call_backup := _squad_has_ability(squad, "call_backup")
	var has_arrest_bonus := _squad_has_ability(squad, "arrest_bonus")
	var has_morale_boost := _squad_has_ability(squad, "morale_boost")
	var commander: GuardData = GuardManager.get_guard(squad.commander_id)
	var has_leader := commander != null and "leader" in commander.traits

	var guard_ids := squad.member_ids.duplicate()
	guard_ids.sort()
	for guard_id in guard_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard == null or not guard.is_alive() or guard.current_hp <= 0:
			continue
		var key := str(guard.id)
		var position: Dictionary = encounter.placements.get(key, {"x": 0, "y": 0})
		actors.append(_guard_actor(
			guard,
			position,
			has_call_backup,
			has_morale_boost,
			has_leader and guard.id == squad.commander_id
		))

	var enemy_count := clampi(raw_enemy_count, 1, MAX_ENEMY_COUNT)
	var enemy_positions := arena.get_default_enemy_cells(enemy_count)
	var difficulty_scale := clampf(0.75 + difficulty, 0.65, 2.0)
	for index in range(enemy_positions.size()):
		actors.append(_enemy_actor(
			index,
			enemy_positions[index],
			raw_enemy_strength,
			difficulty_scale,
			crime_type,
			has_arrest_bonus,
			scenario.dangerous_target and index == 0
		))
	var civilian_count := mini(scenario.civilian_count, arena.civilian_spawn_cells.size())
	for index in range(civilian_count):
		actors.append(_civilian_actor(index, arena.civilian_spawn_cells[index]))

	var snapshot: Dictionary = scenario.to_snapshot()
	snapshot.merge({
		"simulation_version": CombatSimulation.SIMULATION_VERSION,
		"source_type": encounter.source_type,
		"source_id": encounter.source_id,
		"source_title": source_title,
		"arena_id": String(arena.arena_id),
		"arena_name": arena.display_name,
		"squad_id": squad.id,
		"crime_id": crime_id,
		"crime_type": crime_type,
		"xp_reward": maxi(5, xp_reward),
		"tactic": encounter.tactic,
		"force_policy": encounter.force_policy,
		"intel_level": encounter.intel_level,
		"enemy_count": enemy_count,
		"blocked_cells": _serialize_cells(arena.blocked_cells),
		"half_cover_cells": _serialize_cells(arena.half_cover_cells),
		"difficult_cells": _serialize_cells(arena.difficult_cells),
		"objective_cells": _serialize_cells(arena.objective_cells),
		"guard_escape_cells": _serialize_cells(arena.guard_escape_cells),
		"enemy_escape_cells": _serialize_cells(arena.enemy_escape_cells),
		"actors": actors,
		"max_ticks": CombatSimulation.DEFAULT_MAX_TICKS,
	}, true)
	return snapshot

func _guard_actor(
	guard: GuardData,
	position: Dictionary,
	has_call_backup: bool,
	has_morale_boost: bool,
	is_leader: bool
) -> Dictionary:
	var abilities: Array[String] = []
	for equipment: EquipmentData in [guard.weapon, guard.armor, guard.accessory]:
		if equipment and not equipment.special_ability.is_empty() and equipment.special_ability not in abilities:
			abilities.append(equipment.special_ability)

	var profile_id := StringName("unarmed")
	if guard.weapon and not guard.weapon.combat_profile_id.is_empty():
		profile_id = guard.weapon.combat_profile_id
	elif "crossbow" in abilities:
		profile_id = &"crossbow"
	var ranged := profile_id == &"crossbow"
	var weapon_skill := "archery" if ranged else "swordsmanship"
	var attack_attribute := guard.perception if ranged else guard.strength
	var weapon_attack := guard.weapon.get_effective_attack() if guard.weapon else 0
	var armor_defense := guard.armor.get_effective_defense() if guard.armor else 0
	var attack := attack_attribute * 2 + weapon_attack + int(guard.skills.get(weapon_skill, 0)) * 2
	if has_call_backup:
		attack = roundi(attack * 1.10)
	if is_leader:
		attack = roundi(attack * 1.15)
	if guard.specialization == GuardData.Specialization.FIGHTER:
		attack = roundi(attack * 1.15)

	var speed := 1.0
	if guard.weapon:
		speed *= guard.weapon.speed_modifier
	if guard.armor:
		speed *= guard.armor.speed_modifier
	var attack_range := 1
	match profile_id:
		&"crossbow":
			attack_range = 6
		&"spear":
			attack_range = 2
	var role := "vanguard"
	if profile_id == &"crossbow":
		role = "marksman"
	elif profile_id == &"club":
		role = "controller"
	if "heal" in abilities:
		role = "medic"
	match guard.specialization:
		GuardData.Specialization.SCOUT:
			role = "skirmisher"
		GuardData.Specialization.OFFICER:
			role = "officer"
		GuardData.Specialization.SPECIALIST:
			role = "medic" if "heal" in abilities else "controller"
	var morale_damage_multiplier := 1.0
	if "brave" in guard.traits:
		morale_damage_multiplier *= 0.65
	if "coward" in guard.traits:
		morale_damage_multiplier *= 1.45
	var specialization_defense := 2 if guard.specialization == GuardData.Specialization.FIGHTER else 0
	var specialization_initiative := 3 if guard.specialization == GuardData.Specialization.SCOUT else 0
	var specialization_morale := 10.0 if guard.specialization == GuardData.Specialization.OFFICER else 0.0
	var control_power := int(guard.skills.get("interrogation", 0))
	if guard.specialization == GuardData.Specialization.SPECIALIST:
		control_power += 3

	return {
		"id": "guard:%d" % guard.id,
		"display_name": guard.guard_name,
		"team": "guards",
		"persistent_id": guard.id,
		"position": position.duplicate(true),
		"hp": maxi(1, guard.current_hp),
		"max_hp": maxi(1, guard.max_hp),
		"start_hp": maxi(1, guard.current_hp),
		"attack": maxi(2, attack),
		"defense": maxi(0, guard.endurance + armor_defense + specialization_defense),
		"initiative": maxi(1, 10 + guard.perception + int(guard.skills.get("command", 0)) + specialization_initiative - roundi(guard.fatigue * 4.0)),
		"action_interval": clampi(roundi(10.0 / maxf(speed, 0.4)), 6, 18),
		"attack_range": attack_range,
		"archetype": "guard",
		"role": role,
		"combat_profile_id": String(profile_id),
		"abilities": abilities,
		"traits": guard.traits.duplicate(),
		"morale": clampf(guard.morale + (10.0 if has_morale_boost else 0.0) + specialization_morale, 0.0, 100.0),
		"morale_damage_multiplier": morale_damage_multiplier,
		"control_power": control_power,
		"healing_bonus": int(guard.skills.get("first_aid", 0)) * 2,
		"lethal": guard.weapon.is_lethal if guard.weapon else false,
	}

func _enemy_actor(
	index: int,
	position: Vector2i,
	raw_strength: int,
	difficulty_scale: float,
	crime_type: CrimeEvent.CrimeType,
	has_arrest_bonus: bool,
	is_dangerous: bool
) -> Dictionary:
	var strength := maxi(1, roundi(raw_strength * difficulty_scale))
	var archetype := _enemy_archetype(crime_type)
	if crime_type == CrimeEvent.CrimeType.SMUGGLING and index % 2 == 1:
		archetype = "smuggler_marksman"
	var hp := 30 + strength * 5
	var attack := 5 + strength * 2
	var defense := strength
	var initiative := 8 + strength
	if archetype == "thief":
		hp -= 8
		initiative += 4
	elif archetype == "brawler":
		hp += 10
		attack += 3
	elif archetype in ["robber", "enforcer"]:
		defense += 3
	if is_dangerous:
		hp = roundi(hp * 1.25)
		attack = roundi(attack * 1.15)
		initiative += 2
	var role := "skirmisher"
	var attack_range := 1
	match archetype:
		"brawler":
			role = "brute"
		"robber":
			role = "vanguard"
		"enforcer":
			role = "leader" if is_dangerous else "brute"
		"smuggler_marksman":
			role = "marksman"
			attack_range = 5

	return {
		"id": "enemy:%d" % (index + 1),
		"display_name": _enemy_display_name(archetype, index + 1),
		"team": "enemies",
		"persistent_id": -(index + 1),
		"position": {"x": position.x, "y": position.y},
		"hp": maxi(12, hp),
		"max_hp": maxi(12, hp),
		"start_hp": maxi(12, hp),
		"attack": maxi(4, attack),
		"defense": maxi(0, defense),
		"initiative": initiative,
		"action_interval": clampi(12 - int(strength / 4.0), 7, 13),
		"attack_range": attack_range,
		"archetype": archetype,
		"role": role,
		"abilities": [],
		"morale": 60.0 + minf(strength * 2.0, 25.0),
		"lethal": true,
		"dangerous": is_dangerous,
		"escape_tick": 70 if is_dangerous else (80 if has_arrest_bonus else 65),
	}

func _civilian_actor(index: int, position: Vector2i) -> Dictionary:
	return {
		"id": "civilian:%d" % (index + 1),
		"display_name": "Заложник %d" % (index + 1),
		"team": "civilians",
		"persistent_id": -(10_000 + index),
		"position": {"x": position.x, "y": position.y},
		"hp": 32,
		"max_hp": 32,
		"start_hp": 32,
		"attack": 0,
		"defense": 1,
		"initiative": 7 + index,
		"action_interval": 11,
		"attack_range": 0,
		"archetype": "civilian",
		"role": "protected",
		"abilities": [],
		"morale": 55.0,
		"lethal": false,
	}

func _normalize_placements(encounter: CombatEncounter, placements: Dictionary) -> Dictionary:
	var arena := CombatArenaData.create_for_id(encounter.arena_id)
	var normalized: Dictionary = {}
	var occupied: Array[Vector2i] = []
	var guard_ids: Array[int] = []
	var actors = encounter.snapshot.get("actors", [])
	if not actors is Array:
		return {}
	for raw_actor in actors:
		if not raw_actor is Dictionary or raw_actor.get("team") != "guards":
			continue
		guard_ids.append(int(raw_actor.get("persistent_id", -1)))
	guard_ids.sort()

	for guard_id in guard_ids:
		var raw_cell = placements.get(str(guard_id), placements.get(guard_id, null))
		if not raw_cell is Dictionary:
			return {}
		var cell := _cell_from_dict(raw_cell)
		if not arena.is_guard_deployment_cell(cell) or cell in occupied:
			return {}
		occupied.append(cell)
		normalized[str(guard_id)] = _cell_to_dict(cell)
	return normalized if normalized.size() == guard_ids.size() else {}

func _build_default_placements(squad: SquadData, arena: CombatArenaData) -> Dictionary:
	var placements: Dictionary = {}
	var occupied: Array[Vector2i] = []
	var guard_ids := squad.member_ids.duplicate()
	guard_ids.sort()
	var defaults := arena.get_default_guard_cells(guard_ids.size())

	for index in range(guard_ids.size()):
		var guard_id: int = guard_ids[index]
		var cell := Vector2i(-1, -1)
		var saved_cell = squad.combat_placements.get(str(guard_id), null)
		if saved_cell is Dictionary:
			var candidate := _cell_from_dict(saved_cell)
			if arena.is_guard_deployment_cell(candidate) and candidate not in occupied:
				cell = candidate
		if cell.x < 0:
			for default_cell in defaults:
				if default_cell not in occupied:
					cell = default_cell
					break
		if cell.x < 0:
			continue
		occupied.append(cell)
		placements[str(guard_id)] = _cell_to_dict(cell)
	return placements

func _apply_placements_to_snapshot(snapshot: Dictionary, placements: Dictionary) -> void:
	var actors = snapshot.get("actors", [])
	if not actors is Array:
		return
	for raw_actor in actors:
		if not raw_actor is Dictionary or raw_actor.get("team") != "guards":
			continue
		var guard_id := int(raw_actor.get("persistent_id", -1))
		raw_actor["position"] = placements.get(str(guard_id), raw_actor.get("position", {})).duplicate(true)

func _calculate_intel_level(squad: SquadData, difficulty: float) -> CombatEncounter.IntelLevel:
	var detection := SquadManager.get_squad_detection_power(squad.id)
	var is_night := TimeManager.current_hour >= Constants.NIGHT_START or TimeManager.current_hour < Constants.MORNING_START
	if is_night and not _squad_has_ability(squad, "night_vision"):
		detection *= Constants.NIGHT_DETECTION_MODIFIER
	var margin := detection - (8.0 + clampf(difficulty, 0.0, 1.0) * 20.0)
	if margin < 0.0:
		return CombatEncounter.IntelLevel.LOW
	if margin <= 5.0:
		return CombatEncounter.IntelLevel.MEDIUM
	return CombatEncounter.IntelLevel.HIGH

func _apply_campaign_result(encounter: CombatEncounter) -> void:
	if encounter.applied or encounter.result == null:
		return
	var result := encounter.result
	result.guards_injured = 0
	result.guards_killed = 0
	result.guard_casualties_ids.clear()

	for outcome in result.guard_outcomes:
		var guard_id := int(outcome.get("guard_id", -1))
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard == null or not guard.is_alive():
			continue
		FatigueSystem.apply_combat_fatigue(guard)
		_apply_equipment_wear(guard, outcome, encounter.action_log)
		var end_hp := clampi(int(outcome.get("end_hp", 0)), 0, guard.max_hp)
		var downed := bool(outcome.get("downed", false)) or end_hp <= 0
		if downed:
			if _guard_dies_from_outcome(guard, outcome, encounter.seed):
				result.guards_killed += 1
				result.guard_casualties_ids.append(guard.id)
				GuardManager.kill_guard(guard.id)
			else:
				result.guards_injured += 1
				result.guard_casualties_ids.append(guard.id)
				GuardManager.injure_guard(guard.id, true)
		elif end_hp * 2 <= guard.max_hp:
			result.guards_injured += 1
			result.guard_casualties_ids.append(guard.id)
			GuardManager.injure_guard(guard.id, false)
		else:
			guard.current_hp = maxi(1, end_hp)

	for guard_id in result.participating_guard_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard and guard.is_alive():
			_award_combat_xp(guard, encounter.squad_id, result.xp_earned)
	_apply_public_consequences(result)

func _apply_public_consequences(result: CombatResult) -> void:
	var reputation_delta := 0.0
	reputation_delta -= float(result.civilians_killed) * 10.0
	reputation_delta -= float(result.civilians_injured) * 2.0
	reputation_delta -= float(result.criminals_escaped)
	if result.objective_type != CombatEncounter.ObjectiveType.NEUTRALIZE:
		reputation_delta -= float(result.criminals_killed) * 0.75
	if result.evidence_lost:
		reputation_delta -= 5.0
	result.reputation_delta = reputation_delta
	if not is_zero_approx(reputation_delta):
		ReputationManager.change_reputation(reputation_delta)

func _apply_equipment_wear(guard: GuardData, outcome: Dictionary, action_log: Array) -> void:
	var attack_count := 0
	var healed := false
	var actor_id := "guard:%d" % guard.id
	for frame in action_log:
		for action in frame.get("actions", []):
			if action.get("actor_id") != actor_id:
				continue
			if action.get("type") == "attack":
				attack_count += 1
			elif action.get("type") == "heal":
				healed = true
	if guard.weapon:
		guard.weapon.damage_equipment(2 + int(attack_count / 3.0))
	if guard.armor:
		guard.armor.damage_equipment(2 + int(outcome.get("damage_taken", 0) / 15.0))
	if guard.accessory:
		guard.accessory.damage_equipment(2 if healed else 1)

func _guard_dies_from_outcome(guard: GuardData, outcome: Dictionary, seed: int) -> bool:
	if not bool(outcome.get("last_hit_lethal", false)):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + guard.id * 104729
	if _guard_has_ability(guard, "holy_protection") and rng.randf() < 0.20:
		EventBus.notification_requested.emit(
			"Священный символ спас %s от гибели." % guard.guard_name,
			"success"
		)
		return false
	var overkill_ratio := float(outcome.get("overkill", 0)) / float(maxi(1, guard.max_hp))
	var death_chance := clampf(0.04 + overkill_ratio * 0.20, 0.04, 0.25)
	return rng.randf() < death_chance

func _award_combat_xp(guard: GuardData, squad_id: int, total_xp: int) -> void:
	var squad: SquadData = SquadManager.get_squad(squad_id)
	var participant_count := maxi(1, squad.member_ids.size() if squad else 1)
	var personal_xp := maxi(1, int(total_xp / float(participant_count)))
	if squad and squad.commander_id == guard.id:
		personal_xp = roundi(personal_xp * XPRewards.XP_COMMANDER_BONUS)
	var library_bonus := BuildingManager.get_library_xp_bonus()
	personal_xp = roundi(personal_xp * (1.0 + library_bonus))
	personal_xp = roundi(personal_xp * MentorshipSystem.get_xp_multiplier(guard.id))
	var weapon_skill := "archery" if _guard_has_ability(guard, "crossbow") else "swordsmanship"
	guard.add_skill_xp(weapon_skill, 5)
	if guard.add_xp(personal_xp):
		EventBus.guard_leveled_up.emit(guard)
		EventBus.notification_requested.emit(
			"%s достиг уровня %d." % [guard.guard_name, guard.level],
			"success"
		)

func _complete_source(encounter: CombatEncounter) -> void:
	if encounter.source_type == CombatEncounter.SourceType.CRIME:
		CrimeManager.complete_combat(encounter.source_id, encounter.result)
	else:
		InvestigationManager.complete_operation(encounter.source_id, encounter.result)
	SquadManager.finish_combat(encounter.squad_id, encounter.resume_patrol)

func _source_is_valid(encounter: CombatEncounter) -> bool:
	if encounter.source_type == CombatEncounter.SourceType.CRIME:
		var crime: CrimeEvent = CrimeManager.get_crime(encounter.source_id)
		return (
			crime != null
			and crime.responding_squad_id == encounter.squad_id
			and crime.status == CrimeEvent.CrimeStatus.IN_PROGRESS
		)
	var investigation: InvestigationData = InvestigationManager.get_investigation(encounter.source_id)
	return (
		investigation != null
		and investigation.assigned_squad_id == encounter.squad_id
		and investigation.current_phase == InvestigationData.InvestigationPhase.OPERATION
	)

func _add_recent(encounter_id: int) -> void:
	_recent_ids.erase(encounter_id)
	_recent_ids.append(encounter_id)
	while _recent_ids.size() > RECENT_ENCOUNTER_LIMIT:
		_recent_ids.pop_front()
	_prune_encounters()

func _prune_encounters() -> void:
	var remove_ids: Array[int] = []
	for encounter_id in _encounters:
		var encounter: CombatEncounter = _encounters.get(encounter_id)
		if (
			encounter.state != CombatEncounter.State.AWAITING_ORDER
			and int(encounter_id) not in _recent_ids
		):
			remove_ids.append(int(encounter_id))
	for encounter_id in remove_ids:
		_encounters.erase(encounter_id)

func _is_restorable_encounter(encounter: CombatEncounter) -> bool:
	if (
		encounter.id < 0
		or encounter.source_id < 0
		or encounter.squad_id < 0
		or encounter.seed <= 0
		or encounter.arena_id not in CombatArenaData.ARENA_IDS
		or encounter.state == CombatEncounter.State.SIMULATED
	):
		return false
	if encounter.state == CombatEncounter.State.AWAITING_ORDER:
		if encounter.applied or encounter.result != null:
			return false
		if not CombatSimulation.supports_version(int(encounter.snapshot.get("simulation_version", -1))):
			return false
		var actors = encounter.snapshot.get("actors", [])
		if not actors is Array:
			return false
		var guard_count := 0
		var enemy_count := 0
		for actor in actors:
			if not actor is Dictionary:
				return false
			if actor.get("team") == "guards":
				guard_count += 1
			elif actor.get("team") == "enemies":
				enemy_count += 1
		if guard_count == 0 or enemy_count == 0:
			return false
		return not _normalize_placements(encounter, encounter.placements).is_empty()
	return (
		encounter.applied
		and encounter.result != null
		and CombatSimulation.supports_version(encounter.result.simulation_version)
	)

func _squad_has_ability(squad: SquadData, ability: String) -> bool:
	for guard_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard and _guard_has_ability(guard, ability):
			return true
	return false

func _has_combat_ready_guard(squad: SquadData) -> bool:
	for guard_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if guard and guard.is_alive() and guard.current_hp > 0:
			return true
	return false

func _guard_has_ability(guard: GuardData, ability: String) -> bool:
	for equipment: EquipmentData in [guard.weapon, guard.armor, guard.accessory]:
		if equipment and equipment.special_ability == ability:
			return true
	return false

func _build_seed(source_type: int, source_id: int, squad_id: int, encounter_id: int) -> int:
	var seed := (
		TimeManager.current_day * 100_000_000
		+ TimeManager.current_hour * 1_000_000
		+ source_type * 100_000
		+ maxi(0, source_id) * 100
		+ squad_id * 7
		+ encounter_id
	)
	return maxi(1, absi(seed))

func _crime_type_from_string(value: String) -> CrimeEvent.CrimeType:
	match value.to_lower():
		"theft":
			return CrimeEvent.CrimeType.THEFT
		"brawl":
			return CrimeEvent.CrimeType.BRAWL
		"robbery":
			return CrimeEvent.CrimeType.ROBBERY
		"kidnapping":
			return CrimeEvent.CrimeType.KIDNAPPING
		"smuggling":
			return CrimeEvent.CrimeType.SMUGGLING
		"conspiracy":
			return CrimeEvent.CrimeType.CONSPIRACY
		_:
			return CrimeEvent.CrimeType.MURDER

func _enemy_archetype(crime_type: CrimeEvent.CrimeType) -> String:
	match crime_type:
		CrimeEvent.CrimeType.THEFT:
			return "thief"
		CrimeEvent.CrimeType.BRAWL:
			return "brawler"
		CrimeEvent.CrimeType.ROBBERY, CrimeEvent.CrimeType.SMUGGLING:
			return "robber"
		_:
			return "enforcer"

func _crime_display_name(crime_type: CrimeEvent.CrimeType) -> String:
	match crime_type:
		CrimeEvent.CrimeType.THEFT:
			return "Кража"
		CrimeEvent.CrimeType.BRAWL:
			return "Драка"
		CrimeEvent.CrimeType.ROBBERY:
			return "Ограбление"
		CrimeEvent.CrimeType.MURDER:
			return "Убийство"
		CrimeEvent.CrimeType.KIDNAPPING:
			return "Похищение"
		CrimeEvent.CrimeType.SMUGGLING:
			return "Контрабанда"
		_:
			return "Заговор"

func _enemy_display_name(archetype: String, number: int) -> String:
	var title := "Противник"
	match archetype:
		"thief":
			title = "Вор"
		"brawler":
			title = "Буян"
		"robber":
			title = "Грабитель"
		"enforcer":
			title = "Громила"
		"smuggler_marksman":
			title = "Арбалетчик"
	return "%s %d" % [title, number]

func _risk_band(ratio: float) -> StringName:
	if ratio <= 0.15:
		return &"low"
	if ratio <= 0.35:
		return &"medium"
	if ratio <= 0.60:
		return &"high"
	return &"extreme"

func _unknown_forecast() -> Dictionary:
	return {
		"available": false,
		"outcome_risk": "unknown",
		"guard_risk": "unknown",
		"civilian_risk": "unknown",
		"escape_risk": "unknown",
	}

func _invalidate_forecast(encounter_id: int) -> void:
	var prefix := "%d|" % encounter_id
	for key in _forecast_cache.keys():
		if String(key).begins_with(prefix):
			_forecast_cache.erase(key)

func _serialize_cells(cells: Array[Vector2i]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for cell in cells:
		serialized.append(_cell_to_dict(cell))
	return serialized

func _cell_from_dict(data: Dictionary) -> Vector2i:
	return Vector2i(int(data.get("x", -1)), int(data.get("y", -1)))

func _cell_to_dict(cell: Vector2i) -> Dictionary:
	return {"x": cell.x, "y": cell.y}
