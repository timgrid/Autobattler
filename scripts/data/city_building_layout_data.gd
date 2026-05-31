class_name CityBuildingLayoutData
extends Resource
## Layout-facing data for a generated city building footprint or landmark.

@export var building_id: String = ""
@export var building_name: String = ""
@export var district_id: int = -1
@export var position: Vector2 = Vector2.ZERO
@export var footprint: Array[Vector2] = []
@export var icon_path: String = ""
@export var is_landmark: bool = false
@export var access_node_id: int = -1

func get_bounds() -> Rect2:
	if footprint.is_empty():
		return Rect2(position - Vector2(8, 8), Vector2(16, 16))

	var min_x := footprint[0].x
	var min_y := footprint[0].y
	var max_x := footprint[0].x
	var max_y := footprint[0].y
	for point in footprint:
		min_x = minf(min_x, point.x)
		min_y = minf(min_y, point.y)
		max_x = maxf(max_x, point.x)
		max_y = maxf(max_y, point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
