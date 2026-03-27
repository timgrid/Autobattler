extends CanvasLayer
## Top HUD bar + event log + time controls. All UI is created dynamically.

var day_label: Label
var time_label: Label
var gold_label: Label
var reputation_label: Label
var phase_label: Label
var guard_count_label: Label
var event_log: RichTextLabel

func _ready() -> void:
	_build_ui()
	# Connect signals
	EventBus.hour_passed.connect(_on_hour_passed)
	EventBus.day_started.connect(_on_day_started)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.reputation_changed.connect(_on_reputation_changed)
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.crime_occurred.connect(_on_crime_occurred)
	EventBus.crime_detected.connect(_on_crime_detected)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	EventBus.guard_hired.connect(_on_guard_hired)
	EventBus.guard_died.connect(_on_guard_died)
	EventBus.guard_injured.connect(_on_guard_injured)
	EventBus.guard_leveled_up.connect(_on_guard_leveled_up)
	EventBus.notification_requested.connect(_on_notification)
	call_deferred("_update_all")

func _build_ui() -> void:
	# --- Top Bar ---
	var top_panel := PanelContainer.new()
	top_panel.name = "TopPanel"
	top_panel.anchor_right = 1.0
	top_panel.offset_bottom = 44
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = Color(0.1, 0.1, 0.15, 0.9)
	stylebox.corner_radius_bottom_left = 4
	stylebox.corner_radius_bottom_right = 4
	top_panel.add_theme_stylebox_override("panel", stylebox)
	add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.add_theme_constant_override("separation", 16)
	top_panel.add_child(top_bar)

	# Margin
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	top_panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	margin.add_child(hbox)

	day_label = _create_label("День 1", 18, Color(0.9, 0.85, 0.7))
	hbox.add_child(day_label)
	time_label = _create_label("🕐 06:00", 18, Color.WHITE)
	hbox.add_child(time_label)
	phase_label = _create_label("🌅 Утро", 16, Color(0.95, 0.85, 0.5))
	hbox.add_child(phase_label)

	var sep := VSeparator.new()
	hbox.add_child(sep)

	gold_label = _create_label("💰 200", 16, Color.GOLD)
	hbox.add_child(gold_label)
	reputation_label = _create_label("⭐ 50%", 16, Color(0.5, 0.8, 1.0))
	hbox.add_child(reputation_label)
	guard_count_label = _create_label("👤 0", 16, Color(0.7, 1.0, 0.7))
	hbox.add_child(guard_count_label)

	# Spacer
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	# Time control buttons
	var pause_btn := _create_button("⏸", _on_pause_button_pressed)
	hbox.add_child(pause_btn)
	var play_btn := _create_button("▶", _on_play_button_pressed)
	hbox.add_child(play_btn)
	var fast_btn := _create_button("⏩", _on_fast_button_pressed)
	hbox.add_child(fast_btn)
	var next_day_btn := _create_button("⏭ День", _on_next_day_button_pressed)
	next_day_btn.custom_minimum_size.x = 80
	hbox.add_child(next_day_btn)

	# --- Event Log (bottom-left) ---
	var log_panel := PanelContainer.new()
	log_panel.name = "EventLogPanel"
	log_panel.anchor_left = 0
	log_panel.anchor_top = 1
	log_panel.anchor_right = 0.4
	log_panel.anchor_bottom = 1
	log_panel.offset_left = 8
	log_panel.offset_top = -220
	log_panel.offset_bottom = -8
	log_panel.offset_right = 0

	var log_style := StyleBoxFlat.new()
	log_style.bg_color = Color(0.08, 0.08, 0.12, 0.85)
	log_style.corner_radius_top_left = 6
	log_style.corner_radius_top_right = 6
	log_style.corner_radius_bottom_left = 6
	log_style.corner_radius_bottom_right = 6
	log_style.content_margin_left = 8
	log_style.content_margin_right = 8
	log_style.content_margin_top = 4
	log_style.content_margin_bottom = 4
	log_panel.add_theme_stylebox_override("panel", log_style)
	add_child(log_panel)

	var log_vbox := VBoxContainer.new()
	log_panel.add_child(log_vbox)

	var log_title := Label.new()
	log_title.text = "📜 Журнал событий"
	log_title.add_theme_font_size_override("font_size", 14)
	log_title.add_theme_color_override("font_color", Color(0.8, 0.75, 0.6))
	log_vbox.add_child(log_title)

	event_log = RichTextLabel.new()
	event_log.name = "LogText"
	event_log.bbcode_enabled = true
	event_log.scroll_following = true
	event_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_log.add_theme_font_size_override("normal_font_size", 13)
	log_vbox.add_child(event_log)

func _create_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _create_button(text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(40, 30)
	btn.pressed.connect(callback)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.2, 0.2, 0.3, 0.9)
	btn_style.corner_radius_top_left = 4
	btn_style.corner_radius_top_right = 4
	btn_style.corner_radius_bottom_left = 4
	btn_style.corner_radius_bottom_right = 4
	btn.add_theme_stylebox_override("normal", btn_style)
	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color(0.3, 0.3, 0.45, 0.9)
	hover_style.corner_radius_top_left = 4
	hover_style.corner_radius_top_right = 4
	hover_style.corner_radius_bottom_left = 4
	hover_style.corner_radius_bottom_right = 4
	btn.add_theme_stylebox_override("hover", hover_style)
	return btn

func _process(_delta: float) -> void:
	if time_label:
		time_label.text = "🕐 " + TimeManager.get_time_string()

func _update_all() -> void:
	if day_label:
		day_label.text = TimeManager.get_day_string()
	if time_label:
		time_label.text = "🕐 " + TimeManager.get_time_string()
	if gold_label:
		gold_label.text = "💰 " + str(EconomyManager.gold)
	if reputation_label:
		reputation_label.text = "⭐ " + str(roundi(ReputationManager.overall_reputation)) + "%"
	if phase_label:
		phase_label.text = _get_phase_display()
	if guard_count_label:
		guard_count_label.text = "👤 " + str(GuardManager.get_guard_count())

func _get_phase_display() -> String:
	match TimeManager.current_phase:
		TimeManager.Phase.MORNING: return "🌅 Утро"
		TimeManager.Phase.DAY: return "☀️ День"
		TimeManager.Phase.EVENING: return "🌆 Вечер"
		TimeManager.Phase.NIGHT: return "🌙 Ночь"
	return ""

func _log(text: String, color: Color = Color.WHITE) -> void:
	if event_log:
		var time_str: String = "[%s] " % TimeManager.get_time_string()
		event_log.push_color(Color(0.5, 0.5, 0.5))
		event_log.add_text(time_str)
		event_log.pop()
		event_log.push_color(color)
		event_log.add_text(text)
		event_log.pop()
		event_log.newline()

# --- Signal handlers ---

func _on_hour_passed(_hour: int) -> void:
	_update_all()

func _on_day_started(day: int) -> void:
	_log("═══ День %d ═══" % day, Color.GOLD)
	_update_all()

func _on_gold_changed(new_amount: int, change: int) -> void:
	if gold_label:
		gold_label.text = "💰 " + str(new_amount)
	if change > 0:
		_log("+%d золота" % change, Color.GREEN)
	elif change < 0:
		_log("%d золота" % change, Color.ORANGE_RED)

func _on_reputation_changed(new_value: float, change: float) -> void:
	if reputation_label:
		reputation_label.text = "⭐ " + str(roundi(new_value)) + "%"

func _on_phase_changed(phase_name: String) -> void:
	_update_all()
	match phase_name:
		"night":
			_log("Наступила ночь.", Color.SLATE_BLUE)
		"morning":
			_log("Утро. Время планировать.", Color.GOLDENROD)

func _on_crime_occurred(crime: CrimeEvent) -> void:
	var type_names: Dictionary = {
		CrimeEvent.CrimeType.THEFT: "Кража",
		CrimeEvent.CrimeType.BRAWL: "Драка",
		CrimeEvent.CrimeType.ROBBERY: "Ограбление",
	}
	var type_name: String = type_names.get(crime.crime_type, "Преступление")
	var district: DistrictData = DistrictManager.get_district(crime.district_id)
	var district_name: String = district.district_name if district else "???"
	_log("🔴 %s — %s" % [type_name, district_name], Color.RED)

func _on_crime_detected(crime: CrimeEvent, squad_id: int) -> void:
	var squad: SquadData = SquadManager.get_squad(squad_id)
	var name: String = squad.squad_name if squad else "???"
	_log("🔍 '%s' обнаружил преступление!" % name, Color.YELLOW)

func _on_crime_resolved(crime: CrimeEvent, result: CombatResult) -> void:
	if result.is_success():
		_log("✅ Раскрыто! +%d💰" % crime.reward_gold, Color.GREEN)
	else:
		_log("❌ Преступники сбежали!", Color.RED)

func _on_guard_hired(guard: GuardData) -> void:
	_log("👤 Нанят: %s" % guard.guard_name, Color.CYAN)
	if guard_count_label:
		guard_count_label.text = "👤 " + str(GuardManager.get_guard_count())

func _on_guard_died(guard: GuardData) -> void:
	_log("💀 Погиб: %s" % guard.guard_name, Color.DARK_RED)

func _on_guard_injured(guard: GuardData) -> void:
	_log("🩹 Ранен: %s" % guard.guard_name, Color.ORANGE)

var _level_up_queue: Array[GuardData] = []
var _is_showing_level_up: bool = false

func _on_guard_leveled_up(guard: GuardData) -> void:
	_log("⬆️ %s → ур. %d" % [guard.guard_name, guard.level], Color.GOLD)
	_level_up_queue.append(guard)
	_check_level_up_queue()

func _check_level_up_queue() -> void:
	if _is_showing_level_up or _level_up_queue.is_empty():
		return
		
	_is_showing_level_up = true
	var guard = _level_up_queue.pop_front()
	
	var popup = LevelUpPopup.new()
	add_child(popup)
	popup.set_anchors_preset(Control.PRESET_CENTER)
	popup.setup(guard)
	
	popup.skill_points_distributed.connect(func(g):
		_is_showing_level_up = false
		call_deferred("_check_level_up_queue")
	)

func _on_notification(text: String, type: String) -> void:
	var color: Color
	match type:
		"success": color = Color.GREEN
		"warning": color = Color.YELLOW
		"danger": color = Color.RED
		_: color = Color.WHITE
	_log(text, color)

func _on_pause_button_pressed() -> void:
	TimeManager.pause_time()
	_log("⏸ Пауза", Color.GRAY)

func _on_play_button_pressed() -> void:
	TimeManager.set_speed(1.0)
	TimeManager.resume_time()
	_log("▶ x1", Color.GRAY)

func _on_fast_button_pressed() -> void:
	TimeManager.set_speed(3.0)
	TimeManager.resume_time()
	_log("⏩ x3", Color.GRAY)

func _on_next_day_button_pressed() -> void:
	GameManager.run_full_day()
	_log("⏭ Симуляция дня...", Color.GRAY)
