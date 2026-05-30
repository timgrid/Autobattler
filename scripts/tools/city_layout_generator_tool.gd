@tool
extends Control
## Editor tool for previewing, regenerating, and saving procedural city layouts.

const CityLayoutGeneratorScript := preload("res://scripts/systems/city_layout_generator.gd")
const CityLayoutRepositoryScript := preload("res://scripts/utils/city_layout_repository.gd")

@onready var seed_input: SpinBox = %SeedInput
@onready var width_input: SpinBox = %WidthInput
@onready var height_input: SpinBox = %HeightInput
@onready var density_input: SpinBox = %DensityInput
@onready var road_clearance_input: SpinBox = %RoadClearanceInput
@onready var regenerate_button: Button = %RegenerateButton
@onready var accept_button: Button = %AcceptButton
@onready var status_label: Label = %StatusLabel
@onready var preview: Node = %Preview

var _generator = CityLayoutGeneratorScript.new()
var _current_layout = null

func _ready() -> void:
	regenerate_button.pressed.connect(_on_regenerate_pressed)
	accept_button.pressed.connect(_on_accept_pressed)
	_load_initial_layout()

func _load_initial_layout() -> void:
	var layout = CityLayoutRepositoryScript.load_or_create_default()
	seed_input.value = layout.seed if layout else CityLayoutRepositoryScript.DEFAULT_SEED
	width_input.value = layout.city_size.x if layout else 960
	height_input.value = layout.city_size.y if layout else 720
	density_input.value = 1.0
	road_clearance_input.value = 24.0
	_set_layout(layout)
	_set_status("Loaded canonical layout preview")

func _on_regenerate_pressed() -> void:
	var seed := int(seed_input.value)
	var layout = _generator.generate(seed, {
		"city_size": Vector2(width_input.value, height_input.value),
		"building_density": density_input.value,
		"road_clearance": road_clearance_input.value,
	})
	_set_layout(layout)
	_set_status("Generated preview from seed %d" % seed)

func _on_accept_pressed() -> void:
	if _current_layout == null:
		return
	var save_error := CityLayoutRepositoryScript.save_layout(_current_layout)
	if save_error == OK:
		_set_status("Saved canonical layout to %s" % CityLayoutRepositoryScript.DEFAULT_LAYOUT_PATH)
	else:
		_set_status("Failed to save layout: %s" % error_string(save_error), true)

func _set_layout(layout) -> void:
	_current_layout = layout
	if preview:
		preview.set("layout", layout)

func _set_status(message: String, is_error: bool = false) -> void:
	status_label.text = message
	status_label.modulate = Color(0.92, 0.45, 0.45) if is_error else Color(0.82, 0.88, 0.76)
