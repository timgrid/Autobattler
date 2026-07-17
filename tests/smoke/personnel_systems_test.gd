extends "res://tests/smoke/test_base.gd"

const GAME_WORLD_SCENE := preload("res://scenes/main/game_world.tscn")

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
