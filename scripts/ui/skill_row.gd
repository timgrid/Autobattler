class_name SkillRow
extends HBoxContainer

signal upgrade_pressed()

var _skill_name: String
var _level: int
var _can_upgrade: bool

var _name_label: Label
var _progress_bar: ProgressBar
var _level_label: Label
var _upgrade_button: Button

var _skill_translations = {
	"swordsmanship": "Мечник",
	"archery": "Стрельба",
	"patrolling": "Патруль",
	"investigation": "Расслед.",
	"interrogation": "Допрос",
	"first_aid": "Медицина",
	"command": "Командир",
	"stealth": "Скрытность"
}

func _init():
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	_name_label = Label.new()
	_name_label.custom_minimum_size = Vector2(100, 0)
	add_child(_name_label)
	
	_progress_bar = ProgressBar.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_bar.custom_minimum_size = Vector2(0, 14)
	_progress_bar.max_value = 10
	_progress_bar.step = 1
	_progress_bar.show_percentage = false
	add_child(_progress_bar)
	
	_level_label = Label.new()
	_level_label.custom_minimum_size = Vector2(30, 0)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_level_label)
	
	_upgrade_button = Button.new()
	_upgrade_button.text = "+"
	_upgrade_button.custom_minimum_size = Vector2(30, 0)
	_upgrade_button.pressed.connect(func(): upgrade_pressed.emit())
	add_child(_upgrade_button)

func setup(skill_id: String, level: int, can_upgrade: bool) -> void:
	_skill_name = skill_id
	_level = level
	_can_upgrade = can_upgrade
	
	_name_label.text = _skill_translations.get(skill_id, skill_id)
	_progress_bar.value = level
	_level_label.text = str(level)
	_upgrade_button.disabled = not can_upgrade or level >= 10
