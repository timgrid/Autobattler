class_name CityLayoutAnnotationState
extends RefCounted
## Transient layout-linked annotations used by runtime and editor overlays.

var highlighted_district_ids: Array[int] = []
var highlighted_landmark_keys: Array[String] = []
var highlighted_node_ids: Array[int] = []
var district_notes: Dictionary = {}
var landmark_notes: Dictionary = {}

func clear() -> void:
	highlighted_district_ids.clear()
	highlighted_landmark_keys.clear()
	highlighted_node_ids.clear()
	district_notes.clear()
	landmark_notes.clear()

func mark_district(district_id: int, note: String = "") -> void:
	if district_id < 0:
		return
	if district_id not in highlighted_district_ids:
		highlighted_district_ids.append(district_id)
	if note != "":
		district_notes[district_id] = note

func mark_landmark(landmark_key: String, note: String = "") -> void:
	if landmark_key == "":
		return
	if landmark_key not in highlighted_landmark_keys:
		highlighted_landmark_keys.append(landmark_key)
	if note != "":
		landmark_notes[landmark_key] = note

func set_probe_nodes(node_ids: Array[int]) -> void:
	highlighted_node_ids = node_ids.duplicate()
