extends Node2D
## Initializes and visually represents the city map with districts and buildings.

@onready var districts_node: Node2D = $Districts
@onready var buildings_node: Node2D = $Buildings
@onready var route_editor: Node2D = $RouteEditor

var _tooltip: Node = null  # MapTooltip reference

var _district_sprites: Dictionary = {}  # district_id -> Sprite2D
var _district_labels: Dictionary = {}   # district_id -> Label
var _route_lines: Array[Line2D] = []
var _squad_markers: Dictionary = {}     # squad_id -> Sprite2D
var _crime_markers_map: Dictionary = {} # crime_id -> Sprite2D

func _ready() -> void:
	_build_map()
	EventBus.squad_dispatched.connect(_on_squad_changed)
	EventBus.squad_returned.connect(_on_squad_changed)
	EventBus.crime_occurred.connect(_on_crime_occurred)
	EventBus.crime_resolved.connect(_on_crime_resolved)
	InvestigationManager.investigation_opened.connect(_on_investigation_opened)
	InvestigationManager.investigation_resolved.connect(_on_investigation_resolved)
	# Find tooltip
	call_deferred("_find_tooltip")

func _find_tooltip() -> void:
	_tooltip = get_tree().root.find_child("MapTooltip", true, false)

func _on_squad_changed(_squad: SquadData) -> void:
	_update_routes_and_markers()

func _build_map() -> void:
	# Ensure districts are set up
	if DistrictManager.get_all_districts().is_empty():
		DistrictManager.setup_default_districts()
	if FactionManager.get_all_factions().is_empty():
		FactionManager.setup_default_factions()
	if BuildingManager.get_all_buildings().is_empty():
		BuildingManager.setup_default_buildings()

	# Create visual for each district
	for district: DistrictData in DistrictManager.get_all_districts():
		_create_district_visual(district)

	# Add key buildings
	_add_building("Казарма", Vector2(80, 180), "res://assets/sprites/map/building_barracks.png")
	_add_building("Тюрьма", Vector2(160, 160), "res://assets/sprites/map/building_prison.png")
	_add_building("Таверна", Vector2(500, 200), "res://assets/sprites/map/building_tavern.png")
	_add_building("Рынок", Vector2(520, 140), "res://assets/sprites/map/building_tavern.png")
	_add_building("Таверна", Vector2(300, 480), "res://assets/sprites/map/building_tavern.png")

func _create_district_visual(district: DistrictData) -> void:
	# District background sprite
	var sprite := Sprite2D.new()
	sprite.name = "District_%d" % district.id
	sprite.position = district.map_position + district.map_size / 2.0
	sprite.centered = true

	var tex_path: String
	match district.district_type:
		DistrictData.DistrictType.RESIDENTIAL:
			tex_path = "res://assets/sprites/map/district_residential.png"
		DistrictData.DistrictType.COMMERCIAL:
			tex_path = "res://assets/sprites/map/district_commercial.png"
		DistrictData.DistrictType.SLUMS:
			tex_path = "res://assets/sprites/map/district_slums.png"
		DistrictData.DistrictType.PORT:
			tex_path = "res://assets/sprites/map/district_commercial.png" # Fallback
		DistrictData.DistrictType.TEMPLE:
			tex_path = "res://assets/sprites/map/district_residential.png" # Fallback
		DistrictData.DistrictType.PALACE:
			tex_path = "res://assets/sprites/map/district_commercial.png" # Fallback
		_:
			tex_path = "res://assets/sprites/map/district_residential.png"

	var tex: Texture2D = load(tex_path)
	sprite.texture = tex

	# Scale sprite to match district size
	if tex:
		var scale_x: float = district.map_size.x / tex.get_width()
		var scale_y: float = district.map_size.y / tex.get_height()
		sprite.scale = Vector2(scale_x, scale_y)

	districts_node.add_child(sprite)
	_district_sprites[district.id] = sprite

	# District name label
	var label := Label.new()
	label.name = "Label_%d" % district.id
	label.text = district.district_name
	label.position = district.map_position + Vector2(10, 5)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_font_size_override("font_size", 16)
	districts_node.add_child(label)
	_district_labels[district.id] = label

	# Danger indicator
	var danger_label := Label.new()
	danger_label.name = "Danger_%d" % district.id
	danger_label.position = district.map_position + Vector2(10, 25)
	danger_label.add_theme_font_size_override("font_size", 12)
	_update_danger_label(danger_label, district)
	districts_node.add_child(danger_label)

func _update_danger_label(label: Label, district: DistrictData) -> void:
	var danger: String = district.get_danger_level()
	match danger:
		"low":
			label.text = "⚔ Угроза: Низкая"
			label.add_theme_color_override("font_color", Color.GREEN)
		"medium":
			label.text = "⚔ Угроза: Средняя"
			label.add_theme_color_override("font_color", Color.YELLOW)
		"high":
			label.text = "⚔ Угроза: Высокая"
			label.add_theme_color_override("font_color", Color.ORANGE)
		"critical":
			label.text = "⚔ Угроза: Критическая"
			label.add_theme_color_override("font_color", Color.RED)

func _add_building(building_name: String, pos: Vector2, icon_path: String) -> void:
	var sprite := Sprite2D.new()
	sprite.name = building_name.replace(" ", "_")
	sprite.position = pos
	sprite.texture = load(icon_path)
	sprite.scale = Vector2(1.5, 1.5)
	buildings_node.add_child(sprite)

	# Building label
	var label := Label.new()
	label.text = building_name
	label.position = pos + Vector2(-30, 40)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_font_size_override("font_size", 11)
	buildings_node.add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	# Don't handle clicks if route editor is active
	if route_editor and route_editor.is_active():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var world_pos: Vector2 = get_global_mouse_position()
			var screen_pos: Vector2 = mb.position

			# Check investigation markers (highest priority)
			for inv_id: int in _inv_markers_map:
				var marker: Sprite2D = _inv_markers_map[inv_id]
				if marker and is_instance_valid(marker):
					if marker.position.distance_to(world_pos) < 28:
						var inv = null
						for i in InvestigationManager.active_investigations:
							if i.investigation_id == inv_id: inv = i
						if inv:
							EventBus.notification_requested.emit("Расследование: " + inv.title + " (откройте меню Сырск)", "info")
						return

			# Check crime markers second
			for crime_id: int in _crime_markers_map:
				var marker: Sprite2D = _crime_markers_map[crime_id]
				if marker and is_instance_valid(marker):
					if marker.position.distance_to(world_pos) < 24:
						var crime: CrimeEvent = CrimeManager.get_crime(crime_id)
						if crime and _tooltip:
							_tooltip.show_crime_info(crime, screen_pos)
							return

			# Check buildings
			for child in buildings_node.get_children():
				if child is Sprite2D:
					if child.position.distance_to(world_pos) < 40:
						var bname: String = child.name.replace("_", " ")
						if _tooltip:
							_tooltip.show_building_info(bname, screen_pos)
						return

			# Check districts
			for district: DistrictData in DistrictManager.get_all_districts():
				var rect := Rect2(district.map_position, district.map_size)
				if rect.has_point(world_pos):
					if _tooltip:
						_tooltip.show_district_info(district, screen_pos)
					return

			# Clicked empty space — hide tooltip
			if _tooltip:
				_tooltip.hide_tooltip()

func _process(_delta: float) -> void:
	_update_squad_positions()

func _update_routes_and_markers() -> void:
	# Clear old route lines
	for line in _route_lines:
		if is_instance_valid(line):
			line.queue_free()
	_route_lines.clear()

	# Clear old squad markers
	for marker in _squad_markers.values():
		if is_instance_valid(marker):
			marker.queue_free()
	_squad_markers.clear()

	# Draw routes for active squads
	for squad: SquadData in SquadManager.get_active_squads():
		var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
		if route and route.waypoints.size() >= 2:
			_draw_route(route)
			_create_squad_marker(squad)

func _draw_route(route: PatrolRoute) -> void:
	var line := Line2D.new()
	line.width = 2.5
	line.default_color = Color(0.3, 0.5, 1.0, 0.6)
	line.antialiased = true
	var points: PackedVector2Array = PackedVector2Array()
	for wp: Vector2 in route.waypoints:
		points.append(wp)
	if route.is_loop and route.waypoints.size() > 2:
		points.append(route.waypoints[0])
	line.points = points
	var route_node: Node2D = get_node_or_null("PatrolRoutes")
	if route_node:
		route_node.add_child(line)
	_route_lines.append(line)

func _create_squad_marker(squad: SquadData) -> void:
	var marker := Sprite2D.new()
	marker.texture = load("res://assets/sprites/map/waypoint_marker.png")
	marker.scale = Vector2(1.5, 1.5)
	marker.modulate = Color(0.2, 1.0, 0.4)
	var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
	if route:
		marker.position = route.get_position_at(squad.patrol_progress)
	var route_node: Node2D = get_node_or_null("PatrolRoutes")
	if route_node:
		route_node.add_child(marker)
	_squad_markers[squad.id] = marker

	# Squad name label
	var label := Label.new()
	label.text = squad.squad_name
	label.position = Vector2(-40, -24)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
	marker.add_child(label)

func _update_squad_positions() -> void:
	for squad: SquadData in SquadManager.get_active_squads():
		var marker: Sprite2D = _squad_markers.get(squad.id)
		if marker and is_instance_valid(marker):
			var route: PatrolRoute = RouteManager.get_route(squad.patrol_route_id)
			if route:
				marker.position = route.get_position_at(squad.patrol_progress)

func _on_crime_occurred(crime: CrimeEvent) -> void:
	var marker := Sprite2D.new()
	marker.texture = load("res://assets/sprites/map/crime_marker.png")
	marker.position = crime.location
	marker.scale = Vector2(1.2, 1.2)
	var crimes_node: Node2D = get_node_or_null("CrimeMarkers")
	if crimes_node:
		crimes_node.add_child(marker)
	_crime_markers_map[crime.id] = marker

func _on_crime_resolved(crime: CrimeEvent, _result: CombatResult) -> void:
	var marker: Sprite2D = _crime_markers_map.get(crime.id)
	if marker and is_instance_valid(marker):
		marker.queue_free()
	_crime_markers_map.erase(crime.id)

var _inv_markers_map: Dictionary = {}

func _on_investigation_opened(inv: InvestigationData) -> void:
	var marker := Sprite2D.new()
	marker.texture = load("res://assets/sprites/map/crime_marker.png")
	marker.position = inv.location
	marker.scale = Vector2(1.5, 1.5)
	var crimes_node: Node2D = get_node_or_null("CrimeMarkers")
	if crimes_node:
		crimes_node.add_child(marker)
		
	match inv.crime_type:
		"murder": marker.modulate = Color(0.8, 0.2, 0.2)
		"kidnapping": marker.modulate = Color(0.2, 0.4, 0.8)
		"smuggling": marker.modulate = Color(0.8, 0.8, 0.2)
		"conspiracy": marker.modulate = Color(0.6, 0.2, 0.8)
		_: marker.modulate = Color(0.8, 0.2, 0.8)
		
	_inv_markers_map[inv.investigation_id] = marker

func _on_investigation_resolved(inv: InvestigationData, _success: bool) -> void:
	var marker: Sprite2D = _inv_markers_map.get(inv.investigation_id)
	if marker and is_instance_valid(marker):
		marker.queue_free()
	_inv_markers_map.erase(inv.investigation_id)
