class_name CombatArenaData
extends Resource
## Immutable handcrafted battlefield used by deterministic combat simulation.

const WIDTH := 14
const HEIGHT := 8
const GUARD_DEPLOY_MAX_X := 2
const ENEMY_DEPLOY_MIN_X := 11

const ARENA_IDS: Array[StringName] = [
	&"alley",
	&"tavern",
	&"market",
	&"warehouse",
	&"courtyard",
	&"gang_hideout",
]

@export var arena_id: StringName = &"alley"
@export var display_name: String = "Переулок"
@export var blocked_cells: Array[Vector2i] = []
@export var half_cover_cells: Array[Vector2i] = []
@export var difficult_cells: Array[Vector2i] = []
@export var objective_cells: Array[Vector2i] = []
@export var guard_escape_cells: Array[Vector2i] = []
@export var enemy_escape_cells: Array[Vector2i] = []
@export var civilian_spawn_cells: Array[Vector2i] = []

static func create_for_id(id: StringName) -> CombatArenaData:
	var arena := CombatArenaData.new()
	match id:
		&"tavern":
			arena.arena_id = &"tavern"
			arena.display_name = "Таверна"
			arena.blocked_cells = [
				Vector2i(5, 1), Vector2i(6, 1), Vector2i(8, 1), Vector2i(9, 1),
				Vector2i(5, 5), Vector2i(6, 5), Vector2i(8, 5), Vector2i(9, 5),
				Vector2i(7, 3),
			]
			arena.half_cover_cells = [Vector2i(4, 2), Vector2i(9, 4), Vector2i(6, 6)]
			arena.difficult_cells = [Vector2i(6, 2), Vector2i(8, 4), Vector2i(7, 6)]
			arena.objective_cells = [Vector2i(7, 4)]
			arena.civilian_spawn_cells = [Vector2i(8, 3)]
		&"market":
			arena.arena_id = &"market"
			arena.display_name = "Рынок"
			arena.blocked_cells = [
				Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 5), Vector2i(4, 6),
				Vector2i(9, 1), Vector2i(9, 2), Vector2i(9, 5), Vector2i(9, 6),
				Vector2i(6, 3), Vector2i(7, 3),
			]
			arena.half_cover_cells = [Vector2i(5, 1), Vector2i(8, 2), Vector2i(5, 6), Vector2i(8, 5)]
			arena.difficult_cells = [Vector2i(6, 4), Vector2i(7, 4)]
			arena.objective_cells = [Vector2i(7, 5)]
			arena.civilian_spawn_cells = [Vector2i(7, 2)]
		&"warehouse":
			arena.arena_id = &"warehouse"
			arena.display_name = "Склад"
			arena.blocked_cells = [
				Vector2i(4, 1), Vector2i(5, 1), Vector2i(8, 1), Vector2i(9, 1),
				Vector2i(4, 4), Vector2i(5, 4), Vector2i(8, 4), Vector2i(9, 4),
				Vector2i(6, 6), Vector2i(7, 6),
			]
			arena.half_cover_cells = [Vector2i(3, 2), Vector2i(6, 2), Vector2i(10, 3), Vector2i(7, 5)]
			arena.difficult_cells = [Vector2i(5, 2), Vector2i(8, 3), Vector2i(6, 5)]
			arena.objective_cells = [Vector2i(7, 2), Vector2i(7, 3)]
			arena.civilian_spawn_cells = [Vector2i(8, 2)]
		&"courtyard":
			arena.arena_id = &"courtyard"
			arena.display_name = "Внутренний двор"
			arena.blocked_cells = [
				Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(8, 0),
				Vector2i(5, 7), Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7),
				Vector2i(6, 3), Vector2i(7, 4),
			]
			arena.half_cover_cells = [Vector2i(4, 2), Vector2i(9, 2), Vector2i(4, 5), Vector2i(9, 5)]
			arena.difficult_cells = [Vector2i(6, 2), Vector2i(7, 2), Vector2i(6, 5), Vector2i(7, 5)]
			arena.objective_cells = [Vector2i(7, 3)]
			arena.civilian_spawn_cells = [Vector2i(8, 3), Vector2i(8, 4)]
		&"gang_hideout":
			arena.arena_id = &"gang_hideout"
			arena.display_name = "Логово банды"
			arena.blocked_cells = [
				Vector2i(4, 0), Vector2i(5, 0), Vector2i(8, 0), Vector2i(9, 0),
				Vector2i(4, 3), Vector2i(5, 3), Vector2i(8, 3), Vector2i(9, 3),
				Vector2i(4, 7), Vector2i(5, 7), Vector2i(8, 7), Vector2i(9, 7),
			]
			arena.half_cover_cells = [Vector2i(6, 1), Vector2i(7, 2), Vector2i(6, 5), Vector2i(10, 6)]
			arena.difficult_cells = [Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4)]
			arena.objective_cells = [Vector2i(10, 3)]
			arena.civilian_spawn_cells = [Vector2i(9, 5)]
		_:
			arena.arena_id = &"alley"
			arena.display_name = "Переулок"
			arena.blocked_cells = [
				Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
				Vector2i(8, 0), Vector2i(9, 0), Vector2i(10, 0),
				Vector2i(5, 6), Vector2i(6, 6), Vector2i(8, 6), Vector2i(9, 6),
				Vector2i(6, 2),
			]
			arena.half_cover_cells = [Vector2i(4, 2), Vector2i(7, 2), Vector2i(9, 4)]
			arena.difficult_cells = [Vector2i(6, 4), Vector2i(7, 4)]
			arena.objective_cells = [Vector2i(7, 5)]
			arena.civilian_spawn_cells = [Vector2i(8, 3)]
	arena.guard_escape_cells = _edge_cells(0)
	arena.enemy_escape_cells = _edge_cells(WIDTH - 1)
	return arena

static func arena_id_for_crime_type(crime_type: CrimeEvent.CrimeType) -> StringName:
	match crime_type:
		CrimeEvent.CrimeType.BRAWL:
			return &"tavern"
		CrimeEvent.CrimeType.ROBBERY:
			return &"market"
		CrimeEvent.CrimeType.KIDNAPPING:
			return &"courtyard"
		CrimeEvent.CrimeType.SMUGGLING:
			return &"warehouse"
		CrimeEvent.CrimeType.MURDER, CrimeEvent.CrimeType.CONSPIRACY:
			return &"gang_hideout"
		_:
			return &"alley"

func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT

func is_blocked(cell: Vector2i) -> bool:
	return cell in blocked_cells

func is_half_cover(cell: Vector2i) -> bool:
	return cell in half_cover_cells

func is_difficult(cell: Vector2i) -> bool:
	return cell in difficult_cells

func is_objective_cell(cell: Vector2i) -> bool:
	return cell in objective_cells

func is_guard_deployment_cell(cell: Vector2i) -> bool:
	return is_in_bounds(cell) and cell.x <= GUARD_DEPLOY_MAX_X and not is_blocked(cell)

func is_enemy_deployment_cell(cell: Vector2i) -> bool:
	return is_in_bounds(cell) and cell.x >= ENEMY_DEPLOY_MIN_X and not is_blocked(cell)

func get_default_guard_cells(count: int) -> Array[Vector2i]:
	return _deployment_cells(0, GUARD_DEPLOY_MAX_X, count, false)

func get_default_enemy_cells(count: int) -> Array[Vector2i]:
	return _deployment_cells(WIDTH - 1, ENEMY_DEPLOY_MIN_X, count, true)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for cell in blocked_cells + half_cover_cells + difficult_cells + objective_cells + civilian_spawn_cells:
		if not is_in_bounds(cell):
			errors.append("Cell %s is outside the 14x8 arena." % cell)
	for cell in half_cover_cells + difficult_cells + objective_cells + civilian_spawn_cells:
		if is_blocked(cell):
			errors.append("Walkable semantic cell %s overlaps a blocker." % cell)
	if objective_cells.is_empty():
		errors.append("Arena must expose at least one objective cell.")
	if get_default_guard_cells(6).size() < 6 or get_default_enemy_cells(6).size() < 6:
		errors.append("Arena must expose at least six deployment cells per side.")
	return errors

func _deployment_cells(start_x: int, end_x: int, count: int, descending: bool) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var x_values: Array[int] = []
	if descending:
		for x in range(start_x, end_x - 1, -1):
			x_values.append(x)
	else:
		for x in range(start_x, end_x + 1):
			x_values.append(x)
	for x in x_values:
		for y in [3, 4, 2, 5, 1, 6, 0, 7]:
			var cell := Vector2i(x, y)
			if is_in_bounds(cell) and not is_blocked(cell):
				candidates.append(cell)
	return candidates.slice(0, mini(count, candidates.size()))

static func _edge_cells(x: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(HEIGHT):
		cells.append(Vector2i(x, y))
	return cells
