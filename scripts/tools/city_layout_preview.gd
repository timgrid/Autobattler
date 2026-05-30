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
	var margin := 20.0
	var drawable := size - Vector2.ONE * margin * 2.0
	var scale := minf(drawable.x / layout.city_size.x, drawable.y / layout.city_size.y)
	scale = maxf(scale, 0.1)
	var scaled_size := layout.city_size * scale
	var offset := (size - scaled_size) / 2.0
	return {"offset": offset, "scale": scale}

func _get_color(district_type: DistrictData.DistrictType, alpha: float) -> Color:
	var color: Color = DISTRICT_COLORS.get(district_type, Color(0.5, 0.5, 0.5))
	color.a = alpha
	return color
