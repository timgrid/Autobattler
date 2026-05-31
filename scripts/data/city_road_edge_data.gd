class_name CityRoadEdgeData
extends Resource
## A weighted edge between two road nodes.

@export var edge_id: int = -1
@export var from_node_id: int = -1
@export var to_node_id: int = -1
@export var path_points: Array[Vector2] = []
@export var length: float = 0.0
@export var road_class: String = "street"

