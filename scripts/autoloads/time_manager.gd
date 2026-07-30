extends Node
## Manages game time: hours, days, phases, pause, and speed.

enum Phase { MORNING, DAY, EVENING, NIGHT }

var current_day: int = 1
var current_hour: int = 6  # 0-23
var current_phase: Phase = Phase.MORNING
var time_scale: float = 1.0
var is_paused: bool = true  # start paused

var _accumulated_time: float = 0.0

func _ready() -> void:
	_update_phase()

func _process(delta: float) -> void:
	if is_paused:
		return

	_accumulated_time += delta * time_scale

	if _accumulated_time >= Constants.SECONDS_PER_GAME_HOUR:
		_accumulated_time -= Constants.SECONDS_PER_GAME_HOUR
		_advance_hour()

func _advance_hour() -> void:
	current_hour += 1
	if current_hour >= Constants.HOURS_IN_DAY:
		current_hour = 0
		current_day += 1
		EventBus.day_started.emit(current_day)

	EventBus.hour_passed.emit(current_hour)
	_update_phase()

func _update_phase() -> void:
	var new_phase: Phase
	if current_hour >= Constants.NIGHT_START or current_hour < Constants.MORNING_START:
		new_phase = Phase.NIGHT
	elif current_hour >= Constants.EVENING_START:
		new_phase = Phase.EVENING
	elif current_hour >= Constants.DAY_START:
		new_phase = Phase.DAY
	else:
		new_phase = Phase.MORNING

	if new_phase != current_phase:
		current_phase = new_phase
		EventBus.phase_changed.emit(get_phase_name())

func get_phase_name() -> String:
	return Phase.keys()[current_phase].to_lower()

func get_time_string() -> String:
	return "%02d:00" % current_hour

func get_day_string() -> String:
	return "День %d" % current_day

# --- Controls ---
func pause_time() -> void:
	is_paused = true

func resume_time() -> void:
	is_paused = false

func set_speed(multiplier: float) -> void:
	time_scale = clampf(multiplier, 0.5, 5.0)

func skip_to_next_phase() -> void:
	## Advance time to the start of the next phase.
	var target_hour: int
	match current_phase:
		Phase.MORNING: target_hour = Constants.DAY_START
		Phase.DAY: target_hour = Constants.EVENING_START
		Phase.EVENING: target_hour = Constants.NIGHT_START
		Phase.NIGHT: target_hour = Constants.MORNING_START

	while current_hour != target_hour:
		_advance_hour()

func advance_full_day() -> void:
	## Skip to the next morning. Used for "Next Day" button in MVP.
	if CombatManager.has_pending_mandatory():
		return
	var target_day: int = current_day + 1
	while current_day < target_day or current_hour != Constants.MORNING_START:
		_advance_hour()
		if CombatManager.has_pending_mandatory():
			break
		# Safety limit
		if current_day > target_day + 1:
			break
