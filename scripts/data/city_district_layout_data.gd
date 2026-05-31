class_name CityDistrictLayoutData
extends Resource
## Generated geometry and gameplay-facing metadata for a city district.

@export var district_id: int = -1
@export var district_name: String = ""
@export var district_type: DistrictData.DistrictType = DistrictData.DistrictType.RESIDENTIAL
@export var is_core: bool = true
@export var parent_core_id: int = -1
@export var base_crime_rate: float = 0.3
@export var current_crime_rate: float = 0.3
@export var population: int = 500
@export var wealth_level: int = 3
@export var center_position: Vector2 = Vector2.ZERO
@export var boundary_points: Array[Vector2] = []
@export var entry_node_ids: Array[int] = []
@export var primary_entry_node_ids: Array[int] = []
@export var secondary_entry_node_ids: Array[int] = []
@export var patrol_node_ids: Array[int] = []
@export var patrol_hotspot_node_ids: Array[int] = []
@export var waypoints: Array[Vector2] = []

func get_bounds() -> Rect2:
	if boundary_points.is_empty():
		return Rect2(center_position - Vector2(100, 100), Vector2(200, 200))

	var min_x := boundary_points[0].x
	var min_y := boundary_points[0].y
	var max_x := boundary_points[0].x
	var max_y := boundary_points[0].y
	for point in boundary_points:
		min_x = minf(min_x, point.x)
		min_y = minf(min_y, point.y)
		max_x = maxf(max_x, point.x)
		max_y = maxf(max_y, point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
