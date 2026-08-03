class_name CombatSimulationV1
extends RefCounted
## Pure seeded grid simulation. It never mutates manager-owned campaign state.

const SIMULATION_VERSION := 1
const DEFAULT_MAX_TICKS := 400
const ORTHOGONAL_COST := 10
const DIAGONAL_COST := 14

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

static func simulate(snapshot: Dictionary, seed: int, record_log: bool = true) -> CombatResult:
	var result := CombatResult.new()
	result.seed = seed
	result.simulation_version = SIMULATION_VERSION
	result.squad_id = int(snapshot.get("squad_id", -1))
	result.crime_id = int(snapshot.get("crime_id", -1))
	result.xp_earned = int(snapshot.get("xp_reward", 5))

	var actors: Array = snapshot.get("actors", []).duplicate(true)
	var blocked := _deserialize_cells(snapshot.get("blocked_cells", []))
	var guard_exits := _deserialize_cells(snapshot.get("guard_escape_cells", []))
	var enemy_exits := _deserialize_cells(snapshot.get("enemy_escape_cells", []))
	var tactic := int(snapshot.get("tactic", CombatEncounter.Tactic.CORDON))
	var max_ticks := clampi(int(snapshot.get("max_ticks", DEFAULT_MAX_TICKS)), 1, 2000)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var log: Array = []
	var elapsed_ticks := 0
	var terminated := false

	for actor in actors:
		actor["hp"] = int(actor.get("hp", 1))
		actor["max_hp"] = maxi(1, int(actor.get("max_hp", actor.hp)))
		actor["position"] = _cell_dict_to_vector(actor.get("position", {}))
		actor["next_action_tick"] = int(actor.get("next_action_tick", 0))
		actor["downed"] = bool(actor.get("downed", false))
		actor["escaped"] = bool(actor.get("escaped", false))
		actor["retreated"] = bool(actor.get("retreated", false))
		actor["damage_taken"] = 0
		actor["last_hit_lethal"] = false
		actor["overkill"] = 0
		actor["heal_used"] = false
		actor["tactic"] = tactic
		if String(actor.get("team", "")) == "guards":
			result.participating_guard_ids.append(int(actor.get("persistent_id", -1)))

	for tick in range(max_ticks):
		elapsed_ticks = tick
		var terminal := _get_terminal_state(actors)
		if terminal != &"":
			result.termination_reason = terminal
			terminated = true
			break

		var ready := _get_ready_actor_indices(actors, tick)
		for actor_index in ready:
			var actor: Dictionary = actors[actor_index]
			if not _can_act(actor):
				continue
			var actions: Array[Dictionary] = []
			if not _try_heal(actor, actors, tick, actions):
				var target_index := _select_target(actor, actors, tactic, enemy_exits)
				if target_index < 0:
					continue
				var target: Dictionary = actors[target_index]
				if _should_escape(actor, tick):
					_move_toward_exit(actor, actors, blocked, _exits_for_actor(actor, guard_exits, enemy_exits), tick, actions)
				elif _is_in_attack_range(actor, target, blocked):
					_attack(actor, target, actors, tactic, tick, rng, actions)
				else:
					_move_toward_target(actor, target, actors, blocked, tick, actions)

			actor["next_action_tick"] = tick + maxi(1, int(actor.get("action_interval", 10)))
			if record_log and not actions.is_empty():
				log.append({"tick": tick, "actions": actions})

		_update_escapes(actors, guard_exits, enemy_exits, tick, log if record_log else [])
	if not terminated:
		result.termination_reason = &"timeout"
		elapsed_ticks = max_ticks

	result.elapsed_ticks = elapsed_ticks
	result.action_log = log
	_finalize_result(result, actors)
	return result

static func _get_ready_actor_indices(actors: Array, tick: int) -> Array[int]:
	var indices: Array[int] = []
	for index in range(actors.size()):
		var actor: Dictionary = actors[index]
		if _can_act(actor) and int(actor.get("next_action_tick", 0)) <= tick:
			indices.append(index)
	indices.sort_custom(func(left: int, right: int) -> bool:
		var a: Dictionary = actors[left]
		var b: Dictionary = actors[right]
		var a_initiative := int(a.get("initiative", 0))
		var b_initiative := int(b.get("initiative", 0))
		if a_initiative == b_initiative:
			return String(a.get("id", "")) < String(b.get("id", ""))
		return a_initiative > b_initiative
	)
	return indices

static func _can_act(actor: Dictionary) -> bool:
	return not bool(actor.get("downed", false)) and not bool(actor.get("escaped", false)) and not bool(actor.get("retreated", false))

static func _select_target(actor: Dictionary, actors: Array, tactic: int, enemy_exits: Array[Vector2i]) -> int:
	var best_index := -1
	var best_score := INF
	for index in range(actors.size()):
		var candidate: Dictionary = actors[index]
		if not _can_act(candidate) or candidate.get("team") == actor.get("team"):
			continue
		var distance := _octile_distance(actor.position, candidate.position)
		var score := float(distance)
		if actor.get("team") == "guards":
			if tactic == CombatEncounter.Tactic.ASSAULT:
				score += float(candidate.get("hp", 0)) * 0.02
			elif tactic == CombatEncounter.Tactic.CORDON:
				score += float(_distance_to_closest(candidate.position, enemy_exits)) * 0.5
		elif actor.get("archetype") == "robber":
			score += float(candidate.get("hp", 0)) * 0.01
		var candidate_id := String(candidate.get("id", ""))
		var best_id := String(actors[best_index].get("id", "")) if best_index >= 0 else ""
		if score < best_score or (is_equal_approx(score, best_score) and candidate_id < best_id):
			best_score = score
			best_index = index
	return best_index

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
	tactic: int,
	tick: int,
	rng: RandomNumberGenerator,
	actions: Array[Dictionary]
) -> void:
	var attack_multiplier := 1.0
	var defense_multiplier := 1.0
	if actor.get("team") == "guards":
		match tactic:
			CombatEncounter.Tactic.ASSAULT:
				attack_multiplier = 1.10
			CombatEncounter.Tactic.AMBUSH:
				if tick < 30:
					attack_multiplier = 1.10
	if target.get("team") == "guards":
		match tactic:
			CombatEncounter.Tactic.ASSAULT:
				defense_multiplier = 0.90
			CombatEncounter.Tactic.CAUTIOUS:
				defense_multiplier = 1.15

	var variance := rng.randf_range(0.9, 1.1)
	var raw_damage := float(actor.get("attack", 1)) * attack_multiplier * variance
	var blocked_damage := float(target.get("defense", 0)) * 0.5 * defense_multiplier
	var damage := maxi(1, roundi(raw_damage - blocked_damage))
	var previous_hp := int(target.get("hp", 1))
	target["hp"] = maxi(0, previous_hp - damage)
	target["damage_taken"] = int(target.get("damage_taken", 0)) + mini(previous_hp, damage)
	target["last_hit_lethal"] = bool(actor.get("lethal", true))
	target["overkill"] = maxi(0, damage - previous_hp)
	actions.append({
		"type": "attack",
		"actor_id": String(actor.get("id", "")),
		"target_id": String(target.get("id", "")),
		"value": damage,
		"from": _vector_to_cell_dict(actor.position),
		"to": _vector_to_cell_dict(target.position),
	})
	if int(target.hp) <= 0:
		target["downed"] = true
		actions.append({
			"type": "downed",
			"actor_id": String(target.get("id", "")),
			"source_id": String(actor.get("id", "")),
			"to": _vector_to_cell_dict(target.position),
		})
		_apply_morale_loss(target, actors)

static func _try_heal(actor: Dictionary, actors: Array, tick: int, actions: Array[Dictionary]) -> bool:
	if actor.get("team") != "guards" or bool(actor.get("heal_used", false)):
		return false
	if "heal" not in actor.get("abilities", []):
		return false
	var target: Dictionary = {}
	for candidate in actors:
		if candidate.get("team") != "guards" or not _can_act(candidate):
			continue
		if int(candidate.get("hp", 0)) * 100 >= int(candidate.get("max_hp", 1)) * 40:
			continue
		if target.is_empty() or int(candidate.hp) < int(target.hp):
			target = candidate
	if target.is_empty():
		return false
	var amount := mini(25, int(target.max_hp) - int(target.hp))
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
	tick: int,
	actions: Array[Dictionary]
) -> void:
	var occupied := _occupied_cells(actors, actor)
	var next_cell := _find_next_step(actor.position, target.position, blocked, occupied)
	if next_cell == actor.position:
		return
	var from: Vector2i = actor.position
	actor["position"] = next_cell
	actions.append({
		"type": "move",
		"actor_id": String(actor.get("id", "")),
		"from": _vector_to_cell_dict(from),
		"to": _vector_to_cell_dict(next_cell),
		"tick": tick,
	})

static func _move_toward_exit(
	actor: Dictionary,
	actors: Array,
	blocked: Array[Vector2i],
	exits: Array[Vector2i],
	tick: int,
	actions: Array[Dictionary]
) -> void:
	if exits.is_empty():
		return
	var closest := exits[0]
	var closest_distance := _octile_distance(actor.position, closest)
	for exit_cell in exits:
		var distance := _octile_distance(actor.position, exit_cell)
		if distance < closest_distance:
			closest = exit_cell
			closest_distance = distance
	var occupied := _occupied_cells(actors, actor)
	var next_cell := _find_next_step(actor.position, closest, blocked, occupied)
	if next_cell == actor.position:
		return
	var from: Vector2i = actor.position
	actor["position"] = next_cell
	actions.append({
		"type": "move",
		"actor_id": String(actor.get("id", "")),
		"from": _vector_to_cell_dict(from),
		"to": _vector_to_cell_dict(next_cell),
		"tick": tick,
	})

static func _find_next_step(
	start: Vector2i,
	goal: Vector2i,
	blocked: Array[Vector2i],
	occupied: Array[Vector2i]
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
			var tentative := int(g_score.get(_cell_key(current), 1_000_000)) + movement_cost
			if tentative >= int(g_score.get(_cell_key(next), 1_000_000)):
				continue
			came_from[_cell_key(next)] = current
			g_score[_cell_key(next)] = tentative
			if next not in open:
				open.append(next)
	return start

static func _update_escapes(
	actors: Array,
	guard_exits: Array[Vector2i],
	enemy_exits: Array[Vector2i],
	tick: int,
	log: Array
) -> void:
	for actor in actors:
		if not _can_act(actor) or not _should_escape(actor, tick):
			continue
		var exits := _exits_for_actor(actor, guard_exits, enemy_exits)
		if actor.position not in exits:
			continue
		if actor.get("team") == "guards":
			actor["retreated"] = true
		else:
			actor["escaped"] = true
		if not log.is_empty() and int(log[-1].get("tick", -1)) == tick:
			log[-1]["actions"].append({
				"type": "escape",
				"actor_id": String(actor.get("id", "")),
				"to": _vector_to_cell_dict(actor.position),
			})
		else:
			log.append({"tick": tick, "actions": [{
				"type": "escape",
				"actor_id": String(actor.get("id", "")),
				"to": _vector_to_cell_dict(actor.position),
			}]})

static func _should_escape(actor: Dictionary, tick: int) -> bool:
	if actor.get("team") == "guards":
		return float(actor.get("morale", 100.0)) < 15.0 or (
			actor.get("tactic") == CombatEncounter.Tactic.CAUTIOUS
			and int(actor.get("hp", 1)) * 100 < int(actor.get("max_hp", 1)) * 25
		)
	if actor.get("archetype") == "thief" and tick >= int(actor.get("escape_tick", 30)):
		return true
	if (
		tick >= int(actor.get("escape_tick", 30))
		and int(actor.get("hp", 1)) * 2 < int(actor.get("max_hp", 1))
	):
		return true
	return float(actor.get("morale", 100.0)) < 20.0

static func _apply_morale_loss(downed: Dictionary, actors: Array) -> void:
	for actor in actors:
		if actor.get("team") == downed.get("team") and _can_act(actor):
			actor["morale"] = maxf(0.0, float(actor.get("morale", 50.0)) - 15.0)

static func _get_terminal_state(actors: Array) -> StringName:
	var guards_active := 0
	var enemies_active := 0
	var enemies_present := 0
	for actor in actors:
		if actor.get("team") == "guards":
			if _can_act(actor):
				guards_active += 1
		else:
			if not bool(actor.get("escaped", false)):
				enemies_present += 1
			if _can_act(actor):
				enemies_active += 1
	if enemies_active == 0:
		return &"elimination" if enemies_present > 0 else &"escape"
	if guards_active == 0:
		return &"guard_defeat"
	return &""

static func _finalize_result(result: CombatResult, actors: Array) -> void:
	var guard_downed := 0
	var total_guards := 0
	var enemies_remaining := 0
	for actor in actors:
		if actor.get("team") == "guards":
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
		else:
			if bool(actor.get("escaped", false)):
				result.criminals_escaped += 1
			elif bool(actor.get("downed", false)):
				result.criminals_caught += 1
				result.criminals_neutralized += 1
			else:
				enemies_remaining += 1
				result.criminals_escaped += 1

	result.guards_injured = guard_downed
	if result.criminals_escaped == 0 and enemies_remaining == 0:
		if guard_downed == 0:
			result.outcome = CombatResult.Outcome.DECISIVE_VICTORY
		elif guard_downed * 2 < maxi(1, total_guards):
			result.outcome = CombatResult.Outcome.VICTORY
		else:
			result.outcome = CombatResult.Outcome.PYRRHIC_VICTORY
	elif result.criminals_caught > 0:
		result.outcome = CombatResult.Outcome.PYRRHIC_VICTORY
	elif result.termination_reason == &"timeout":
		result.outcome = CombatResult.Outcome.RETREAT
	else:
		result.outcome = CombatResult.Outcome.DEFEAT

static func _occupied_cells(actors: Array, ignored_actor: Dictionary) -> Array[Vector2i]:
	var occupied: Array[Vector2i] = []
	for actor in actors:
		if actor == ignored_actor or not _can_act(actor):
			continue
		occupied.append(actor.position)
	return occupied

static func _is_walkable(cell: Vector2i, blocked: Array[Vector2i]) -> bool:
	return cell.x >= 0 and cell.x < CombatArenaData.WIDTH and cell.y >= 0 and cell.y < CombatArenaData.HEIGHT and cell not in blocked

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

static func _exits_for_actor(
	actor: Dictionary,
	guard_exits: Array[Vector2i],
	enemy_exits: Array[Vector2i]
) -> Array[Vector2i]:
	return guard_exits if actor.get("team") == "guards" else enemy_exits

static func _serialize_cells(cells: Array[Vector2i]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell in cells:
		result.append(_vector_to_cell_dict(cell))
	return result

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
