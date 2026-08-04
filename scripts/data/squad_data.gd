class_name SquadData
extends Resource
## Data for a squad of guards.

enum AssignmentType { IDLE, PATROL, GUARD_POST, INVESTIGATE, AMBUSH, RAID }
enum SquadStatus { IDLE, EN_ROUTE, ON_DUTY, IN_COMBAT, RETURNING }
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
@export var current_node_id: int = -1
@export var current_world_position: Vector2 = Vector2.ZERO
@export var travel_node_ids: Array[int] = []
@export var travel_path_positions: Array[Vector2] = []
@export var travel_progress: float = 0.0
@export var target_investigation_id: int = -1
@export var target_crime_id: int = -1
@export var resume_patrol_after_response: bool = false
@export var combat_tactic: int = 1
@export var combat_force_policy: int = 1
@export var combat_placements: Dictionary = {}

func get_size() -> int:
	return member_ids.size()

func is_full() -> bool:
	return member_ids.size() >= Constants.MAX_SQUAD_SIZE

func can_deploy() -> bool:
	return member_ids.size() >= Constants.MIN_SQUAD_SIZE and current_status == SquadStatus.IDLE

func get_travel_position() -> Vector2:
	if travel_path_positions.is_empty():
		return current_world_position
	if travel_path_positions.size() == 1:
		return travel_path_positions[0]

	var total_distance := _get_polyline_distance(travel_path_positions)
	if total_distance <= 0.0:
		return travel_path_positions[0]

	var target_distance := clampf(travel_progress, 0.0, 1.0) * total_distance
	var distance_so_far := 0.0
	for index in range(travel_path_positions.size() - 1):
		var segment_start: Vector2 = travel_path_positions[index]
		var segment_end: Vector2 = travel_path_positions[index + 1]
		var segment_length := segment_start.distance_to(segment_end)
		if distance_so_far + segment_length >= target_distance:
			var local_progress := 0.0
			if segment_length > 0.0:
				local_progress = (target_distance - distance_so_far) / segment_length
			return segment_start.lerp(segment_end, local_progress)
		distance_so_far += segment_length

	return travel_path_positions[-1]

func get_travel_total_distance() -> float:
	return _get_polyline_distance(travel_path_positions)

func to_dict() -> Dictionary:
	return {
		"id": id, "squad_name": squad_name, "commander_id": commander_id,
		"member_ids": member_ids.duplicate(), "assignment_type": assignment_type,
		"patrol_route_id": patrol_route_id, "schedule": schedule,
		"current_status": current_status, "patrol_progress": patrol_progress,
		"patrol_direction": patrol_direction, "current_node_id": current_node_id,
		"current_world_position_x": current_world_position.x,
		"current_world_position_y": current_world_position.y,
		"travel_node_ids": travel_node_ids.duplicate(),
		"travel_progress": travel_progress,
		"target_investigation_id": target_investigation_id,
		"target_crime_id": target_crime_id,
		"resume_patrol_after_response": resume_patrol_after_response,
		"combat_tactic": combat_tactic,
		"combat_force_policy": combat_force_policy,
		"combat_placements": combat_placements.duplicate(true),
		"travel_path_positions": _serialize_positions(travel_path_positions),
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
	s.current_node_id = d.get("current_node_id", -1)
	s.current_world_position = Vector2(
		d.get("current_world_position_x", 0.0),
		d.get("current_world_position_y", 0.0)
	)
	for node_id in d.get("travel_node_ids", []):
		s.travel_node_ids.append(int(node_id))
	s.travel_progress = d.get("travel_progress", 0.0)
	s.target_investigation_id = d.get("target_investigation_id", -1)
	s.target_crime_id = d.get("target_crime_id", -1)
	s.resume_patrol_after_response = d.get("resume_patrol_after_response", false)
	s.combat_tactic = clampi(int(d.get("combat_tactic", 1)), 0, 3)
	s.combat_force_policy = clampi(int(d.get("combat_force_policy", 1)), 0, 2)
	var saved_placements = d.get("combat_placements", {})
	if saved_placements is Dictionary:
		s.combat_placements = saved_placements.duplicate(true)
	s.travel_path_positions = _deserialize_positions(d.get("travel_path_positions", []))
	return s

static func _serialize_positions(positions: Array[Vector2]) -> Array[Dictionary]:
	var serialized: Array[Dictionary] = []
	for position in positions:
		serialized.append({"x": position.x, "y": position.y})
	return serialized

static func _deserialize_positions(serialized_positions: Array) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for entry in serialized_positions:
		if entry is Dictionary:
			positions.append(Vector2(entry.get("x", 0.0), entry.get("y", 0.0)))
	return positions

func _get_polyline_distance(points: Array[Vector2]) -> float:
	if points.size() < 2:
		return 0.0

	var total_distance := 0.0
	for index in range(points.size() - 1):
		total_distance += points[index].distance_to(points[index + 1])
	return total_distance
