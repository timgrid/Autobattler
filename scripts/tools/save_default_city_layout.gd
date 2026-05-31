extends Node
## Headless helper that writes the canonical default city layout resource.

func _ready() -> void:
	var generator := CityLayoutGenerator.new()
	var layout = generator.generate(CityLayoutRepository.DEFAULT_SEED, {})
	var save_error := CityLayoutRepository.save_layout(layout)
	if save_error != OK:
		push_error("Failed to save canonical city layout: %s" % error_string(save_error))
		get_tree().quit(1)
		return

	print("[CityLayoutSave] Saved canonical layout to %s" % CityLayoutRepository.DEFAULT_LAYOUT_PATH)
	get_tree().quit()
