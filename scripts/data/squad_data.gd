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

func to_dict() -> Dictionary:
	return {
		"id": id, "squad_name": squad_name, "commander_id": commander_id,
		"member_ids": member_ids.duplicate(), "assignment_type": assignment_type,
		"patrol_route_id": patrol_route_id, "schedule": schedule,
		"current_status": current_status, "patrol_progress": patrol_progress,
		"patrol_direction": patrol_direction,
	}

static func from_dict(d: Dictionary) -> SquadData:
	var s := SquadData.new()
	s.id = d.get("id", -1)
	s.squad_name = d.get("squad_name", "")
	s.commander_id = d.get("commander_id", -1)
	for mid in d.get("member_ids", []):
		s.member_ids.append(mid)
	s.assignment_type = d.get("assignment_type", 0)
	s.patrol_route_id = d.get("patrol_route_id", -1)
	s.schedule = d.get("schedule", 0)
	s.current_status = d.get("current_status", 0)
	s.patrol_progress = d.get("patrol_progress", 0.0)
	s.patrol_direction = d.get("patrol_direction", 1)
	return s
