class_name UIFlowCoordinator
extends Node
## Local presentation flow. It never owns campaign state.

signal mode_changed(mode: Mode)

enum Mode { MAP, MANAGEMENT, ROUTE_EDIT }

var mode: Mode = Mode.MAP
var _blockers: Array[StringName] = []
var _passive_blockers: Array[StringName] = []
var _paused_before_blocker: bool = true
var _speed_before_blocker: float = 1.0

func set_mode(next_mode: Mode) -> void:
	if mode == next_mode:
		return
	mode = next_mode
	mode_changed.emit(mode)

func push_blocker(token: StringName) -> void:
	if token in _blockers:
		return
	if _blockers.is_empty():
		_paused_before_blocker = TimeManager.is_paused
		_speed_before_blocker = TimeManager.time_scale
		TimeManager.pause_time()
	_blockers.append(token)

func pop_blocker(token: StringName) -> void:
	_blockers.erase(token)
	if not _blockers.is_empty():
		return
	if not _paused_before_blocker:
		TimeManager.set_speed(_speed_before_blocker)
		TimeManager.resume_time()

func push_passive_blocker(token: StringName) -> void:
	## Passive blockers participate in UI ordering without taking ownership of time.
	if token not in _passive_blockers:
		_passive_blockers.append(token)

func pop_passive_blocker(token: StringName) -> void:
	_passive_blockers.erase(token)

func reset_to_map_after_load() -> void:
	_blockers.clear()
	_passive_blockers.clear()
	_paused_before_blocker = true
	_speed_before_blocker = 1.0
	set_mode(Mode.MAP)

func has_blocker() -> bool:
	return not _blockers.is_empty() or not _passive_blockers.is_empty()
