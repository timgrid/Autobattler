extends Node2D
## Interactive route editor. Clicks snap to the generated road graph.

const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")
const WAYPOINT_MARKER_PATH := "res://assets/sprites/map/waypoint_marker.svg"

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
signal editing_state_changed(active: bool)
signal control_point_count_changed(count: int)

func _ready() -> void:
	waypoint_tex = load(WAYPOINT_MARKER_PATH)
	_create_preview_line()
	EventBus.game_loaded.connect(func(_slot: int): _cancel_for_rehydration())
	EventBus.new_game_requested.connect(_cancel_for_rehydration)

func _cancel_for_rehydration() -> void:
	if state != EditorState.INACTIVE:
		cancel_editing()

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
	editing_state_changed.emit(true)
	control_point_count_changed.emit(0)
	preview_line.visible = true
	preview_line.clear_points()
	_refresh_route_annotations()
	EventBus.notification_requested.emit("Режим редактора маршрутов: ЛКМ добавляет дорожные точки, ПКМ завершает маршрут.", "info")

func cancel_editing() -> void:
	state = EditorState.INACTIVE
	editing_state_changed.emit(false)
	control_point_count_changed.emit(0)
	current_waypoints.clear()
	current_control_node_ids.clear()
	current_node_ids.clear()
	_clear_markers()
	preview_line.visible = false
	preview_line.clear_points()
	_refresh_route_annotations()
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
			EventBus.notification_requested.emit("Эти точки не соединены дорожной сетью.", "danger")
			return
		for node_id in stitched_path.slice(1):
			current_node_ids.append(node_id)
	else:
		current_node_ids.append(snapped_node_id)
	current_control_node_ids.append(snapped_node_id)
	control_point_count_changed.emit(current_control_node_ids.size())

	_rebuild_route_points_from_nodes()
	_rebuild_markers()
	preview_line.points = PackedVector2Array(current_waypoints)
	_refresh_route_annotations(current_node_ids)
	EventBus.notification_requested.emit("Дорожная точка %d добавлена." % current_control_node_ids.size(), "info")

func _update_preview(world_pos: Vector2) -> void:
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return

	var snapped_node_id := CityNavigationScript.get_nearest_node_id(layout, world_pos, 48.0)
	var preview_points := current_waypoints.duplicate()
	var preview_node_ids := current_node_ids.duplicate()
	if snapped_node_id >= 0 and not current_node_ids.is_empty():
		var stitched_path: Array[int] = CityNavigationScript.find_path_node_ids(layout, current_node_ids[-1], snapped_node_id)
		if not stitched_path.is_empty():
			var stitched_points := CityNavigationScript.build_positions_for_node_ids(layout, stitched_path)
			for point in stitched_points.slice(1):
				preview_points.append(point)
			for node_id in stitched_path.slice(1):
				preview_node_ids.append(node_id)
	preview_line.points = PackedVector2Array(preview_points)
	_refresh_route_annotations(preview_node_ids)

func finish_editing() -> void:
	if current_control_node_ids.size() < 2:
		EventBus.notification_requested.emit("Нужно минимум 2 дорожные точки для маршрута.", "warning")
		return
	_finish_route()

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
	editing_state_changed.emit(false)
	control_point_count_changed.emit(0)
	current_waypoints.clear()
	current_control_node_ids.clear()
	current_node_ids.clear()
	_clear_markers()
	preview_line.visible = false
	preview_line.clear_points()
	_refresh_route_annotations()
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

func undo_last_waypoint() -> void:
	if current_control_node_ids.is_empty():
		return
	current_control_node_ids.pop_back()
	current_node_ids.clear()
	var layout = DistrictManager.get_current_layout()
	if layout == null:
		return
	for node_id in current_control_node_ids:
		if current_node_ids.is_empty():
			current_node_ids.append(node_id)
			continue
		var stitched_path: Array[int] = CityNavigationScript.find_path_node_ids(layout, current_node_ids[-1], node_id)
		for stitched_node_id in stitched_path.slice(1):
			current_node_ids.append(stitched_node_id)
	_rebuild_route_points_from_nodes()
	_rebuild_markers()
	preview_line.points = PackedVector2Array(current_waypoints)
	control_point_count_changed.emit(current_control_node_ids.size())
	_refresh_route_annotations(current_node_ids)

func _refresh_route_annotations(node_ids: Array[int] = []) -> void:
	DistrictManager.clear_layout_annotations()
	if state != EditorState.PLACING_WAYPOINTS:
		_refresh_city_map_annotations()
		return

	var layout = DistrictManager.get_current_layout()
	if layout == null:
		_refresh_city_map_annotations()
		return

	var effective_node_ids: Array[int] = node_ids if not node_ids.is_empty() else current_node_ids
	if not effective_node_ids.is_empty():
		DistrictManager.set_layout_probe_nodes(effective_node_ids)

	var route_points: Array[Vector2] = []
	if not effective_node_ids.is_empty():
		route_points = CityNavigationScript.build_positions_for_node_ids(layout, effective_node_ids)
	else:
		route_points = current_waypoints.duplicate()

	for district: DistrictData in DistrictManager.get_all_districts():
		for point in route_points:
			if district.contains_point(point):
				DistrictManager.mark_layout_district(district.id)
				break

	_refresh_city_map_annotations()

func _refresh_city_map_annotations() -> void:
	var city_map := get_tree().root.find_child("CityMap", true, false)
	if city_map and city_map.has_method("refresh_layout_annotations"):
		city_map.refresh_layout_annotations()
