@tool
extends Control
## Lightweight editor preview for generated city layouts.

const DISTRICT_COLORS := {
	DistrictData.DistrictType.RESIDENTIAL: Color("6b8f71"),
	DistrictData.DistrictType.COMMERCIAL: Color("9d7f4f"),
	DistrictData.DistrictType.SLUMS: Color("6c5b5b"),
	DistrictData.DistrictType.PORT: Color("4d728c"),
	DistrictData.DistrictType.TEMPLE: Color("7d6998"),
	DistrictData.DistrictType.PALACE: Color("9a8c5b"),
}
const DEBUG_PRIMARY_COLOR := Color(0.35, 0.86, 1.0, 0.96)
const DEBUG_SECONDARY_COLOR := Color(0.42, 0.62, 1.0, 0.92)
const DEBUG_HOTSPOT_COLOR := Color(1.0, 0.78, 0.28, 0.96)
const DEBUG_PROBE_COLOR := Color(0.94, 0.46, 1.0, 0.96)

@export var show_debug_overlay: bool = true

var layout = null:
	set(value):
		layout = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.06, 0.08))
	if layout == null:
		return

	var transform_data := _get_transform_data()
	var offset: Vector2 = transform_data.offset
	var scale: float = transform_data.scale

	for district_layout in layout.secondary_district_layouts:
		_draw_polygon_outline(district_layout.boundary_points, _get_color(district_layout.district_type, 0.12), _get_color(district_layout.district_type, 0.28), offset, scale, 1.0)
	for periphery_layout in layout.periphery_layouts:
		_draw_polygon_outline(periphery_layout.boundary_points, _get_color(periphery_layout.district_type, 0.08), _get_color(periphery_layout.district_type, 0.18), offset, scale, 1.0)

	for district_layout in layout.district_layouts:
		_draw_polygon_outline(district_layout.boundary_points, _get_color(district_layout.district_type, 0.68), _get_color(district_layout.district_type, 1.0), offset, scale, 2.0)

	for road_path in layout.road_paths:
		if road_path.size() < 2:
			continue
		var points := PackedVector2Array()
		for point in road_path:
			points.append(offset + point * scale)
		draw_polyline(points, Color(0.76, 0.72, 0.62), 3.0, true)

	for building_layout in layout.building_layouts:
		var color := Color(0.82, 0.76, 0.56) if building_layout.is_landmark else Color(0.18, 0.17, 0.15, 0.72)
		_draw_polygon(building_layout.footprint, color, offset, scale)

	if show_debug_overlay:
		_draw_debug_overlay(offset, scale)

func _draw_polygon_outline(points: Array[Vector2], fill_color: Color, line_color: Color, offset: Vector2, scale: float, line_width: float) -> void:
	if points.size() < 3:
		return
	_draw_polygon(points, fill_color, offset, scale)
	var line_points := PackedVector2Array()
	for point in points:
		line_points.append(offset + point * scale)
	line_points.append(offset + points[0] * scale)
	draw_polyline(line_points, line_color, line_width, true)

func _draw_polygon(points: Array[Vector2], fill_color: Color, offset: Vector2, scale: float) -> void:
	if points.size() < 3:
		return
	var polygon := PackedVector2Array()
	for point in points:
		polygon.append(offset + point * scale)
	draw_colored_polygon(polygon, fill_color)

func _get_transform_data() -> Dictionary:
	var margin: float = 20.0
	var drawable: Vector2 = size - Vector2.ONE * margin * 2.0
	var scale: float = minf(drawable.x / layout.city_size.x, drawable.y / layout.city_size.y)
	scale = maxf(scale, 0.1)
	var scaled_size: Vector2 = layout.city_size * scale
	var offset: Vector2 = (size - scaled_size) / 2.0
	return {"offset": offset, "scale": scale}

func _get_color(district_type: DistrictData.DistrictType, alpha: float) -> Color:
	var color: Color = DISTRICT_COLORS.get(district_type, Color(0.5, 0.5, 0.5))
	color.a = alpha
	return color

func _draw_debug_overlay(offset: Vector2, scale: float) -> void:
	for district_layout in layout.district_layouts:
		for node_id in district_layout.primary_entry_node_ids:
			_draw_debug_marker(layout.get_road_node_position(node_id), DEBUG_PRIMARY_COLOR, offset, scale)
		for node_id in district_layout.secondary_entry_node_ids:
			_draw_debug_marker(layout.get_road_node_position(node_id), DEBUG_SECONDARY_COLOR, offset, scale)
		for node_id in district_layout.patrol_hotspot_node_ids:
			_draw_debug_marker(layout.get_road_node_position(node_id), DEBUG_HOTSPOT_COLOR, offset, scale)
		for node_id in _get_probe_nodes(district_layout):
			_draw_debug_marker(layout.get_road_node_position(node_id), DEBUG_PROBE_COLOR, offset, scale)

func _draw_debug_marker(position: Vector2, color: Color, offset: Vector2, scale: float) -> void:
	var center := offset + position * scale
	draw_circle(center, 4.0, color)
	draw_arc(center, 4.8, 0.0, TAU, 12, Color(0.05, 0.05, 0.06, 0.95), 1.0, true)

func _get_probe_nodes(district_layout) -> Array[int]:
	var result: Array[int] = []
	for node_id in district_layout.patrol_node_ids:
		if node_id in district_layout.primary_entry_node_ids:
			continue
		if node_id in district_layout.patrol_hotspot_node_ids:
			continue
		var road_node = layout.get_road_node(node_id)
		if road_node == null:
			continue
		for road_edge in layout.get_road_edges_for_node(node_id):
			if road_edge.road_class == "alley":
				result.append(node_id)
				break
	return result
