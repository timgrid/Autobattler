class_name CityLayoutData
extends Resource
## Canonical generated city layout used by runtime map/gameplay systems.

@export var generator_version: int = 1
@export var seed: int = 0
@export var preset_id: String = "compact_port_city"
@export var city_size: Vector2 = Vector2(960, 720)
@export var road_paths: Array[PackedVector2Array] = []
@export var road_nodes: Array = []
@export var road_edges: Array = []
@export var district_layouts: Array = []
@export var secondary_district_layouts: Array = []
@export var periphery_layouts: Array = []
@export var building_layouts: Array = []

func get_core_district_layouts() -> Array:
	var result: Array = []
	for district_layout in district_layouts:
		if district_layout and district_layout.is_core:
			result.append(district_layout)
	return result

func get_district_layout_by_id(district_id: int):
	for district_layout in district_layouts:
		if district_layout and district_layout.district_id == district_id:
			return district_layout
	return null

func get_road_node(node_id: int):
	for road_node in road_nodes:
		if road_node and road_node.node_id == node_id:
			return road_node
	return null

func get_road_edge(edge_id: int):
	for road_edge in road_edges:
		if road_edge and road_edge.edge_id == edge_id:
			return road_edge
	return null

func get_road_edges_for_node(node_id: int) -> Array:
	var result: Array = []
	var road_node = get_road_node(node_id)
	if road_node == null:
		return result
	for edge_id in road_node.connected_edge_ids:
		var road_edge = get_road_edge(edge_id)
		if road_edge:
			result.append(road_edge)
	return result

func get_road_node_position(node_id: int) -> Vector2:
	var road_node = get_road_node(node_id)
	if road_node == null:
		return Vector2.ZERO
	return road_node.position

func get_buildings_for_district(district_id: int) -> Array:
	var result: Array = []
	for building_layout in building_layouts:
		if building_layout and building_layout.district_id == district_id:
			result.append(building_layout)
	return result
