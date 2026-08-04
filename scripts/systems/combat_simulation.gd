class_name CombatSimulation
extends RefCounted
## Version-dispatched pure seeded grid simulation. It never mutates campaign state.

const SIMULATION_VERSION := 2
const SUPPORTED_VERSIONS: Array[int] = [1, 2]
const DEFAULT_MAX_TICKS := 400
const ORTHOGONAL_COST := 10
const DIAGONAL_COST := 14
const DIFFICULT_TERRAIN_COST := 6
const HALF_COVER_RANGED_MULTIPLIER := 0.70
const V1_SIMULATION = preload("res://scripts/systems/combat_simulation_v1.gd")

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
	Vector2i(0, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(-1, -1),
	Vector2i(1, -1),
]

static func supports_version(version: int) -> bool:
	return version in SUPPORTED_VERSIONS

static func simulate(snapshot: Dictionary, seed: int, record_log: bool = true) -> CombatResult:
	var version := int(snapshot.get("simulation_version", SIMULATION_VERSION))
	if version == 1:
		return V1_SIMULATION.simulate(snapshot, seed, record_log)
	if version != SIMULATION_VERSION:
		push_error("[CombatSimulation] Unsupported simulation version: %d" % version)
		return null
	return _simulate_v2(snapshot, seed, record_log)

static func _simulate_v2(snapshot: Dictionary, seed: int, record_log: bool) -> CombatResult:
	var result := CombatResult.new()
	result.seed = seed
	result.simulation_version = SIMULATION_VERSION
	result.squad_id = int(snapshot.get("squad_id", -1))
	result.crime_id = int(snapshot.get("crime_id", -1))
	result.xp_earned = int(snapshot.get("xp_reward", 5))
	result.force_policy = clampi(
		int(snapshot.get("force_policy", CombatEncounter.ForcePolicy.PROPORTIONAL)),
		CombatEncounter.ForcePolicy.ARREST_FIRST,
		CombatEncounter.ForcePolicy.LETHAL
	)
	result.objective_type = clampi(
		int(snapshot.get("objective_type", CombatEncounter.ObjectiveType.CONTAIN)),
		CombatEncounter.ObjectiveType.CONTAIN,
		CombatEncounter.ObjectiveType.NEUTRALIZE
	)

	var actors: Array = snapshot.get("actors", []).duplicate(true)
	var blocked := _deserialize_cells(snapshot.get("blocked_cells", []))
	var half_cover := _deserialize_cells(snapshot.get("half_cover_cells", []))
	var difficult := _deserialize_cells(snapshot.get("difficult_cells", []))
	var objective_cells := _deserialize_cells(snapshot.get("objective_cells", []))
	var guard_exits := _deserialize_cells(snapshot.get("guard_escape_cells", []))
	var enemy_exits := _deserialize_cells(snapshot.get("enemy_escape_cells", []))
	var tactic := int(snapshot.get("tactic", CombatEncounter.Tactic.CORDON))
	var intel_level := int(snapshot.get("intel_level", CombatEncounter.IntelLevel.LOW))
	var max_ticks := clampi(int(snapshot.get("max_ticks", DEFAULT_MAX_TICKS)), 1, 2000)
	var objective_state := {
		"progress": 0,
		"required": maxi(1, int(snapshot.get("objective_hold_ticks", 20))),
		"secured": false,
		"lost": false,
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var log: Array = []
	var elapsed_ticks := 0
	var terminated := false

	for actor in actors:
		_initialize_actor(actor, tactic)
		if String(actor.get("team", "")) == "guards":
			result.participating_guard_ids.append(int(actor.get("persistent_id", -1)))

	for tick in range(max_ticks):
		elapsed_ticks = tick
		_update_secure_objective(
			actors,
			objective_cells,
			result.objective_type,
			objective_state,
			tick,
			log if record_log else []
		)
		var terminal := _get_terminal_state(actors, result.objective_type, objective_state)
		if terminal != &"":
			result.termination_reason = terminal
			terminated = true
			break

		var ready := _get_ready_actor_indices(actors, tick, tactic, intel_level)
		for actor_index in ready:
			var actor: Dictionary = actors[actor_index]
			if not _can_act(actor):
				continue
			var actions: Array[Dictionary] = []
			var team := String(actor.get("team", ""))
			if team == "civilians":
				_move_toward_exit(actor, actors, blocked, difficult, guard_exits, tick, actions)
			elif team == "guards":
				_take_guard_action(
					actor,
					actors,
					blocked,
					half_cover,
					difficult,
					objective_cells,
					enemy_exits,
					guard_exits,
					tactic,
					intel_level,
					result.force_policy,
					result.objective_type,
					objective_state,
					tick,
					rng,
					actions
				)
			else:
				_take_enemy_action(
					actor,
					actors,
					blocked,
					half_cover,
					difficult,
					guard_exits,
					enemy_exits,
					tactic,
					result.objective_type,
					tick,
					rng,
					actions
				)

			var movement_delay := int(actor.get("movement_delay", 0))
			actor.erase("movement_delay")
			actor["next_action_tick"] = tick + maxi(1, int(actor.get("action_interval", 10)) + movement_delay)
			if record_log and not actions.is_empty():
				log.append({"tick": tick, "actions": actions})

		_update_escapes(
			actors,
			guard_exits,
			enemy_exits,
			tick,
			log if record_log else []
		)

	if not terminated:
		result.termination_reason = &"timeout"
		elapsed_ticks = max_ticks

	result.elapsed_ticks = elapsed_ticks
	result.action_log = log
	_finalize_result(result, actors, objective_state)
	return result

static func _initialize_actor(actor: Dictionary, tactic: int) -> void:
	actor["hp"] = int(actor.get("hp", 1))
	actor["max_hp"] = maxi(1, int(actor.get("max_hp", actor.hp)))
	actor["position"] = _cell_dict_to_vector(actor.get("position", {}))
	actor["next_action_tick"] = int(actor.get("next_action_tick", 0))
	actor["downed"] = bool(actor.get("downed", false))
	actor["dead"] = bool(actor.get("dead", false))
	actor["escaped"] = bool(actor.get("escaped", false))
	actor["retreated"] = bool(actor.get("retreated", false))
	actor["surrendered"] = bool(actor.get("surrendered", false))
	actor["restrained"] = bool(actor.get("restrained", false))
	actor["rescued"] = bool(actor.get("rescued", false))
	actor["damage_taken"] = 0
	actor["last_hit_lethal"] = false
	actor["overkill"] = 0
	actor["heal_used"] = false
	actor["tactic"] = tactic

static func _take_guard_action(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	half_cover: Array[Vector2i],
	difficult: Array[Vector2i],
	objective_cells: Array[Vector2i],
	enemy_exits: Array[Vector2i],
	guard_exits: Array[Vector2i],
	tactic: int,
	intel_level: int,
	force_policy: int,
	objective_type: int,
	objective_state: Dictionary,
	tick: int,
	rng: RandomNumberGenerator,
	actions: Array[Dictionary]
) -> void:
	if _try_restrain(actor, actors, blocked, difficult, tick, actions):
		return
	if _try_heal(actor, actors, tick, actions):
		return
	if (
		objective_type == CombatEncounter.ObjectiveType.SECURE
		and not bool(objective_state.get("secured", false))
		and not objective_cells.is_empty()
		and not _has_enemy_in_attack_range(actor, actors, blocked)
	):
		_move_toward_cells(actor, actors, blocked, difficult, objective_cells, tick, actions)
		return

	var target_index := _select_target(actor, actors, tactic, objective_type, enemy_exits)
	if target_index < 0:
		return
	var target: Dictionary = actors[target_index]
	if _should_escape(actor, tick):
		_move_toward_exit(actor, actors, blocked, difficult, guard_exits, tick, actions)
	elif _is_in_attack_range(actor, target, blocked):
		_attack(
			actor,
			target,
			actors,
			half_cover,
			tactic,
			intel_level,
			force_policy,
			tick,
			rng,
			actions
		)
	else:
		_move_toward_target(actor, target, actors, blocked, difficult, tick, actions)

static func _take_enemy_action(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	half_cover: Array[Vector2i],
	difficult: Array[Vector2i],
	guard_exits: Array[Vector2i],
	enemy_exits: Array[Vector2i],
	tactic: int,
	objective_type: int,
	tick: int,
	rng: RandomNumberGenerator,
	actions: Array[Dictionary]
) -> void:
	var target_index := _select_target(actor, actors, tactic, objective_type, guard_exits)
	if target_index < 0:
		return
	var target: Dictionary = actors[target_index]
	if _should_escape(actor, tick):
		_move_toward_exit(actor, actors, blocked, difficult, enemy_exits, tick, actions)
	elif _is_in_attack_range(actor, target, blocked):
		_attack(
			actor,
			target,
			actors,
			half_cover,
			tactic,
			CombatEncounter.IntelLevel.LOW,
			CombatEncounter.ForcePolicy.LETHAL,
			tick,
			rng,
			actions
		)
	else:
		_move_toward_target(actor, target, actors, blocked, difficult, tick, actions)

static func _get_ready_actor_indices(
	actors: Array,
	tick: int,
	tactic: int,
	intel_level: int
) -> Array[int]:
	var indices: Array[int] = []
	for index in range(actors.size()):
		var actor: Dictionary = actors[index]
		if _can_act(actor) and int(actor.get("next_action_tick", 0)) <= tick:
			indices.append(index)
	indices.sort_custom(func(left: int, right: int) -> bool:
		var a: Dictionary = actors[left]
		var b: Dictionary = actors[right]
		var a_initiative := _effective_initiative(a, tick, tactic, intel_level)
		var b_initiative := _effective_initiative(b, tick, tactic, intel_level)
		if a_initiative == b_initiative:
			return String(a.get("id", "")) < String(b.get("id", ""))
		return a_initiative > b_initiative
	)
	return indices

static func _effective_initiative(actor: Dictionary, tick: int, tactic: int, intel_level: int) -> int:
	var initiative := int(actor.get("initiative", 0))
	if (
		actor.get("team") == "guards"
		and tactic == CombatEncounter.Tactic.AMBUSH
		and tick < 30
	):
		initiative += 2 + intel_level * 2
	return initiative

static func _can_act(actor: Dictionary) -> bool:
	return (
		not bool(actor.get("downed", false))
		and not bool(actor.get("dead", false))
		and not bool(actor.get("escaped", false))
		and not bool(actor.get("retreated", false))
		and not bool(actor.get("surrendered", false))
		and not bool(actor.get("restrained", false))
		and not bool(actor.get("rescued", false))
	)

static func _select_target(
	actor: Dictionary,
	actors: Array,
	tactic: int,
	objective_type: int,
	target_exits: Array[Vector2i]
) -> int:
	var best_index := -1
	var best_score := INF
	var actor_team := String(actor.get("team", ""))
	for index in range(actors.size()):
		var candidate: Dictionary = actors[index]
		if not _is_hostile_target(actor_team, candidate, objective_type):
			continue
		var distance := _octile_distance(actor.position, candidate.position)
		var score := float(distance)
		if actor_team == "guards":
			if tactic == CombatEncounter.Tactic.ASSAULT and bool(candidate.get("dangerous", false)):
				score -= 80.0
			elif tactic == CombatEncounter.Tactic.CORDON:
				score += float(_distance_to_closest(candidate.position, target_exits)) * 0.60
			if candidate.get("archetype") in ["thief", "runner"]:
				score -= 12.0
		else:
			if candidate.get("team") == "civilians":
				score -= 55.0
			if candidate.get("role") == "officer":
				score -= 8.0
		var candidate_id := String(candidate.get("id", ""))
		var best_id := String(actors[best_index].get("id", "")) if best_index >= 0 else ""
		if score < best_score or (is_equal_approx(score, best_score) and candidate_id < best_id):
			best_score = score
			best_index = index
	return best_index

static func _is_hostile_target(actor_team: String, candidate: Dictionary, objective_type: int) -> bool:
	if not _can_act(candidate):
		return false
	var candidate_team := String(candidate.get("team", ""))
	if actor_team == "guards":
		return candidate_team == "enemies"
	if actor_team == "enemies":
		return candidate_team == "guards" or (
			objective_type == CombatEncounter.ObjectiveType.PROTECT
			and candidate_team == "civilians"
		)
	return false

static func _has_enemy_in_attack_range(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i]
) -> bool:
	for target in actors:
		if target.get("team") == "enemies" and _can_act(target) and _is_in_attack_range(actor, target, blocked):
			return true
	return false

static func _is_in_attack_range(actor: Dictionary, target: Dictionary, blocked: Array[Vector2i]) -> bool:
	var distance := maxi(absi(actor.position.x - target.position.x), absi(actor.position.y - target.position.y))
	if distance > int(actor.get("attack_range", 1)):
		return false
	if int(actor.get("attack_range", 1)) > 2:
		return _has_line_of_sight(actor.position, target.position, blocked)
	return true

static func _attack(
	actor: Dictionary,
	target: Dictionary,
	actors: Array,
	half_cover: Array[Vector2i],
	tactic: int,
	intel_level: int,
	force_policy: int,
	tick: int,
	rng: RandomNumberGenerator,
	actions: Array[Dictionary]
) -> void:
	var attack_is_lethal := _attack_is_lethal(actor, target, force_policy)
	actions.append({
		"type": "attack",
		"actor_id": String(actor.get("id", "")),
		"target_id": String(target.get("id", "")),
		"from": _vector_to_cell_dict(actor.position),
		"to": _vector_to_cell_dict(target.position),
		"lethal": attack_is_lethal,
	})

	var hit_chance := clampf(
		0.82 + float(actor.get("initiative", 0) - target.get("initiative", 0)) * 0.01,
		0.55,
		0.95
	)
	var ranged := int(actor.get("attack_range", 1)) > 2
	if ranged and target.position in half_cover:
		hit_chance -= 0.12
	if rng.randf() > hit_chance:
		actions.append({
			"type": "miss",
			"actor_id": String(actor.get("id", "")),
			"target_id": String(target.get("id", "")),
			"to": _vector_to_cell_dict(target.position),
		})
		return

	var attack_multiplier := 1.0
	var defense_multiplier := 1.0
	if actor.get("team") == "guards":
		match tactic:
			CombatEncounter.Tactic.ASSAULT:
				attack_multiplier *= 1.10
			CombatEncounter.Tactic.AMBUSH:
				if tick < 30:
					attack_multiplier *= 1.05 + float(intel_level) * 0.025
		match force_policy:
			CombatEncounter.ForcePolicy.ARREST_FIRST:
				attack_multiplier *= 0.65
			CombatEncounter.ForcePolicy.LETHAL:
				attack_multiplier *= 1.10
	if target.get("team") == "guards":
		match tactic:
			CombatEncounter.Tactic.ASSAULT:
				defense_multiplier = 0.90
			CombatEncounter.Tactic.CAUTIOUS:
				defense_multiplier = 1.15

	var variance := rng.randf_range(0.90, 1.10)
	var raw_damage := float(actor.get("attack", 1)) * attack_multiplier * variance
	var blocked_damage := float(target.get("defense", 0)) * 0.5 * defense_multiplier
	var damage := maxi(1, roundi(raw_damage - blocked_damage))
	if ranged and target.position in half_cover:
		damage = maxi(1, roundi(float(damage) * HALF_COVER_RANGED_MULTIPLIER))
	var previous_hp := int(target.get("hp", 1))
	target["hp"] = maxi(0, previous_hp - damage)
	target["damage_taken"] = int(target.get("damage_taken", 0)) + mini(previous_hp, damage)
	target["last_hit_lethal"] = attack_is_lethal
	target["overkill"] = maxi(0, damage - previous_hp)
	actions.append({
		"type": "damage",
		"actor_id": String(actor.get("id", "")),
		"target_id": String(target.get("id", "")),
		"value": damage,
		"from": _vector_to_cell_dict(actor.position),
		"to": _vector_to_cell_dict(target.position),
		"lethal": attack_is_lethal,
	})

	var morale_multiplier := 1.0
	if actor.get("team") == "guards":
		if force_policy == CombatEncounter.ForcePolicy.ARREST_FIRST:
			morale_multiplier *= 1.50
		if tactic == CombatEncounter.Tactic.CORDON:
			morale_multiplier *= 1.25
		morale_multiplier *= 1.0 + float(actor.get("control_power", 0)) * 0.05
	var morale_damage := maxf(2.0, float(damage) * 0.35 * morale_multiplier)
	morale_damage *= float(target.get("morale_damage_multiplier", 1.0))
	target["morale"] = maxf(0.0, float(target.get("morale", 50.0)) - morale_damage)
	actions.append({
		"type": "morale",
		"actor_id": String(actor.get("id", "")),
		"target_id": String(target.get("id", "")),
		"value": snappedf(morale_damage, 0.1),
		"to": _vector_to_cell_dict(target.position),
	})

	if int(target.hp) <= 0:
		_down_actor(target, actor, actors, attack_is_lethal, actions)
	elif target.get("team") == "enemies":
		_try_force_surrender(target, actor, force_policy, actions)

static func _attack_is_lethal(actor: Dictionary, target: Dictionary, force_policy: int) -> bool:
	if actor.get("team") != "guards":
		return bool(actor.get("lethal", true))
	match force_policy:
		CombatEncounter.ForcePolicy.ARREST_FIRST:
			return false
		CombatEncounter.ForcePolicy.LETHAL:
			return true
		_:
			return bool(target.get("dangerous", false))

static func _down_actor(
	target: Dictionary,
	actor: Dictionary,
	actors: Array,
	lethal: bool,
	actions: Array[Dictionary]
) -> void:
	target["downed"] = true
	actions.append({
		"type": "downed",
		"actor_id": String(target.get("id", "")),
		"source_id": String(actor.get("id", "")),
		"to": _vector_to_cell_dict(target.position),
		"lethal": lethal,
	})
	if target.get("team") in ["enemies", "civilians"] and lethal:
		target["dead"] = true
		actions.append({
			"type": "death",
			"actor_id": String(target.get("id", "")),
			"source_id": String(actor.get("id", "")),
			"to": _vector_to_cell_dict(target.position),
		})
	_apply_morale_loss(target, actors, actions)

static func _try_force_surrender(
	target: Dictionary,
	actor: Dictionary,
	force_policy: int,
	actions: Array[Dictionary]
) -> void:
	if force_policy == CombatEncounter.ForcePolicy.LETHAL:
		return
	var threshold := 10.0 if bool(target.get("dangerous", false)) else 24.0
	if force_policy == CombatEncounter.ForcePolicy.ARREST_FIRST:
		threshold += 8.0
	if float(target.get("morale", 100.0)) > threshold:
		return
	target["surrendered"] = true
	actions.append({
		"type": "surrender",
		"actor_id": String(target.get("id", "")),
		"source_id": String(actor.get("id", "")),
		"to": _vector_to_cell_dict(target.position),
	})
	actions.append({
		"type": "status",
		"actor_id": String(target.get("id", "")),
		"status": "surrendered",
		"to": _vector_to_cell_dict(target.position),
	})

static func _try_restrain(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	difficult: Array[Vector2i],
	tick: int,
	actions: Array[Dictionary]
) -> bool:
	var target: Dictionary = {}
	var best_distance := 1_000_000
	for candidate in actors:
		if (
			candidate.get("team") != "enemies"
			or not bool(candidate.get("surrendered", false))
			or bool(candidate.get("restrained", false))
		):
			continue
		var distance := _octile_distance(actor.position, candidate.position)
		if distance < best_distance:
			best_distance = distance
			target = candidate
	if target.is_empty():
		return false
	if maxi(absi(actor.position.x - target.position.x), absi(actor.position.y - target.position.y)) <= 1:
		target["restrained"] = true
		actions.append({
			"type": "restrain",
			"actor_id": String(actor.get("id", "")),
			"target_id": String(target.get("id", "")),
			"to": _vector_to_cell_dict(target.position),
		})
		return true
	_move_toward_target(actor, target, actors, blocked, difficult, tick, actions)
	return true

static func _try_heal(actor: Dictionary, actors: Array, tick: int, actions: Array[Dictionary]) -> bool:
	if actor.get("team") != "guards" or bool(actor.get("heal_used", false)):
		return false
	if "heal" not in actor.get("abilities", []):
		return false
	var target: Dictionary = {}
	for candidate in actors:
		if candidate.get("team") != "guards" or not _can_act(candidate):
			continue
		if int(candidate.get("hp", 0)) * 100 >= int(candidate.get("max_hp", 1)) * 45:
			continue
		if target.is_empty() or int(candidate.hp) < int(target.hp):
			target = candidate
	if target.is_empty():
		return false
	var amount := mini(25 + int(actor.get("healing_bonus", 0)), int(target.max_hp) - int(target.hp))
	target["hp"] = int(target.hp) + amount
	actor["heal_used"] = true
	actions.append({
		"type": "heal",
		"actor_id": String(actor.get("id", "")),
		"target_id": String(target.get("id", "")),
		"value": amount,
		"to": _vector_to_cell_dict(target.position),
		"tick": tick,
	})
	return true

static func _move_toward_target(
	actor: Dictionary,
	target: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	difficult: Array[Vector2i],
	tick: int,
	actions: Array[Dictionary]
) -> void:
	_move_toward_cell(actor, actors, blocked, difficult, target.position, tick, actions)

static func _move_toward_exit(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	difficult: Array[Vector2i],
	exits: Array[Vector2i],
	tick: int,
	actions: Array[Dictionary]
) -> void:
	if exits.is_empty():
		return
	_move_toward_cells(actor, actors, blocked, difficult, exits, tick, actions)

static func _move_toward_cells(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	difficult: Array[Vector2i],
	targets: Array[Vector2i],
	tick: int,
	actions: Array[Dictionary]
) -> void:
	if targets.is_empty():
		return
	var closest := targets[0]
	var closest_distance := _octile_distance(actor.position, closest)
	for target in targets:
		var distance := _octile_distance(actor.position, target)
		if distance < closest_distance or (distance == closest_distance and _cell_key(target) < _cell_key(closest)):
			closest = target
			closest_distance = distance
	_move_toward_cell(actor, actors, blocked, difficult, closest, tick, actions)

static func _move_toward_cell(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	difficult: Array[Vector2i],
	target: Vector2i,
	tick: int,
	actions: Array[Dictionary]
) -> void:
	var occupied := _occupied_cells(actors, actor)
	var next_cell := _find_next_step(actor.position, target, blocked, occupied, difficult)
	if next_cell == actor.position or next_cell in occupied:
		return
	var from: Vector2i = actor.position
	actor["position"] = next_cell
	if next_cell in difficult:
		actor["movement_delay"] = DIFFICULT_TERRAIN_COST
	actions.append({
		"type": "move",
		"actor_id": String(actor.get("id", "")),
		"from": _vector_to_cell_dict(from),
		"to": _vector_to_cell_dict(next_cell),
		"difficult": next_cell in difficult,
		"tick": tick,
	})

static func _find_next_step(
	start: Vector2i,
	goal: Vector2i,
	blocked: Array[Vector2i],
	occupied: Array[Vector2i],
	difficult: Array[Vector2i]
) -> Vector2i:
	if start == goal:
		return start
	var open: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {_cell_key(start): 0}
	var closed: Dictionary = {}

	while not open.is_empty():
		open.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var a_score := int(g_score.get(_cell_key(a), 1_000_000)) + _octile_distance(a, goal)
			var b_score := int(g_score.get(_cell_key(b), 1_000_000)) + _octile_distance(b, goal)
			if a_score == b_score:
				return _cell_key(a) < _cell_key(b)
			return a_score < b_score
		)
		var current: Vector2i = open.pop_front()
		if current == goal:
			var step: Vector2i = current
			while came_from.has(_cell_key(step)) and came_from[_cell_key(step)] != start:
				step = Vector2i(came_from[_cell_key(step)])
			return step
		closed[_cell_key(current)] = true
		for direction in DIRECTIONS:
			var next: Vector2i = current + direction
			if not _is_walkable(next, blocked) or closed.has(_cell_key(next)):
				continue
			if next in occupied and next != goal:
				continue
			if direction.x != 0 and direction.y != 0:
				if not _is_walkable(current + Vector2i(direction.x, 0), blocked):
					continue
				if not _is_walkable(current + Vector2i(0, direction.y), blocked):
					continue
			var movement_cost := DIAGONAL_COST if direction.x != 0 and direction.y != 0 else ORTHOGONAL_COST
			if next in difficult:
				movement_cost += DIFFICULT_TERRAIN_COST
			var tentative := int(g_score.get(_cell_key(current), 1_000_000)) + movement_cost
			if tentative >= int(g_score.get(_cell_key(next), 1_000_000)):
				continue
			came_from[_cell_key(next)] = current
			g_score[_cell_key(next)] = tentative
			if next not in open:
				open.append(next)
	return start

static func _update_secure_objective(
	actors: Array,
	objective_cells: Array[Vector2i],
	objective_type: int,
	objective_state: Dictionary,
	tick: int,
	log: Array
) -> void:
	if (
		objective_type != CombatEncounter.ObjectiveType.SECURE
		or bool(objective_state.get("secured", false))
		or objective_cells.is_empty()
	):
		return
	var guards_on_objective := 0
	var enemies_on_objective := 0
	for actor in actors:
		if not _can_act(actor) or actor.position not in objective_cells:
			continue
		if actor.get("team") == "guards":
			guards_on_objective += 1
		elif actor.get("team") == "enemies":
			enemies_on_objective += 1
	if guards_on_objective == 0 or enemies_on_objective > 0:
		return
	objective_state["progress"] = int(objective_state.get("progress", 0)) + guards_on_objective
	if int(objective_state.progress) < int(objective_state.required):
		return
	objective_state["secured"] = true
	_append_log_action(log, tick, {
		"type": "objective",
		"actor_id": "objective:evidence",
		"status": "secured",
		"value": int(objective_state.required),
		"to": _vector_to_cell_dict(objective_cells[0]),
	})

static func _update_escapes(
	actors: Array,
	guard_exits: Array[Vector2i],
	enemy_exits: Array[Vector2i],
	tick: int,
	log: Array
) -> void:
	for actor in actors:
		if not _can_act(actor):
			continue
		var team := String(actor.get("team", ""))
		if team == "civilians" and actor.position in guard_exits:
			actor["rescued"] = true
			_append_log_action(log, tick, {
				"type": "objective",
				"actor_id": String(actor.get("id", "")),
				"status": "rescued",
				"to": _vector_to_cell_dict(actor.position),
			})
			continue
		if not _should_escape(actor, tick):
			continue
		var exits := guard_exits if team == "guards" else enemy_exits
		if actor.position not in exits:
			continue
		if team == "guards":
			actor["retreated"] = true
		else:
			actor["escaped"] = true
		_append_log_action(log, tick, {
			"type": "escape",
			"actor_id": String(actor.get("id", "")),
			"to": _vector_to_cell_dict(actor.position),
		})

static func _should_escape(actor: Dictionary, tick: int) -> bool:
	if actor.get("team") == "civilians":
		return false
	if actor.get("team") == "guards":
		return float(actor.get("morale", 100.0)) < 15.0 or (
			actor.get("tactic") == CombatEncounter.Tactic.CAUTIOUS
			and int(actor.get("hp", 1)) * 100 < int(actor.get("max_hp", 1)) * 35
		)
	if bool(actor.get("dangerous", false)):
		return tick >= int(actor.get("escape_tick", 55)) and int(actor.get("hp", 1)) * 3 < int(actor.get("max_hp", 1)) * 2
	if actor.get("archetype") in ["thief", "runner"] and tick >= int(actor.get("escape_tick", 30)):
		return true
	if tick >= int(actor.get("escape_tick", 35)) and int(actor.get("hp", 1)) * 2 < int(actor.get("max_hp", 1)):
		return true
	return float(actor.get("morale", 100.0)) < 18.0

static func _apply_morale_loss(downed: Dictionary, actors: Array, actions: Array[Dictionary]) -> void:
	for actor in actors:
		if actor.get("team") != downed.get("team") or not _can_act(actor):
			continue
		var loss := 15.0 * float(actor.get("morale_damage_multiplier", 1.0))
		actor["morale"] = maxf(0.0, float(actor.get("morale", 50.0)) - loss)
		actions.append({
			"type": "morale",
			"actor_id": String(downed.get("id", "")),
			"target_id": String(actor.get("id", "")),
			"value": loss,
			"to": _vector_to_cell_dict(actor.position),
		})

static func _get_terminal_state(
	actors: Array,
	objective_type: int,
	objective_state: Dictionary
) -> StringName:
	var guards_active := 0
	var enemies_active := 0
	var enemies_pending_restrain := 0
	var enemies_present := 0
	var civilians_alive_or_rescued := 0
	var dangerous_escaped := false
	for actor in actors:
		match String(actor.get("team", "")):
			"guards":
				if _can_act(actor):
					guards_active += 1
			"enemies":
				if not bool(actor.get("escaped", false)):
					enemies_present += 1
				if _can_act(actor):
					enemies_active += 1
				elif bool(actor.get("surrendered", false)) and not bool(actor.get("restrained", false)):
					enemies_pending_restrain += 1
				if bool(actor.get("dangerous", false)) and bool(actor.get("escaped", false)):
					dangerous_escaped = true
			"civilians":
				if not bool(actor.get("dead", false)):
					civilians_alive_or_rescued += 1
	if objective_type == CombatEncounter.ObjectiveType.NEUTRALIZE and dangerous_escaped:
		return &"target_escape"
	if objective_type == CombatEncounter.ObjectiveType.PROTECT and civilians_alive_or_rescued == 0:
		return &"civilian_loss"
	if guards_active == 0:
		return &"guard_defeat"
	if enemies_active == 0 and enemies_pending_restrain == 0:
		if objective_type == CombatEncounter.ObjectiveType.SECURE and not bool(objective_state.get("secured", false)):
			return &"area_clear"
		return &"elimination" if enemies_present > 0 else &"escape"
	return &""

static func _finalize_result(result: CombatResult, actors: Array, objective_state: Dictionary) -> void:
	var guard_downed := 0
	var total_guards := 0
	var enemies_remaining := 0
	for actor in actors:
		match String(actor.get("team", "")):
			"guards":
				total_guards += 1
				var guard_id := int(actor.get("persistent_id", -1))
				var downed := bool(actor.get("downed", false))
				if downed:
					guard_downed += 1
					result.guard_casualties_ids.append(guard_id)
				result.guard_outcomes.append({
					"guard_id": guard_id,
					"start_hp": int(actor.get("start_hp", actor.get("max_hp", 1))),
					"end_hp": int(actor.get("hp", 0)),
					"max_hp": int(actor.get("max_hp", 1)),
					"downed": downed,
					"retreated": bool(actor.get("retreated", false)),
					"damage_taken": int(actor.get("damage_taken", 0)),
					"last_hit_lethal": bool(actor.get("last_hit_lethal", false)),
					"overkill": int(actor.get("overkill", 0)),
				})
			"enemies":
				if bool(actor.get("dangerous", false)):
					result.dangerous_target_captured = bool(actor.get("restrained", false)) or (
						bool(actor.get("downed", false)) and not bool(actor.get("dead", false))
					)
					result.dangerous_target_neutralized = result.dangerous_target_captured or bool(actor.get("dead", false))
				if bool(actor.get("escaped", false)):
					result.criminals_escaped += 1
				elif bool(actor.get("dead", false)):
					result.criminals_killed += 1
					result.criminals_neutralized += 1
				elif bool(actor.get("restrained", false)) or bool(actor.get("downed", false)):
					result.criminals_caught += 1
					result.criminals_neutralized += 1
				else:
					enemies_remaining += 1
					result.criminals_escaped += 1
			"civilians":
				result.civilians_total += 1
				if bool(actor.get("dead", false)):
					result.civilians_killed += 1
				elif bool(actor.get("rescued", false)) or result.termination_reason == &"elimination":
					result.civilians_rescued += 1
				if int(actor.get("damage_taken", 0)) > 0 and not bool(actor.get("dead", false)):
					result.civilians_injured += 1

	result.guards_injured = guard_downed
	result.evidence_secured = bool(objective_state.get("secured", false))
	result.evidence_lost = bool(objective_state.get("lost", false)) or (
		result.objective_type == CombatEncounter.ObjectiveType.SECURE
		and not result.evidence_secured
		and result.criminals_escaped > 0
	)
	_evaluate_objective(result, enemies_remaining)

	match result.objective_status:
		CombatResult.ObjectiveStatus.FULL:
			if guard_downed == 0:
				result.outcome = CombatResult.Outcome.DECISIVE_VICTORY
			elif guard_downed * 2 < maxi(1, total_guards):
				result.outcome = CombatResult.Outcome.VICTORY
			else:
				result.outcome = CombatResult.Outcome.PYRRHIC_VICTORY
		CombatResult.ObjectiveStatus.PARTIAL:
			result.outcome = CombatResult.Outcome.PYRRHIC_VICTORY
		_:
			result.outcome = CombatResult.Outcome.RETREAT if result.termination_reason == &"timeout" else CombatResult.Outcome.DEFEAT

static func _evaluate_objective(result: CombatResult, enemies_remaining: int) -> void:
	match result.objective_type:
		CombatEncounter.ObjectiveType.CONTAIN:
			var total := result.criminals_caught + result.criminals_killed + result.criminals_escaped
			if result.criminals_escaped == 0 and result.criminals_caught > 0:
				result.objective_status = CombatResult.ObjectiveStatus.FULL
				result.objective_score = 1.0
			elif result.criminals_escaped == 0 and result.criminals_killed > 0:
				result.objective_status = CombatResult.ObjectiveStatus.PARTIAL
				result.objective_score = 0.65
			elif result.criminals_caught > 0:
				result.objective_status = CombatResult.ObjectiveStatus.PARTIAL
				result.objective_score = float(result.criminals_caught) / float(maxi(1, total))
			else:
				result.objective_status = CombatResult.ObjectiveStatus.FAILED
				result.objective_score = 0.0
		CombatEncounter.ObjectiveType.PROTECT:
			if result.civilians_total > 0 and result.civilians_rescued == result.civilians_total and result.civilians_killed == 0:
				result.objective_status = CombatResult.ObjectiveStatus.FULL
				result.objective_score = 1.0
			elif result.civilians_rescued > 0:
				result.objective_status = CombatResult.ObjectiveStatus.PARTIAL
				result.objective_score = float(result.civilians_rescued) / float(maxi(1, result.civilians_total))
			else:
				result.objective_status = CombatResult.ObjectiveStatus.FAILED
				result.objective_score = 0.0
		CombatEncounter.ObjectiveType.SECURE:
			if result.evidence_secured:
				result.objective_status = CombatResult.ObjectiveStatus.FULL
				result.objective_score = 1.0
			elif not result.evidence_lost and result.criminals_caught > 0:
				result.objective_status = CombatResult.ObjectiveStatus.PARTIAL
				result.objective_score = 0.5
			else:
				result.objective_status = CombatResult.ObjectiveStatus.FAILED
				result.objective_score = 0.0
		CombatEncounter.ObjectiveType.NEUTRALIZE:
			if result.dangerous_target_neutralized:
				result.objective_status = CombatResult.ObjectiveStatus.FULL
				result.objective_score = 1.0
			elif result.criminals_caught > 0 or result.criminals_killed > 0 or enemies_remaining == 0:
				result.objective_status = CombatResult.ObjectiveStatus.PARTIAL
				result.objective_score = 0.4
			else:
				result.objective_status = CombatResult.ObjectiveStatus.FAILED
				result.objective_score = 0.0

static func _occupied_cells(actors: Array, ignored_actor: Dictionary) -> Array[Vector2i]:
	var occupied: Array[Vector2i] = []
	for actor in actors:
		if actor == ignored_actor:
			continue
		if (
			bool(actor.get("downed", false))
			or bool(actor.get("dead", false))
			or bool(actor.get("escaped", false))
			or bool(actor.get("retreated", false))
			or bool(actor.get("restrained", false))
			or bool(actor.get("rescued", false))
		):
			continue
		occupied.append(actor.position)
	return occupied

static func _is_walkable(cell: Vector2i, blocked: Array[Vector2i]) -> bool:
	return (
		cell.x >= 0
		and cell.x < CombatArenaData.WIDTH
		and cell.y >= 0
		and cell.y < CombatArenaData.HEIGHT
		and cell not in blocked
	)

static func _has_line_of_sight(start: Vector2i, finish: Vector2i, blocked: Array[Vector2i]) -> bool:
	var x0 := start.x
	var y0 := start.y
	var x1 := finish.x
	var y1 := finish.y
	var dx := absi(x1 - x0)
	var sx := 1 if x0 < x1 else -1
	var dy := -absi(y1 - y0)
	var sy := 1 if y0 < y1 else -1
	var error := dx + dy
	while true:
		var cell := Vector2i(x0, y0)
		if cell != start and cell != finish and cell in blocked:
			return false
		if x0 == x1 and y0 == y1:
			break
		var doubled := 2 * error
		if doubled >= dy:
			error += dy
			x0 += sx
		if doubled <= dx:
			error += dx
			y0 += sy
	return true

static func _distance_to_closest(cell: Vector2i, targets: Array[Vector2i]) -> int:
	var best := 1_000_000
	for target in targets:
		best = mini(best, _octile_distance(cell, target))
	return best

static func _octile_distance(a: Vector2i, b: Vector2i) -> int:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return DIAGONAL_COST * mini(dx, dy) + ORTHOGONAL_COST * (maxi(dx, dy) - mini(dx, dy))

static func _append_log_action(log: Array, tick: int, action: Dictionary) -> void:
	if log == null:
		return
	if not log.is_empty() and int(log[-1].get("tick", -1)) == tick:
		log[-1]["actions"].append(action)
	else:
		log.append({"tick": tick, "actions": [action]})

static func _deserialize_cells(raw_cells: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for raw_cell in raw_cells:
		result.append(_cell_dict_to_vector(raw_cell))
	return result

static func _cell_dict_to_vector(raw_cell: Variant) -> Vector2i:
	if raw_cell is Vector2i:
		return raw_cell
	if raw_cell is Dictionary:
		return Vector2i(int(raw_cell.get("x", 0)), int(raw_cell.get("y", 0)))
	return Vector2i.ZERO

static func _vector_to_cell_dict(cell: Vector2i) -> Dictionary:
	return {"x": cell.x, "y": cell.y}

static func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]
