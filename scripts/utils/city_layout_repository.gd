class_name CityLayoutRepository
extends RefCounted
## Loads and stores canonical procedural city layouts.

const CityLayoutGeneratorScript := preload("res://scripts/systems/city_layout_generator.gd")

const DEFAULT_LAYOUT_PATH := "res://generated/city_layouts/default_city_layout.tres"
const DEFAULT_SEED := 642531

static func load_or_create_default():
	if ResourceLoader.exists(DEFAULT_LAYOUT_PATH):
		var layout = load(DEFAULT_LAYOUT_PATH)
		if layout != null:
			return layout

	var generator = CityLayoutGeneratorScript.new()
	return generator.generate(DEFAULT_SEED, {})

static func save_layout(layout, path: String = DEFAULT_LAYOUT_PATH) -> Error:
	var dir_path := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
		var make_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
		if make_error != OK:
			return make_error
	return ResourceSaver.save(layout, path)
