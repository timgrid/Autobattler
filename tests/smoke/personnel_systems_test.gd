extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")
const CombatResolverScript := preload("res://scripts/systems/combat_resolver.gd")

const EXPECTED_TRAITS: Array[String] = [
	"brave", "enduring", "fast_learner", "loyal", "coward",
	"lazy", "greedy", "pious", "corrupt", "leader",
]
const EXPECTED_SPECIAL_ABILITIES: Array[String] = [
	"night_vision", "call_backup", "arrest_bonus", "heal",
	"morale_boost", "holy_protection", "crossbow",
]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[PersonnelSystemsTest] Verifying schedules, fatigue, training, and morale...")
	seed(7007)
	var game_world := GAME_WORLD_SCENE.instantiate()
	add_child(game_world)
	await _wait_for_frames(3)

	var context := _create_patrol_context(game_world)
	if not context.is_empty():
		_check_schedule_and_fatigue(context)
		_check_equipment_morale_bonus(context)
		_check_training_cycle(context.training_guard)
		_check_trait_effects(context)
		_check_equipment_abilities(context)
		_check_personnel_serialization()
		_cleanup_context(context)

	_finish_test("PersonnelSystemsTest")

func _create_patrol_context(game_world: Node) -> Dictionary:
	var routes := RouteManager.get_all_routes()
	var guards := GuardManager.get_all_guards()
	_assert_condition(not routes.is_empty(), "Personnel test requires a patrol route.")
	_assert_condition(guards.size() >= Constants.MIN_SQUAD_SIZE + 1, "Personnel test requires a patrol pair and one training guard.")
	if routes.is_empty() or guards.size() < Constants.MIN_SQUAD_SIZE + 1:
		return {}

	var squad := SquadManager.create_squad("Personnel Smoke")
	for index in range(Constants.MIN_SQUAD_SIZE):
		_assert_condition(SquadManager.add_member(squad.id, guards[index].id), "Personnel smoke squad should accept an available guard.")
	_assert_condition(SquadManager.set_commander(squad.id, squad.member_ids[0]), "Personnel smoke squad should have a commander.")
	_assert_condition(SquadManager.assign_patrol(squad.id, routes[0].id), "Personnel smoke squad should begin a patrol.")

	var patrol_simulator: Node = game_world.get_node_or_null("PatrolSimulator")
	_assert_condition(patrol_simulator != null, "GameWorld should provide PatrolSimulator.")
	if patrol_simulator == null:
		SquadManager.disband_squad(squad.id)
		return {}

	return {
		"squad": squad,
		"route": routes[0],
		"patrol_simulator": patrol_simulator,
		"on_duty_guard": guards[0],
		"training_guard": guards[Constants.MIN_SQUAD_SIZE],
		"original_hour": TimeManager.current_hour,
		"original_phase": TimeManager.current_phase,
		"original_gold": EconomyManager.gold,
	}

func _check_schedule_and_fatigue(context: Dictionary) -> void:
	var squad: SquadData = context.squad
	var route: PatrolRoute = context.route
	var patrol_simulator: Node = context.patrol_simulator
	var guard: GuardData = context.on_duty_guard

	squad.schedule = SquadData.Schedule.DAY
	squad.patrol_progress = 0.25
	TimeManager.current_phase = TimeManager.Phase.NIGHT
	patrol_simulator.simulate_hour(squad, route)
	_assert_condition(is_equal_approx(squad.patrol_progress, 0.25), "Day schedule should not advance patrol during the night.")

	TimeManager.current_phase = TimeManager.Phase.DAY
	patrol_simulator.simulate_hour(squad, route)
	_assert_condition(squad.patrol_progress > 0.25, "Day schedule should advance patrol during the day.")

	guard.fatigue = 0.20
	FatigueSystem._on_hour_passed(12)
	_assert_condition(guard.fatigue > 0.20, "On-schedule patrol duty should increase fatigue.")

	guard.fatigue = 0.50
	TimeManager.current_phase = TimeManager.Phase.NIGHT
	FatigueSystem._on_hour_passed(22)
	_assert_condition(guard.fatigue < 0.50, "Off-schedule guard should recover fatigue.")

	var restored_squad := SquadData.from_dict(squad.to_dict())
	_assert_condition(restored_squad.schedule == SquadData.Schedule.DAY, "Squad schedule should survive SquadData serialization.")

func _check_equipment_morale_bonus(context: Dictionary) -> void:
	var squad: SquadData = context.squad
	for guard_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		guard.traits.clear()
		guard.hidden_traits.clear()
		guard.morale = 50.0
	var commander: GuardData = GuardManager.get_guard(squad.commander_id)
	commander.weapon = EquipmentPresets.guard_sword()

	MoraleSystem.daily_check(TimeManager.current_day)
	for guard_id in squad.member_ids:
		var guard: GuardData = GuardManager.get_guard(guard_id)
		_assert_condition(is_equal_approx(guard.morale, 53.0), "morale_boost equipment should improve every squad member morale.")

func _check_training_cycle(training_guard: GuardData) -> void:
	TrainingSystem.training_slots.clear()
	training_guard.status = GuardData.Status.HEALTHY
	training_guard.xp = 0
	training_guard.skills["patrolling"] = 0
	training_guard.skill_experience.erase("patrolling")
	var gold_before := EconomyManager.gold

	_assert_condition(TrainingSystem.start_training(training_guard.id, "patrolling"), "Available guard should start training.")
	_assert_condition(training_guard.status == GuardData.Status.TRAINING, "Training should mark the guard as TRAINING.")
	_assert_condition(EconomyManager.gold == gold_before - 8, "Training should charge all eight hours up front.")
	_assert_condition(TrainingSystem.training_slots.has(training_guard.id), "Training should register an active training slot.")

	for hour in range(8):
		TrainingSystem._on_hour_passed(hour)

	_assert_condition(not TrainingSystem.training_slots.has(training_guard.id), "Training should clear its slot after eight hours.")
	_assert_condition(training_guard.status == GuardData.Status.HEALTHY, "Completed training should restore HEALTHY status.")
	_assert_condition(training_guard.skill_experience.get("patrolling", 0) == 37, "Training should grant the deterministic starting and hourly skill XP.")
	_assert_condition(training_guard.xp == XPRewards.XP_TRAINING_PER_HOUR * 8, "Training should grant regular XP each hour.")

func _check_trait_effects(context: Dictionary) -> void:
	_check_trait_catalog()
	var guards := _ensure_trait_guards(6)

	_prepare_trait_guards(guards)
	_check_morale_traits(guards)
	_check_fatigue_traits(context, guards)
	_check_pious_blessing(guards)
	_check_progression_traits(guards)
	_check_corrupt_trait(guards)

func _ensure_trait_guards(required_count: int) -> Array[GuardData]:
	var guards := GuardManager.get_all_guards()
	while guards.size() < required_count:
		var guard := GuardData.new()
		guard.guard_name = "Personnel Trait %d" % (guards.size() + 1)
		GuardManager.hire_guard(guard)
		guards = GuardManager.get_all_guards()
	return guards

func _check_trait_catalog() -> void:
	var registered_traits: Array = TraitsDictionary.DATA.keys()
	_assert_condition(registered_traits.size() == EXPECTED_TRAITS.size(), "Every registered trait should have a deterministic personnel check.")
	for trait_id in EXPECTED_TRAITS:
		_assert_condition(registered_traits.has(trait_id), "Trait catalog should contain %s." % trait_id)

func _prepare_trait_guards(guards: Array[GuardData]) -> void:
	for guard in guards:
		guard.traits.clear()
		guard.hidden_traits.clear()
		guard.status = GuardData.Status.HEALTHY
		guard.morale = 50.0
		guard.fatigue = 0.0
		guard.daily_wage = 3

func _check_morale_traits(guards: Array[GuardData]) -> void:
	var neutral: GuardData = guards[0]
	var brave: GuardData = guards[1]
	var coward: GuardData = guards[2]
	brave.traits.append("brave")
	coward.traits.append("coward")
	MoraleSystem._on_guard_died(GuardData.new())
	_assert_condition(is_equal_approx(neutral.morale, 35.0), "A neutral guard should lose the baseline morale after a death.")
	_assert_condition(is_equal_approx(brave.morale, 42.0), "Brave should reduce the morale loss after a death.")
	_assert_condition(is_equal_approx(coward.morale, 25.0), "Coward should increase the morale loss after a death.")

	for guard in guards:
		guard.morale = 50.0
		guard.traits.clear()
	var greedy: GuardData = guards[3]
	greedy.traits.append("greedy")
	MoraleSystem._on_payday(0)
	_assert_condition(is_equal_approx(neutral.morale, 53.0), "A regular payday should improve morale by three.")
	_assert_condition(is_equal_approx(greedy.morale, 48.0), "Greedy should lose morale after an underpaid payday.")

	var loyal: GuardData = guards[4]
	loyal.traits.append("loyal")
	loyal.morale = 0.0
	neutral.morale = 0.0
	var loyal_chance := MoraleSystem._get_desertion_chance(loyal)
	var neutral_chance := MoraleSystem._get_desertion_chance(neutral)
	_assert_condition(is_equal_approx(loyal_chance, neutral_chance * 0.1), "Loyal should reduce the desertion chance tenfold.")

func _check_fatigue_traits(context: Dictionary, guards: Array[GuardData]) -> void:
	var squad: SquadData = context.squad
	var enduring: GuardData = guards[0]
	var lazy: GuardData = guards[1]
	var baseline: GuardData = guards[2]
	if baseline.squad_id < 0:
		_assert_condition(SquadManager.add_member(squad.id, baseline.id), "Personnel fatigue check should add a baseline guard to the patrol.")
	if baseline.squad_id != squad.id:
		return

	for guard in [enduring, lazy, baseline]:
		guard.traits.clear()
		guard.fatigue = 0.0
		guard.endurance = 0
	enduring.traits.append("enduring")
	lazy.traits.append("lazy")
	squad.schedule = SquadData.Schedule.DAY
	TimeManager.current_phase = TimeManager.Phase.DAY
	FatigueSystem._on_hour_passed(12)
	_assert_condition(enduring.fatigue < baseline.fatigue, "Enduring should gain less patrol fatigue than the baseline.")
	_assert_condition(lazy.fatigue > baseline.fatigue, "Lazy should gain more patrol fatigue than the baseline.")

func _check_pious_blessing(guards: Array[GuardData]) -> void:
	var regular: GuardData = guards[0]
	var pious: GuardData = guards[1]
	for guard in guards:
		guard.traits.clear()
		guard.morale = 50.0
	pious.traits.append("pious")
	var church := FactionManager.get_faction("church")
	_assert_condition(church != null, "Pious trait check requires the Church faction.")
	if church == null:
		return
	var original_standing := church.standing
	church.standing = 70.0
	FactionManager._apply_daily_effects(3)
	_assert_condition(is_equal_approx(regular.morale, 55.0), "Church blessing should give regular guards five morale.")
	_assert_condition(is_equal_approx(pious.morale, 60.0), "Pious should receive double morale from Church blessing.")
	church.standing = original_standing

func _check_progression_traits(guards: Array[GuardData]) -> void:
	var learner := GuardData.new()
	learner.traits.append("fast_learner")
	learner.add_xp(10)
	_assert_condition(learner.xp == 12, "Fast learner should gain twenty percent extra regular XP.")

	var leader_case := _create_temp_squad("Leader Trait", null, null, ["leader"])
	if leader_case.is_empty():
		return
	var leader_result := _resolve_threshold_crime(leader_case.squad, 1.9)
	_assert_condition(leader_result.outcome == CombatResult.Outcome.DECISIVE_VICTORY, "Leader should lift a near-decisive combat into decisive victory.")

func _check_corrupt_trait(guards: Array[GuardData]) -> void:
	for guard in guards:
		guard.traits.clear()
		guard.status = GuardData.Status.HEALTHY
		guard.morale = 100.0
	var corrupt: GuardData = guards[5]
	corrupt.traits.append("corrupt")
	var gold_before := EconomyManager.gold
	EconomyManager.gold = 1000
	seed(9128)
	for day in range(200):
		MoraleSystem.daily_check(day)
	_assert_condition(EconomyManager.gold < 1000, "Corrupt should eventually steal gold in a fixed deterministic sample.")
	EconomyManager.gold = gold_before

func _check_equipment_abilities(context: Dictionary) -> void:
	_check_equipment_catalog()
	_check_night_vision(context)
	_check_threshold_combat_abilities()
	_check_protective_abilities()

func _check_equipment_catalog() -> void:
	var found: Dictionary = {}
	var presets: Array[EquipmentData] = []
	presets.append_array(EquipmentPresets.get_shop_weapons())
	presets.append_array(EquipmentPresets.get_shop_armor())
	presets.append_array(EquipmentPresets.get_shop_accessories())
	for item in presets:
		if not item.special_ability.is_empty():
			found[item.special_ability] = true
	_assert_condition(found.size() == EXPECTED_SPECIAL_ABILITIES.size(), "Every preset special ability should have an effect test.")
	for ability in EXPECTED_SPECIAL_ABILITIES:
		_assert_condition(found.has(ability), "Equipment catalog should include %s." % ability)

func _check_night_vision(context: Dictionary) -> void:
	var case := _create_temp_squad("Night Vision", EquipmentPresets.lantern())
	if case.is_empty():
		return
	var crime := CrimeEvent.new()
	crime.detection_difficulty = 0.5
	TimeManager.current_phase = TimeManager.Phase.NIGHT
	var patrol_simulator: Node = context.patrol_simulator
	var with_lantern: float = patrol_simulator._calc_detection_chance(case.squad, crime)
	case.leader.accessory = null
	var without_lantern: float = patrol_simulator._calc_detection_chance(case.squad, crime)
	_assert_condition(with_lantern > without_lantern, "Night vision should cancel the night detection penalty.")

func _check_threshold_combat_abilities() -> void:
	var backup_case := _create_temp_squad("Call Backup", EquipmentPresets.whistle())
	if not backup_case.is_empty():
		var backup_result := _resolve_threshold_crime(backup_case.squad, 1.9)
		_assert_condition(backup_result.outcome == CombatResult.Outcome.DECISIVE_VICTORY, "Call backup should lift a near-decisive combat into decisive victory.")

	var arrest_case := _create_temp_squad("Arrest Bonus", EquipmentPresets.handcuffs())
	if not arrest_case.is_empty():
		var arrest_result := _resolve_threshold_crime(arrest_case.squad, 1.9)
		_assert_condition(arrest_result.outcome == CombatResult.Outcome.DECISIVE_VICTORY, "Arrest bonus should lift a near-decisive combat into decisive victory.")

	var crossbow_case := _create_temp_squad("Crossbow", null, EquipmentPresets.crossbow())
	if not crossbow_case.is_empty():
		crossbow_case.leader.skill_experience.erase("archery")
		crossbow_case.leader.skill_experience.erase("swordsmanship")
		var crossbow_result := _resolve_threshold_crime(crossbow_case.squad, 2.5)
		_assert_condition(crossbow_result.is_success(), "Crossbow smoke combat should resolve successfully.")
		_assert_condition(crossbow_case.leader.skill_experience.get("archery", 0) == 5, "Crossbow should grant archery skill XP.")
		_assert_condition(not crossbow_case.leader.skill_experience.has("swordsmanship"), "Crossbow should not grant swordsmanship XP.")

func _check_protective_abilities() -> void:
	var resolver := CombatResolverScript.new()
	var healing_case := _create_temp_squad("Healing Potion", EquipmentPresets.healing_potion(), null, [], 1)
	if not healing_case.is_empty():
		var potion_triggered := false
		_assert_condition(healing_case.leader.accessory != null and healing_case.leader.accessory.special_ability == "heal", "Healing potion fixture should equip the heal ability.")
		for attempt in range(64):
			seed(9129 + attempt)
			healing_case.leader.status = GuardData.Status.HEALTHY
			healing_case.leader.current_hp = healing_case.leader.max_hp
			healing_case.leader.heal_days_remaining = 0
			if healing_case.leader.squad_id < 0:
				_assert_condition(SquadManager.add_member(healing_case.squad.id, healing_case.leader.id), "Healing potion guard should rejoin after an untreated injury.")
			healing_case.leader.accessory.durability = healing_case.leader.accessory.max_durability
			resolver._apply_injury(healing_case.squad, false)
			if healing_case.leader.accessory.durability == healing_case.leader.accessory.max_durability - 30:
				potion_triggered = true
				_assert_condition(healing_case.leader.status == GuardData.Status.HEALTHY, "Healing potion should prevent the selected injury.")
				break
		_assert_condition(potion_triggered, "Healing potion should trigger in a fixed deterministic sample.")

	var holy_case := _create_temp_squad("Holy Protection", EquipmentPresets.holy_symbol(), null, [], 1)
	if not holy_case.is_empty():
		var protection_triggered := false
		seed(9130)
		for _attempt in range(64):
			holy_case.leader.status = GuardData.Status.HEALTHY
			holy_case.leader.current_hp = holy_case.leader.max_hp
			holy_case.leader.heal_days_remaining = 0
			if holy_case.leader.squad_id < 0:
				_assert_condition(SquadManager.add_member(holy_case.squad.id, holy_case.leader.id), "Holy protection guard should rejoin after a failed death roll.")
			resolver._apply_death(holy_case.squad)
			if holy_case.leader.status != GuardData.Status.DEAD:
				protection_triggered = true
				_assert_condition(holy_case.leader.status == GuardData.Status.INJURED_HEAVY, "Holy protection should convert death into a heavy injury.")
				break
		_assert_condition(protection_triggered, "Holy protection should trigger in a fixed deterministic sample.")

	resolver.free()

func _create_temp_squad(
	name: String,
	accessory: EquipmentData = null,
	weapon: EquipmentData = null,
	commander_traits: Array[String] = [],
	member_count: int = Constants.MIN_SQUAD_SIZE
) -> Dictionary:
	var squad := SquadManager.create_squad(name)
	var leader: GuardData = null
	for index in range(member_count):
		var guard := GuardData.new()
		guard.guard_name = "%s %d" % [name, index + 1]
		guard.strength = 10
		guard.perception = 10
		guard.endurance = 10
		guard.morale = 100.0
		if index == 0:
			guard.accessory = accessory
			guard.weapon = weapon if weapon else EquipmentPresets.club()
			guard.traits = commander_traits.duplicate()
			leader = guard
		else:
			guard.weapon = EquipmentPresets.club()
		GuardManager.hire_guard(guard)
		if not SquadManager.add_member(squad.id, guard.id):
			_assert_condition(false, "%s should accept its temporary guard." % name)
			return {}
	if leader == null or not SquadManager.set_commander(squad.id, leader.id):
		_assert_condition(false, "%s should have a temporary commander." % name)
		return {}
	return {"squad": squad, "leader": leader}

func _resolve_threshold_crime(squad: SquadData, base_ratio: float) -> CombatResult:
	var crime := CrimeEvent.new()
	crime.id = 800000 + squad.id
	crime.crime_type = CrimeEvent.CrimeType.THEFT
	crime.severity = CrimeEvent.Severity.MINOR
	crime.perpetrator_count = 1
	crime.perpetrator_strength = 1
	crime.combat_difficulty = SquadManager.get_squad_combat_power(squad.id) / base_ratio
	var resolver := CombatResolverScript.new()
	var result := resolver.resolve(squad.id, crime)
	resolver.free()
	return result

func _check_personnel_serialization() -> void:
	var guard := GuardData.new()
	guard.guard_name = "Personnel Serialization"
	guard.fatigue = 0.35
	guard.morale = 61.0
	guard.traits = ["pious", "fast_learner"]
	guard.hidden_traits = ["corrupt"]
	guard.weapon = EquipmentPresets.crossbow()
	guard.accessory = EquipmentPresets.holy_symbol()
	var restored_guard := GuardData.from_dict(guard.to_dict())
	_assert_condition(restored_guard.traits == guard.traits, "Guard traits should survive serialization.")
	_assert_condition(restored_guard.hidden_traits == guard.hidden_traits, "Hidden guard traits should survive serialization.")
	_assert_condition(restored_guard.weapon != null and restored_guard.weapon.special_ability == "crossbow", "Crossbow ability should survive guard serialization.")
	_assert_condition(restored_guard.accessory != null and restored_guard.accessory.special_ability == "holy_protection", "Accessory ability should survive guard serialization.")

	var squad := SquadData.new()
	squad.schedule = SquadData.Schedule.NIGHT
	squad.current_node_id = 12
	squad.travel_node_ids = [12, 13]
	squad.travel_progress = 0.4
	var restored_squad := SquadData.from_dict(squad.to_dict())
	_assert_condition(restored_squad.schedule == SquadData.Schedule.NIGHT, "Squad schedule should survive serialization.")
	_assert_condition(restored_squad.travel_node_ids == [12, 13], "Squad travel nodes should survive serialization.")
	_assert_condition(is_equal_approx(restored_squad.travel_progress, 0.4), "Squad travel progress should survive serialization.")

func _cleanup_context(context: Dictionary) -> void:
	TrainingSystem.training_slots.clear()
	var squad: SquadData = context.squad
	if SquadManager.get_squad(squad.id):
		SquadManager.disband_squad(squad.id)
	TimeManager.current_hour = context.original_hour
	TimeManager.current_phase = context.original_phase
	EconomyManager.gold = context.original_gold

func _wait_for_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		await get_tree().process_frame

func _assert_condition(condition: bool, message: String) -> void:
	_record_assertion(condition, message)
