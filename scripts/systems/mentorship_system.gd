extends Node
## Manages mentor-student relationships. Veterans train newcomers.

const MENTORSHIP_DURATION: int = 5  # days
const MIN_MENTOR_LEVEL: int = 4
const MAX_STUDENT_LEVEL: int = 2
const XP_BONUS: float = 0.5  # +50% XP for students

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func assign_mentor(mentor_id: int, student_id: int) -> bool:
	var mentor := GuardManager.get_guard(mentor_id)
	var student := GuardManager.get_guard(student_id)
	if not mentor or not student:
		return false
	if mentor.level < MIN_MENTOR_LEVEL:
		EventBus.notification_requested.emit("❌ Наставник должен быть не ниже %d уровня" % MIN_MENTOR_LEVEL, "warning")
		return false
	if student.level > MAX_STUDENT_LEVEL:
		EventBus.notification_requested.emit("❌ Ученик должен быть не выше %d уровня" % MAX_STUDENT_LEVEL, "warning")
		return false
	if student.mentor_id >= 0:
		EventBus.notification_requested.emit("❌ %s уже обучается" % student.guard_name, "warning")
		return false
	# Check same squad
	if mentor.squad_id < 0 or mentor.squad_id != student.squad_id:
		EventBus.notification_requested.emit("❌ Наставник и ученик должны быть в одном отряде", "warning")
		return false

	student.mentor_id = mentor_id
	student.mentorship_days = MENTORSHIP_DURATION
	EventBus.notification_requested.emit(
		"📖 %s стал наставником для %s (5 дней)" % [mentor.guard_name, student.guard_name], "success"
	)
	return true

func cancel_mentorship(student_id: int) -> void:
	var student := GuardManager.get_guard(student_id)
	if student:
		student.mentor_id = -1
		student.mentorship_days = 0

func get_active_mentorships() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for guard in GuardManager.get_all_guards():
		if guard.mentor_id >= 0 and guard.mentorship_days > 0:
			var mentor := GuardManager.get_guard(guard.mentor_id)
			result.append({
				"mentor_id": guard.mentor_id,
				"mentor_name": mentor.guard_name if mentor else "?",
				"student_id": guard.id,
				"student_name": guard.guard_name,
				"days_left": guard.mentorship_days,
			})
	return result

func is_being_mentored(guard_id: int) -> bool:
	var guard := GuardManager.get_guard(guard_id)
	return guard != null and guard.mentor_id >= 0 and guard.mentorship_days > 0

func get_xp_multiplier(guard_id: int) -> float:
	if is_being_mentored(guard_id):
		return 1.0 + XP_BONUS
	return 1.0

func _on_day_started(_day: int) -> void:
	for guard in GuardManager.get_all_guards():
		if guard.mentor_id < 0 or guard.mentorship_days <= 0:
			continue
		guard.mentorship_days -= 1
		# Grant bonus XP from training
		guard.add_xp(10)  # Passive daily XP from mentorship
		if guard.mentorship_days <= 0:
			var mentor := GuardManager.get_guard(guard.mentor_id)
			EventBus.notification_requested.emit(
				"🎓 %s завершил обучение у %s!" % [guard.guard_name, mentor.guard_name if mentor else "?"], "success"
			)
			guard.mentor_id = -1
