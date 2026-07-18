class_name CityRoadNodeData
extends Resource
## A navigable node on the generated city road graph.

enum IntersectionKind {
	NONE,
	END,
	STRAIGHT,
	BEND,
	T_JUNCTION,
	CROSSROAD,
	MULTIWAY,
}

@export var node_id: int = -1
@export var position: Vector2 = Vector2.ZERO
@export var connected_edge_ids: Array[int] = []
@export var road_class: String = "street"
@export var intersection_kind: IntersectionKind = IntersectionKind.NONE
