extends Node
## Manages saving and loading game state to JSON files.

const SAVE_DIR = "user://saves/"
const SAVE_VERSION = "1.0"
const AUTO_SAVE_SLOT = 99
const AUTO_SAVE_INTERVAL = 3  # Auto-save every N days

func _ready() -> void:
	# Ensure save directory exists
	DirAccess.make_dir_recursive_absolute(SAVE_DIR.replace("user://", OS.get_user_data_dir() + "/"))

func save_game(slot: int = 0) -> bool:
	var data := {
		"version": SAVE_VERSION,
		"save_date": Time.get_datetime_string_from_system(),
		"game_state": {
			"current_day": TimeManager.current_day,
			"current_hour": TimeManager.current_hour,
			"total_crimes_resolved": GameManager.total_crimes_resolved,
			"total_guards_lost": GameManager.total_guards_lost,
			"reputation": ReputationManager.overall_reputation,
		},
		"guards": GuardManager.serialize_all(),
		"squads": SquadManager.serialize_all(),
		"routes": RouteManager.serialize_all(),
		"districts": DistrictManager.serialize_all(),
		"crimes": CrimeManager.serialize_all(),
		"investigations": InvestigationManager.serialize_all(),
		"gangs": GangManager.serialize_all(),
		"events": EventManager.serialize_all(),
		"economy": EconomyManager.serialize_all(),
		"stats": StatsTracker.serialize_all(),
		"factions": FactionManager.serialize_all(),
		"buildings": BuildingManager.serialize_all(),
		"stories": StoryManager.serialize_all(),
	}

	var json_string := JSON.stringify(data, "\t")
	var path := _get_save_path(slot)

	var dir := DirAccess.open("user://")
	if dir and not dir.dir_exists("saves"):
		dir.make_dir("saves")

	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("[SaveManager] ERROR: Can't write to %s" % path)
		return false
	file.store_string(json_string)
	file.close()
	
	var slot_name := "Автосэйв" if slot == AUTO_SAVE_SLOT else "Слот %d" % (slot + 1)
	EventBus.notification_requested.emit("💾 Игра сохранена (%s)" % slot_name, "success")
	print("[SaveManager] Saved to slot %d (day %d)" % [slot, TimeManager.current_day])
	return true

func load_game(slot: int = 0) -> bool:
	var path := _get_save_path(slot)
	if not FileAccess.file_exists(path):
		EventBus.notification_requested.emit("❌ Сохранение не найдено", "warning")
		return false

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var json_string := file.get_as_text()
	file.close()

	var json := JSON.new()
	var err := json.parse(json_string)
	if err != OK:
		print("[SaveManager] ERROR: JSON parse failed: %s" % json.get_error_message())
		return false

	var data: Dictionary = json.data

	# Game state
	var gs: Dictionary = data.get("game_state", {})
	TimeManager.current_day = gs.get("current_day", 1)
	TimeManager.current_hour = gs.get("current_hour", 0)
	TimeManager.pause_time()
	GameManager.total_crimes_resolved = gs.get("total_crimes_resolved", 0)
	GameManager.total_guards_lost = gs.get("total_guards_lost", 0)
	GameManager.state = GameManager.GameState.PLANNING
	ReputationManager.overall_reputation = gs.get("reputation", 50.0)

	# All managers
	GuardManager.deserialize_all(data.get("guards", []))
	SquadManager.deserialize_all(data.get("squads", []))
	RouteManager.deserialize_all(data.get("routes", []))
	DistrictManager.deserialize_all(data.get("districts", []))
	CrimeManager.deserialize_all(data.get("crimes", []))
	InvestigationManager.deserialize_all(data.get("investigations", {}))
	GangManager.deserialize_all(data.get("gangs", []))
	EventManager.deserialize_all(data.get("events", []))
	EconomyManager.deserialize_all(data.get("economy", {}))
	StatsTracker.deserialize_all(data.get("stats", {}))
	FactionManager.deserialize_all(data.get("factions", []))
	BuildingManager.deserialize_all(data.get("buildings", []))
	StoryManager.deserialize_all(data.get("stories", {}))

	EventBus.notification_requested.emit("📂 Игра загружена (день %d)" % TimeManager.current_day, "success")
	print("[SaveManager] Loaded slot %d (day %d)" % [slot, TimeManager.current_day])
	return true

func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(_get_save_path(slot))

func delete_save(slot: int = 0) -> void:
	var path := _get_save_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func get_save_info(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var file := FileAccess.open(_get_save_path(slot), FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	json.parse(file.get_as_text())
	file.close()
	var data: Dictionary = json.data if json.data is Dictionary else {}
	var gs = data.get("game_state", {})
	return {
		"slot": slot,
		"date": data.get("save_date", "?"),
		"day": gs.get("current_day", 0),
		"gold": data.get("economy", {}).get("gold", 0),
		"guards": data.get("guards", []).size(),
		"reputation": gs.get("reputation", 50),
	}

func auto_save() -> void:
	if TimeManager.current_day % AUTO_SAVE_INTERVAL == 0:
		save_game(AUTO_SAVE_SLOT)

func _get_save_path(slot: int) -> String:
	return SAVE_DIR + "save_%d.json" % slot
