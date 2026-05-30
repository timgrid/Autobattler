extends Node2D
## Interactive route editor. Click on map to place waypoints, create routes.

enum EditorState { INACTIVE, PLACING_WAYPOINTS }

var state: EditorState = EditorState.INACTIVE
var current_waypoints: Array[Vector2] = []
var current_route_name: String = ""
var waypoint_markers: Array[Sprite2D] = []
var preview_line: Line2D = null
var _route_counter: int = 0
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
	_route_counter += 1
	current_route_name = route_name if route_name != "" else "Маршрут %d" % (RouteManager.get_all_routes().size() + 1)
	current_waypoints.clear()
	_clear_markers()
	state = EditorState.PLACING_WAYPOINTS
	preview_line.visible = true
	preview_line.clear_points()
	EventBus.notification_requested.emit("🗺 Режим редактора маршрутов: кликайте ЛКМ для расстановки точек, ПКМ для завершения", "info")

func cancel_editing() -> void:
	state = EditorState.INACTIVE
	current_waypoints.clear()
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
			if current_waypoints.size() >= 2:
				_finish_route()
			else:
				EventBus.notification_requested.emit("Нужно минимум 2 точки для маршрута!", "warning")
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			cancel_editing()
			EventBus.notification_requested.emit("Редактирование отменено", "info")
			get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion and state == EditorState.PLACING_WAYPOINTS and not current_waypoints.is_empty():
		_update_preview(get_global_mouse_position())

func _place_waypoint(pos: Vector2) -> void:
	current_waypoints.append(pos)
	var marker := Sprite2D.new()
	marker.texture = waypoint_tex
	marker.position = pos
	marker.scale = Vector2(1.5, 1.5)
	marker.modulate = Color(0.3, 0.8, 1.0)
	add_child(marker)
	waypoint_markers.append(marker)

	var label := Label.new()
	label.text = str(current_waypoints.size())
	label.position = Vector2(-5, -20)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color.WHITE)
	marker.add_child(label)

	preview_line.add_point(pos)
	EventBus.notification_requested.emit("Точка %d добавлена" % current_waypoints.size(), "info")

func _update_preview(mouse_pos: Vector2) -> void:
	var total_points: int = current_waypoints.size()
	while preview_line.get_point_count() > total_points:
		preview_line.remove_point(preview_line.get_point_count() - 1)
	if preview_line.get_point_count() == total_points:
		preview_line.add_point(mouse_pos)
	else:
		preview_line.set_point_position(total_points, mouse_pos)

func _finish_route() -> void:
	var covered_districts: Array[int] = []
	for district: DistrictData in DistrictManager.get_all_districts():
		for waypoint: Vector2 in current_waypoints:
			if district.contains_point(waypoint):
				if district.id not in covered_districts:
					covered_districts.append(district.id)
				break

	var route := RouteManager.create_route(current_route_name, current_waypoints.duplicate(), true)
	RouteManager.set_covered_districts(route.id, covered_districts)

	var district_names: Array[String] = []
	for district_id: int in covered_districts:
		var district: DistrictData = DistrictManager.get_district(district_id)
		if district:
			district_names.append(district.district_name)
	var coverage_text: String = ", ".join(district_names) if not district_names.is_empty() else "нет"

	EventBus.notification_requested.emit(
		"✅ Маршрут '%s' создан! %d точек, покрытие: %s" % [current_route_name, current_waypoints.size(), coverage_text],
		"success"
	)

	state = EditorState.INACTIVE
	_clear_markers()
	preview_line.visible = false
	preview_line.clear_points()
	current_waypoints.clear()
	route_created.emit(route)
	editor_closed.emit()

func _clear_markers() -> void:
	for marker in waypoint_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	waypoint_markers.clear()

func is_active() -> bool:
	return state == EditorState.PLACING_WAYPOINTS
