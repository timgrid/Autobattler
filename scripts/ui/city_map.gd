extends Node2D
## Renders the procedural city layout, routes, active incidents, and hover highlights.

signal entity_selected(kind: StringName, entity_id: Variant)
signal selection_cleared

const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")
const CityRoadNodeDataScript := preload("res://scripts/data/city_road_node_data.gd")

const DISTRICT_COLORS := {
	DistrictData.DistrictType.RESIDENTIAL: Color("6b8f71"),
	DistrictData.DistrictType.COMMERCIAL: Color("9d7f4f"),
	DistrictData.DistrictType.SLUMS: Color("6c5b5b"),
	DistrictData.DistrictType.PORT: Color("4d728c"),
	DistrictData.DistrictType.TEMPLE: Color("7d6998"),
	DistrictData.DistrictType.PALACE: Color("9a8c5b"),
}

const GENERIC_BUILDING_COLOR := Color(0.18, 0.16, 0.14, 0.72)
const RUIN_BUILDING_COLOR := Color(0.42, 0.34, 0.28, 0.62)
const LANDMARK_BUILDING_COLOR := Color(0.83, 0.77, 0.57, 0.92)
const ROAD_SHADOW_COLOR := Color(0.07, 0.06, 0.05, 0.65)
const WAYPOINT_MARKER_PATH := "res://assets/sprites/map/waypoint_marker.svg"
const CRIME_MARKER_PATH := "res://assets/sprites/map/crime_marker.svg"
const LANDMARK_ICON_FIT_RATIO := 1.15
const LANDMARK_ICON_HOVER_MULT := 1.10
const BASE_DISTRICT_ALPHA := 0.62
const HOVER_DISTRICT_ALPHA := 0.82
const BASE_LANDMARK_SCALE := 1.35
const HOVER_LANDMARK_SCALE := 1.5
const DETAIL_LABEL_ZOOM := 0.95
const SQUAD_MARKER_SCALE := 1.2
const INCIDENT_MARKER_SCALE := 1.2
const INVESTIGATION_MARKER_SCALE := 1.3
const DEBUG_PRIMARY_COLOR := Color(0.35, 0.86, 1.0, 0.96)
const DEBUG_SECONDARY_COLOR := Color(0.42, 0.62, 1.0, 0.92)
const DEBUG_HOTSPOT_COLOR := Color(1.0, 0.78, 0.28, 0.96)
const DEBUG_PROBE_COLOR := Color(0.94, 0.46, 1.0, 0.96)
const DEBUG_INTERSECTION_COLOR := Color(0.40, 1.0, 0.58, 0.96)

@onready var districts_node: Node2D = $Districts
@onready var buildings_node: Node2D = $Buildings
@onready var route_editor: Node = get_node_or_null("RouteEditor")

@export var debug_overlay_enabled: bool = false

var _tooltip: Node = null
var _district_shapes: Dictionary = {}
var _district_labels: Dictionary = {}
var _district_danger_labels: Dictionary = {}
var _route_lines: Array[Line2D] = []
var _squad_markers: Dictionary = {}
var _crime_markers_map: Dictionary = {}
var _inv_markers_map: Dictionary = {}
var _landmark_layouts: Array = []
var _landmark_nodes: Dictionary = {}
var _hovered_district_id: int = -1
var _hovered_landmark_key: String = ""
var _hovered_squad_id: int = -1
var _selected_kind: StringName = &""
var _selected_id: Variant = -1
var _detail_labels_visible: bool = true
var _layer_visibility := {
	&"crimes": true,
	&"investigations": true,
	&"squads": true,
	&"routes": true,
	&"labels": true,
}

var _roads_node: Node2D = null
var _water_node: Node2D = null
var _focal_space_node: Node2D = null
var _enclosure_node: Node2D = null
var _annotation_node: Node2D = null
var _secondary_districts_node: Node2D = null
var _periphery_districts_node: Node2D = null
var _district_overlay_node: Node2D = null
var _generic_buildings_node: Node2D = null
var _landmarks_node: Node2D = null
var _debug_overlay_node: Node2D = null

func _ready() -> void:
	_ensure_generated_nodes()
	refresh_from_game_state()
	EventBus.squad_dispatched.connect(_on_squad_changed)
	EventBus.squad_returned.connect(_on_squad_changed)
	EventBus.crime_occurred.connect(_on_crime_occurred)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	InvestigationManager.investigation_opened.connect(_on_investigation_opened)
	InvestigationManager.investigation_resolved.connect(_on_investigation_resolved)
	EventBus.game_loaded.connect(_on_game_loaded)
	call_deferred("_find_tooltip")

func _ensure_generated_nodes() -> void:
	_water_node = _ensure_child_node(districts_node, "Water")
	_roads_node = _ensure_child_node(districts_node, "GeneratedRoads")
	_focal_space_node = _ensure_child_node(districts_node, "FocalSpace")
	_enclosure_node = _ensure_child_node(districts_node, "Enclosure")
	_annotation_node = _ensure_child_node(districts_node, "Annotations")
	_secondary_districts_node = _ensure_child_node(districts_node, "SecondaryDistricts")
	_periphery_districts_node = _ensure_child_node(districts_node, "PeripheryDistricts")
	_district_overlay_node = _ensure_child_node(districts_node, "DistrictOverlays")
	_generic_buildings_node = _ensure_child_node(buildings_node, "GenericBuildings")
	_landmarks_node = _ensure_child_node(buildings_node, "Landmarks")
	_debug_overlay_node = _ensure_child_node(districts_node, "DebugOverlay")

func _ensure_child_node(parent: Node2D, child_name: String) -> Node2D:
	var child := parent.get_node_or_null(child_name) as Node2D
	if child == null:
		child = Node2D.new()
		child.name = child_name
		parent.add_child(child)
	return child

func _find_tooltip() -> void:
	_tooltip = get_tree().root.find_child("MapTooltip", true, false)

func _on_squad_changed(_squad: SquadData) -> void:
	_update_routes_and_markers()

func _on_game_loaded(_slot: int) -> void:
	refresh_from_game_state()

func refresh_from_game_state() -> void:
	## Rendering must follow manager state; it must never initialize it.
	_build_map()

func set_layer_visibility(layer_name: StringName, visible: bool) -> void:
	if not _layer_visibility.has(layer_name):
		return
	_layer_visibility[layer_name] = visible
	match layer_name:
		&"crimes":
			for marker: Sprite2D in _crime_markers_map.values():
				if is_instance_valid(marker):
					marker.visible = visible
		&"investigations":
			for marker: Sprite2D in _inv_markers_map.values():
				if is_instance_valid(marker):
					marker.visible = visible
		&"squads":
			for marker: Sprite2D in _squad_markers.values():
				if is_instance_valid(marker):
					marker.visible = visible
		&"routes":
			for line: Line2D in _route_lines:
				if is_instance_valid(line):
					line.visible = visible
		&"labels":
			_apply_map_label_visibility()

func is_layer_visible(layer_name: StringName) -> bool:
	return bool(_layer_visibility.get(layer_name, false))

func _build_map() -> void:
	_clear_map_visuals()

	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return

	for secondary_layout in layout.secondary_district_layouts:
		_create_secondary_district_visual(secondary_layout)
	for periphery_layout in layout.periphery_layouts:
		_create_periphery_visual(periphery_layout)
	_create_water_visuals(layout)
	_create_focal_space_visual(layout)
	_create_enclosure_visual(layout)

	for district: DistrictData in DistrictManager.get_all_districts():
		_create_district_visual(district)

	if not layout.road_edges.is_empty():
		for road_edge in layout.road_edges:
			_create_road_visual(road_edge.path_points, road_edge.road_class, road_edge.is_bridge, road_edge.bridge_tier)
	else:
		for road_path in layout.road_paths:
			_create_road_visual(road_path, "street")

	for building_layout in layout.building_layouts:
		_create_building_visual(building_layout)

	refresh_layout_annotations()
	_refresh_debug_overlay()
	_update_routes_and_markers()
	_rebuild_incident_markers()
	_apply_map_label_visibility()

func _clear_map_visuals() -> void:
	for node in [_water_node, _roads_node, _focal_space_node, _enclosure_node, _annotation_node, _secondary_districts_node, _periphery_districts_node, _district_overlay_node, _generic_buildings_node, _landmarks_node]:
		if node:
			for child in node.get_children():
				child.queue_free()
	_district_shapes.clear()
	_district_labels.clear()
	_district_danger_labels.clear()
	_landmark_layouts.clear()
	_landmark_nodes.clear()
	_hovered_district_id = -1
	_hovered_landmark_key = ""
	_hovered_squad_id = -1
	for line in _route_lines:
		if is_instance_valid(line):
			line.queue_free()
	_route_lines.clear()
	for marker in _squad_markers.values():
		if is_instance_valid(marker):
			marker.queue_free()
	_squad_markers.clear()
	var crime_markers_node := get_node_or_null("CrimeMarkers") as Node2D
	if crime_markers_node:
		for child in crime_markers_node.get_children():
			child.queue_free()
	_crime_markers_map.clear()
	_inv_markers_map.clear()
	_refresh_debug_overlay()

func _create_secondary_district_visual(layout) -> void:
	if layout.boundary_points.size() < 3:
		return

	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array(layout.boundary_points)
	polygon.color = _get_district_color(layout.district_type, 0.10)
	_secondary_districts_node.add_child(polygon)

	var outline := Line2D.new()
	outline.width = 1.2
	outline.default_color = _get_district_color(layout.district_type, 0.30)
	outline.closed = true
	outline.points = PackedVector2Array(layout.boundary_points)
	_secondary_districts_node.add_child(outline)

func _create_periphery_visual(layout) -> void:
	if layout.boundary_points.size() < 3:
		return

	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array(layout.boundary_points)
	polygon.color = _get_periphery_fill_color(layout)
	_periphery_districts_node.add_child(polygon)

	var outline := Line2D.new()
	outline.width = _get_periphery_outline_width(layout)
	outline.default_color = _get_periphery_outline_color(layout)
	outline.closed = true
	outline.points = PackedVector2Array(layout.boundary_points)
	_periphery_districts_node.add_child(outline)

	_create_periphery_accent(layout)

func _create_focal_space_visual(layout) -> void:
	if layout == null or layout.focal_space_type == "none" or layout.focal_space_radius <= 0.0:
		return

	var polygon := Polygon2D.new()
	polygon.polygon = _make_circle_points(layout.focal_space_position, layout.focal_space_radius, 28)
	polygon.color = _get_focal_space_fill_color(layout.focal_space_type)
	_focal_space_node.add_child(polygon)

	var outline := Line2D.new()
	outline.width = 2.2
	outline.default_color = _get_focal_space_outline_color(layout.focal_space_type)
	outline.closed = true
	outline.points = polygon.polygon
	_focal_space_node.add_child(outline)

	var center_marker := Polygon2D.new()
	center_marker.polygon = _make_circle_points(layout.focal_space_position, 5.0 if layout.focal_space_type == "bridge_focus" else 4.0, 16)
	center_marker.color = _get_focal_space_outline_color(layout.focal_space_type)
	_focal_space_node.add_child(center_marker)

func _create_enclosure_visual(layout) -> void:
	if layout == null or layout.enclosure_mode == "none" or layout.enclosure_points.size() < 3:
		return

	_add_enclosure_ring_lines(layout.enclosure_points, layout.enclosure_watergate_positions, layout.enclosure_watergate_types, 4.2, Color(0.27, 0.21, 0.13, 0.90))
	_add_enclosure_ring_lines(layout.enclosure_points, layout.enclosure_watergate_positions, layout.enclosure_watergate_types, 2.1, Color(0.77, 0.67, 0.44, 0.78))

	for gate_point in layout.enclosure_gate_positions:
		var gate_marker := Polygon2D.new()
		gate_marker.polygon = _make_circle_points(gate_point, 4.0, 12)
		gate_marker.color = Color(0.94, 0.88, 0.68, 0.96)
		_enclosure_node.add_child(gate_marker)

	for watergate_index in range(layout.enclosure_watergate_positions.size()):
		var watergate_point: Vector2 = layout.enclosure_watergate_positions[watergate_index]
		var watergate_type := "waterfront_gate"
		if watergate_index < layout.enclosure_watergate_types.size():
			watergate_type = layout.enclosure_watergate_types[watergate_index]
		var watergate_marker := Polygon2D.new()
		if watergate_type == "dock_gate":
			watergate_marker.polygon = PackedVector2Array([
				watergate_point + Vector2(-6, -4),
				watergate_point + Vector2(6, -4),
				watergate_point + Vector2(6, 4),
				watergate_point + Vector2(-6, 4),
			])
			watergate_marker.color = Color(0.44, 0.78, 0.92, 0.98)
		else:
			watergate_marker.polygon = PackedVector2Array([
				watergate_point + Vector2(0, -5),
				watergate_point + Vector2(6, 0),
				watergate_point + Vector2(0, 5),
				watergate_point + Vector2(-6, 0),
			])
			watergate_marker.color = Color(0.56, 0.86, 0.94, 0.96)
		_enclosure_node.add_child(watergate_marker)

func _add_enclosure_ring_lines(ring_points: Array, watergate_positions: Array, watergate_types: Array, width: float, color: Color) -> void:
	if ring_points.size() < 3:
		return
	for index in range(ring_points.size()):
		var next_index := (index + 1) % ring_points.size()
		var from_point: Vector2 = ring_points[index]
		var to_point: Vector2 = ring_points[next_index]
		if _segment_is_open_waterfront(from_point, to_point, watergate_positions, watergate_types):
			continue
		var segment := Line2D.new()
		segment.width = width
		segment.default_color = color
		segment.points = PackedVector2Array([from_point, to_point])
		_enclosure_node.add_child(segment)

func _segment_is_open_waterfront(from_point: Vector2, to_point: Vector2, watergate_positions: Array, watergate_types: Array) -> bool:
	var midpoint := from_point.lerp(to_point, 0.5)
	for watergate_index in range(watergate_positions.size()):
		var watergate_point: Vector2 = watergate_positions[watergate_index]
		var open_radius := 28.0
		if watergate_index < watergate_types.size() and watergate_types[watergate_index] == "dock_gate":
			open_radius = 42.0
		if midpoint.distance_to(watergate_point) < open_radius:
			return true
	return false

func _create_annotation_visuals(layout, annotation_state) -> void:
	if _annotation_node == null or annotation_state == null:
		return

	for district_id in annotation_state.highlighted_district_ids:
		var district: DistrictData = DistrictManager.get_district(district_id)
		if district == null:
			continue
		var marker := Polygon2D.new()
		marker.polygon = _make_circle_points(district.get_center(), 11.0, 20)
		marker.color = Color(0.98, 0.78, 0.26, 0.90)
		_annotation_node.add_child(marker)
		var note: String = String(annotation_state.district_notes.get(district_id, ""))
		if note != "":
			_add_annotation_label(note, district.get_center() + Vector2(12, -14))

	for landmark_key in annotation_state.highlighted_landmark_keys:
		var landmark_node: Node2D = _landmark_nodes.get(landmark_key)
		if landmark_node == null:
			continue
		var ring := Line2D.new()
		ring.width = 2.2
		ring.default_color = Color(1.0, 0.86, 0.34, 0.96)
		ring.closed = true
		ring.points = _make_circle_points(landmark_node.position, 15.0, 18)
		_annotation_node.add_child(ring)
		var landmark_note: String = String(annotation_state.landmark_notes.get(landmark_key, ""))
		if landmark_note != "":
			_add_annotation_label(landmark_note, landmark_node.position + Vector2(12, -18))

	if layout != null:
		for node_id in annotation_state.highlighted_node_ids:
			var node_position: Vector2 = layout.get_road_node_position(node_id)
			if node_position == Vector2.ZERO and layout.get_road_node(node_id) == null:
				continue
			var probe := Polygon2D.new()
			probe.polygon = PackedVector2Array([
				node_position + Vector2(-5, 0),
				node_position + Vector2(0, -5),
				node_position + Vector2(5, 0),
				node_position + Vector2(0, 5),
			])
			probe.color = Color(0.35, 0.86, 1.0, 0.94)
			_annotation_node.add_child(probe)

func _add_annotation_label(text: String, position: Vector2) -> void:
	var label := Label.new()
	label.text = text
	label.position = position
	label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.76))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_font_size_override("font_size", 11)
	_annotation_node.add_child(label)

func refresh_layout_annotations() -> void:
	if _annotation_node == null:
		return
	for child in _annotation_node.get_children():
		child.queue_free()
	var layout = DistrictManager.get_current_layout()
	_create_annotation_visuals(layout, DistrictManager.get_layout_annotation_state())

func _create_water_visuals(layout) -> void:
	if layout == null or layout.water_polygons.is_empty():
		return

	for polygon_points in layout.water_polygons:
		if polygon_points.size() < 3:
			continue

		var polygon := Polygon2D.new()
		polygon.polygon = polygon_points
		polygon.color = _get_water_fill_color(layout.water_archetype)
		_water_node.add_child(polygon)

		var outline := Line2D.new()
		outline.width = 2.4
		outline.default_color = _get_water_outline_color(layout.water_archetype)
		outline.closed = true
		outline.points = polygon_points
		_water_node.add_child(outline)

func _create_district_visual(district: DistrictData) -> void:
	if district.boundary_points.size() < 3:
		return

	var polygon := Polygon2D.new()
	polygon.name = "District_%d" % district.id
	polygon.polygon = PackedVector2Array(district.boundary_points)
	polygon.color = _get_district_color(district.district_type, BASE_DISTRICT_ALPHA)
	_district_overlay_node.add_child(polygon)
	_district_shapes[district.id] = polygon

	var outline := Line2D.new()
	outline.width = 3.0
	outline.default_color = _get_district_color(district.district_type, 0.96)
	outline.closed = true
	outline.points = PackedVector2Array(district.boundary_points)
	_district_overlay_node.add_child(outline)

	var label := Label.new()
	label.name = "Label_%d" % district.id
	label.text = district.district_name
	label.position = district.get_center() + Vector2(-48, -10)
	label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_font_size_override("font_size", 16)
	_district_overlay_node.add_child(label)
	_district_labels[district.id] = label

	var danger_label := Label.new()
	danger_label.name = "Danger_%d" % district.id
	danger_label.position = district.get_bounds().position + Vector2(8, 8)
	danger_label.add_theme_font_size_override("font_size", 12)
	_update_danger_label(danger_label, district)
	_district_overlay_node.add_child(danger_label)
	_district_danger_labels[district.id] = danger_label

func _create_road_visual(road_path, road_class: String, is_bridge: bool = false, bridge_tier: String = "") -> void:
	if road_path.size() < 2:
		return

	var road_width := _get_road_width(road_class)
	var road_color := _get_road_color(road_class)

	var shadow := Line2D.new()
	shadow.width = road_width + 3.0
	shadow.default_color = ROAD_SHADOW_COLOR
	shadow.antialiased = true
	shadow.round_precision = 8
	shadow.points = PackedVector2Array(road_path)
	_roads_node.add_child(shadow)

	var road := Line2D.new()
	road.width = road_width
	road.default_color = road_color
	road.antialiased = true
	road.round_precision = 8
	road.points = PackedVector2Array(road_path)
	_roads_node.add_child(road)

	if is_bridge:
		_create_bridge_visual(road_path, road_width, bridge_tier)

func _create_bridge_visual(road_path, road_width: float, bridge_tier: String) -> void:
	if road_path.size() < 2:
		return

	var bridge := Line2D.new()
	bridge.width = road_width + (1.8 if bridge_tier == "major" else 1.0)
	bridge.default_color = Color(0.94, 0.90, 0.78, 0.95)
	bridge.antialiased = true
	bridge.round_precision = 8
	bridge.points = PackedVector2Array(road_path)
	_roads_node.add_child(bridge)

	for index in range(road_path.size() - 1):
		var from_point: Vector2 = road_path[index]
		var to_point: Vector2 = road_path[index + 1]
		var span_length := from_point.distance_to(to_point)
		if span_length < 16.0:
			continue
		var tangent := (to_point - from_point).normalized()
		var normal := tangent.orthogonal()
		var step := 14.0 if bridge_tier == "major" else 16.0
		var half_plank := 6.0 if bridge_tier == "major" else 4.5
		var plank_count := maxi(1, int(span_length / step))
		for plank_index in range(plank_count):
			var t := (float(plank_index) + 0.5) / float(plank_count)
			var center := from_point.lerp(to_point, t)
			var plank := Line2D.new()
			plank.width = 1.4 if bridge_tier == "major" else 1.1
			plank.default_color = Color(0.52, 0.39, 0.23, 0.82)
			plank.points = PackedVector2Array([
				center - normal * half_plank,
				center + normal * half_plank,
			])
			_roads_node.add_child(plank)

func _get_road_width(road_class: String) -> float:
	match road_class:
		"arterial":
			return 6.0
		"street":
			return 4.2
		"alley":
			return 2.8
		"trail":
			return 2.0
	return 4.2

func _get_road_color(road_class: String) -> Color:
	match road_class:
		"arterial":
			return Color(0.84, 0.79, 0.67, 0.95)
		"street":
			return Color(0.78, 0.73, 0.63, 0.92)
		"alley":
			return Color(0.67, 0.63, 0.56, 0.82)
		"trail":
			return Color(0.58, 0.54, 0.46, 0.74)
	return Color(0.78, 0.73, 0.63, 0.92)

func _create_building_visual(building_layout) -> void:
	if building_layout.footprint.size() < 3:
		return

	if building_layout.is_landmark:
		_landmark_layouts.append(building_layout)
		_create_landmark_visual(building_layout)
		return

	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array(building_layout.footprint)
	polygon.color = RUIN_BUILDING_COLOR if building_layout.building_id.begins_with("ruin_") else GENERIC_BUILDING_COLOR
	_generic_buildings_node.add_child(polygon)

func _create_landmark_visual(building_layout) -> void:
	var marker_parent := Node2D.new()
	marker_parent.name = _get_landmark_key(building_layout)
	marker_parent.position = building_layout.position
	_landmarks_node.add_child(marker_parent)

	var icon_loaded := false
	if building_layout.icon_path != "" and ResourceLoader.exists(building_layout.icon_path):
		var sprite := Sprite2D.new()
		sprite.texture = load(building_layout.icon_path)
		var base_scale := _get_landmark_icon_scale(sprite.texture, building_layout)
		sprite.scale = base_scale
		sprite.set_meta("base_scale", base_scale)
		sprite.set_meta("hover_scale", base_scale * LANDMARK_ICON_HOVER_MULT)
		marker_parent.add_child(sprite)
		icon_loaded = true

	if not icon_loaded:
		var polygon := Polygon2D.new()
		var local_points := PackedVector2Array()
		for footprint_point in building_layout.footprint:
			local_points.append(footprint_point - building_layout.position)
		polygon.polygon = local_points
		polygon.color = LANDMARK_BUILDING_COLOR
		marker_parent.add_child(polygon)

	var outline := Line2D.new()
	outline.width = 2.0
	outline.default_color = Color(0.14, 0.10, 0.05, 0.95)
	outline.closed = true
	var outline_points := PackedVector2Array()
	for footprint_point in building_layout.footprint:
		outline_points.append(footprint_point - building_layout.position)
	outline.points = outline_points
	marker_parent.add_child(outline)

	var label := Label.new()
	label.text = building_layout.building_name
	label.position = Vector2(-46, 22)
	label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_font_size_override("font_size", 11)
	marker_parent.add_child(label)

	_landmark_nodes[_get_landmark_key(building_layout)] = marker_parent

func _get_district_color(district_type: DistrictData.DistrictType, alpha: float) -> Color:
	var color: Color = DISTRICT_COLORS.get(district_type, Color(0.52, 0.52, 0.52))
	color.a = alpha
	return color

func _get_periphery_fill_color(layout) -> Color:
	var alpha := 0.15
	if layout.district_type == DistrictData.DistrictType.PORT:
		alpha = 0.19
	elif layout.district_type == DistrictData.DistrictType.SLUMS:
		alpha = 0.18
	elif layout.district_name == "far_gardens":
		alpha = 0.22

	var color := _get_district_color(layout.district_type, alpha)
	if layout.district_name == "far_gardens":
		color = Color(0.42, 0.50, 0.24, alpha)
	elif layout.district_type == DistrictData.DistrictType.SLUMS:
		color = Color(0.44, 0.34, 0.30, alpha)
	elif layout.district_type == DistrictData.DistrictType.RESIDENTIAL:
		color = Color(0.42, 0.50, 0.41, alpha)
	return color

func _get_focal_space_fill_color(focal_space_type: String) -> Color:
	match focal_space_type:
		"civic_square":
			return Color(0.91, 0.86, 0.70, 0.86)
		"harbor_square":
			return Color(0.84, 0.80, 0.66, 0.82)
		"gate_square":
			return Color(0.90, 0.84, 0.69, 0.84)
		"confluence_focus":
			return Color(0.82, 0.80, 0.70, 0.78)
		"bridge_focus":
			return Color(0.86, 0.82, 0.68, 0.80)
		_:
			return Color(0.88, 0.82, 0.66, 0.84)

func _get_focal_space_outline_color(focal_space_type: String) -> Color:
	match focal_space_type:
		"civic_square":
			return Color(0.58, 0.49, 0.27, 0.92)
		"harbor_square":
			return Color(0.48, 0.42, 0.25, 0.88)
		"gate_square":
			return Color(0.56, 0.43, 0.22, 0.90)
		"confluence_focus":
			return Color(0.46, 0.40, 0.28, 0.86)
		"bridge_focus":
			return Color(0.52, 0.42, 0.23, 0.88)
		_:
			return Color(0.55, 0.45, 0.24, 0.90)

func _get_water_fill_color(water_archetype: String) -> Color:
	match water_archetype:
		"river_bank":
			return Color(0.37, 0.57, 0.74, 0.88)
		"coast":
			return Color(0.33, 0.53, 0.69, 0.92)
		_:
			return Color(0.35, 0.55, 0.72, 0.86)

func _get_water_outline_color(water_archetype: String) -> Color:
	match water_archetype:
		"river_bank":
			return Color(0.76, 0.88, 0.95, 0.70)
		"coast":
			return Color(0.82, 0.92, 0.98, 0.76)
		_:
			return Color(0.76, 0.88, 0.95, 0.72)

func _make_circle_points(center: Vector2, radius: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points

func _get_periphery_outline_color(layout) -> Color:
	var alpha := 0.36
	if layout.district_type == DistrictData.DistrictType.PORT:
		alpha = 0.48
	elif layout.district_type == DistrictData.DistrictType.SLUMS:
		alpha = 0.50
	elif layout.district_name == "far_gardens":
		alpha = 0.58

	var color := _get_district_color(layout.district_type, alpha)
	if layout.district_name == "far_gardens":
		color = Color(0.78, 0.82, 0.42, alpha)
	elif layout.district_type == DistrictData.DistrictType.SLUMS:
		color = Color(0.72, 0.48, 0.40, alpha)
	elif layout.district_type == DistrictData.DistrictType.RESIDENTIAL:
		color = Color(0.68, 0.77, 0.63, alpha)
	return color

func _get_periphery_outline_width(layout) -> float:
	if layout.district_name == "far_gardens":
		return 3.0
	if layout.district_type == DistrictData.DistrictType.SLUMS:
		return 2.7
	if layout.district_type == DistrictData.DistrictType.PORT:
		return 2.3
	return 2.1

func _create_periphery_accent(layout) -> void:
	var accent_parent := Node2D.new()
	accent_parent.name = "PeripheryAccent_%d" % layout.district_id
	accent_parent.position = layout.center_position
	_periphery_districts_node.add_child(accent_parent)

	if layout.district_name == "far_gardens":
		for row_offset in [-24.0, -8.0, 8.0, 24.0]:
			var furrow := Line2D.new()
			furrow.width = 2.0
			furrow.default_color = Color(0.86, 0.88, 0.50, 0.72)
			furrow.points = PackedVector2Array([
				Vector2(-42.0, row_offset + 10.0),
				Vector2(0.0, row_offset - 8.0),
				Vector2(42.0, row_offset + 10.0),
			])
			accent_parent.add_child(furrow)
	elif layout.district_type == DistrictData.DistrictType.SLUMS:
		var shard := Line2D.new()
		shard.width = 2.2
		shard.default_color = Color(0.78, 0.48, 0.40, 0.74)
		shard.points = PackedVector2Array([
			Vector2(-28.0, 20.0),
			Vector2(-10.0, -16.0),
			Vector2(14.0, 12.0),
			Vector2(32.0, -22.0),
		])
		accent_parent.add_child(shard)
	elif layout.district_type == DistrictData.DistrictType.PORT:
		var pier := Line2D.new()
		pier.width = 2.0
		pier.default_color = Color(0.76, 0.88, 0.96, 0.70)
		pier.points = PackedVector2Array([
			Vector2(-28.0, 0.0),
			Vector2(28.0, 0.0),
		])
		accent_parent.add_child(pier)
		for x in [-14.0, 0.0, 14.0]:
			var post := Line2D.new()
			post.width = 1.5
			post.default_color = Color(0.76, 0.88, 0.96, 0.62)
			post.points = PackedVector2Array([
				Vector2(x, -12.0),
				Vector2(x, 12.0),
			])
			accent_parent.add_child(post)
	elif layout.district_type == DistrictData.DistrictType.RESIDENTIAL:
		for row_offset in [-12.0, 12.0]:
			var path := Line2D.new()
			path.width = 1.4
			path.default_color = Color(0.76, 0.84, 0.72, 0.42)
			path.points = PackedVector2Array([
				Vector2(-26.0, row_offset),
				Vector2(0.0, row_offset - 8.0),
				Vector2(26.0, row_offset),
			])
			accent_parent.add_child(path)

	var label_text := _get_periphery_label_text(layout)
	if label_text == "":
		return

	var label := Label.new()
	label.text = label_text
	label.position = Vector2(-44.0, 26.0)
	label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.82))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.82))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_font_size_override("font_size", 11)
	accent_parent.add_child(label)

func _get_periphery_label_text(layout) -> String:
	if layout.district_name == "far_gardens":
		return "Дальние огороды"
	if layout.district_type == DistrictData.DistrictType.PORT:
		return "Пристани"
	if layout.district_type == DistrictData.DistrictType.SLUMS:
		return "Внешние трущобы"
	if layout.district_id == 202:
		return "Поля"
	return ""

func _update_danger_label(label: Label, district: DistrictData) -> void:
	var danger: String = district.get_danger_level()
	match danger:
		"low":
			label.text = "Угроза: низкая"
			label.add_theme_color_override("font_color", Color(0.54, 0.92, 0.58))
		"medium":
			label.text = "Угроза: средняя"
			label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.36))
		"high":
			label.text = "Угроза: высокая"
			label.add_theme_color_override("font_color", Color(0.98, 0.54, 0.22))
		"critical":
			label.text = "Угроза: критическая"
			label.add_theme_color_override("font_color", Color(0.92, 0.28, 0.28))

func _unhandled_input(event: InputEvent) -> void:
	if route_editor and route_editor.has_method("is_active") and route_editor.call("is_active"):
		return

	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			var world_pos := get_global_mouse_position()
			var screen_pos := mouse_event.position

			var investigation = _find_investigation_at_point(world_pos)
			if investigation:
				entity_selected.emit(&"investigation", investigation.investigation_id)
				return

			var crime := _find_crime_at_point(world_pos)
			if crime:
				entity_selected.emit(&"crime", crime.id)
				return

			var squad := _find_squad_at_point(world_pos)
			if squad:
				entity_selected.emit(&"squad", squad.id)
				return

			var building_layout = _find_landmark_at_point(world_pos)
			if building_layout:
				entity_selected.emit(&"building", _get_landmark_key(building_layout))
				return

			var route := _find_route_at_point(world_pos)
			if route:
				entity_selected.emit(&"route", route.id)
				return

			var district := _find_district_at_point(world_pos)
			if district:
				entity_selected.emit(&"district", district.id)
				return

			if _tooltip:
				_tooltip.hide_tooltip()
			selection_cleared.emit()
	elif event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_F3:
			debug_overlay_enabled = not debug_overlay_enabled
			if not debug_overlay_enabled:
				DistrictManager.clear_layout_annotations()
				refresh_layout_annotations()
			elif _hovered_district_id >= 0:
				DistrictManager.preview_default_patrol_annotations(_hovered_district_id)
				refresh_layout_annotations()
			_refresh_debug_overlay()

func _find_investigation_at_point(world_pos: Vector2):
	for investigation_id in _inv_markers_map:
		var marker: Sprite2D = _inv_markers_map[investigation_id]
		if marker and is_instance_valid(marker) and marker.position.distance_to(world_pos) < 28.0:
			for investigation in InvestigationManager.active_investigations:
				if investigation.investigation_id == investigation_id:
					return investigation
	return null

func _find_crime_at_point(world_pos: Vector2) -> CrimeEvent:
	for crime_id in _crime_markers_map:
		var marker: Sprite2D = _crime_markers_map[crime_id]
		if marker and is_instance_valid(marker) and marker.position.distance_to(world_pos) < 24.0:
			return CrimeManager.get_crime(crime_id)
	return null

func _find_squad_at_point(world_pos: Vector2) -> SquadData:
	for squad_id in _squad_markers:
		var marker: Sprite2D = _squad_markers[squad_id]
		if marker and is_instance_valid(marker) and marker.position.distance_to(world_pos) < 24.0:
			return SquadManager.get_squad(squad_id)
	return null

func _find_route_at_point(world_pos: Vector2) -> PatrolRoute:
	for route: PatrolRoute in RouteManager.get_all_routes():
		var points: Array[Vector2] = route.path_positions if not route.path_positions.is_empty() else route.waypoints
		if points.size() < 2:
			continue
		for index in range(points.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(world_pos, points[index], points[index + 1])
			if closest.distance_to(world_pos) <= 9.0:
				return route
		if route.is_loop:
			var loop_closest := Geometry2D.get_closest_point_to_segment(world_pos, points[-1], points[0])
			if loop_closest.distance_to(world_pos) <= 9.0:
				return route
	return null

func _find_landmark_at_point(world_pos: Vector2):
	for building_layout in _landmark_layouts:
		if building_layout.get_bounds().grow(10.0).has_point(world_pos):
			return building_layout
	return null

func _find_district_at_point(world_pos: Vector2) -> DistrictData:
	for district: DistrictData in DistrictManager.get_all_districts():
		if district.contains_point(world_pos):
			return district
	return null

func _process(_delta: float) -> void:
	_update_hover_state(get_global_mouse_position())
	_update_label_detail_level()
	_update_squad_positions()

func _update_hover_state(world_pos: Vector2) -> void:
	var hovered_landmark = _find_landmark_at_point(world_pos)
	var hovered_district = _find_district_at_point(world_pos)

	var district_id: int = hovered_district.id if hovered_district else -1
	if district_id != _hovered_district_id:
		_hovered_district_id = district_id
		if debug_overlay_enabled and not (route_editor and route_editor.has_method("is_active") and route_editor.call("is_active")):
			if _hovered_district_id >= 0:
				DistrictManager.preview_default_patrol_annotations(_hovered_district_id)
			else:
				DistrictManager.clear_layout_annotations()
			refresh_layout_annotations()
		_apply_district_hover_state()

	var landmark_key: String = _get_landmark_key(hovered_landmark) if hovered_landmark else ""
	if landmark_key != _hovered_landmark_key:
		_hovered_landmark_key = landmark_key
		_apply_landmark_hover_state()

	var hovered_squad := _find_squad_at_point(world_pos)
	var squad_id := hovered_squad.id if hovered_squad else -1
	if squad_id != _hovered_squad_id:
		_hovered_squad_id = squad_id
		_apply_map_label_visibility()

func _apply_district_hover_state() -> void:
	for district_id in _district_shapes.keys():
		var district: DistrictData = DistrictManager.get_district(district_id)
		if district == null:
			continue

		var polygon: Polygon2D = _district_shapes[district_id]
		var label: Label = _district_labels.get(district_id)
		var danger_label: Label = _district_danger_labels.get(district_id)
		var is_hovered: bool = district_id == _hovered_district_id

		polygon.color = _get_district_color(district.district_type, HOVER_DISTRICT_ALPHA if is_hovered else BASE_DISTRICT_ALPHA)
		if label:
			label.scale = Vector2.ONE * (1.05 if is_hovered else 1.0)
			label.modulate = Color(1.0, 1.0, 1.0, 1.0 if is_hovered else 0.92)
		if danger_label:
			danger_label.scale = Vector2.ONE * (1.03 if is_hovered else 1.0)
			danger_label.modulate = Color(1.0, 1.0, 1.0, 1.0 if is_hovered else 0.88)
	_apply_map_label_visibility()

func _apply_landmark_hover_state() -> void:
	for landmark_key in _landmark_nodes.keys():
		var node: Node2D = _landmark_nodes[landmark_key]
		var is_hovered: bool = landmark_key == _hovered_landmark_key
		for child in node.get_children():
			if child is Sprite2D:
				var sprite := child as Sprite2D
				var base_scale: Vector2 = sprite.get_meta("base_scale", Vector2.ONE * BASE_LANDMARK_SCALE)
				var hover_scale: Vector2 = sprite.get_meta("hover_scale", Vector2.ONE * HOVER_LANDMARK_SCALE)
				sprite.scale = hover_scale if is_hovered else base_scale
				sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_hovered else Color(0.96, 0.96, 0.96, 1.0)
			elif child is Polygon2D:
				var polygon := child as Polygon2D
				polygon.color = LANDMARK_BUILDING_COLOR.lightened(0.15) if is_hovered else LANDMARK_BUILDING_COLOR
			elif child is Label:
				var label := child as Label
				label.scale = Vector2.ONE * (1.04 if is_hovered else 1.0)
				label.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_hovered else Color(1.0, 1.0, 1.0, 0.92)
	_apply_map_label_visibility()

func _update_routes_and_markers() -> void:
	for line in _route_lines:
		if is_instance_valid(line):
			line.queue_free()
	_route_lines.clear()

	for marker in _squad_markers.values():
		if is_instance_valid(marker):
			marker.queue_free()
	_squad_markers.clear()

	for squad: SquadData in SquadManager.get_active_squads():
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if squad.assignment_type == SquadData.AssignmentType.PATROL and route and (route.path_positions.size() >= 2 or route.waypoints.size() >= 2):
			_draw_route(route)
		_create_squad_marker(squad)

func _rebuild_incident_markers() -> void:
	for crime: CrimeEvent in CrimeManager.get_active_crimes():
		_on_crime_occurred(crime)
	for investigation: InvestigationData in InvestigationManager.active_investigations:
		_on_investigation_opened(investigation)

func _draw_route(route: PatrolRoute) -> void:
	var line := Line2D.new()
	line.width = 2.5
	line.default_color = Color(0.28, 0.56, 1.0, 0.65)
	line.antialiased = true
	var points := PackedVector2Array()
	var route_points: Array[Vector2] = route.path_positions if not route.path_positions.is_empty() else route.waypoints
	for waypoint in route_points:
		points.append(waypoint)
	if route.is_loop and route_points.size() > 2 and (points.is_empty() or not points[-1].is_equal_approx(route_points[0])):
		points.append(route_points[0])
	line.points = points
	line.visible = is_layer_visible(&"routes")
	var route_node := get_node_or_null("PatrolRoutes") as Node2D
	if route_node:
		route_node.add_child(line)
	_route_lines.append(line)

func _create_squad_marker(squad: SquadData) -> void:
	var marker := Sprite2D.new()
	marker.texture = load(WAYPOINT_MARKER_PATH)
	marker.scale = Vector2.ONE * SQUAD_MARKER_SCALE
	marker.modulate = Color(0.98, 0.84, 0.34) if squad.current_status == SquadData.SquadStatus.EN_ROUTE else Color(0.2, 1.0, 0.4)
	marker.position = SquadManager.get_squad_world_position(squad.id)
	marker.visible = is_layer_visible(&"squads")
	var route_node := get_node_or_null("PatrolRoutes") as Node2D
	if route_node:
		route_node.add_child(marker)
	_squad_markers[squad.id] = marker

	var label := Label.new()
	label.name = "Caption"
	label.text = squad.squad_name
	label.position = Vector2(-40, -24)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
	marker.add_child(label)
	_apply_map_label_visibility()

func _update_squad_positions() -> void:
	for squad: SquadData in SquadManager.get_active_squads():
		var marker: Sprite2D = _squad_markers.get(squad.id)
		if marker and is_instance_valid(marker):
			marker.position = SquadManager.get_squad_world_position(squad.id)

func _on_crime_occurred(crime: CrimeEvent) -> void:
	var marker := Sprite2D.new()
	marker.texture = load(CRIME_MARKER_PATH)
	marker.position = crime.location
	marker.scale = Vector2.ONE * INCIDENT_MARKER_SCALE
	marker.visible = is_layer_visible(&"crimes")
	var crimes_node := get_node_or_null("CrimeMarkers") as Node2D
	if crimes_node:
		crimes_node.add_child(marker)
	_crime_markers_map[crime.id] = marker

func _on_crime_resolved(crime: CrimeEvent, _result: CombatResult) -> void:
	var marker: Sprite2D = _crime_markers_map.get(crime.id)
	if marker and is_instance_valid(marker):
		marker.queue_free()
	_crime_markers_map.erase(crime.id)

func _on_investigation_opened(investigation: InvestigationData) -> void:
	var marker := Sprite2D.new()
	marker.texture = load(CRIME_MARKER_PATH)
	marker.position = investigation.location
	marker.scale = Vector2.ONE * INVESTIGATION_MARKER_SCALE
	marker.visible = is_layer_visible(&"investigations")
	var crimes_node := get_node_or_null("CrimeMarkers") as Node2D
	if crimes_node:
		crimes_node.add_child(marker)

	match investigation.crime_type:
		"murder":
			marker.modulate = Color(0.8, 0.2, 0.2)
		"kidnapping":
			marker.modulate = Color(0.2, 0.4, 0.8)
		"smuggling":
			marker.modulate = Color(0.8, 0.8, 0.2)
		"conspiracy":
			marker.modulate = Color(0.6, 0.2, 0.8)
		_:
			marker.modulate = Color(0.8, 0.2, 0.8)

	_inv_markers_map[investigation.investigation_id] = marker
	_apply_incident_selection_state()

func set_context_selection(kind: StringName, entity_id: Variant) -> void:
	_selected_kind = kind
	_selected_id = entity_id
	_apply_map_label_visibility()
	_apply_incident_selection_state()

func clear_context_selection() -> void:
	_selected_kind = &""
	_selected_id = -1
	_apply_map_label_visibility()
	_apply_incident_selection_state()

func _update_label_detail_level() -> void:
	var camera := get_viewport().get_camera_2d()
	var should_show_detail := camera != null and camera.zoom.x >= DETAIL_LABEL_ZOOM
	if should_show_detail == _detail_labels_visible:
		return
	_detail_labels_visible = should_show_detail
	_apply_map_label_visibility()

func _apply_map_label_visibility() -> void:
	var show_detail_labels: bool = is_layer_visible(&"labels") and _detail_labels_visible
	for district_id in _district_labels:
		var is_context: bool = _selected_kind == &"district" and _selected_id == district_id
		var is_hovered: bool = district_id == _hovered_district_id
		var label: Label = _district_labels[district_id]
		if label:
			label.visible = show_detail_labels or is_context or is_hovered
		var danger_label: Label = _district_danger_labels.get(district_id)
		if danger_label:
			danger_label.visible = is_context or is_hovered
	for landmark_key in _landmark_nodes:
		var landmark: Node2D = _landmark_nodes[landmark_key]
		var show_landmark_label: bool = show_detail_labels or landmark_key == _hovered_landmark_key or (_selected_kind == &"building" and str(_selected_id) == landmark_key)
		for child in landmark.get_children():
			if child is Label:
				(child as Label).visible = show_landmark_label
	for squad_id in _squad_markers:
		var marker: Sprite2D = _squad_markers[squad_id]
		var caption := marker.get_node_or_null("Caption") as Label if marker else null
		if caption:
			caption.visible = show_detail_labels or squad_id == _hovered_squad_id or (_selected_kind == &"squad" and _selected_id == squad_id)
	_set_node_label_visibility(_periphery_districts_node, show_detail_labels)

func _set_node_label_visibility(node: Node, visible: bool) -> void:
	if node == null:
		return
	for child in node.get_children():
		if child is Label:
			(child as Label).visible = visible
		else:
			_set_node_label_visibility(child, visible)

func _apply_incident_selection_state() -> void:
	for crime_id in _crime_markers_map:
		var crime_marker: Sprite2D = _crime_markers_map[crime_id]
		if crime_marker:
			var selected: bool = _selected_kind == &"crime" and _selected_id == crime_id
			crime_marker.scale = Vector2.ONE * (INCIDENT_MARKER_SCALE * 1.2 if selected else INCIDENT_MARKER_SCALE)
	for investigation_id in _inv_markers_map:
		var investigation_marker: Sprite2D = _inv_markers_map[investigation_id]
		if investigation_marker:
			var selected: bool = _selected_kind == &"investigation" and _selected_id == investigation_id
			investigation_marker.scale = Vector2.ONE * (INVESTIGATION_MARKER_SCALE * 1.18 if selected else INVESTIGATION_MARKER_SCALE)

func _on_investigation_resolved(investigation: InvestigationData, _success: bool) -> void:
	var marker: Sprite2D = _inv_markers_map.get(investigation.investigation_id)
	if marker and is_instance_valid(marker):
		marker.queue_free()
	_inv_markers_map.erase(investigation.investigation_id)

func _get_landmark_key(building_layout) -> String:
	if building_layout == null:
		return ""
	if building_layout.building_id != "":
		return building_layout.building_id
	return "%d:%s:%d:%d" % [
		building_layout.district_id,
		building_layout.building_name,
		roundi(building_layout.position.x),
		roundi(building_layout.position.y),
	]

func _get_landmark_icon_scale(texture: Texture2D, building_layout) -> Vector2:
	if texture == null:
		return Vector2.ONE * BASE_LANDMARK_SCALE
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Vector2.ONE * BASE_LANDMARK_SCALE
	var bounds: Rect2 = building_layout.get_bounds()
	var target_size := bounds.size * LANDMARK_ICON_FIT_RATIO
	if target_size.x <= 0.0 or target_size.y <= 0.0:
		return Vector2.ONE * BASE_LANDMARK_SCALE
	var uniform_scale := minf(target_size.x / texture_size.x, target_size.y / texture_size.y)
	return Vector2.ONE * clampf(uniform_scale, 0.18, 0.72)

func _refresh_debug_overlay() -> void:
	if _debug_overlay_node == null:
		return
	for child in _debug_overlay_node.get_children():
		child.queue_free()
	if not debug_overlay_enabled:
		return

	for district: DistrictData in DistrictManager.get_all_districts():
		_add_debug_nodes_for_district(district)
	_add_debug_intersection_nodes()

func _add_debug_nodes_for_district(district: DistrictData) -> void:
	var added_probe_nodes: Array[int] = []
	for node_id in district.primary_entry_node_ids:
		_create_debug_marker(node_id, DEBUG_PRIMARY_COLOR, "P")
	for node_id in district.secondary_entry_node_ids:
		_create_debug_marker(node_id, DEBUG_SECONDARY_COLOR, "S")
	for node_id in district.patrol_hotspot_node_ids:
		_create_debug_marker(node_id, DEBUG_HOTSPOT_COLOR, "H")

	for node_id in DistrictManager.build_default_patrol_nodes(district):
		if node_id in district.primary_entry_node_ids:
			continue
		if node_id in district.patrol_hotspot_node_ids:
			continue
		if node_id in added_probe_nodes:
			continue
		added_probe_nodes.append(node_id)
		_create_debug_marker(node_id, DEBUG_PROBE_COLOR, "A")

func _add_debug_intersection_nodes() -> void:
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return
	for road_node in layout.road_nodes:
		if road_node == null:
			continue
		var text := _get_intersection_debug_label(CityNavigationScript.get_node_intersection_kind(layout, road_node.node_id))
		if not text.is_empty():
			_create_debug_marker(road_node.node_id, DEBUG_INTERSECTION_COLOR, text)

func _get_intersection_debug_label(intersection_kind: int) -> String:
	match intersection_kind:
		CityRoadNodeDataScript.IntersectionKind.END:
			return "E"
		CityRoadNodeDataScript.IntersectionKind.BEND:
			return "B"
		CityRoadNodeDataScript.IntersectionKind.T_JUNCTION:
			return "T"
		CityRoadNodeDataScript.IntersectionKind.CROSSROAD:
			return "X"
		CityRoadNodeDataScript.IntersectionKind.MULTIWAY:
			return "M"
	return ""

func _create_debug_marker(node_id: int, color: Color, text: String) -> void:
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return
	var node_position: Vector2 = layout.get_road_node_position(node_id)
	if node_position == Vector2.ZERO and layout.get_road_node(node_id) == null:
		return

	var marker_root := Node2D.new()
	marker_root.position = node_position
	_debug_overlay_node.add_child(marker_root)

	var marker := Polygon2D.new()
	marker.polygon = PackedVector2Array([
		Vector2(0, -8),
		Vector2(8, 0),
		Vector2(0, 8),
		Vector2(-8, 0),
	])
	marker.color = color
	marker_root.add_child(marker)

	var outline := Line2D.new()
	outline.width = 1.5
	outline.default_color = Color(0.05, 0.05, 0.06, 0.95)
	outline.closed = true
	outline.points = PackedVector2Array([
		Vector2(0, -8),
		Vector2(8, 0),
		Vector2(0, 8),
		Vector2(-8, 0),
	])
	marker_root.add_child(outline)

	var label := Label.new()
	label.text = text
	label.position = Vector2(-5, -10)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	marker_root.add_child(label)
