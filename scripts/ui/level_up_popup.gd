class_name LevelUpPopup
extends PanelContainer

signal skill_points_distributed(guard: GuardData)
signal distribution_deferred(guard_id: int)

var guard: GuardData
var remaining_points: int = 0
var _original_skills: Dictionary = {}
var _original_skill_points: int = 0

var _name_label: Label
var _level_label: Label
var _points_label: Label
var _skills_vbox: VBoxContainer
var _confirm_button: Button

func _init():
	# Styling
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.15, 0.95)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.8, 0.7, 0.2)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	add_theme_stylebox_override("panel", style)
	
	custom_minimum_size = Vector2(350, 400)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)
	
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 18)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_name_label)
	
	_level_label = Label.new()
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_level_label)
	
	var sep1 = HSeparator.new()
	vbox.add_child(sep1)
	
	_points_label = Label.new()
	_points_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_points_label)
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	
	_skills_vbox = VBoxContainer.new()
	_skills_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skills_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_skills_vbox)
	
	var sep2 = HSeparator.new()
	vbox.add_child(sep2)
	
	_confirm_button = Button.new()
	_confirm_button.text = "Подтвердить"
	_confirm_button.custom_minimum_size = Vector2(0, 40)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	vbox.add_child(_confirm_button)

	var defer_button := Button.new()
	defer_button.text = "Позже"
	defer_button.custom_minimum_size = Vector2(0, 36)
	defer_button.pressed.connect(_defer_distribution)
	vbox.add_child(defer_button)

func setup(g: GuardData) -> void:
	guard = g
	remaining_points = g.skill_points
	_original_skills = g.skills.duplicate(true)
	_original_skill_points = g.skill_points
	
	_name_label.text = "🎉 %s повысил уровень!" % g.guard_name
	_level_label.text = "Текущий уровень: %d" % g.level
	
	# Make sure skills dictionary exists
	if not guard.skills:
		guard.skills = {
			"swordsmanship": 0, "archery": 0, "patrolling": 0, "investigation": 0,
			"interrogation": 0, "first_aid": 0, "command": 0, "stealth": 0
		}
	
	_refresh()

func _refresh() -> void:
	_points_label.text = "Свободные очки навыков: %d" % remaining_points
	_confirm_button.disabled = remaining_points > 0
	
	for child in _skills_vbox.get_children():
		child.queue_free()
		
	for skill_name in guard.skills:
		var row = SkillRow.new()
		# Add directly to tree first, then setup
		_skills_vbox.add_child(row)
		row.setup(skill_name, guard.skills[skill_name], remaining_points > 0)
		row.upgrade_pressed.connect(_on_skill_upgrade.bind(skill_name))

func _on_skill_upgrade(skill_name: String) -> void:
	if remaining_points <= 0:
		return
	guard.skills[skill_name] += 1
	remaining_points -= 1
	_refresh()

func _on_confirm_pressed() -> void:
	guard.skill_points = remaining_points
	skill_points_distributed.emit(guard)
	queue_free()

func _defer_distribution() -> void:
	if guard:
		guard.skills = _original_skills.duplicate(true)
		guard.skill_points = _original_skill_points
		distribution_deferred.emit(guard.id)
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_defer_distribution()
		get_viewport().set_input_as_handled()
