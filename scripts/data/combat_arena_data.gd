class_name CombatArenaData
extends Resource
## Immutable logical battlefield used by deterministic combat simulation.

const WIDTH := 14
const HEIGHT := 8
const GUARD_DEPLOY_MAX_X := 2
const ENEMY_DEPLOY_MIN_X := 11

@export var arena_id: StringName = &"alley"
@export var display_name: String = "Переулок"
@export var blocked_cells: Array[Vector2i] = []
@export var guard_escape_cells: Array[Vector2i] = []
@export var enemy_escape_cells: Array[Vector2i] = []

static func create_for_id(id: StringName) -> CombatArenaData:
	var arena := CombatArenaData.new()
	arena.arena_id = id
	match id:
		&"tavern":
			arena.display_name = "Таверна"
			arena.blocked_cells = [
				Vector2i(5, 1), Vector2i(6, 1),
				Vector2i(8, 1), Vector2i(9, 1),
				Vector2i(5, 5), Vector2i(6, 5),
				Vector2i(8, 5), Vector2i(9, 5),
				Vector2i(7, 3),
			]
		&"market":
			arena.display_name = "Рынок"
			arena.blocked_cells = [
				Vector2i(4, 1), Vector2i(4, 2),
				Vector2i(4, 5), Vector2i(4, 6),
				Vector2i(9, 1), Vector2i(9, 2),
				Vector2i(9, 5), Vector2i(9, 6),
				Vector2i(6, 3), Vector2i(7, 3),
			]
		_:
			arena.arena_id = &"alley"
			arena.display_name = "Переулок"
			arena.blocked_cells = [
				Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
				Vector2i(8, 0), Vector2i(9, 0), Vector2i(10, 0),
				Vector2i(5, 6), Vector2i(6, 6),
				Vector2i(8, 6), Vector2i(9, 6),
				Vector2i(6, 2),
			]
	arena.guard_escape_cells = _edge_cells(0)
	arena.enemy_escape_cells = _edge_cells(WIDTH - 1)
	return arena

static func arena_id_for_crime_type(crime_type: CrimeEvent.CrimeType) -> StringName:
	match crime_type:
		CrimeEvent.CrimeType.BRAWL:
			return &"tavern"
		CrimeEvent.CrimeType.ROBBERY:
			return &"market"
		_:
			return &"alley"

func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT

func is_blocked(cell: Vector2i) -> bool:
	return cell in blocked_cells

func is_guard_deployment_cell(cell: Vector2i) -> bool:
	return is_in_bounds(cell) and cell.x <= GUARD_DEPLOY_MAX_X and not is_blocked(cell)

func is_enemy_deployment_cell(cell: Vector2i) -> bool:
	return is_in_bounds(cell) and cell.x >= ENEMY_DEPLOY_MIN_X and not is_blocked(cell)

func get_default_guard_cells(count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for x in range(GUARD_DEPLOY_MAX_X + 1):
		for y in [3, 4, 2, 5, 1, 6, 0, 7]:
			var cell := Vector2i(x, y)
			if is_guard_deployment_cell(cell):
				candidates.append(cell)
	return candidates.slice(0, mini(count, candidates.size()))

func get_default_enemy_cells(count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for x in range(WIDTH - 1, ENEMY_DEPLOY_MIN_X - 1, -1):
		for y in [3, 4, 2, 5, 1, 6, 0, 7]:
			var cell := Vector2i(x, y)
			if is_enemy_deployment_cell(cell):
				candidates.append(cell)
	return candidates.slice(0, mini(count, candidates.size()))

static func _edge_cells(x: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(HEIGHT):
		cells.append(Vector2i(x, y))
	return cells
