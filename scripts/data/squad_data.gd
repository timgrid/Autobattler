class_name SquadData
extends Resource
## Data for a squad of guards.

enum AssignmentType { IDLE, PATROL, GUARD_POST, INVESTIGATE, AMBUSH, RAID }
enum SquadStatus { IDLE, ON_DUTY, IN_COMBAT, RETURNING }
enum Schedule { DAY, NIGHT, FULL }

@export var id: int = -1
@export var squad_name: String = ""
@export var commander_id: int = -1
@export var member_ids: Array[int] = []
@export var assignment_type: AssignmentType = AssignmentType.IDLE
@export var patrol_route_id: int = -1
@export var schedule: Schedule = Schedule.DAY
@export var current_status: SquadStatus = SquadStatus.IDLE

# Patrol progress (0.0 to 1.0 along route)
@export var patrol_progress: float = 0.0
@export var patrol_direction: int = 1  # 1 = forward, -1 = backward

func get_size() -> int:
	return member_ids.size()

func is_full() -> bool:
	return member_ids.size() >= Constants.MAX_SQUAD_SIZE

func can_deploy() -> bool:
	return member_ids.size() >= Constants.MIN_SQUAD_SIZE and current_status == SquadStatus.IDLE
