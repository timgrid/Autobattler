extends Node2D
## Interactive route editor. Clicks snap to the generated road graph.

const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")

enum EditorState { INACTIVE, PLACING_WAYPOINTS }

var state: EditorState = EditorState.INACTIVE
var current_waypoints: Array[Vector2] = []
var current_control_node_ids: Array[int] = []
var current_node_ids: Array[int] = []
var current_route_name: String = ""
var waypoint_markers: Array[Sprite2D] = []
var preview_line: Line2D = null
var waypoint_tex: Texture2D

signal route_created(route: PatrolRoute)
signal editor_closed

func _ready() -> void:
	waypoint_tex = load("res://assets/sprites/map/waypoint_marker.png")
	_create_preview_line()

func _create_preview_line() -> void:
	preview_line = Line2D.new()
	preview_line.name = "PreviewLine"
	preview_line.width = 3.0
	preview_line.default_color = Color(0.3, 0.8, 1.0, 0.5)
	preview_line.antialiased = true
	preview_line.visible = false
	add_child(preview_line)

func start_editing(route_name: String = "") -> void:
	current_route_name = route_name if route_name != "" else "Маршрут %d" % (RouteManager.get_all_routes().size() + 1)
	current_waypoints.clear()
	current_control_node_ids.clear()
	current_node_ids.clear()
	_clear_markers()
	state = EditorState.PLACING_WAYPOINTS
	preview_line.visible = true
	preview_line.clear_points()
	EventBus.notification_requested.emit("Режим редактора маршрутов: ЛКМ добавляет дорожные точки, ПКМ завершает маршрут.", "info")

func cancel_editing() -> void:
	state = EditorState.INACTIVE
	current_waypoints.clear()
	current_control_node_ids.clear()
	current_node_ids.clear()
	_clear_markers()
	preview_line.visible = false
	preview_line.clear_points()
	editor_closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if state != EditorState.PLACING_WAYPOINTS:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return

		var world_pos: Vector2 = get_global_mouse_position()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_place_waypoint(world_pos)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if current_control_node_ids.size() >= 2:
				_finish_route()
			else:
				EventBus.notification_requested.emit("Нужно минимум 2 дорожные точки для маршрута.", "warning")
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			cancel_editing()
			EventBus.notification_requested.emit("Редактирование маршрута отменено.", "info")
			get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion and state == EditorState.PLACING_WAYPOINTS and not current_node_ids.is_empty():
		_update_preview(get_global_mouse_position())

func _place_waypoint(world_pos: Vector2) -> void:
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return

	var snapped_node_id := CityNavigationScript.get_nearest_node_id(layout, world_pos, 48.0)
	if snapped_node_id < 0:
		EventBus.notification_requested.emit("Рядом нет подходящей дороги для точки маршрута.", "warning")
		return
	if not current_control_node_ids.is_empty() and current_control_node_ids[-1] == snapped_node_id:
		return

	if not current_node_ids.is_empty():
		var stitched_path: Array[int] = CityNavigationScript.find_path_node_ids(layout, current_node_ids[-1], snapped_node_id)
		if stitched_path.is_empty():
			EventBus.notification_requested.emit("Эти точки не соединены дорожной сетью.", "error")
			return
		for node_id in stitched_path.slice(1):
			current_node_ids.append(node_id)
	else:
		current_node_ids.append(snapped_node_id)
	current_control_node_ids.append(snapped_node_id)

	_rebuild_route_points_from_nodes()
	_rebuild_markers()
	preview_line.points = PackedVector2Array(current_waypoints)
	EventBus.notification_requested.emit("Дорожная точка %d добавлена." % current_control_node_ids.size(), "info")

func _update_preview(world_pos: Vector2) -> void:
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return

	var snapped_node_id := CityNavigationScript.get_nearest_node_id(layout, world_pos, 48.0)
	var preview_points := current_waypoints.duplicate()
	if snapped_node_id >= 0 and not current_node_ids.is_empty():
		var stitched_path: Array[int] = CityNavigationScript.find_path_node_ids(layout, current_node_ids[-1], snapped_node_id)
		if not stitched_path.is_empty():
			var stitched_points := CityNavigationScript.build_positions_for_node_ids(layout, stitched_path)
			for point in stitched_points.slice(1):
				preview_points.append(point)
	preview_line.points = PackedVector2Array(preview_points)

func _finish_route() -> void:
	var route := RouteManager.create_graph_route(current_route_name, current_control_node_ids.duplicate(), true)
	var covered_districts: Array[int] = []
	for district: DistrictData in DistrictManager.get_all_districts():
		for waypoint: Vector2 in route.waypoints:
			if district.contains_point(waypoint):
				if district.id not in covered_districts:
					covered_districts.append(district.id)
				break

	RouteManager.set_covered_districts(route.id, covered_districts)
	EventBus.notification_requested.emit("Маршрут '%s' создан по дорожной сети." % current_route_name, "success")

	state = EditorState.INACTIVE
	current_waypoints.clear()
	current_control_node_ids.clear()
	current_node_ids.clear()
	_clear_markers()
	preview_line.visible = false
	preview_line.clear_points()
	route_created.emit(route)
	editor_closed.emit()

func _rebuild_route_points_from_nodes() -> void:
	var layout = DistrictManager.get_current_layout()
	current_waypoints = CityNavigationScript.build_positions_for_node_ids(layout, current_node_ids)

func _rebuild_markers() -> void:
	_clear_markers()
	var layout = DistrictManager.get_current_layout()
	for index in range(current_control_node_ids.size()):
		var marker := Sprite2D.new()
		marker.texture = waypoint_tex
		marker.position = layout.get_road_node_position(current_control_node_ids[index])
		marker.scale = Vector2(1.5, 1.5)
		marker.modulate = Color(0.3, 0.8, 1.0)
		add_child(marker)
		waypoint_markers.append(marker)

		var label := Label.new()
		label.text = str(index + 1)
		label.position = Vector2(-5, -20)
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color.WHITE)
		marker.add_child(label)

func _clear_markers() -> void:
	for marker in waypoint_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	waypoint_markers.clear()

func is_active() -> bool:
	return state == EditorState.PLACING_WAYPOINTS
