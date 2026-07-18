class_name CityLayoutGenerator
extends RefCounted
## Seeded procedural city generator inspired by Watabou-style settlements.

const CityLayoutDataScript := preload("res://scripts/data/city_layout_data.gd")
const CityDistrictLayoutDataScript := preload("res://scripts/data/city_district_layout_data.gd")
const CityBuildingLayoutDataScript := preload("res://scripts/data/city_building_layout_data.gd")
const CityRoadNodeDataScript := preload("res://scripts/data/city_road_node_data.gd")
const CityRoadEdgeDataScript := preload("res://scripts/data/city_road_edge_data.gd")
const CityNavigationScript := preload("res://scripts/utils/city_navigation.gd")
const CityRoadTopologyScript := preload("res://scripts/utils/city_road_topology.gd")

const PRESET_ORDER := [
	"compact_port_city",
	"walled_market_town",
	"temple_civic_city",
	"slum_heavy_river_city",
]

const PRESET_SPECS := {
	"compact_port_city": {
		"label": "Compact Port City",
		"water_archetype": "coast",
		"density_profile": "waterfront_pressure",
		"city_margin": 56.0,
		"building_density_mult": 1.08,
		"road_clearance_bias": -2.0,
		"alley_bonus": 0,
		"arterial_jitter_scale": 0.80,
		"street_jitter_scale": 0.90,
		"alley_jitter_scale": 0.80,
		"street_spine_bonus": 1,
		"extra_dock_connectors": true,
		"anchor_overrides": {
			DistrictData.DistrictType.PORT: Vector2(0.78, 0.76),
			DistrictData.DistrictType.COMMERCIAL: Vector2(0.64, 0.31),
			DistrictData.DistrictType.SLUMS: Vector2(0.33, 0.77),
		},
	},
	"walled_market_town": {
		"label": "Walled Market Town",
		"water_archetype": "inland",
		"density_profile": "structured",
		"enclosure_mode": "palisade",
		"city_margin": 72.0,
		"building_density_mult": 0.94,
		"road_clearance_bias": 4.0,
		"alley_bonus": -1,
		"arterial_jitter_scale": 0.55,
		"street_jitter_scale": 0.70,
		"alley_jitter_scale": 0.70,
		"street_spine_bonus": 0,
		"extra_market_spokes": true,
		"anchor_overrides": {
			DistrictData.DistrictType.COMMERCIAL: Vector2(0.53, 0.36),
			DistrictData.DistrictType.PALACE: Vector2(0.50, 0.19),
			DistrictData.DistrictType.TEMPLE: Vector2(0.31, 0.39),
			DistrictData.DistrictType.PORT: Vector2(0.71, 0.69),
		},
	},
	"temple_civic_city": {
		"label": "Temple Civic City",
		"water_archetype": "inland",
		"density_profile": "ceremonial",
		"city_margin": 60.0,
		"building_density_mult": 0.98,
		"road_clearance_bias": 2.0,
		"alley_bonus": 0,
		"arterial_jitter_scale": 0.45,
		"street_jitter_scale": 0.70,
		"alley_jitter_scale": 0.75,
		"street_spine_bonus": 0,
		"ceremonial_spokes": true,
		"anchor_overrides": {
			DistrictData.DistrictType.TEMPLE: Vector2(0.41, 0.28),
			DistrictData.DistrictType.PALACE: Vector2(0.57, 0.24),
			DistrictData.DistrictType.COMMERCIAL: Vector2(0.63, 0.43),
			DistrictData.DistrictType.SLUMS: Vector2(0.25, 0.74),
		},
	},
	"slum_heavy_river_city": {
		"label": "Slum Heavy River City",
		"water_archetype": "river_bank",
		"density_profile": "river_sprawl",
		"city_margin": 52.0,
		"building_density_mult": 1.18,
		"road_clearance_bias": -4.0,
		"alley_bonus": 2,
		"arterial_jitter_scale": 1.10,
		"street_jitter_scale": 1.20,
		"alley_jitter_scale": 1.30,
		"street_spine_bonus": 2,
		"extra_slum_spill": true,
		"anchor_overrides": {
			DistrictData.DistrictType.SLUMS: Vector2(0.23, 0.80),
			DistrictData.DistrictType.PORT: Vector2(0.82, 0.78),
			DistrictData.DistrictType.COMMERCIAL: Vector2(0.64, 0.35),
			DistrictData.DistrictType.RESIDENTIAL: Vector2(0.31, 0.31),
		},
	},
}

const GRID_STEP := 48.0
const DISTRICT_SPECS := [
	{
		"name": "Жилой квартал",
		"type": DistrictData.DistrictType.RESIDENTIAL,
		"population": 620,
		"wealth": 3,
		"crime": 0.25,
		"anchor_ratio": Vector2(0.28, 0.34),
	},
	{
		"name": "Торговый район",
		"type": DistrictData.DistrictType.COMMERCIAL,
		"population": 420,
		"wealth": 4,
		"crime": 0.35,
		"anchor_ratio": Vector2(0.66, 0.30),
	},
	{
		"name": "Трущобы",
		"type": DistrictData.DistrictType.SLUMS,
		"population": 360,
		"wealth": 1,
		"crime": 0.60,
		"anchor_ratio": Vector2(0.30, 0.74),
	},
	{
		"name": "Порт",
		"type": DistrictData.DistrictType.PORT,
		"population": 300,
		"wealth": 2,
		"crime": 0.45,
		"anchor_ratio": Vector2(0.75, 0.73),
	},
	{
		"name": "Храмовый квартал",
		"type": DistrictData.DistrictType.TEMPLE,
		"population": 220,
		"wealth": 4,
		"crime": 0.15,
		"anchor_ratio": Vector2(0.15, 0.58),
	},
	{
		"name": "Дворцовый квартал",
		"type": DistrictData.DistrictType.PALACE,
		"population": 160,
		"wealth": 5,
		"crime": 0.10,
		"anchor_ratio": Vector2(0.50, 0.13),
	},
]

const LANDMARK_SPECS := [
	{"id": "city_hall", "district_type": DistrictData.DistrictType.PALACE, "icon": "res://assets/sprites/map/building_city_hall.svg", "size": Vector2(24, 19)},
	{"id": "barracks", "district_type": DistrictData.DistrictType.PALACE, "icon": "res://assets/sprites/map/building_barracks.svg", "size": Vector2(25, 20)},
	{"id": "prison", "district_type": DistrictData.DistrictType.PALACE, "icon": "res://assets/sprites/map/building_prison.svg", "size": Vector2(21, 17)},
	{"id": "armory", "district_type": DistrictData.DistrictType.PALACE, "icon": ""},
	{"id": "court", "district_type": DistrictData.DistrictType.PALACE, "icon": ""},
	{"id": "library", "district_type": DistrictData.DistrictType.TEMPLE, "icon": "res://assets/sprites/map/building_library.svg"},
	{"id": "temple_b", "district_type": DistrictData.DistrictType.TEMPLE, "icon": "res://assets/sprites/map/building_temple.svg", "size": Vector2(24, 19)},
	{"id": "archive", "district_type": DistrictData.DistrictType.TEMPLE, "icon": ""},
	{"id": "market", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": "res://assets/sprites/map/building_market.svg", "size": Vector2(24, 19)},
	{"id": "warehouse", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": "res://assets/sprites/map/building_warehouse.svg"},
	{"id": "forge", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": "res://assets/sprites/map/building_forge.svg"},
	{"id": "alchemy", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": ""},
	{"id": "rookery", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": ""},
	{"id": "tavern", "district_type": DistrictData.DistrictType.COMMERCIAL, "icon": "res://assets/sprites/map/building_tavern.svg"},
	{"id": "stables", "district_type": DistrictData.DistrictType.RESIDENTIAL, "icon": ""},
	{"id": "infirmary", "district_type": DistrictData.DistrictType.RESIDENTIAL, "icon": ""},
	{"id": "training", "district_type": DistrictData.DistrictType.RESIDENTIAL, "icon": ""},
	{"id": "watchtower", "district_type": DistrictData.DistrictType.PORT, "icon": "res://assets/sprites/map/building_watchtower.svg"},
	{"id": "wall", "district_type": DistrictData.DistrictType.PORT, "icon": "res://assets/sprites/map/building_wall.svg"},
	{"id": "arena", "district_type": DistrictData.DistrictType.SLUMS, "icon": "res://assets/sprites/map/building_arena.svg"},
]

var _rng := RandomNumberGenerator.new()

static func get_preset_ids() -> Array:
	var result: Array = []
	for preset_id in PRESET_ORDER:
		result.append(String(preset_id))
	return result

static func get_preset_label(preset_id: String) -> String:
	var preset: Dictionary = PRESET_SPECS.get(preset_id, {})
	return preset.get("label", preset_id)

func generate(seed: int, settings: Dictionary):
	_rng.seed = seed
	var layout = CityLayoutDataScript.new()
	layout.seed = seed
	layout.generator_version = 22
	var preset_id: String = settings.get("preset_id", PRESET_ORDER[0])
	var preset: Dictionary = PRESET_SPECS.get(preset_id, PRESET_SPECS[PRESET_ORDER[0]])
	layout.preset_id = preset_id
	layout.water_archetype = String(settings.get("water_archetype", preset.get("water_archetype", "inland")))
	layout.density_profile = String(settings.get("density_profile", preset.get("density_profile", "balanced")))
	layout.fragment_mode = String(settings.get("fragment_mode", "none"))
	layout.enclosure_mode = String(settings.get("enclosure_mode", preset.get("enclosure_mode", "none")))
	layout.city_size = settings.get("city_size", Vector2(960, 720))

	var city_margin: float = settings.get("city_margin", preset.get("city_margin", 64.0))
	var district_inset: float = settings.get("district_inset", 8.0)
	var building_density: float = settings.get("building_density", 1.0) * preset.get("building_density_mult", 1.0)
	var road_clearance: float = settings.get("road_clearance", 24.0) + preset.get("road_clearance_bias", 0.0)

	var city_center: Vector2 = layout.city_size / 2.0
	var anchors := _generate_anchors(layout.city_size, city_center, preset, layout.water_archetype)
	var density_field := _build_density_field(layout, preset, anchors)
	var focal_space := _build_focal_space(layout, anchors, density_field)
	layout.focal_space_type = String(focal_space.get("type", "none"))
	layout.focal_space_position = focal_space.get("position", city_center)
	layout.focal_space_radius = float(focal_space.get("radius", 0.0))
	layout.water_polygons = _build_water_geometry(layout, preset, anchors, focal_space)
	var arterial_skeleton := _build_arterial_skeleton(layout.city_size, anchors, preset, layout.water_archetype, focal_space)
	var district_cells := _assign_grid_cells(layout.city_size, city_margin, anchors, arterial_skeleton, density_field, layout.water_polygons)

	layout.district_layouts = _build_core_district_layouts(district_cells, anchors, district_inset)
	var road_records := _build_roads(layout.city_size, anchors, layout.district_layouts, preset, arterial_skeleton, density_field)
	road_records = _repair_road_records(road_records)
	road_records = _smooth_road_records(road_records)
	road_records = _repair_road_records(road_records)
	road_records = _apply_bridge_hierarchy(road_records, layout.water_polygons)
	road_records = CityRoadTopologyScript.split_at_grade_intersections(road_records)
	layout.road_paths = _extract_road_paths(road_records)
	var graph_data := _build_road_graph(road_records)
	layout.road_nodes = graph_data.get("nodes", [])
	layout.road_edges = graph_data.get("edges", [])
	CityRoadTopologyScript.classify_intersections(layout.road_nodes, layout.road_edges)
	_attach_navigation_references(layout)
	layout.secondary_district_layouts = _build_secondary_district_layouts(layout.district_layouts)
	layout.periphery_layouts = _build_periphery_layouts(layout)
	_repair_layout_tissue(layout, density_field)
	_apply_fragment_mode(layout)
	_apply_enclosure_mode(layout, density_field, focal_space)
	layout.building_layouts = _build_buildings(layout, building_density, road_clearance, density_field)
	return layout

func _build_density_field(layout, preset: Dictionary, anchors: Array[Dictionary]) -> Dictionary:
	var district_density_mult_by_type := {}
	var district_spine_bonus_by_type := {}
	var district_alley_bonus_by_type := {}
	var periphery_roadside_count_by_type := {}
	var center_pull_mult := 1.0
	var edge_pull_mult := 1.0
	var waterfront_pull_mult := 1.0

	match String(layout.density_profile):
		"waterfront_pressure":
			district_density_mult_by_type = {
				DistrictData.DistrictType.PORT: 1.18,
				DistrictData.DistrictType.COMMERCIAL: 1.10,
				DistrictData.DistrictType.SLUMS: 1.06,
				DistrictData.DistrictType.RESIDENTIAL: 0.94,
			}
			district_spine_bonus_by_type = {
				DistrictData.DistrictType.PORT: 1,
				DistrictData.DistrictType.COMMERCIAL: 1,
			}
			district_alley_bonus_by_type = {
				DistrictData.DistrictType.PORT: 1,
				DistrictData.DistrictType.COMMERCIAL: 1,
			}
			periphery_roadside_count_by_type = {
				DistrictData.DistrictType.PORT: 4,
				DistrictData.DistrictType.RESIDENTIAL: 3,
			}
			center_pull_mult = 1.05
			edge_pull_mult = 0.92
			waterfront_pull_mult = 1.25
		"structured":
			district_density_mult_by_type = {
				DistrictData.DistrictType.PALACE: 1.08,
				DistrictData.DistrictType.COMMERCIAL: 1.05,
				DistrictData.DistrictType.SLUMS: 0.90,
				DistrictData.DistrictType.PORT: 0.92,
			}
			district_spine_bonus_by_type = {
				DistrictData.DistrictType.COMMERCIAL: 1,
				DistrictData.DistrictType.PALACE: 1,
			}
			district_alley_bonus_by_type = {
				DistrictData.DistrictType.SLUMS: -1,
				DistrictData.DistrictType.PORT: -1,
			}
			center_pull_mult = 1.18
			edge_pull_mult = 0.88
		"ceremonial":
			district_density_mult_by_type = {
				DistrictData.DistrictType.TEMPLE: 1.10,
				DistrictData.DistrictType.PALACE: 1.08,
				DistrictData.DistrictType.COMMERCIAL: 1.02,
				DistrictData.DistrictType.SLUMS: 0.88,
			}
			district_spine_bonus_by_type = {
				DistrictData.DistrictType.TEMPLE: 1,
				DistrictData.DistrictType.PALACE: 1,
			}
			district_alley_bonus_by_type = {
				DistrictData.DistrictType.TEMPLE: -1,
				DistrictData.DistrictType.PALACE: -1,
			}
			center_pull_mult = 1.20
			edge_pull_mult = 0.84
		"river_sprawl":
			district_density_mult_by_type = {
				DistrictData.DistrictType.SLUMS: 1.24,
				DistrictData.DistrictType.PORT: 1.10,
				DistrictData.DistrictType.RESIDENTIAL: 0.96,
				DistrictData.DistrictType.PALACE: 0.90,
			}
			district_spine_bonus_by_type = {
				DistrictData.DistrictType.SLUMS: 1,
				DistrictData.DistrictType.PORT: 1,
			}
			district_alley_bonus_by_type = {
				DistrictData.DistrictType.SLUMS: 2,
				DistrictData.DistrictType.PORT: 1,
			}
			periphery_roadside_count_by_type = {
				DistrictData.DistrictType.SLUMS: 5,
				DistrictData.DistrictType.PORT: 4,
			}
			center_pull_mult = 0.94
			edge_pull_mult = 1.16
			waterfront_pull_mult = 1.18

	return {
		"profile": layout.density_profile,
		"district_density_mult_by_type": district_density_mult_by_type,
		"district_spine_bonus_by_type": district_spine_bonus_by_type,
		"district_alley_bonus_by_type": district_alley_bonus_by_type,
		"periphery_roadside_count_by_type": periphery_roadside_count_by_type,
		"center_pull_mult": center_pull_mult,
		"edge_pull_mult": edge_pull_mult,
		"waterfront_pull_mult": waterfront_pull_mult,
	}

func _build_focal_space(layout, anchors: Array[Dictionary], density_field: Dictionary) -> Dictionary:
	var anchors_by_type := _map_anchors_by_type(anchors)
	var city_center: Vector2 = layout.city_size / 2.0
	var commercial = anchors_by_type.get(DistrictData.DistrictType.COMMERCIAL)
	var palace = anchors_by_type.get(DistrictData.DistrictType.PALACE)
	var temple = anchors_by_type.get(DistrictData.DistrictType.TEMPLE)
	var port = anchors_by_type.get(DistrictData.DistrictType.PORT)
	var slums = anchors_by_type.get(DistrictData.DistrictType.SLUMS)
	var residential = anchors_by_type.get(DistrictData.DistrictType.RESIDENTIAL)
	var position := city_center
	var focal_type := "market_square"
	var radius := 34.0

	if layout.enclosure_mode == "palisade" and layout.density_profile == "structured":
		focal_type = "gate_square"
		if commercial and palace and residential:
			position = (commercial["position"] + palace["position"] + residential["position"]) / 3.0
		elif commercial and palace:
			position = commercial["position"].lerp(palace["position"], 0.42)
		elif commercial and residential:
			position = residential["position"].lerp(commercial["position"], 0.58)
		radius = 38.0
	else:
		match layout.density_profile:
			"ceremonial":
				focal_type = "civic_square"
				if temple and palace and commercial:
					position = (temple["position"] + palace["position"] + commercial["position"]) / 3.0
				elif palace and commercial:
					position = palace["position"].lerp(commercial["position"], 0.45)
				radius = 40.0
			"structured":
				focal_type = "market_square"
				if commercial and palace:
					position = commercial["position"].lerp(palace["position"], 0.32)
				elif commercial:
					position = commercial["position"].lerp(city_center, 0.35)
				radius = 36.0
			"river_sprawl":
				focal_type = "bridge_focus"
				if commercial and slums and port:
					position = (commercial["position"] + slums["position"] + port["position"]) / 3.0
				elif commercial and port:
					position = commercial["position"].lerp(port["position"], 0.48)
				radius = 32.0
			_:
				match layout.water_archetype:
					"coast", "estuary":
						focal_type = "harbor_square"
						if commercial and port:
							position = commercial["position"].lerp(port["position"], 0.48)
						elif port and residential:
							position = residential["position"].lerp(port["position"], 0.58)
						radius = 36.0
					"confluence":
						focal_type = "confluence_focus"
						if commercial and slums and port:
							position = (commercial["position"] + slums["position"] + port["position"]) / 3.0
						elif commercial and residential:
							position = residential["position"].lerp(commercial["position"], 0.54)
						radius = 34.0
					"river_crossing", "river_bank":
						focal_type = "bridge_focus"
						if commercial and port:
							position = commercial["position"].lerp(port["position"], 0.42)
						elif port and residential:
							position = residential["position"].lerp(port["position"], 0.55)
						if layout.water_archetype == "river_crossing" and commercial and residential:
							position = residential["position"].lerp(commercial["position"], 0.58)
						radius = 34.0
					_:
						focal_type = "market_square"
						if commercial and residential:
							position = residential["position"].lerp(commercial["position"], 0.56)
						elif commercial:
							position = commercial["position"].lerp(city_center, 0.30)
						radius = 34.0

	position = position.clamp(Vector2(96.0, 96.0), layout.city_size - Vector2(96.0, 96.0))
	return {
		"type": focal_type,
		"position": position,
		"radius": radius,
	}

func _build_water_geometry(layout, preset: Dictionary, anchors: Array[Dictionary], focal_space: Dictionary) -> Array[PackedVector2Array]:
	var polygons: Array[PackedVector2Array] = []
	match layout.water_archetype:
		"coast":
			polygons.append(_build_coast_polygon(layout.city_size, preset))
		"river_bank":
			polygons.append(_build_river_polygon(layout.city_size, focal_space))
		"river_crossing":
			polygons.append(_build_river_crossing_polygon(layout.city_size, focal_space))
		"estuary":
			polygons.append(_build_estuary_coast_polygon(layout.city_size, preset))
			polygons.append(_build_estuary_river_polygon(layout.city_size, focal_space))
		"confluence":
			polygons.append(_build_confluence_main_river_polygon(layout.city_size, focal_space))
			polygons.append(_build_confluence_branch_river_polygon(layout.city_size, focal_space))
	return polygons

func _build_coast_polygon(city_size: Vector2, preset: Dictionary) -> PackedVector2Array:
	var shoreline_x := city_size.x * 0.79
	var jitter_scale: float = preset.get("arterial_jitter_scale", 1.0)
	var points := PackedVector2Array()
	points.append(Vector2(city_size.x, 0.0))
	points.append(Vector2(shoreline_x + 22.0, 0.0))
	for step in range(7):
		var t := float(step) / 6.0
		var y := lerpf(0.0, city_size.y, t)
		var local_shore_x := shoreline_x \
			+ sin(t * TAU * 1.25 + 0.35) * 26.0 * jitter_scale \
			+ cos(t * TAU * 2.1) * 12.0
		points.append(Vector2(local_shore_x, y))
	points.append(Vector2(city_size.x, city_size.y))
	return points

func _build_river_polygon(city_size: Vector2, focal_space: Dictionary) -> PackedVector2Array:
	var center_x := city_size.x * 0.67
	var top_x := center_x - 54.0
	var bottom_x := center_x + 34.0
	var focal_position: Vector2 = focal_space.get("position", city_size / 2.0)
	var width_top := 72.0
	var width_mid := 88.0
	var width_bottom := 78.0
	var left_bank := PackedVector2Array()
	var right_bank := PackedVector2Array()
	for step in range(7):
		var t := float(step) / 6.0
		var y := lerpf(0.0, city_size.y, t)
		var axis_x := lerpf(top_x, bottom_x, t)
		axis_x += sin(t * TAU * 1.35 + 0.2) * 18.0
		axis_x += cos(t * TAU * 2.4 + 0.8) * 10.0
		var focus_pull := clampf(1.0 - absf(y - focal_position.y) / 170.0, 0.0, 1.0)
		axis_x = lerpf(axis_x, focal_position.x + 16.0, focus_pull * 0.25)
		var width := lerpf(width_top, width_bottom, t)
		width = lerpf(width, width_mid, 1.0 - absf(t - 0.5) * 2.0)
		left_bank.append(Vector2(axis_x - width * 0.5, y))
		right_bank.append(Vector2(axis_x + width * 0.5, y))
	for index in range(right_bank.size() - 1, -1, -1):
		left_bank.append(right_bank[index])
	return left_bank

func _build_river_crossing_polygon(city_size: Vector2, focal_space: Dictionary) -> PackedVector2Array:
	var center_x := city_size.x * 0.50
	var top_x := center_x - 42.0
	var bottom_x := center_x + 26.0
	var focal_position: Vector2 = focal_space.get("position", city_size / 2.0)
	var width_top := 64.0
	var width_mid := 82.0
	var width_bottom := 70.0
	var left_bank := PackedVector2Array()
	var right_bank := PackedVector2Array()
	for step in range(7):
		var t := float(step) / 6.0
		var y := lerpf(0.0, city_size.y, t)
		var axis_x := lerpf(top_x, bottom_x, t)
		axis_x += sin(t * TAU * 1.15 + 0.55) * 22.0
		axis_x += cos(t * TAU * 2.2 + 0.35) * 8.0
		var focus_pull := clampf(1.0 - absf(y - focal_position.y) / 150.0, 0.0, 1.0)
		axis_x = lerpf(axis_x, focal_position.x, focus_pull * 0.35)
		var width := lerpf(width_top, width_bottom, t)
		width = lerpf(width, width_mid, 1.0 - absf(t - 0.5) * 2.0)
		left_bank.append(Vector2(axis_x - width * 0.5, y))
		right_bank.append(Vector2(axis_x + width * 0.5, y))
	for index in range(right_bank.size() - 1, -1, -1):
		left_bank.append(right_bank[index])
	return left_bank

func _build_estuary_coast_polygon(city_size: Vector2, preset: Dictionary) -> PackedVector2Array:
	var shoreline_x := city_size.x * 0.78
	var jitter_scale: float = preset.get("arterial_jitter_scale", 1.0)
	var points := PackedVector2Array()
	points.append(Vector2(city_size.x, 0.0))
	points.append(Vector2(shoreline_x + 30.0, 0.0))
	for step in range(7):
		var t := float(step) / 6.0
		var y := lerpf(0.0, city_size.y, t)
		var bay_pull := exp(-pow((t - 0.70) / 0.22, 2.0)) * 56.0
		var local_shore_x := shoreline_x \
			+ sin(t * TAU * 1.1 + 0.2) * 22.0 * jitter_scale \
			+ cos(t * TAU * 2.0) * 10.0 \
			- bay_pull
		points.append(Vector2(local_shore_x, y))
	points.append(Vector2(city_size.x, city_size.y))
	return points

func _build_estuary_river_polygon(city_size: Vector2, focal_space: Dictionary) -> PackedVector2Array:
	var center_x := city_size.x * 0.58
	var top_x := center_x - 34.0
	var mouth_x := city_size.x * 0.73
	var focal_position: Vector2 = focal_space.get("position", city_size / 2.0)
	var width_top := 52.0
	var width_mid := 70.0
	var width_bottom := 132.0
	var left_bank := PackedVector2Array()
	var right_bank := PackedVector2Array()
	for step in range(7):
		var t := float(step) / 6.0
		var y := lerpf(0.0, city_size.y, t)
		var axis_x := lerpf(top_x, mouth_x, t)
		axis_x += sin(t * TAU * 1.18 + 0.15) * 16.0
		axis_x += cos(t * TAU * 2.35 + 0.55) * 7.0
		var focus_pull := clampf(1.0 - absf(y - focal_position.y) / 180.0, 0.0, 1.0)
		axis_x = lerpf(axis_x, focal_position.x + 20.0, focus_pull * 0.20)
		var width := lerpf(width_top, width_bottom, t)
		width = lerpf(width, width_mid, clampf(1.0 - absf(t - 0.42) * 2.2, 0.0, 1.0))
		left_bank.append(Vector2(axis_x - width * 0.5, y))
		right_bank.append(Vector2(axis_x + width * 0.5, y))
	for index in range(right_bank.size() - 1, -1, -1):
		left_bank.append(right_bank[index])
	return left_bank

func _build_confluence_main_river_polygon(city_size: Vector2, focal_space: Dictionary) -> PackedVector2Array:
	var center_x := city_size.x * 0.60
	var top_x := center_x - 26.0
	var bottom_x := center_x + 36.0
	var focal_position: Vector2 = focal_space.get("position", city_size / 2.0)
	var width_top := 54.0
	var width_mid := 74.0
	var width_bottom := 68.0
	var left_bank := PackedVector2Array()
	var right_bank := PackedVector2Array()
	for step in range(7):
		var t := float(step) / 6.0
		var y := lerpf(0.0, city_size.y, t)
		var axis_x := lerpf(top_x, bottom_x, t)
		axis_x += sin(t * TAU * 1.22 + 0.2) * 17.0
		axis_x += cos(t * TAU * 2.0 + 0.6) * 8.0
		var focus_pull := clampf(1.0 - absf(y - focal_position.y) / 160.0, 0.0, 1.0)
		axis_x = lerpf(axis_x, focal_position.x + 10.0, focus_pull * 0.28)
		var width := lerpf(width_top, width_bottom, t)
		width = lerpf(width, width_mid, 1.0 - absf(t - 0.5) * 2.0)
		left_bank.append(Vector2(axis_x - width * 0.5, y))
		right_bank.append(Vector2(axis_x + width * 0.5, y))
	for index in range(right_bank.size() - 1, -1, -1):
		left_bank.append(right_bank[index])
	return left_bank

func _build_confluence_branch_river_polygon(city_size: Vector2, focal_space: Dictionary) -> PackedVector2Array:
	var focal_position: Vector2 = focal_space.get("position", city_size / 2.0)
	var start := Vector2(0.0, city_size.y * 0.28)
	var end := focal_position + Vector2(18.0, 6.0)
	var width_start := 42.0
	var width_end := 58.0
	var left_bank := PackedVector2Array()
	var right_bank := PackedVector2Array()
	for step in range(6):
		var t := float(step) / 5.0
		var axis := start.lerp(end, t)
		axis += Vector2(
			sin(t * TAU * 1.35 + 0.45) * 10.0,
			cos(t * TAU * 1.15 + 0.2) * 8.0
		)
		var width := lerpf(width_start, width_end, t)
		var tangent := (end - start).normalized()
		if tangent == Vector2.ZERO:
			tangent = Vector2.RIGHT
		var normal := tangent.orthogonal()
		left_bank.append(axis - normal * width * 0.5)
		right_bank.append(axis + normal * width * 0.5)
	for index in range(right_bank.size() - 1, -1, -1):
		left_bank.append(right_bank[index])
	return left_bank

func _generate_anchors(city_size: Vector2, city_center: Vector2, preset: Dictionary, water_archetype: String) -> Array[Dictionary]:
	var anchors: Array[Dictionary] = []
	var anchor_overrides: Dictionary = preset.get("anchor_overrides", {})
	for index in range(DISTRICT_SPECS.size()):
		var spec: Dictionary = DISTRICT_SPECS[index]
		var anchor_ratio: Vector2 = anchor_overrides.get(spec["type"], spec["anchor_ratio"])
		var anchor := Vector2(
			city_size.x * anchor_ratio.x + _rng.randf_range(-42.0, 42.0),
			city_size.y * anchor_ratio.y + _rng.randf_range(-36.0, 36.0)
		)
		anchor += _get_water_anchor_bias(spec["type"], water_archetype, city_size)
		anchor = anchor.clamp(Vector2(72, 72), city_size - Vector2(72, 72))
		anchors.append({
			"id": index,
			"spec": spec,
			"position": anchor,
			"distance_to_center": anchor.distance_to(city_center),
	})
	return anchors

func _get_water_anchor_bias(district_type: DistrictData.DistrictType, water_archetype: String, city_size: Vector2) -> Vector2:
	match water_archetype:
		"coast":
			match district_type:
				DistrictData.DistrictType.PORT:
					return Vector2(city_size.x * 0.06, city_size.y * 0.03)
				DistrictData.DistrictType.COMMERCIAL:
					return Vector2(city_size.x * 0.04, city_size.y * 0.02)
				DistrictData.DistrictType.SLUMS:
					return Vector2(city_size.x * 0.02, city_size.y * 0.04)
				DistrictData.DistrictType.RESIDENTIAL:
					return Vector2(-city_size.x * 0.02, -city_size.y * 0.01)
		"river_bank":
			match district_type:
				DistrictData.DistrictType.PORT:
					return Vector2(city_size.x * 0.05, city_size.y * 0.02)
				DistrictData.DistrictType.SLUMS:
					return Vector2(city_size.x * 0.03, city_size.y * 0.03)
				DistrictData.DistrictType.COMMERCIAL:
					return Vector2(city_size.x * 0.02, city_size.y * 0.00)
				DistrictData.DistrictType.RESIDENTIAL:
					return Vector2(-city_size.x * 0.01, -city_size.y * 0.02)
		"river_crossing":
			match district_type:
				DistrictData.DistrictType.PORT:
					return Vector2(city_size.x * 0.01, city_size.y * 0.04)
				DistrictData.DistrictType.COMMERCIAL:
					return Vector2(city_size.x * 0.03, city_size.y * 0.01)
				DistrictData.DistrictType.SLUMS:
					return Vector2(-city_size.x * 0.02, city_size.y * 0.02)
				DistrictData.DistrictType.RESIDENTIAL:
					return Vector2(-city_size.x * 0.05, -city_size.y * 0.01)
		"estuary":
			match district_type:
				DistrictData.DistrictType.PORT:
					return Vector2(city_size.x * 0.07, city_size.y * 0.05)
				DistrictData.DistrictType.COMMERCIAL:
					return Vector2(city_size.x * 0.05, city_size.y * 0.01)
				DistrictData.DistrictType.SLUMS:
					return Vector2(city_size.x * 0.01, city_size.y * 0.05)
				DistrictData.DistrictType.RESIDENTIAL:
					return Vector2(-city_size.x * 0.03, -city_size.y * 0.01)
		"confluence":
			match district_type:
				DistrictData.DistrictType.PORT:
					return Vector2(city_size.x * 0.03, city_size.y * 0.04)
				DistrictData.DistrictType.COMMERCIAL:
					return Vector2(city_size.x * 0.02, city_size.y * 0.02)
				DistrictData.DistrictType.SLUMS:
					return Vector2(-city_size.x * 0.02, city_size.y * 0.04)
				DistrictData.DistrictType.RESIDENTIAL:
					return Vector2(-city_size.x * 0.05, -city_size.y * 0.02)
	return Vector2.ZERO

func _assign_grid_cells(city_size: Vector2, city_margin: float, anchors: Array[Dictionary], arterial_skeleton: Array[Dictionary], density_field: Dictionary, water_polygons: Array[PackedVector2Array]) -> Dictionary:
	var district_cells: Dictionary = {}
	for anchor in anchors:
		district_cells[anchor["id"]] = []

	var center := city_size / 2.0
	var radius_x := city_size.x * 0.44
	var radius_y := city_size.y * 0.42
	var y := city_margin
	while y <= city_size.y - city_margin:
		var x := city_margin
		while x <= city_size.x - city_margin:
			var point := Vector2(x, y)
			if _point_in_city_envelope(point, center, radius_x, radius_y, arterial_skeleton) and not _point_in_any_polygon(point, water_polygons):
				var best_anchor_id := 0
				var best_score := INF
				for anchor in anchors:
					var spec: Dictionary = anchor["spec"]
					var score := point.distance_squared_to(anchor["position"])
					score += absf(anchor["distance_to_center"] - point.distance_to(center)) * 8.0
					score += _get_arterial_influence_score(point, anchor["id"], arterial_skeleton)
					score += _get_density_assignment_bias(point, center, city_size, spec["type"], density_field)
					match spec["type"]:
						DistrictData.DistrictType.PORT:
							score += point.y * -0.35
						DistrictData.DistrictType.PALACE:
							score += point.y * 0.55
						DistrictData.DistrictType.TEMPLE:
							score += point.x * 0.18
					if score < best_score:
						best_score = score
						best_anchor_id = anchor["id"]
				district_cells[best_anchor_id].append(point)
			x += GRID_STEP
		y += GRID_STEP
	return district_cells

func _get_density_assignment_bias(point: Vector2, center: Vector2, city_size: Vector2, district_type: DistrictData.DistrictType, density_field: Dictionary) -> float:
	var center_distance_ratio := point.distance_to(center) / maxf(city_size.length() * 0.42, 1.0)
	var center_pull_mult: float = density_field.get("center_pull_mult", 1.0)
	var edge_pull_mult: float = density_field.get("edge_pull_mult", 1.0)
	var waterfront_pull_mult: float = density_field.get("waterfront_pull_mult", 1.0)
	var district_density_mult_by_type: Dictionary = density_field.get("district_density_mult_by_type", {})
	var density_mult: float = district_density_mult_by_type.get(district_type, 1.0)
	var score := 0.0

	match district_type:
		DistrictData.DistrictType.PALACE, DistrictData.DistrictType.TEMPLE, DistrictData.DistrictType.COMMERCIAL:
			score += center_distance_ratio * 420.0 * center_pull_mult / maxf(density_mult, 0.75)
		DistrictData.DistrictType.SLUMS, DistrictData.DistrictType.PORT:
			score += (1.0 - center_distance_ratio) * 320.0 * edge_pull_mult / maxf(density_mult, 0.75)
		DistrictData.DistrictType.RESIDENTIAL:
			score += center_distance_ratio * 120.0 * (2.0 - density_mult)

	if district_type in [DistrictData.DistrictType.PORT, DistrictData.DistrictType.SLUMS, DistrictData.DistrictType.COMMERCIAL]:
		var shoreline_bias := (1.0 - clampf(point.x / maxf(city_size.x, 1.0), 0.0, 1.0))
		score -= shoreline_bias * 110.0 * maxf(waterfront_pull_mult - 1.0, 0.0)

	return score

func _point_in_city_envelope(point: Vector2, center: Vector2, radius_x: float, radius_y: float, arterial_skeleton: Array[Dictionary]) -> bool:
	var ellipse_value := pow((point.x - center.x) / radius_x, 2.0) + pow((point.y - center.y) / radius_y, 2.0)
	if ellipse_value <= 1.0:
		return true

	var nearest_approach := INF
	for road_record in arterial_skeleton:
		var role: String = road_record.get("role", "")
		if role in ["north_approach", "port_approach", "west_approach", "south_approach", "outer_approach"]:
			var points: PackedVector2Array = road_record.get("points", PackedVector2Array())
			nearest_approach = minf(nearest_approach, _distance_to_polyline(point, points))
	if nearest_approach < 54.0 and ellipse_value <= 1.22:
		return true
	return false

func _build_core_district_layouts(district_cells: Dictionary, anchors: Array[Dictionary], district_inset: float) -> Array:
	var result: Array = []
	for anchor in anchors:
		var district_layout = CityDistrictLayoutDataScript.new()
		var spec: Dictionary = anchor["spec"]
		var cells: Array = district_cells.get(anchor["id"], [])
		district_layout.district_id = anchor["id"]
		district_layout.district_name = spec["name"]
		district_layout.district_type = spec["type"]
		district_layout.is_core = true
		district_layout.parent_core_id = anchor["id"]
		district_layout.population = spec["population"]
		district_layout.wealth_level = spec["wealth"]
		district_layout.base_crime_rate = spec["crime"]
		district_layout.current_crime_rate = spec["crime"]
		district_layout.center_position = anchor["position"]
		district_layout.boundary_points = _build_boundary_from_cells(cells, anchor["position"], district_inset)
		district_layout.waypoints = _build_waypoints(district_layout.boundary_points, anchor["position"])
		result.append(district_layout)
	return result

func _build_secondary_district_layouts(core_layouts: Array) -> Array:
	var result: Array = []
	for core_layout in core_layouts:
		if core_layout.boundary_points.size() < 4:
			continue

		var secondary = CityDistrictLayoutDataScript.new()
		secondary.district_id = 100 + core_layout.district_id
		secondary.district_name = "%s - внутренний квартал" % core_layout.district_name
		secondary.district_type = core_layout.district_type
		secondary.is_core = false
		secondary.parent_core_id = core_layout.district_id
		secondary.population = maxi(int(core_layout.population * 0.35), 60)
		secondary.wealth_level = core_layout.wealth_level
		secondary.base_crime_rate = core_layout.base_crime_rate
		secondary.current_crime_rate = core_layout.current_crime_rate
		secondary.center_position = core_layout.center_position
		secondary.entry_node_ids = core_layout.entry_node_ids.duplicate()
		secondary.primary_entry_node_ids = core_layout.primary_entry_node_ids.duplicate()
		secondary.secondary_entry_node_ids = core_layout.secondary_entry_node_ids.duplicate()
		secondary.patrol_node_ids = core_layout.patrol_node_ids.duplicate()
		secondary.patrol_hotspot_node_ids = core_layout.patrol_hotspot_node_ids.duplicate()
		for point in core_layout.boundary_points:
			secondary.boundary_points.append(core_layout.center_position.lerp(point, 0.55))
		secondary.waypoints = core_layout.waypoints.duplicate()
		result.append(secondary)
	return result

func _build_periphery_layouts(layout) -> Array:
	var result: Array = []
	var city_size: Vector2 = layout.city_size
	var center_x := city_size.x * 0.5
	var preset_id: String = layout.preset_id

	result.append(_make_periphery_layout(
		201,
		"Северные ворота",
		DistrictData.DistrictType.PALACE,
		[
			Vector2(center_x - 96.0, 0.0),
			Vector2(center_x + 96.0, 0.0),
			Vector2(center_x + 152.0, 118.0),
			Vector2(center_x - 152.0, 118.0),
		]
	))
	result.append(_make_periphery_layout(
		202,
		"Пригородные поля",
		DistrictData.DistrictType.RESIDENTIAL,
		[
			Vector2(18.0, 24.0),
			Vector2(center_x - 152.0, 24.0),
			Vector2(center_x - 98.0, 76.0),
			Vector2(center_x - 42.0, 164.0),
			Vector2(28.0, 196.0),
			Vector2(0.0, 152.0),
		],
		{
			"population": 92,
			"wealth_level": 2,
			"crime_rate": 0.14,
		}
	))
	result.append(_make_periphery_layout(
		203,
		"Южный тракт",
		DistrictData.DistrictType.RESIDENTIAL,
		[
			Vector2(city_size.x * 0.06, city_size.y - 92.0),
			Vector2(city_size.x * 0.18, city_size.y - 144.0),
			Vector2(city_size.x * 0.34, city_size.y - 118.0),
			Vector2(city_size.x * 0.42, city_size.y - 56.0),
			Vector2(city_size.x * 0.40, city_size.y),
			Vector2(0.0, city_size.y),
		],
		{
			"population": 88,
			"wealth_level": 2,
			"crime_rate": 0.16,
		}
	))

	if true:
		result.append(_make_periphery_layout(
			204,
			"Гавань и пристани",
			DistrictData.DistrictType.PORT,
			[
				Vector2(city_size.x * 0.80, city_size.y * 0.54),
				Vector2(city_size.x * 0.92, city_size.y * 0.58),
				Vector2(city_size.x, city_size.y * 0.60),
				Vector2(city_size.x, city_size.y),
				Vector2(city_size.x * 0.80, city_size.y * 0.94),
				Vector2(city_size.x * 0.72, city_size.y * 0.82),
				Vector2(city_size.x * 0.72, city_size.y * 0.62),
			],
			{
				"population": 108,
				"wealth_level": 2,
				"crime_rate": 0.32,
			}
		))

	if preset_id != "walled_market_town":
		result.append(_make_periphery_layout(
			206,
			"Р”Р°Р»СЊРЅРёРµ РѕРіРѕСЂРѕРґС‹",
			DistrictData.DistrictType.RESIDENTIAL,
			[
				Vector2(city_size.x * 0.58, 0.0),
				Vector2(city_size.x * 0.84, 0.0),
				Vector2(city_size.x * 0.90, 38.0),
				Vector2(city_size.x * 0.82, 112.0),
				Vector2(city_size.x * 0.66, 132.0),
				Vector2(city_size.x * 0.54, 76.0),
			],
			{
				"population": 74,
				"wealth_level": 2,
				"crime_rate": 0.12,
			}
		))
		result[-1].district_name = "far_gardens"

	if preset_id == "slum_heavy_river_city":
		result.append(_make_periphery_layout(
			205,
			"Внешние трущобы",
			DistrictData.DistrictType.SLUMS,
			[
				Vector2(0.0, city_size.y * 0.62),
				Vector2(city_size.x * 0.12, city_size.y * 0.58),
				Vector2(city_size.x * 0.22, city_size.y * 0.68),
				Vector2(city_size.x * 0.28, city_size.y * 0.84),
				Vector2(city_size.x * 0.20, city_size.y),
				Vector2(0.0, city_size.y),
			],
			{
				"population": 132,
				"wealth_level": 1,
				"crime_rate": 0.48,
			}
		))
		result.append(_make_periphery_layout(
			207,
			"Р РµС‡РЅС‹Рµ Р»Р°С‡СѓРіРё",
			DistrictData.DistrictType.SLUMS,
			[
				Vector2(city_size.x * 0.72, city_size.y * 0.84),
				Vector2(city_size.x * 0.82, city_size.y * 0.78),
				Vector2(city_size.x * 0.92, city_size.y * 0.82),
				Vector2(city_size.x * 0.96, city_size.y),
				Vector2(city_size.x * 0.76, city_size.y),
				Vector2(city_size.x * 0.68, city_size.y * 0.92),
			],
			{
				"population": 118,
				"wealth_level": 1,
				"crime_rate": 0.52,
			}
		))
		result[-1].district_name = "river_shacks"

	return result

func _repair_layout_tissue(layout, density_field: Dictionary) -> void:
	layout.periphery_layouts = _repair_periphery_layouts(layout.periphery_layouts, layout.city_size, density_field)

func _apply_fragment_mode(layout) -> void:
	match layout.fragment_mode:
		"district_fragment":
			layout.secondary_district_layouts.clear()
			layout.periphery_layouts.clear()
		"riverfront_fragment":
			var allowed_types := [
				DistrictData.DistrictType.PORT,
				DistrictData.DistrictType.COMMERCIAL,
				DistrictData.DistrictType.SLUMS,
				DistrictData.DistrictType.RESIDENTIAL,
			]
			layout.secondary_district_layouts = _filter_layouts_by_types(layout.secondary_district_layouts, allowed_types)
			layout.periphery_layouts = _filter_layouts_by_types(layout.periphery_layouts, [
				DistrictData.DistrictType.PORT,
				DistrictData.DistrictType.RESIDENTIAL,
				DistrictData.DistrictType.SLUMS,
			])
		"ruined_fringe":
			layout.secondary_district_layouts.clear()

func _apply_enclosure_mode(layout, density_field: Dictionary, focal_space: Dictionary) -> void:
	layout.enclosure_points.clear()
	layout.enclosure_gate_positions.clear()
	layout.enclosure_watergate_positions.clear()
	layout.enclosure_watergate_types.clear()
	if layout.enclosure_mode == "none":
		return

	match layout.enclosure_mode:
		"palisade":
			layout.enclosure_points = _build_palisade_ring(layout, density_field, focal_space)
			layout.enclosure_gate_positions = _extract_enclosure_gates(layout)
			layout.enclosure_watergate_positions = _extract_enclosure_watergates(layout)
			layout.enclosure_watergate_types = _classify_enclosure_watergates(layout, layout.enclosure_watergate_positions)

func _build_palisade_ring(layout, density_field: Dictionary, focal_space: Dictionary) -> Array[Vector2]:
	var center: Vector2 = focal_space.get("position", layout.city_size / 2.0)
	var center_pull_mult: float = float(density_field.get("center_pull_mult", 1.0))
	var radius_x := clampf(layout.city_size.x * (0.26 + center_pull_mult * 0.03), 180.0, layout.city_size.x * 0.42)
	var radius_y := clampf(layout.city_size.y * (0.24 + center_pull_mult * 0.03), 152.0, layout.city_size.y * 0.40)
	var water_escape := _get_enclosure_water_escape_vector(layout, center)
	center += water_escape
	match layout.water_archetype:
		"coast", "estuary":
			radius_x *= 0.90
			radius_y *= 0.96
		"river_bank":
			radius_x *= 0.94
			radius_y *= 0.90
		"river_crossing", "confluence":
			radius_x *= 0.88
			radius_y *= 0.88
	if layout.fragment_mode == "district_fragment":
		radius_x *= 0.84
		radius_y *= 0.82

	var ring_points: Array[Vector2] = []
	var point_count := 16
	for index in range(point_count):
		var angle := TAU * float(index) / float(point_count)
		var x_radius := radius_x * (1.0 + sin(angle * 2.0) * 0.06 + cos(angle * 3.0) * 0.04)
		var y_radius := radius_y * (1.0 + cos(angle * 2.0) * 0.05 + sin(angle * 3.0) * 0.03)
		var point := center + Vector2(cos(angle) * x_radius, sin(angle) * y_radius)
		point.x = clampf(point.x, 36.0, layout.city_size.x - 36.0)
		point.y = clampf(point.y, 36.0, layout.city_size.y - 36.0)
		ring_points.append(point)

	var hull := _convex_hull(ring_points)
	if hull.size() >= 6:
		ring_points = hull
	ring_points = _repair_boundary_points(ring_points)
	if ring_points.size() >= 3:
		ring_points = _resolve_ring_water_conflicts(ring_points, layout.water_polygons, center)
		if layout.water_archetype in ["coast", "estuary"]:
			ring_points = _ensure_enclosure_water_access(ring_points, layout.water_polygons)
	return ring_points

func _ensure_enclosure_water_access(ring_points: Array[Vector2], water_polygons: Array[PackedVector2Array]) -> Array[Vector2]:
	if ring_points.is_empty() or water_polygons.is_empty():
		return ring_points

	var closest_ring_index := -1
	var closest_water_point := Vector2.INF
	var closest_distance := INF
	for ring_index in range(ring_points.size()):
		var ring_point: Vector2 = ring_points[ring_index]
		for water_polygon in water_polygons:
			for point_index in range(water_polygon.size()):
				var next_index := (point_index + 1) % water_polygon.size()
				var water_point := Geometry2D.get_closest_point_to_segment(ring_point, water_polygon[point_index], water_polygon[next_index])
				var distance := ring_point.distance_to(water_point)
				if distance < closest_distance:
					closest_distance = distance
					closest_ring_index = ring_index
					closest_water_point = water_point
	if closest_ring_index < 0 or closest_distance <= 64.0:
		return ring_points

	var direction := (ring_points[closest_ring_index] - closest_water_point).normalized()
	if direction == Vector2.ZERO:
		return ring_points
	var adjusted := ring_points.duplicate()
	adjusted[closest_ring_index] = closest_water_point + direction * 48.0
	return _repair_boundary_points(adjusted)

func _extract_enclosure_gates(layout) -> Array[Vector2]:
	if layout.enclosure_points.size() < 3:
		return []

	var ring := PackedVector2Array(layout.enclosure_points)
	var center := _average_points(layout.enclosure_points)
	var gates: Array[Vector2] = []
	for road_edge in layout.road_edges:
		if road_edge == null or road_edge.road_class != "arterial":
			continue
		if road_edge.path_points.size() < 2:
			continue
		var inner_point := _find_inner_ring_point(road_edge.path_points, ring, center)
		if inner_point == Vector2.INF:
			continue
		var gate_point := _find_nearest_point_on_ring(inner_point, ring)
		if gate_point == Vector2.INF:
			continue
		if gate_point.distance_to(center) < 96.0:
			continue
		if _point_in_any_polygon(gate_point, layout.water_polygons):
			continue
		if _is_gate_point_redundant(gates, gate_point):
			continue
		gates.append(gate_point)

	gates.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return center.angle_to_point(a) < center.angle_to_point(b)
	)
	if gates.size() < 2:
		gates = _build_fallback_enclosure_gates(layout.enclosure_points, center)
	return gates

func _extract_enclosure_watergates(layout) -> Array[Vector2]:
	if layout.enclosure_points.size() < 3 or layout.water_polygons.is_empty():
		return []
	if layout.water_archetype not in ["coast", "river_bank", "estuary", "river_crossing", "confluence"]:
		return []

	var candidate_limit := 2 if layout.water_archetype in ["estuary", "confluence"] else 1
	var center := _average_points(layout.enclosure_points)
	var candidates: Array = []
	for ring_point in layout.enclosure_points:
		if _point_in_any_polygon(ring_point, layout.water_polygons):
			continue
		if _is_gate_point_redundant(layout.enclosure_gate_positions, ring_point):
			continue
		var water_distance := INF
		for water_polygon in layout.water_polygons:
			var polygon_points: Array[Vector2] = []
			for point in water_polygon:
				polygon_points.append(point)
			water_distance = minf(water_distance, _distance_to_polygon_edges(ring_point, polygon_points))
		if water_distance > 88.0:
			continue
		var score := 100.0 - water_distance
		score += center.distance_to(ring_point) * 0.02
		candidates.append({
			"point": ring_point,
			"score": score,
		})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("score", 0.0)) > float(b.get("score", 0.0))
	)

	var result: Array[Vector2] = []
	for candidate in candidates:
		var candidate_point: Vector2 = candidate.get("point", Vector2.ZERO)
		if _is_gate_point_redundant(result, candidate_point):
			continue
		result.append(candidate_point)
		if result.size() >= candidate_limit:
			break
	if result.is_empty() and layout.water_archetype in ["coast", "estuary"]:
		var nearest_point := Vector2.INF
		var nearest_distance := INF
		for ring_point in layout.enclosure_points:
			if _point_in_any_polygon(ring_point, layout.water_polygons):
				continue
			for water_polygon in layout.water_polygons:
				var polygon_points: Array[Vector2] = []
				for point in water_polygon:
					polygon_points.append(point)
				var distance := _distance_to_polygon_edges(ring_point, polygon_points)
				if distance < nearest_distance:
					nearest_distance = distance
					nearest_point = ring_point
		if nearest_point != Vector2.INF and nearest_distance <= 96.0:
			result.append(nearest_point)
	return result

func _classify_enclosure_watergates(layout, watergate_positions: Array[Vector2]) -> Array[String]:
	var result: Array[String] = []
	var port_anchor: Dictionary = {}
	var commercial_anchor: Dictionary = {}
	for district_layout in layout.district_layouts:
		if district_layout.district_type == DistrictData.DistrictType.PORT and port_anchor.is_empty():
			port_anchor = {"position": district_layout.center_position}
		elif district_layout.district_type == DistrictData.DistrictType.COMMERCIAL and commercial_anchor.is_empty():
			commercial_anchor = {"position": district_layout.center_position}

	for watergate_point in watergate_positions:
		var watergate_type := "waterfront_gate"
		var nearest_port_distance: float = port_anchor.get("position", Vector2.INF).distance_to(watergate_point) if not port_anchor.is_empty() else INF
		var nearest_commercial_distance: float = commercial_anchor.get("position", Vector2.INF).distance_to(watergate_point) if not commercial_anchor.is_empty() else INF
		if layout.water_archetype in ["coast", "estuary"] or minf(nearest_port_distance, nearest_commercial_distance) < 170.0:
			watergate_type = "dock_gate"
		result.append(watergate_type)
	return result

func _push_ring_away_from_water(ring_points: Array[Vector2], water_polygon: PackedVector2Array, center: Vector2) -> Array[Vector2]:
	var adjusted: Array[Vector2] = []
	for point in ring_points:
		var shifted_point := point
		if Geometry2D.is_point_in_polygon(point, water_polygon):
			var direction := (point - center).normalized()
			if direction == Vector2.ZERO:
				direction = Vector2.RIGHT
			shifted_point += direction * 32.0
		else:
			for index in range(water_polygon.size()):
				var next_index := (index + 1) % water_polygon.size()
				var closest := Geometry2D.get_closest_point_to_segment(point, water_polygon[index], water_polygon[next_index])
				if point.distance_to(closest) < 18.0:
					var repel := (point - closest).normalized()
					if repel == Vector2.ZERO:
						repel = (point - center).normalized()
					if repel == Vector2.ZERO:
						repel = Vector2.RIGHT
					shifted_point += repel * 18.0
					break
		adjusted.append(shifted_point)
	return _repair_boundary_points(adjusted)

func _resolve_ring_water_conflicts(ring_points: Array[Vector2], water_polygons: Array[PackedVector2Array], center: Vector2) -> Array[Vector2]:
	var resolved := ring_points.duplicate()
	for _iteration in range(3):
		var changed := false
		var packed_ring := PackedVector2Array(resolved)
		for water_polygon in water_polygons:
			if water_polygon.size() < 3:
				continue
			var intersections := Geometry2D.intersect_polygons(packed_ring, water_polygon)
			if intersections.is_empty():
				continue
			resolved = _push_ring_away_from_water(resolved, water_polygon, center)
			packed_ring = PackedVector2Array(resolved)
			changed = true
		if not changed:
			break
	return _repair_boundary_points(resolved)

func _get_enclosure_water_escape_vector(layout, center: Vector2) -> Vector2:
	match layout.water_archetype:
		"coast":
			return Vector2(-layout.city_size.x * 0.08, 0.0)
		"river_bank":
			var river_center := _average_packed_polygon_points(layout.water_polygons[0]) if not layout.water_polygons.is_empty() else center
			return (center - river_center).normalized() * 28.0
		"river_crossing":
			return Vector2(-layout.city_size.x * 0.04, layout.city_size.y * 0.02)
		"estuary":
			return Vector2(-layout.city_size.x * 0.06, -layout.city_size.y * 0.02)
		"confluence":
			return Vector2(-layout.city_size.x * 0.04, layout.city_size.y * 0.04)
	return Vector2.ZERO

func _average_packed_polygon_points(points: PackedVector2Array) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var total := Vector2.ZERO
	for point in points:
		total += point
	return total / float(points.size())

func _find_inner_ring_point(points: PackedVector2Array, ring: PackedVector2Array, center: Vector2) -> Vector2:
	var best_point := Vector2.INF
	var best_distance := -INF
	for point in points:
		if not Geometry2D.is_point_in_polygon(point, ring):
			continue
		var distance := point.distance_to(center)
		if distance > best_distance:
			best_distance = distance
			best_point = point
	return best_point

func _find_nearest_point_on_ring(point: Vector2, ring: PackedVector2Array) -> Vector2:
	if ring.size() < 2:
		return Vector2.INF

	var best_point := Vector2.INF
	var best_distance := INF
	for index in range(ring.size()):
		var next_index := (index + 1) % ring.size()
		var candidate := Geometry2D.get_closest_point_to_segment(point, ring[index], ring[next_index])
		var distance := point.distance_to(candidate)
		if distance < best_distance:
			best_distance = distance
			best_point = candidate
	return best_point

func _is_gate_point_redundant(existing_gates: Array[Vector2], candidate: Vector2) -> bool:
	for gate_point in existing_gates:
		if gate_point.distance_to(candidate) < 64.0:
			return true
	return false

func _build_fallback_enclosure_gates(ring_points: Array[Vector2], center: Vector2) -> Array[Vector2]:
	if ring_points.size() < 3:
		return []

	var gates: Array[Vector2] = []
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		var probe_point: Vector2 = center + direction * 320.0
		var gate_point: Vector2 = _find_nearest_point_on_ring(probe_point, PackedVector2Array(ring_points))
		if gate_point != Vector2.INF and not _is_gate_point_redundant(gates, gate_point):
			gates.append(gate_point)
	return gates

func _filter_layouts_by_types(layouts: Array, allowed_types: Array) -> Array:
	var result: Array = []
	for item in layouts:
		if item != null and item.district_type in allowed_types:
			result.append(item)
	return result

func _repair_periphery_layouts(periphery_layouts: Array, city_size: Vector2, density_field: Dictionary) -> Array:
	var result: Array = []
	for periphery_layout in periphery_layouts:
		if periphery_layout == null:
			continue
		periphery_layout.boundary_points = _repair_boundary_points(periphery_layout.boundary_points)
		if periphery_layout.boundary_points.size() < 3:
			continue
		periphery_layout.center_position = _average_points(periphery_layout.boundary_points)
		periphery_layout.waypoints = _build_waypoints(periphery_layout.boundary_points, periphery_layout.center_position)
		_maybe_convert_periphery_layout(periphery_layout, city_size, density_field)
		result.append(periphery_layout)
	return result

func _repair_boundary_points(boundary_points: Array[Vector2]) -> Array[Vector2]:
	var packed := PackedVector2Array(boundary_points)
	for _i in range(2):
		packed = _remove_collinear_points(packed)
		packed = _remove_short_boundary_segments(packed, 18.0)
	return _packed_to_array(packed)

func _remove_short_boundary_segments(points: PackedVector2Array, min_length: float) -> PackedVector2Array:
	if points.size() < 4:
		return points
	var simplified := PackedVector2Array()
	for index in range(points.size()):
		var previous := points[(index - 1 + points.size()) % points.size()]
		var current := points[index]
		var next := points[(index + 1) % points.size()]
		if current.distance_to(previous) < min_length or current.distance_to(next) < min_length:
			continue
		simplified.append(current)
	return simplified if simplified.size() >= 3 else points

func _average_points(points: Array[Vector2]) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var total := Vector2.ZERO
	for point in points:
		total += point
	return total / float(points.size())

func _maybe_convert_periphery_layout(periphery_layout, city_size: Vector2, density_field: Dictionary) -> void:
	if periphery_layout.district_type != DistrictData.DistrictType.RESIDENTIAL:
		return
	if periphery_layout.district_name == "far_gardens":
		return
	var layout_name: String = String(periphery_layout.district_name).to_lower()
	if "ворот" in layout_name or "тракт" in layout_name:
		return

	var area := absf(_polygon_area(PackedVector2Array(periphery_layout.boundary_points)))
	var small_pocket_threshold := city_size.x * city_size.y * 0.012
	if area > small_pocket_threshold:
		return

	periphery_layout.district_name = "garden_fringe"
	periphery_layout.population = mini(periphery_layout.population, 64)
	periphery_layout.wealth_level = mini(periphery_layout.wealth_level, 2)
	periphery_layout.base_crime_rate = minf(periphery_layout.base_crime_rate, 0.12)
	periphery_layout.current_crime_rate = periphery_layout.base_crime_rate

func _make_periphery_layout(layout_id: int, layout_name: String, district_type: DistrictData.DistrictType, boundary_points: Array[Vector2], profile: Dictionary = {}):
	var periphery = CityDistrictLayoutDataScript.new()
	periphery.district_id = layout_id
	periphery.district_name = layout_name
	periphery.district_type = district_type
	periphery.is_core = false
	periphery.parent_core_id = -1
	periphery.population = int(profile.get("population", 80))
	periphery.wealth_level = int(profile.get("wealth_level", 1 if district_type == DistrictData.DistrictType.SLUMS else 2))
	periphery.base_crime_rate = float(profile.get("crime_rate", 0.18 if district_type == DistrictData.DistrictType.RESIDENTIAL else 0.35))
	periphery.current_crime_rate = periphery.base_crime_rate
	periphery.boundary_points = boundary_points.duplicate()
	var total := Vector2.ZERO
	for point in boundary_points:
		total += point
	periphery.center_position = total / float(boundary_points.size())
	periphery.waypoints = _build_waypoints(periphery.boundary_points, periphery.center_position)
	return periphery

func _build_roads(city_size: Vector2, anchors: Array[Dictionary], district_layouts: Array, preset: Dictionary, arterial_skeleton: Array[Dictionary], density_field: Dictionary) -> Array[Dictionary]:
	var roads: Array[Dictionary] = arterial_skeleton.duplicate(true)
	var alley_bonus: int = preset.get("alley_bonus", 0)
	var street_jitter_scale: float = preset.get("street_jitter_scale", 1.0)
	var alley_jitter_scale: float = preset.get("alley_jitter_scale", 1.0)
	var street_spine_bonus: int = preset.get("street_spine_bonus", 0)
	var district_spine_bonus_by_type: Dictionary = density_field.get("district_spine_bonus_by_type", {})
	var district_alley_bonus_by_type: Dictionary = density_field.get("district_alley_bonus_by_type", {})

	for district_layout in district_layouts:
		var local_waypoints: Array[Vector2] = district_layout.waypoints.duplicate()
		var local_spine_bonus := street_spine_bonus + int(district_spine_bonus_by_type.get(district_layout.district_type, 0))
		if local_spine_bonus > 0:
			for extra_index in range(mini(local_spine_bonus, district_layout.boundary_points.size())):
				var boundary_index := int(float(extra_index) / maxf(float(local_spine_bonus), 1.0) * float(district_layout.boundary_points.size() - 1))
				var extra_waypoint: Vector2 = district_layout.center_position.lerp(district_layout.boundary_points[boundary_index], 0.82)
				local_waypoints.append(extra_waypoint)

		var spine_targets := _build_district_spine_targets(local_waypoints, district_layout.district_type)
		for waypoint in spine_targets:
			roads.append(_make_road_record(
				_make_curved_path(district_layout.center_position, waypoint, 1, street_jitter_scale),
				"street",
				[district_layout.district_id],
				"local_spine"
			))

		var side_street_pairs := _build_district_side_street_pairs(local_waypoints, district_layout.district_type)
		for side_street_pair in side_street_pairs:
			var from_waypoint: Vector2 = side_street_pair[0]
			var to_waypoint: Vector2 = side_street_pair[1]
			if from_waypoint.distance_to(to_waypoint) < GRID_STEP * 0.95:
				continue
			roads.append(_make_road_record(
				_make_curved_path(from_waypoint, to_waypoint, 1, street_jitter_scale * 0.82),
				"street",
				[district_layout.district_id],
				"local_side_street"
			))

		var peripheral_waypoints: Array[Vector2] = local_waypoints.slice(1)
		if peripheral_waypoints.size() < 2:
			continue
		var local_alley_bonus := alley_bonus + int(district_alley_bonus_by_type.get(district_layout.district_type, 0))
		var alley_pairs := _build_local_alley_pairs(peripheral_waypoints, district_layout.district_type, local_alley_bonus)
		for alley_pair in alley_pairs:
			var from_waypoint: Vector2 = alley_pair[0]
			var to_waypoint: Vector2 = alley_pair[1]
			if from_waypoint.distance_to(to_waypoint) < GRID_STEP * 0.9:
				continue
			roads.append(_make_road_record(
				_make_curved_path(from_waypoint, to_waypoint, 2, alley_jitter_scale),
				"alley",
				[district_layout.district_id],
				"local_alley"
			))

	return roads

func _build_district_spine_targets(local_waypoints: Array[Vector2], district_type: DistrictData.DistrictType) -> Array:
	if local_waypoints.size() <= 1:
		return []

	var peripheral_waypoints: Array = local_waypoints.slice(1)
	match district_type:
		DistrictData.DistrictType.PORT:
			peripheral_waypoints.sort_custom(func(a: Vector2, b: Vector2) -> bool:
				return a.x > b.x
			)
			return peripheral_waypoints.slice(0, mini(3, peripheral_waypoints.size()))
		DistrictData.DistrictType.COMMERCIAL:
			return peripheral_waypoints
		DistrictData.DistrictType.RESIDENTIAL:
			var result: Array = []
			for index in range(peripheral_waypoints.size()):
				if index % 2 == 0:
					result.append(peripheral_waypoints[index])
			if result.is_empty() and not peripheral_waypoints.is_empty():
				result.append(peripheral_waypoints[0])
			return result
		DistrictData.DistrictType.PALACE, DistrictData.DistrictType.TEMPLE:
			return peripheral_waypoints.slice(0, mini(2, peripheral_waypoints.size()))
	return peripheral_waypoints

func _build_district_side_street_pairs(local_waypoints: Array[Vector2], district_type: DistrictData.DistrictType) -> Array:
	var result: Array = []
	var peripheral_waypoints: Array = local_waypoints.slice(1)
	if peripheral_waypoints.size() < 2:
		return result

	match district_type:
		DistrictData.DistrictType.PORT:
			if peripheral_waypoints.size() >= 3:
				var sorted_waypoints := peripheral_waypoints.duplicate()
				sorted_waypoints.sort_custom(func(a: Vector2, b: Vector2) -> bool:
					return a.x > b.x
				)
				result.append([sorted_waypoints[0], sorted_waypoints[1]])
				result.append([sorted_waypoints[1], sorted_waypoints[2]])
		DistrictData.DistrictType.COMMERCIAL:
			for index in range(peripheral_waypoints.size() - 1):
				result.append([peripheral_waypoints[index], peripheral_waypoints[index + 1]])
		DistrictData.DistrictType.RESIDENTIAL:
			if peripheral_waypoints.size() >= 3:
				result.append([peripheral_waypoints[0], peripheral_waypoints[1]])
				result.append([peripheral_waypoints[1], peripheral_waypoints[2]])
		DistrictData.DistrictType.SLUMS:
			for index in range(peripheral_waypoints.size() - 1):
				if index % 2 == 0:
					result.append([peripheral_waypoints[index], peripheral_waypoints[index + 1]])
	return result

func _build_local_alley_pairs(peripheral_waypoints: Array[Vector2], district_type: DistrictData.DistrictType, alley_bonus: int) -> Array:
	var result: Array = []
	if peripheral_waypoints.size() < 2:
		return result

	var alley_ratio := _get_local_alley_ratio(district_type)
	var target_count := int(round(float(peripheral_waypoints.size()) * alley_ratio)) + alley_bonus
	var max_count := maxi(1, peripheral_waypoints.size() / 2)
	target_count = clampi(target_count, 1, max_count)

	var used_start_indices: Array[int] = []
	for alley_index in range(target_count):
		var start_index := mini(int(floor(float(alley_index) * float(peripheral_waypoints.size() - 1) / maxf(float(target_count), 1.0))), peripheral_waypoints.size() - 2)
		while start_index in used_start_indices and start_index < peripheral_waypoints.size() - 2:
			start_index += 1
		if start_index in used_start_indices:
			continue
		used_start_indices.append(start_index)
		result.append([peripheral_waypoints[start_index], peripheral_waypoints[start_index + 1]])
	return result

func _get_local_alley_ratio(district_type: DistrictData.DistrictType) -> float:
	match district_type:
		DistrictData.DistrictType.PORT:
			return 0.34
		DistrictData.DistrictType.COMMERCIAL:
			return 0.42
		DistrictData.DistrictType.RESIDENTIAL:
			return 0.38
		DistrictData.DistrictType.SLUMS:
			return 0.62
		DistrictData.DistrictType.PALACE, DistrictData.DistrictType.TEMPLE:
			return 0.24
	return 0.40

func _repair_road_records(road_records: Array[Dictionary]) -> Array[Dictionary]:
	var repaired: Array[Dictionary] = []
	for road_record in road_records:
		var new_record := road_record.duplicate(true)
		var road_class: String = new_record.get("road_class", "street")
		var points: PackedVector2Array = _dedupe_path_points(new_record.get("points", PackedVector2Array()))
		if road_class != "arterial":
			points = _simplify_short_minor_segments(points)
		if points.size() < 2:
			continue
		if road_class != "arterial" and points[0].distance_to(points[-1]) < GRID_STEP * 0.45:
			continue

		var min_length := 0.0
		match road_class:
			"street":
				min_length = GRID_STEP * 0.95
			"alley":
				min_length = GRID_STEP * 0.72
			"trail":
				min_length = GRID_STEP * 0.68
		if min_length > 0.0 and _polyline_length(points) < min_length:
			continue

		new_record["points"] = points
		repaired.append(new_record)
	return _repair_crossing_role_records(repaired)

func _simplify_short_minor_segments(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 3:
		return points

	var simplified := PackedVector2Array([points[0]])
	for index in range(1, points.size()):
		var point: Vector2 = points[index]
		if point.distance_to(simplified[-1]) >= 24.0:
			simplified.append(point)
			continue
		if index == points.size() - 1 and simplified.size() >= 2:
			simplified[-1] = point
	return _dedupe_path_points(simplified)

func _repair_crossing_role_records(road_records: Array[Dictionary]) -> Array[Dictionary]:
	var repaired: Array[Dictionary] = []
	for road_record in road_records:
		var new_record := road_record.duplicate(true)
		var role: String = String(new_record.get("role", "local"))
		var road_class: String = String(new_record.get("road_class", "street"))
		var points: PackedVector2Array = new_record.get("points", PackedVector2Array())
		if _is_crossing_cleanup_role(role):
			points = _simplify_crossing_role_points(points)
			var direct_distance := points[0].distance_to(points[-1]) if points.size() >= 2 else 0.0
			if road_class == "arterial" and direct_distance < GRID_STEP * 1.55:
				continue
			if _has_similar_crossing_record(repaired, points, road_class):
				continue
			new_record["points"] = points
		repaired.append(new_record)
	repaired = _repair_minor_parallel_records(repaired)
	repaired = _repair_minor_triangle_chords(repaired)
	return repaired

func _is_crossing_cleanup_role(role: String) -> bool:
	return role in [
		"crossing_main",
		"crossing_minor",
		"confluence_main",
		"confluence_branch",
		"confluence_bank",
		"estuary_port",
		"estuary_bank",
	]

func _simplify_crossing_role_points(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 4:
		return points
	var direct_distance := points[0].distance_to(points[-1])
	if direct_distance <= 0.0:
		return points
	var length_ratio := _polyline_length(points) / maxf(direct_distance, 1.0)
	if length_ratio <= 1.28:
		return points

	var midpoint := points[points.size() / 2]
	var simplified := PackedVector2Array([points[0], midpoint, points[-1]])
	return _dedupe_path_points(simplified)

func _has_similar_crossing_record(existing_records: Array[Dictionary], points: PackedVector2Array, road_class: String) -> bool:
	for existing_record in existing_records:
		var existing_role: String = String(existing_record.get("role", "local"))
		if not _is_crossing_cleanup_role(existing_role):
			continue
		if String(existing_record.get("road_class", "street")) != road_class:
			continue
		var existing_points: PackedVector2Array = existing_record.get("points", PackedVector2Array())
		if _road_endpoints_match(points, existing_points, 42.0):
			return true
	return false

func _road_endpoints_match(a: PackedVector2Array, b: PackedVector2Array, tolerance: float) -> bool:
	if a.size() < 2 or b.size() < 2:
		return false
	var forward_match := a[0].distance_to(b[0]) <= tolerance and a[-1].distance_to(b[-1]) <= tolerance
	var reverse_match := a[0].distance_to(b[-1]) <= tolerance and a[-1].distance_to(b[0]) <= tolerance
	return forward_match or reverse_match

func _repair_minor_parallel_records(road_records: Array[Dictionary]) -> Array[Dictionary]:
	var repaired: Array[Dictionary] = []
	for road_record in road_records:
		var road_class: String = String(road_record.get("road_class", "street"))
		if road_class == "arterial":
			repaired.append(road_record)
			continue

		var replaced_existing := false
		var skipped_candidate := false
		var candidate_points: PackedVector2Array = road_record.get("points", PackedVector2Array())
		var candidate_role: String = String(road_record.get("role", "local"))
		var candidate_owners: Array = road_record.get("owners", [])
		for index in range(repaired.size()):
			var existing_record: Dictionary = repaired[index]
			if String(existing_record.get("road_class", "street")) == "arterial":
				continue
			if existing_record.get("owners", []) != candidate_owners:
				continue
			var existing_points: PackedVector2Array = existing_record.get("points", PackedVector2Array())
			if not _road_endpoints_match(candidate_points, existing_points, 10.0):
				continue
			var existing_role: String = String(existing_record.get("role", "local"))
			if _minor_role_priority(candidate_role) > _minor_role_priority(existing_role):
				repaired[index] = road_record
				replaced_existing = true
			else:
				skipped_candidate = true
			break

		if replaced_existing or skipped_candidate:
			continue
		repaired.append(road_record)
	return repaired

func _minor_role_priority(role: String) -> int:
	match role:
		"local_spine":
			return 4
		"local_side_street":
			return 3
		"local_alley":
			return 2
		"trail":
			return 1
	return 0

func _repair_minor_triangle_chords(road_records: Array[Dictionary]) -> Array[Dictionary]:
	var spine_endpoint_keys_by_owner: Dictionary = {}
	for road_record in road_records:
		if String(road_record.get("role", "local")) != "local_spine":
			continue
		var owners: Array = road_record.get("owners", [])
		if owners.is_empty():
			continue
		var owner_id: int = owners[0]
		if not spine_endpoint_keys_by_owner.has(owner_id):
			spine_endpoint_keys_by_owner[owner_id] = []
		var points: PackedVector2Array = road_record.get("points", PackedVector2Array())
		if points.size() < 2:
			continue
		spine_endpoint_keys_by_owner[owner_id].append(_road_point_key(points[-1]))

	var repaired: Array[Dictionary] = []
	for road_record in road_records:
		var role: String = String(road_record.get("role", "local"))
		if role != "local_alley":
			repaired.append(road_record)
			continue
		var owners: Array = road_record.get("owners", [])
		if owners.is_empty():
			repaired.append(road_record)
			continue
		var owner_id: int = owners[0]
		var points: PackedVector2Array = road_record.get("points", PackedVector2Array())
		if points.size() < 2:
			continue
		var direct_distance := points[0].distance_to(points[-1])
		var spine_endpoint_keys: Array = spine_endpoint_keys_by_owner.get(owner_id, [])
		var from_key := _road_point_key(points[0])
		var to_key := _road_point_key(points[-1])
		if from_key in spine_endpoint_keys and to_key in spine_endpoint_keys and direct_distance < GRID_STEP * 1.35:
			continue
		repaired.append(road_record)
	return repaired

func _road_point_key(point: Vector2) -> String:
	return "%d:%d" % [roundi(point.x), roundi(point.y)]

func _polyline_length(points: PackedVector2Array) -> float:
	if points.size() < 2:
		return 0.0
	var total := 0.0
	for index in range(points.size() - 1):
		total += points[index].distance_to(points[index + 1])
	return total

func _build_buildings(layout, building_density: float, road_clearance: float, density_field: Dictionary) -> Array:
	var buildings: Array = []
	var occupied_by_district: Dictionary = {}
	var district_density_mult_by_type: Dictionary = density_field.get("district_density_mult_by_type", {})
	var periphery_roadside_count_by_type: Dictionary = density_field.get("periphery_roadside_count_by_type", {})
	for district_layout in layout.district_layouts:
		occupied_by_district[district_layout.district_id] = []
	for periphery_layout in layout.periphery_layouts:
		occupied_by_district[periphery_layout.district_id] = []

	for spec in LANDMARK_SPECS:
		var district_layout = _find_core_district_by_type(layout.district_layouts, spec["district_type"])
		if district_layout == null:
			continue

		var bounds := _get_bounds(district_layout.boundary_points)
		var occupied_rects: Array = occupied_by_district.get(district_layout.district_id, [])
		var building = _build_landmark_with_fallback(spec, district_layout, bounds, layout, road_clearance, occupied_rects)
		if building:
			building.access_node_id = _find_nearest_road_node_id(layout.road_nodes, building.position)
			buildings.append(building)
			occupied_rects.append(building.get_bounds())
			occupied_by_district[district_layout.district_id] = occupied_rects

	for district_layout in layout.district_layouts:
		var bounds := _get_bounds(district_layout.boundary_points)
		var occupied_rects: Array = occupied_by_district.get(district_layout.district_id, [])
		var district_density_mult: float = district_density_mult_by_type.get(district_layout.district_type, 1.0)
		var fragment_mult := _get_fragment_building_density_mult(layout.fragment_mode, district_layout.district_type, false)
		var generic_count := maxi(0, int((10 + district_layout.wealth_level * 2) * building_density * district_density_mult * fragment_mult))
		for _i in range(generic_count):
			var size := Vector2(
				_rng.randf_range(13.0, 22.0),
				_rng.randf_range(11.0, 19.0)
			)
			var building = _build_building_in_district("", "", district_layout, bounds, size, layout, road_clearance, occupied_rects, "generic")
			if building:
				if layout.fragment_mode == "ruined_fringe" and _rng.randf() < 0.38:
					building.building_id = "ruin_generic"
				building.access_node_id = _find_nearest_road_node_id(layout.road_nodes, building.position)
				buildings.append(building)
				occupied_rects.append(building.get_bounds())
		occupied_by_district[district_layout.district_id] = occupied_rects

	for building in _build_periphery_gate_landmarks(layout, road_clearance, occupied_by_district):
		buildings.append(building)

	for periphery_layout in layout.periphery_layouts:
		var bounds := _get_bounds(periphery_layout.boundary_points)
		var occupied_rects: Array = occupied_by_district.get(periphery_layout.district_id, [])
		var roadside_count := 3 if periphery_layout.district_type == DistrictData.DistrictType.PORT else 2
		if periphery_layout.district_type == DistrictData.DistrictType.SLUMS:
			roadside_count = 4
		roadside_count = int(periphery_roadside_count_by_type.get(periphery_layout.district_type, roadside_count))
		if periphery_layout.district_name == "garden_fringe":
			roadside_count = mini(roadside_count, 1)
		roadside_count = int(round(roadside_count * _get_fragment_building_density_mult(layout.fragment_mode, periphery_layout.district_type, true)))
		for _i in range(roadside_count):
			var size := Vector2(
				_rng.randf_range(12.0, 20.0),
				_rng.randf_range(10.0, 16.0)
			)
			var building = _build_building_in_district("", "", periphery_layout, bounds, size, layout, maxf(road_clearance * 0.8, 10.0), occupied_rects, "periphery")
			if building:
				if layout.fragment_mode == "ruined_fringe" and _rng.randf() < 0.22:
					building.building_id = "ruin_generic"
				building.access_node_id = _find_nearest_road_node_id(layout.road_nodes, building.position)
				buildings.append(building)
				occupied_rects.append(building.get_bounds())
		occupied_by_district[periphery_layout.district_id] = occupied_rects

	return _remove_overlapping_buildings(buildings)

func _remove_overlapping_buildings(buildings: Array) -> Array:
	var result: Array = []
	var occupied_rects: Array[Rect2] = []
	for landmark_pass in [true, false]:
		for building in buildings:
			if building.is_landmark != landmark_pass:
				continue
			var bounds: Rect2 = building.get_bounds().grow(2.0)
			if building.building_id.begins_with("gatehouse_") or building.building_id.begins_with("wall_segment_") or building.building_id.begins_with("dock_gate_") or building.building_id.begins_with("waterfront_gate_"):
				result.append(building)
				occupied_rects.append(bounds)
				continue
			var overlaps := false
			for occupied_rect in occupied_rects:
				if occupied_rect.intersects(bounds):
					overlaps = true
					break
			if overlaps:
				continue
			result.append(building)
			occupied_rects.append(bounds)
	return result

func _get_fragment_building_density_mult(fragment_mode: String, district_type: DistrictData.DistrictType, is_periphery: bool) -> float:
	match fragment_mode:
		"district_fragment":
			return 0.0 if is_periphery else 0.45
		"riverfront_fragment":
			if district_type in [DistrictData.DistrictType.PORT, DistrictData.DistrictType.COMMERCIAL]:
				return 0.95 if is_periphery else 0.82
			if district_type in [DistrictData.DistrictType.RESIDENTIAL, DistrictData.DistrictType.SLUMS]:
				return 0.78 if is_periphery else 0.58
			return 0.12
		"ruined_fringe":
			if is_periphery:
				return 0.68
			if district_type in [DistrictData.DistrictType.RESIDENTIAL, DistrictData.DistrictType.SLUMS]:
				return 0.34
			return 0.22
	return 1.0

func _build_periphery_gate_landmarks(layout, road_clearance: float, occupied_by_district: Dictionary) -> Array:
	var result: Array = []
	var is_enclosed: bool = layout.enclosure_mode != "none" and layout.enclosure_points.size() >= 3
	var is_walled_preset: bool = layout.preset_id == "walled_market_town"
	if is_enclosed:
		var gate_host_layout = _build_enclosure_host_layout(layout)
		if gate_host_layout != null:
			var gate_bounds := _get_bounds(gate_host_layout.boundary_points)
			var gate_occupied_rects: Array = occupied_by_district.get(gate_host_layout.district_id, [])
			for gate_index in range(layout.enclosure_gate_positions.size()):
				var gate_point: Vector2 = layout.enclosure_gate_positions[gate_index]
				var gatehouse = _build_named_landmark_with_preference(
					"gatehouse_%d" % (900 + gate_index),
					"Р“РѕСЂРѕРґСЃРєРёРµ РІРѕСЂРѕС‚Р°",
					gate_host_layout,
					gate_bounds,
					Vector2(30, 22),
					layout,
					maxf(road_clearance * 0.72, 8.0),
					gate_occupied_rects,
					gate_point
				)
				if gatehouse:
					_set_building_position(gatehouse, gate_point, Vector2(30, 22))
					gatehouse.access_node_id = _find_nearest_road_node_id(layout.road_nodes, gatehouse.position)
					result.append(gatehouse)
					gate_occupied_rects.append(gatehouse.get_bounds())

				for flank_step in [-1, 1]:
					var wall_target := _get_ring_point_near_gate(layout.enclosure_points, gate_point, flank_step)
					if wall_target == Vector2.INF:
						continue
					if _is_gate_point_redundant(layout.enclosure_watergate_positions, wall_target):
						continue
					var wall_segment = _build_named_landmark_with_preference(
						"wall_segment_%d_%d" % [900 + gate_index, maxi(flank_step, 0)],
						"Р“РѕСЂРѕРґСЃРєР°СЏ СЃС‚РµРЅР°",
						gate_host_layout,
						gate_bounds,
						Vector2(22, 14),
						layout,
						maxf(road_clearance * 0.68, 7.0),
						gate_occupied_rects,
						wall_target
					)
					if wall_segment:
						_set_building_position(wall_segment, wall_target, Vector2(22, 14))
						wall_segment.access_node_id = _find_nearest_road_node_id(layout.road_nodes, wall_segment.position)
						result.append(wall_segment)
						gate_occupied_rects.append(wall_segment.get_bounds())
			for watergate_index in range(layout.enclosure_watergate_positions.size()):
				var watergate_point: Vector2 = layout.enclosure_watergate_positions[watergate_index]
				var watergate_type := "waterfront_gate"
				if watergate_index < layout.enclosure_watergate_types.size():
					watergate_type = layout.enclosure_watergate_types[watergate_index]
				var watergate = _build_named_landmark_with_preference(
					("%s_%d" % [watergate_type, 950 + watergate_index]),
					"Dock Gate" if watergate_type == "dock_gate" else "Waterfront Gate",
					gate_host_layout,
					gate_bounds,
					Vector2(30, 18) if watergate_type == "dock_gate" else Vector2(24, 18),
					layout,
					maxf(road_clearance * 0.64, 7.0),
					gate_occupied_rects,
					watergate_point
				)
				if watergate:
					_set_building_position(watergate, watergate_point, Vector2(30, 18) if watergate_type == "dock_gate" else Vector2(24, 18))
					watergate.access_node_id = _find_nearest_road_node_id(layout.road_nodes, watergate.position)
					result.append(watergate)
					gate_occupied_rects.append(watergate.get_bounds())
			occupied_by_district[gate_host_layout.district_id] = gate_occupied_rects
	for periphery_layout in layout.periphery_layouts:
		var bounds := _get_bounds(periphery_layout.boundary_points)
		var occupied_rects: Array = occupied_by_district.get(periphery_layout.district_id, [])
		var nearest_node_id := _find_nearest_road_node_id(layout.road_nodes, periphery_layout.center_position)
		var nearest_node_position: Vector2 = layout.get_road_node_position(nearest_node_id)
		var layout_name: String = periphery_layout.district_name
		var should_place_gate: bool = "ворот" in layout_name or "тракт" in layout_name
		var should_place_watchtower: bool = periphery_layout.district_type == DistrictData.DistrictType.PORT

		if should_place_gate and not is_enclosed:
			var gatehouse = _build_named_landmark_with_preference(
				"gatehouse_%d" % periphery_layout.district_id,
				"Городские ворота",
				periphery_layout,
				bounds,
				Vector2(30, 22),
				layout,
				maxf(road_clearance * 0.72, 8.0),
				occupied_rects,
				nearest_node_position
			)
			if gatehouse:
				gatehouse.access_node_id = nearest_node_id
				result.append(gatehouse)
				occupied_rects.append(gatehouse.get_bounds())

		if should_place_watchtower:
			var tower = _build_named_landmark_with_preference(
				"watchtower_periphery_%d" % periphery_layout.district_id,
				"Сторожевая башня",
				periphery_layout,
				bounds,
				Vector2(22, 20),
				layout,
				maxf(road_clearance * 0.74, 8.0),
				occupied_rects,
				nearest_node_position
			)
			if tower:
				tower.access_node_id = nearest_node_id
				result.append(tower)
				occupied_rects.append(tower.get_bounds())

		if is_walled_preset and should_place_gate and not is_enclosed:
			var flank_points := _get_gate_flank_points(periphery_layout)
			for flank_index in range(flank_points.size()):
				var wall_segment = _build_named_landmark_with_preference(
					"wall_segment_%d_%d" % [periphery_layout.district_id, flank_index],
					"Городская стена",
					periphery_layout,
					bounds,
					Vector2(22, 14),
					layout,
					maxf(road_clearance * 0.68, 7.0),
					occupied_rects,
					flank_points[flank_index]
				)
				if wall_segment:
					wall_segment.access_node_id = _find_nearest_road_node_id(layout.road_nodes, wall_segment.position)
					result.append(wall_segment)
					occupied_rects.append(wall_segment.get_bounds())

		occupied_by_district[periphery_layout.district_id] = occupied_rects
	return result

func _build_road_graph(road_records: Array[Dictionary]) -> Dictionary:
	var road_nodes: Array = []
	var road_edges: Array = []
	var point_to_node_id: Dictionary = {}
	var next_node_id := 0
	var next_edge_id := 0

	for road_record in road_records:
		var road_path: PackedVector2Array = road_record.get("points", PackedVector2Array())
		var road_class: String = road_record.get("road_class", "street")
		var road_role: String = road_record.get("role", "local")
		var is_bridge: bool = road_record.get("is_bridge", false)
		var bridge_tier: String = road_record.get("bridge_tier", "")
		if road_path.size() < 2:
			continue
		for index in range(road_path.size()):
			var point: Vector2 = road_path[index]
			var node_id := _find_or_create_road_node_id(road_nodes, point_to_node_id, point, next_node_id)
			if node_id == next_node_id:
				next_node_id += 1

			if index == 0:
				continue

			var previous_point: Vector2 = road_path[index - 1]
			var previous_node_id := _find_or_create_road_node_id(road_nodes, point_to_node_id, previous_point, next_node_id)
			if previous_node_id == next_node_id:
				next_node_id += 1

			if previous_node_id == node_id or _edge_exists(road_edges, previous_node_id, node_id):
				continue

			var edge = CityRoadEdgeDataScript.new()
			edge.edge_id = next_edge_id
			next_edge_id += 1
			edge.from_node_id = previous_node_id
			edge.to_node_id = node_id
			var path_points: Array[Vector2] = [previous_point, point]
			edge.path_points = path_points
			edge.length = previous_point.distance_to(point)
			edge.road_class = road_class
			edge.road_role = road_role
			edge.is_bridge = is_bridge
			edge.bridge_tier = bridge_tier
			road_edges.append(edge)

	for road_edge in road_edges:
		var from_node = road_nodes[road_edge.from_node_id]
		var to_node = road_nodes[road_edge.to_node_id]
		if road_edge.edge_id not in from_node.connected_edge_ids:
			from_node.connected_edge_ids.append(road_edge.edge_id)
		if road_edge.edge_id not in to_node.connected_edge_ids:
			to_node.connected_edge_ids.append(road_edge.edge_id)

	return {"nodes": road_nodes, "edges": road_edges}

func _build_arterial_skeleton(city_size: Vector2, anchors: Array[Dictionary], preset: Dictionary, water_archetype: String, focal_space: Dictionary) -> Array[Dictionary]:
	var roads: Array[Dictionary] = []
	var anchors_by_type := _map_anchors_by_type(anchors)
	var center := city_size / 2.0
	var focal_position: Vector2 = focal_space.get("position", center)
	var focal_type: String = String(focal_space.get("type", "none"))
	var arterial_jitter_scale: float = preset.get("arterial_jitter_scale", 1.0)

	var palace = anchors_by_type.get(DistrictData.DistrictType.PALACE)
	var commercial = anchors_by_type.get(DistrictData.DistrictType.COMMERCIAL)
	var port = anchors_by_type.get(DistrictData.DistrictType.PORT)
	var temple = anchors_by_type.get(DistrictData.DistrictType.TEMPLE)
	var slums = anchors_by_type.get(DistrictData.DistrictType.SLUMS)
	var residential = anchors_by_type.get(DistrictData.DistrictType.RESIDENTIAL)

	if palace and commercial:
		roads.append(_make_road_record(
			_make_curved_path(palace["position"], commercial["position"], 1, arterial_jitter_scale),
			"arterial",
			[palace["id"], commercial["id"]],
			"civic_spine"
		))
	if commercial and port:
		roads.append(_make_road_record(
			_make_curved_path(commercial["position"], port["position"], 1, arterial_jitter_scale),
			"arterial",
			[commercial["id"], port["id"]],
			"trade_spine"
		))
	if commercial and residential:
		roads.append(_make_road_record(
			_make_curved_path(residential["position"], commercial["position"], 1, arterial_jitter_scale),
			"arterial",
			[residential["id"], commercial["id"]],
			"market_residential"
		))
	if commercial and slums:
		roads.append(_make_road_record(
			_make_curved_path(commercial["position"], slums["position"], 1, arterial_jitter_scale),
			"arterial",
			[commercial["id"], slums["id"]],
			"market_slums"
		))
	if temple and palace:
		roads.append(_make_road_record(
			_make_curved_path(temple["position"], palace["position"], 1, arterial_jitter_scale),
			"arterial",
			[temple["id"], palace["id"]],
			"civic_temple"
		))

	var ring_points := PackedVector2Array()
	for district_type in [
		DistrictData.DistrictType.RESIDENTIAL,
		DistrictData.DistrictType.TEMPLE,
		DistrictData.DistrictType.PALACE,
		DistrictData.DistrictType.COMMERCIAL,
		DistrictData.DistrictType.PORT,
		DistrictData.DistrictType.SLUMS,
	]:
		var anchor = anchors_by_type.get(district_type)
		if anchor:
			ring_points.append(anchor["position"])
	if ring_points.size() >= 4:
		ring_points.append(ring_points[0])
		var owned_ids: Array[int] = []
		for anchor in anchors:
			owned_ids.append(anchor["id"])
		roads.append(_make_road_record(ring_points, "arterial", owned_ids, "inner_ring"))

	if palace:
		roads.append(_make_road_record(
			_make_curved_path(palace["position"], Vector2(city_size.x * 0.50, 24.0), 1, arterial_jitter_scale),
			"arterial",
			[palace["id"]],
			"north_approach"
		))
	if port:
		roads.append(_make_road_record(
			_make_curved_path(port["position"], Vector2(city_size.x - 24.0, city_size.y * 0.78), 1, arterial_jitter_scale),
			"arterial",
			[port["id"]],
			"port_approach"
		))
	if residential:
		roads.append(_make_road_record(
			_make_curved_path(residential["position"], Vector2(24.0, city_size.y * 0.36), 1, arterial_jitter_scale),
			"arterial",
			[residential["id"]],
			"west_approach"
		))
	if slums:
		roads.append(_make_road_record(
			_make_curved_path(slums["position"], Vector2(city_size.x * 0.22, city_size.y - 24.0), 1, arterial_jitter_scale),
			"arterial",
			[slums["id"]],
			"south_approach"
		))

	match water_archetype:
		"coast":
			if port and commercial:
				roads.append(_make_road_record(
					_make_curved_path(port["position"], Vector2(city_size.x - 24.0, city_size.y * 0.58), 1, arterial_jitter_scale * 0.75),
					"arterial",
					[port["id"], commercial["id"]],
					"shoreline_approach"
				))
			if port and residential:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], port["position"], 1, arterial_jitter_scale * 0.90),
					"street",
					[residential["id"], port["id"]],
					"shoreline_cross"
				))
		"river_bank":
			if port and commercial:
				roads.append(_make_road_record(
					_make_curved_path(commercial["position"], port["position"], 2, arterial_jitter_scale * 1.05),
					"arterial",
					[commercial["id"], port["id"]],
					"riverbank_trade"
				))
			if slums and commercial:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], commercial["position"], 2, arterial_jitter_scale * 1.10),
					"street",
					[slums["id"], commercial["id"]],
					"riverbank_spill"
				))
		"river_crossing":
			if residential and commercial:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], commercial["position"], 2, arterial_jitter_scale * 0.95),
					"arterial",
					[residential["id"], commercial["id"]],
					"crossing_main"
				))
			if slums and port:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], port["position"], 1, arterial_jitter_scale * 1.00),
					"street",
					[slums["id"], port["id"]],
					"crossing_minor"
				))
		"estuary":
			if commercial and port:
				roads.append(_make_road_record(
					_make_curved_path(commercial["position"], port["position"], 2, arterial_jitter_scale * 0.90),
					"arterial",
					[commercial["id"], port["id"]],
					"estuary_port"
				))
			if residential and commercial:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], commercial["position"], 1, arterial_jitter_scale * 0.85),
					"street",
					[residential["id"], commercial["id"]],
					"estuary_bank"
				))
		"confluence":
			if commercial and residential:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], commercial["position"], 2, arterial_jitter_scale * 0.92),
					"arterial",
					[residential["id"], commercial["id"]],
					"confluence_main"
				))
			if slums and commercial:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], commercial["position"], 2, arterial_jitter_scale * 1.04),
					"street",
					[slums["id"], commercial["id"]],
					"confluence_branch"
				))
			if port and commercial:
				roads.append(_make_road_record(
					_make_curved_path(port["position"], commercial["position"], 1, arterial_jitter_scale * 0.88),
					"street",
					[port["id"], commercial["id"]],
					"confluence_bank"
				))

	if focal_type != "none":
		if commercial:
			roads.append(_make_road_record(
				_make_curved_path(commercial["position"], focal_position, 1, arterial_jitter_scale * 0.70),
				"arterial" if focal_type in ["market_square", "civic_square", "gate_square", "harbor_square"] else "street",
				[commercial["id"]],
				"focal_commercial"
			))
		if focal_type == "civic_square":
			if palace:
				roads.append(_make_road_record(
					_make_curved_path(palace["position"], focal_position, 1, arterial_jitter_scale * 0.60),
					"arterial",
					[palace["id"]],
					"focal_palace"
				))
			if temple:
				roads.append(_make_road_record(
					_make_curved_path(temple["position"], focal_position, 1, arterial_jitter_scale * 0.60),
					"arterial",
					[temple["id"]],
					"focal_temple"
				))
		elif focal_type == "bridge_focus":
			if port:
				roads.append(_make_road_record(
					_make_curved_path(port["position"], focal_position, 1, arterial_jitter_scale * 0.72),
					"street",
					[port["id"]],
					"focal_port"
				))
			if slums:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], focal_position, 1, arterial_jitter_scale * 0.82),
					"street",
					[slums["id"]],
					"focal_slums"
				))
		elif focal_type == "harbor_square":
			if port:
				roads.append(_make_road_record(
					_make_curved_path(port["position"], focal_position, 1, arterial_jitter_scale * 0.64),
					"arterial",
					[port["id"]],
					"focal_harbor_port"
				))
			if residential:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], focal_position, 1, arterial_jitter_scale * 0.74),
					"street",
					[residential["id"]],
					"focal_harbor_residential"
				))
		elif focal_type == "gate_square":
			if residential:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], focal_position, 1, arterial_jitter_scale * 0.66),
					"arterial",
					[residential["id"]],
					"focal_gate_residential"
				))
			if palace:
				roads.append(_make_road_record(
					_make_curved_path(palace["position"], focal_position, 1, arterial_jitter_scale * 0.60),
					"street",
					[palace["id"]],
					"focal_gate_palace"
				))
		elif focal_type == "confluence_focus":
			if slums:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], focal_position, 1, arterial_jitter_scale * 0.86),
					"street",
					[slums["id"]],
					"focal_confluence_slums"
				))
			if port:
				roads.append(_make_road_record(
					_make_curved_path(port["position"], focal_position, 1, arterial_jitter_scale * 0.78),
					"street",
					[port["id"]],
					"focal_confluence_port"
				))

	var preset_label := String(preset.get("label", ""))
	match preset_label:
		"Walled Market Town":
			if commercial:
				roads.append(_make_road_record(
					_make_curved_path(commercial["position"], focal_position, 1, arterial_jitter_scale * 0.75),
					"arterial",
					[commercial["id"]],
					"market_square"
				))
			if preset.get("extra_market_spokes", false):
				if residential and commercial:
					roads.append(_make_road_record(
						_make_curved_path(residential["position"], focal_position, 1, arterial_jitter_scale * 0.70),
						"arterial",
						[residential["id"], commercial["id"]],
						"market_spoke_west"
					))
				if port and commercial:
					roads.append(_make_road_record(
						_make_curved_path(port["position"], focal_position, 1, arterial_jitter_scale * 0.70),
						"arterial",
						[port["id"], commercial["id"]],
						"market_spoke_south"
					))
		"Temple Civic City":
			if temple and commercial:
				roads.append(_make_road_record(
					_make_curved_path(temple["position"], commercial["position"], 1, arterial_jitter_scale * 0.65),
					"arterial",
					[temple["id"], commercial["id"]],
					"ceremonial_axis"
				))
			if preset.get("ceremonial_spokes", false):
				if palace:
					roads.append(_make_road_record(
						_make_curved_path(palace["position"], focal_position, 1, arterial_jitter_scale * 0.55),
						"arterial",
						[palace["id"]],
						"civic_spoke"
					))
				if temple:
					roads.append(_make_road_record(
						_make_curved_path(temple["position"], focal_position, 1, arterial_jitter_scale * 0.55),
						"arterial",
						[temple["id"]],
						"temple_spoke"
					))
		"Slum Heavy River City":
			if slums and port:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], port["position"], 2, arterial_jitter_scale * 1.20),
					"arterial",
					[slums["id"], port["id"]],
					"river_edge"
				))
			if slums:
				roads.append(_make_road_record(
					_make_curved_path(slums["position"], Vector2(24.0, city_size.y * 0.88), 2, arterial_jitter_scale * 1.20),
					"arterial",
					[slums["id"]],
					"outer_approach"
				))
			if preset.get("extra_slum_spill", false) and residential and slums:
				roads.append(_make_road_record(
					_make_curved_path(residential["position"], slums["position"], 2, arterial_jitter_scale * 1.25),
					"street",
					[residential["id"], slums["id"]],
					"slum_spill"
				))
		"Compact Port City":
			if preset.get("extra_dock_connectors", false):
				if port and commercial:
					roads.append(_make_road_record(
						_make_curved_path(port["position"], focal_position, 1, arterial_jitter_scale * 0.85),
						"street",
						[port["id"], commercial["id"]],
						"dock_cross"
					))
				if port and palace:
					roads.append(_make_road_record(
						_make_curved_path(port["position"], palace["position"], 1, arterial_jitter_scale * 0.95),
						"street",
						[port["id"], palace["id"]],
						"harbor_civic"
					))

	return roads

func _extract_road_paths(road_records: Array[Dictionary]) -> Array[PackedVector2Array]:
	var road_paths: Array[PackedVector2Array] = []
	for road_record in road_records:
		var road_path: PackedVector2Array = road_record.get("points", PackedVector2Array())
		if road_path.size() >= 2:
			road_paths.append(road_path)
	return road_paths

func _apply_bridge_hierarchy(road_records: Array[Dictionary], water_polygons: Array[PackedVector2Array]) -> Array[Dictionary]:
	if water_polygons.is_empty():
		return road_records

	var result: Array[Dictionary] = []
	for road_record in road_records:
		var new_record := road_record.duplicate(true)
		var points: PackedVector2Array = new_record.get("points", PackedVector2Array())
		if points.size() < 2:
			continue

		var crossing_range := _find_water_crossing_range(points, water_polygons)
		if crossing_range.x >= 0 and crossing_range.y > crossing_range.x:
			var road_class: String = new_record.get("road_class", "street")
			new_record["is_bridge"] = true
			new_record["bridge_tier"] = "major" if road_class == "arterial" else "minor"
			new_record["points"] = _straighten_bridge_points(points, crossing_range.x, crossing_range.y)
		else:
			new_record["is_bridge"] = false
			new_record["bridge_tier"] = ""

		result.append(new_record)
	return result

func _smooth_road_records(road_records: Array[Dictionary]) -> Array[Dictionary]:
	var smoothed: Array[Dictionary] = []
	for road_record in road_records:
		var new_record := road_record.duplicate(true)
		var road_class: String = new_record.get("road_class", "street")
		var road_role: String = new_record.get("role", "local")
		var iterations := 0
		match road_class:
			"arterial":
				iterations = 2
		if _is_crossing_cleanup_role(road_role):
			iterations = 0
		var points: PackedVector2Array = new_record.get("points", PackedVector2Array())
		for _i in range(iterations):
			points = _chaikin_smooth(points)
		new_record["points"] = points
		smoothed.append(new_record)
	return smoothed

func _find_water_crossing_range(points: PackedVector2Array, water_polygons: Array[PackedVector2Array]) -> Vector2i:
	var first_index := -1
	var last_index := -1
	for index in range(points.size() - 1):
		if _segment_crosses_any_water(points[index], points[index + 1], water_polygons):
			if first_index == -1:
				first_index = index
			last_index = index + 1
	if first_index == -1:
		return Vector2i(-1, -1)
	return Vector2i(first_index, last_index)

func _segment_crosses_any_water(from_point: Vector2, to_point: Vector2, water_polygons: Array[PackedVector2Array]) -> bool:
	if _point_in_any_polygon(from_point, water_polygons) or _point_in_any_polygon(to_point, water_polygons):
		return true
	for sample_index in range(1, 8):
		var t := float(sample_index) / 8.0
		if _point_in_any_polygon(from_point.lerp(to_point, t), water_polygons):
			return true
	return false

func _straighten_bridge_points(points: PackedVector2Array, start_index: int, end_index: int) -> PackedVector2Array:
	if points.size() < 2:
		return points
	var clamped_start := clampi(start_index, 0, points.size() - 2)
	var clamped_end := clampi(end_index, clamped_start + 1, points.size() - 1)
	var straightened := PackedVector2Array()
	for index in range(clamped_start + 1):
		straightened.append(points[index])
	straightened.append(points[clamped_end])
	for index in range(clamped_end + 1, points.size()):
		straightened.append(points[index])
	return _dedupe_path_points(straightened)

func _chaikin_smooth(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 3:
		return points

	var smoothed := PackedVector2Array()
	smoothed.append(points[0])
	for index in range(points.size() - 1):
		var a: Vector2 = points[index]
		var b: Vector2 = points[index + 1]
		smoothed.append(a.lerp(b, 0.25))
		smoothed.append(a.lerp(b, 0.75))
	smoothed.append(points[-1])
	return _dedupe_path_points(smoothed)

func _dedupe_path_points(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		if result.is_empty() or not result[-1].is_equal_approx(point):
			result.append(point)
	return result

func _map_anchors_by_type(anchors: Array[Dictionary]) -> Dictionary:
	var result := {}
	for anchor in anchors:
		result[anchor["spec"]["type"]] = anchor
	return result

func _get_arterial_influence_score(point: Vector2, anchor_id: int, arterial_skeleton: Array[Dictionary]) -> float:
	if arterial_skeleton.is_empty():
		return 0.0

	var own_distance := INF
	var foreign_distance := INF
	for road_record in arterial_skeleton:
		var owners: Array = road_record.get("owners", [])
		var distance := _distance_to_polyline(point, road_record.get("points", PackedVector2Array()))
		if anchor_id in owners:
			own_distance = minf(own_distance, distance)
		else:
			foreign_distance = minf(foreign_distance, distance)

	var score := 0.0
	if own_distance < INF:
		score += own_distance * 42.0
	if foreign_distance < INF:
		score += maxf(160.0 - foreign_distance, 0.0) * 18.0
	return score

func _make_road_record(points: PackedVector2Array, road_class: String, owners: Array[int] = [], role: String = "local") -> Dictionary:
	return {
		"points": points,
		"road_class": road_class,
		"owners": owners.duplicate(),
		"role": role,
	}

func _attach_navigation_references(layout) -> void:
	for district_layout in layout.district_layouts:
		district_layout.entry_node_ids.clear()
		district_layout.primary_entry_node_ids.clear()
		district_layout.secondary_entry_node_ids.clear()
		district_layout.patrol_node_ids.clear()
		district_layout.patrol_hotspot_node_ids.clear()
		district_layout.waypoints.clear()

		var patrol_candidates := _find_district_road_nodes(layout.road_nodes, district_layout.boundary_points, district_layout.center_position)
		if patrol_candidates.size() < 4:
			for node_id in _find_nearest_road_nodes(layout.road_nodes, district_layout.center_position, 4):
				if node_id not in patrol_candidates:
					patrol_candidates.append(node_id)

		var navigation_plan := _build_district_navigation_plan(layout, district_layout, patrol_candidates)
		district_layout.primary_entry_node_ids = navigation_plan.get("primary_entries", [])
		district_layout.secondary_entry_node_ids = navigation_plan.get("secondary_entries", [])
		district_layout.patrol_hotspot_node_ids = navigation_plan.get("hotspots", [])

		for node_id in district_layout.primary_entry_node_ids:
			if node_id not in district_layout.entry_node_ids:
				district_layout.entry_node_ids.append(node_id)
		for node_id in district_layout.secondary_entry_node_ids:
			if node_id not in district_layout.entry_node_ids:
				district_layout.entry_node_ids.append(node_id)
		for node_id in district_layout.patrol_hotspot_node_ids:
			if node_id not in district_layout.patrol_node_ids:
				district_layout.patrol_node_ids.append(node_id)

		for node_id in district_layout.patrol_node_ids:
			district_layout.waypoints.append(layout.get_road_node_position(node_id))

func _build_district_navigation_plan(layout, district_layout, patrol_candidates: Array[int]) -> Dictionary:
	var scored_entries: Array[Dictionary] = []
	var scored_hotspots: Array[Dictionary] = []
	for node_id in patrol_candidates:
		var road_node = layout.get_road_node(node_id)
		if road_node == null:
			continue
		var road_class: String = CityNavigationScript.get_node_primary_road_class(layout, node_id)
		var center_distance: float = road_node.position.distance_to(district_layout.center_position)
		var boundary_distance: float = _distance_to_polygon_edges(road_node.position, district_layout.boundary_points)
		var degree: int = road_node.connected_edge_ids.size()
		scored_entries.append({
			"node_id": node_id,
			"road_class": road_class,
			"boundary_distance": boundary_distance,
			"center_distance": center_distance,
			"degree": degree,
			"class_rank": _road_class_rank(road_class),
		})
		scored_hotspots.append({
			"node_id": node_id,
			"road_class": road_class,
			"center_distance": center_distance,
			"degree": degree,
			"preference": _district_hotspot_preference(district_layout, road_class),
		})

	scored_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["class_rank"] != b["class_rank"]:
			return a["class_rank"] < b["class_rank"]
		if not is_equal_approx(a["boundary_distance"], b["boundary_distance"]):
			return a["boundary_distance"] < b["boundary_distance"]
		if a["degree"] != b["degree"]:
			return a["degree"] > b["degree"]
		return a["center_distance"] > b["center_distance"]
	)
	scored_hotspots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a["preference"], b["preference"]):
			return a["preference"] > b["preference"]
		if a["degree"] != b["degree"]:
			return a["degree"] > b["degree"]
		return a["center_distance"] < b["center_distance"]
	)

	var primary_entries := _take_unique_nodes(scored_entries, 2)
	var secondary_entries := _take_unique_nodes(scored_entries.slice(primary_entries.size()), 2, primary_entries)
	var hotspot_target := 2 if district_layout.current_crime_rate < 0.35 else 3
	if district_layout.current_crime_rate > 0.65:
		hotspot_target = 4
	var hotspots := _take_unique_nodes(scored_hotspots, hotspot_target, primary_entries + secondary_entries)
	if hotspots.is_empty():
		hotspots = _take_unique_nodes(scored_hotspots, 2)

	return {
		"primary_entries": primary_entries,
		"secondary_entries": secondary_entries,
		"hotspots": hotspots,
	}

func _find_district_road_nodes(road_nodes: Array, boundary_points: Array[Vector2], center_position: Vector2) -> Array[int]:
	var polygon := PackedVector2Array(boundary_points)
	var scored: Array[Dictionary] = []
	for road_node in road_nodes:
		if road_node == null:
			continue
		if not Geometry2D.is_point_in_polygon(road_node.position, polygon):
			continue
		scored.append({
			"node_id": road_node.node_id,
			"distance": road_node.position.distance_to(center_position),
		})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["distance"] < b["distance"]
	)

	var result: Array[int] = []
	for candidate in scored:
		result.append(candidate["node_id"])
	return result

func _find_or_create_road_node_id(road_nodes: Array, point_to_node_id: Dictionary, point: Vector2, fallback_node_id: int) -> int:
	var point_key := _vec_key(point)
	if point_to_node_id.has(point_key):
		return point_to_node_id[point_key]

	for road_node in road_nodes:
		if road_node.position.distance_to(point) <= 1.0:
			point_to_node_id[point_key] = road_node.node_id
			return road_node.node_id

	var road_node = CityRoadNodeDataScript.new()
	road_node.node_id = fallback_node_id
	road_node.position = point
	road_nodes.append(road_node)
	point_to_node_id[point_key] = road_node.node_id
	return road_node.node_id

func _find_nearest_road_node_id(road_nodes: Array, point: Vector2) -> int:
	var best_node_id := -1
	var best_distance: float = INF
	for road_node in road_nodes:
		if road_node == null:
			continue
		var distance: float = road_node.position.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best_node_id = road_node.node_id
	return best_node_id

func _find_nearest_road_nodes(road_nodes: Array, point: Vector2, limit: int) -> Array[int]:
	var scored: Array[Dictionary] = []
	for road_node in road_nodes:
		if road_node == null:
			continue
		scored.append({
			"node_id": road_node.node_id,
			"distance": road_node.position.distance_to(point),
		})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["distance"] < b["distance"]
	)
	var result: Array[int] = []
	for candidate in scored:
		result.append(candidate["node_id"])
		if result.size() >= limit:
			break
	return result

func _distance_to_polygon_edges(point: Vector2, polygon: Array[Vector2]) -> float:
	if polygon.size() < 2:
		return INF
	var best := INF
	for index in range(polygon.size()):
		var next_index := (index + 1) % polygon.size()
		var closest := Geometry2D.get_closest_point_to_segment(point, polygon[index], polygon[next_index])
		best = minf(best, point.distance_to(closest))
	return best

func _district_hotspot_preference(district_layout, road_class: String) -> float:
	var base := 0.0
	match road_class:
		"arterial":
			base = 1.0
		"street":
			base = 1.15
		"alley":
			base = 0.35
		"trail":
			base = 0.10

	if district_layout.current_crime_rate >= 0.5 and road_class == "alley":
		base += 0.65
	if district_layout.current_crime_rate >= 0.7 and road_class == "alley":
		base += 0.35
	if district_layout.district_type == DistrictData.DistrictType.SLUMS and road_class == "alley":
		base += 0.25
	if district_layout.district_type in [DistrictData.DistrictType.PALACE, DistrictData.DistrictType.TEMPLE] and road_class == "arterial":
		base += 0.10
	return base

func _road_class_rank(road_class: String) -> int:
	match road_class:
		"arterial":
			return 0
		"street":
			return 1
		"alley":
			return 2
		"trail":
			return 3
	return 4

func _take_unique_nodes(scored_candidates: Array, limit: int, excluded: Array[int] = []) -> Array[int]:
	var result: Array[int] = []
	for candidate in scored_candidates:
		var node_id: int = candidate.get("node_id", -1)
		if node_id < 0 or node_id in excluded or node_id in result:
			continue
		result.append(node_id)
		if result.size() >= limit:
			break
	return result

func _edge_exists(road_edges: Array, from_node_id: int, to_node_id: int) -> bool:
	for road_edge in road_edges:
		if road_edge == null:
			continue
		if road_edge.from_node_id == from_node_id and road_edge.to_node_id == to_node_id:
			return true
		if road_edge.from_node_id == to_node_id and road_edge.to_node_id == from_node_id:
			return true
	return false

func _build_landmark_with_fallback(spec: Dictionary, district_layout, bounds: Rect2, layout, road_clearance: float, occupied_rects: Array):
	var size: Vector2 = spec.get("size", Vector2(28, 22))
	var preferred_point: Vector2 = _get_landmark_preferred_point(spec, layout, district_layout)
	var clearance_variants := [road_clearance + 6.0, road_clearance, maxf(road_clearance * 0.6, 10.0)]
	for clearance in clearance_variants:
		var building = _build_building_in_district(
			spec["id"],
			_resolve_building_name(spec["id"]),
			district_layout,
			bounds,
			size,
			layout,
			clearance,
			occupied_rects,
			"landmark",
			preferred_point
		)
		if building:
			building.icon_path = spec["icon"]
			building.is_landmark = true
			return building
	return null

func _get_landmark_preferred_point(spec: Dictionary, layout, district_layout) -> Vector2:
	if layout.focal_space_radius <= 0.0:
		return Vector2.INF
	if spec["id"] not in ["city_hall", "market", "temple_b"]:
		return Vector2.INF
	if district_layout.district_type not in [DistrictData.DistrictType.PALACE, DistrictData.DistrictType.COMMERCIAL, DistrictData.DistrictType.TEMPLE]:
		return Vector2.INF
	var direction: Vector2 = (district_layout.center_position - layout.focal_space_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	return layout.focal_space_position + direction * (layout.focal_space_radius + 22.0)

func _build_named_landmark_with_preference(building_id: String, building_name: String, district_layout, bounds: Rect2, size: Vector2, layout, road_clearance: float, occupied_rects: Array, preferred_point: Vector2):
	var building = _build_building_in_district(
		building_id,
		building_name,
		district_layout,
		bounds,
		size,
		layout,
		road_clearance,
		occupied_rects,
		"landmark",
		preferred_point
	)
	if building:
		building.is_landmark = true
	return building

func _build_building_in_district(building_id: String, building_name: String, district_layout, bounds: Rect2, size: Vector2, layout, road_clearance: float, occupied_rects: Array, frontage_mode: String, preferred_point: Vector2 = Vector2.INF):
	var position := _find_buildable_point(
		district_layout.boundary_points,
		bounds,
		district_layout.center_position,
		size,
		layout,
		district_layout,
		road_clearance,
		occupied_rects,
		frontage_mode,
		preferred_point
	)
	if position == Vector2.INF:
		return null

	var building = CityBuildingLayoutDataScript.new()
	building.building_id = building_id
	building.building_name = building_name
	building.district_id = district_layout.district_id
	building.position = position
	building.footprint = _make_building_footprint(position, size)
	building.is_landmark = false
	return building

func _set_building_position(building, position: Vector2, size: Vector2) -> void:
	building.position = position
	building.footprint = _make_building_footprint(position, size)

func _build_boundary_from_cells(cells: Array, fallback_center: Vector2, district_inset: float) -> Array[Vector2]:
	if cells.is_empty():
		return _make_building_footprint(fallback_center, Vector2(120, 90))

	var loops := _trace_cell_loops(cells)
	var merged := _pick_largest_polygon(loops)
	if merged.is_empty():
		return _make_building_footprint(fallback_center, Vector2(120, 90))

	var inset_result := Geometry2D.offset_polygon(merged, -district_inset)
	if not inset_result.is_empty():
		merged = _pick_largest_polygon(inset_result)
	return _packed_to_array(merged)

func _trace_cell_loops(cells: Array) -> Array[PackedVector2Array]:
	var occupied := {}
	for cell in cells:
		occupied[_vec_key(cell)] = cell

	var next_edges := {}
	var point_lookup := {}
	for cell in cells:
		var center: Vector2 = cell
		var top_left := center + Vector2(-GRID_STEP * 0.5, -GRID_STEP * 0.5)
		var top_right := center + Vector2(GRID_STEP * 0.5, -GRID_STEP * 0.5)
		var bottom_right := center + Vector2(GRID_STEP * 0.5, GRID_STEP * 0.5)
		var bottom_left := center + Vector2(-GRID_STEP * 0.5, GRID_STEP * 0.5)

		if not occupied.has(_vec_key(center + Vector2(0.0, -GRID_STEP))):
			_register_edge(next_edges, point_lookup, top_left, top_right)
		if not occupied.has(_vec_key(center + Vector2(GRID_STEP, 0.0))):
			_register_edge(next_edges, point_lookup, top_right, bottom_right)
		if not occupied.has(_vec_key(center + Vector2(0.0, GRID_STEP))):
			_register_edge(next_edges, point_lookup, bottom_right, bottom_left)
		if not occupied.has(_vec_key(center + Vector2(-GRID_STEP, 0.0))):
			_register_edge(next_edges, point_lookup, bottom_left, top_left)

	var remaining := next_edges.duplicate()
	var loops: Array[PackedVector2Array] = []
	while not remaining.is_empty():
		var start_key: String = remaining.keys()[0]
		var current_key := start_key
		var loop := PackedVector2Array()
		while remaining.has(current_key):
			loop.append(point_lookup[current_key])
			var next_key: String = remaining[current_key]
			remaining.erase(current_key)
			current_key = next_key
			if current_key == start_key:
				break
		loop = _remove_collinear_points(loop)
		if loop.size() >= 3:
			loops.append(loop)
	return loops

func _register_edge(next_edges: Dictionary, point_lookup: Dictionary, from_point: Vector2, to_point: Vector2) -> void:
	var from_key := _vec_key(from_point)
	var to_key := _vec_key(to_point)
	next_edges[from_key] = to_key
	point_lookup[from_key] = from_point
	point_lookup[to_key] = to_point

func _remove_collinear_points(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 4:
		return points

	var simplified := PackedVector2Array()
	for index in range(points.size()):
		var previous := points[(index - 1 + points.size()) % points.size()]
		var current := points[index]
		var next := points[(index + 1) % points.size()]
		if absf(_cross(previous, current, next)) <= 0.01:
			continue
		simplified.append(current)
	return simplified

func _vec_key(point: Vector2) -> String:
	return "%0.3f:%0.3f" % [point.x, point.y]

func _pick_largest_polygon(polygons: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area := -1.0
	for polygon in polygons:
		var area := absf(_polygon_area(polygon))
		if area > best_area:
			best_area = area
			best = polygon
	return best

func _packed_to_array(points: PackedVector2Array) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point in points:
		result.append(point)
	return result

func _build_waypoints(boundary_points: Array[Vector2], center_position: Vector2) -> Array[Vector2]:
	var waypoints: Array[Vector2] = [center_position]
	if boundary_points.is_empty():
		return waypoints

	var step := maxi(1, int(boundary_points.size() / 4.0))
	for index in range(0, boundary_points.size(), step):
		var point: Vector2 = boundary_points[index]
		waypoints.append(center_position.lerp(point, 0.70))
		if waypoints.size() >= 5:
			break
	return waypoints

func _make_curved_path(from_point: Vector2, to_point: Vector2, jitter_steps: int, jitter_scale: float = 1.0) -> PackedVector2Array:
	var path := PackedVector2Array()
	path.append(from_point)
	for step in range(1, jitter_steps + 1):
		var t := float(step) / float(jitter_steps + 1)
		var mid := from_point.lerp(to_point, t)
		var tangent := (to_point - from_point).normalized().orthogonal()
		mid += tangent * _rng.randf_range(-28.0 * jitter_scale, 28.0 * jitter_scale)
		path.append(mid)
	path.append(to_point)
	return path

func _make_building_footprint(center_position: Vector2, size: Vector2 = Vector2(18, 14)) -> Array[Vector2]:
	var half := size / 2.0
	return [
		center_position + Vector2(-half.x, -half.y),
		center_position + Vector2(half.x, -half.y),
		center_position + Vector2(half.x, half.y),
		center_position + Vector2(-half.x, half.y),
	]

func _find_buildable_point(polygon: Array[Vector2], bounds: Rect2, fallback_center: Vector2, size: Vector2, layout, district_layout, road_clearance: float, occupied_rects: Array, frontage_mode: String, preferred_point: Vector2 = Vector2.INF) -> Vector2:
	if polygon.is_empty():
		return Vector2.INF

	var best_candidate := Vector2.INF
	var best_score := -INF
	for _i in range(96):
		var candidate := Vector2(
			_rng.randf_range(bounds.position.x + size.x, bounds.end.x - size.x),
			_rng.randf_range(bounds.position.y + size.y, bounds.end.y - size.y)
		)
		var footprint := _make_building_footprint(candidate, size)
		if frontage_mode != "landmark" and _intersects_focal_space(footprint, layout):
			continue
		if _intersects_water_geometry(footprint, layout):
			continue
		if _is_footprint_valid(footprint, polygon, layout.road_paths, road_clearance, occupied_rects):
			var score := _score_frontage_candidate(candidate, layout, district_layout, frontage_mode, road_clearance, preferred_point)
			if score > best_score:
				best_score = score
				best_candidate = candidate

	var fallback_points: Array[Vector2] = []
	if preferred_point != Vector2.INF:
		fallback_points.append(preferred_point)
	fallback_points.append(fallback_center)
	for fallback_point in fallback_points:
		var fallback_footprint := _make_building_footprint(fallback_point, size)
		if frontage_mode != "landmark" and _intersects_focal_space(fallback_footprint, layout):
			continue
		if _intersects_water_geometry(fallback_footprint, layout):
			continue
		if _is_footprint_valid(fallback_footprint, polygon, layout.road_paths, road_clearance, occupied_rects):
			var fallback_score := _score_frontage_candidate(fallback_point, layout, district_layout, frontage_mode, road_clearance, preferred_point)
			if fallback_score > best_score:
				best_candidate = fallback_point

	return best_candidate

func _is_footprint_valid(footprint: Array[Vector2], polygon: Array[Vector2], road_paths: Array, road_clearance: float, occupied_rects: Array) -> bool:
	var center := Vector2.ZERO
	for point in footprint:
		center += point
		if not Geometry2D.is_point_in_polygon(point, PackedVector2Array(polygon)):
			return false
	center /= float(footprint.size())
	if not Geometry2D.is_point_in_polygon(center, PackedVector2Array(polygon)):
		return false

	var bounds := _get_bounds(footprint).grow(4.0)
	for occupied_rect in occupied_rects:
		if occupied_rect.intersects(bounds):
			return false

	for road_path in road_paths:
		for point in footprint:
			if _distance_to_polyline(point, road_path) < road_clearance:
				return false
		if _distance_to_polyline(center, road_path) < road_clearance:
			return false

	return true

func _intersects_focal_space(footprint: Array[Vector2], layout) -> bool:
	if layout == null or layout.focal_space_radius <= 0.0:
		return false
	var focal_position: Vector2 = layout.focal_space_position
	var focal_radius: float = layout.focal_space_radius
	for point in footprint:
		if point.distance_to(focal_position) < focal_radius:
			return true
	var center := Vector2.ZERO
	for point in footprint:
		center += point
	center /= maxf(float(footprint.size()), 1.0)
	return center.distance_to(focal_position) < focal_radius

func _point_in_any_polygon(point: Vector2, polygons: Array[PackedVector2Array]) -> bool:
	for polygon in polygons:
		if polygon.size() >= 3 and Geometry2D.is_point_in_polygon(point, polygon):
			return true
	return false

func _intersects_water_geometry(footprint: Array[Vector2], layout) -> bool:
	if layout == null or layout.water_polygons.is_empty():
		return false
	for point in footprint:
		if _point_in_any_polygon(point, layout.water_polygons):
			return true
	var center := Vector2.ZERO
	for point in footprint:
		center += point
	center /= maxf(float(footprint.size()), 1.0)
	return _point_in_any_polygon(center, layout.water_polygons)

func _distance_to_polyline(point: Vector2, polyline: PackedVector2Array) -> float:
	if polyline.size() < 2:
		return INF

	var best := INF
	for index in range(polyline.size() - 1):
		best = minf(best, Geometry2D.get_closest_point_to_segment(point, polyline[index], polyline[index + 1]).distance_to(point))
	return best

func _score_frontage_candidate(position: Vector2, layout, district_layout, frontage_mode: String, road_clearance: float, preferred_point: Vector2 = Vector2.INF) -> float:
	var best_arterial := INF
	var best_street := INF
	var best_alley := INF
	for road_edge in layout.road_edges:
		if road_edge == null:
			continue
		var distance := _distance_to_polyline(position, PackedVector2Array(road_edge.path_points))
		match road_edge.road_class:
			"arterial":
				best_arterial = minf(best_arterial, distance)
			"street":
				best_street = minf(best_street, distance)
			"alley":
				best_alley = minf(best_alley, distance)

	var street_target := road_clearance + 18.0
	var arterial_target := road_clearance + 26.0
	var alley_target := road_clearance + 12.0
	var score := 0.0

	if frontage_mode == "landmark":
		score += _distance_band_score(best_arterial, arterial_target, 24.0) * 1.25
		score += _distance_band_score(best_street, street_target, 20.0) * 0.55
	else:
		match district_layout.district_type:
			DistrictData.DistrictType.PALACE, DistrictData.DistrictType.TEMPLE:
				score += _distance_band_score(best_arterial, arterial_target, 20.0) * 1.10
				score += _distance_band_score(best_street, street_target, 18.0) * 0.60
			DistrictData.DistrictType.SLUMS:
				score += _distance_band_score(best_street, street_target, 18.0) * 0.85
				score += _distance_band_score(best_alley, alley_target, 14.0) * 0.95
			DistrictData.DistrictType.PORT:
				score += _distance_band_score(best_street, street_target, 18.0) * 0.90
				score += _distance_band_score(best_arterial, arterial_target, 20.0) * 0.70
				score += _distance_band_score(best_alley, alley_target, 12.0) * 0.40
			_:
				score += _distance_band_score(best_street, street_target, 18.0) * 1.00
				score += _distance_band_score(best_alley, alley_target, 12.0) * 0.35
				score += _distance_band_score(best_arterial, arterial_target, 22.0) * 0.35

	if frontage_mode == "periphery":
		score = 0.0
		score += _distance_band_score(best_arterial, arterial_target + 6.0, 22.0) * 0.90
		score += _distance_band_score(best_street, street_target + 4.0, 18.0) * 0.55
	elif preferred_point != Vector2.INF:
		score += _distance_band_score(position.distance_to(preferred_point), 0.0, 54.0) * 1.75

	return score

func _get_gate_flank_points(periphery_layout) -> Array[Vector2]:
	if periphery_layout.boundary_points.size() < 4:
		return [periphery_layout.center_position]

	var sorted_points: Array[Vector2] = periphery_layout.boundary_points.duplicate()
	sorted_points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(periphery_layout.center_position) > b.distance_squared_to(periphery_layout.center_position)
	)

	var result: Array[Vector2] = []
	for point in sorted_points.slice(0, mini(2, sorted_points.size())):
		result.append(periphery_layout.center_position.lerp(point, 0.45))
	return result

func _build_enclosure_host_layout(layout):
	if layout.enclosure_points.size() < 3:
		return null

	var host = CityDistrictLayoutDataScript.new()
	host.district_id = 990
	host.district_name = "enclosure_host"
	host.district_type = DistrictData.DistrictType.PALACE
	host.is_core = false
	host.center_position = _average_points(layout.enclosure_points)
	host.boundary_points = layout.enclosure_points.duplicate()
	host.waypoints = _build_waypoints(host.boundary_points, host.center_position)
	return host

func _get_ring_point_near_gate(ring_points: Array[Vector2], gate_point: Vector2, flank_step: int) -> Vector2:
	if ring_points.size() < 3:
		return Vector2.INF

	var nearest_index := -1
	var best_distance := INF
	for index in range(ring_points.size()):
		var distance := ring_points[index].distance_to(gate_point)
		if distance < best_distance:
			best_distance = distance
			nearest_index = index
	if nearest_index < 0:
		return Vector2.INF

	var target_index := posmod(nearest_index + flank_step, ring_points.size())
	return gate_point.lerp(ring_points[target_index], 0.58)

func _distance_band_score(distance: float, target: float, tolerance: float) -> float:
	if distance == INF:
		return 0.0
	var normalized := absf(distance - target) / maxf(tolerance, 1.0)
	return clampf(1.0 - normalized, 0.0, 1.0)

func _find_core_district_by_type(core_layouts: Array, district_type: DistrictData.DistrictType):
	for district_layout in core_layouts:
		if district_layout.district_type == district_type:
			return district_layout
	return null

func _resolve_building_name(building_id: String) -> String:
	match building_id:
		"barracks":
			return "Казарма"
		"prison":
			return "Тюрьма"
		"armory":
			return "Оружейная"
		"infirmary":
			return "Лазарет"
		"training":
			return "Тренировочный плац"
		"watchtower":
			return "Сторожевая башня"
		"wall":
			return "Городская стена"
		"city_hall":
			return "Ратуша"
		"market":
			return "Рынок"
		"temple_b":
			return "Храм"
		"tavern":
			return "Таверна"
		"stables":
			return "Конюшня"
		"archive":
			return "Архив"
		"forge":
			return "Кузница"
		"warehouse":
			return "Склад"
		"library":
			return "Библиотека"
		"court":
			return "Суд"
		"alchemy":
			return "Алхимическая лаборатория"
		"rookery":
			return "Голубятня"
		"arena":
			return "Арена"
	return building_id.capitalize()

func _get_bounds(points: Array[Vector2]) -> Rect2:
	if points.is_empty():
		return Rect2(Vector2.ZERO, Vector2.ZERO)

	var min_x := points[0].x
	var min_y := points[0].y
	var max_x := points[0].x
	var max_y := points[0].y
	for point in points:
		min_x = minf(min_x, point.x)
		min_y = minf(min_y, point.y)
		max_x = maxf(max_x, point.x)
		max_y = maxf(max_y, point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))

func _convex_hull(points: Array[Vector2]) -> Array[Vector2]:
	var unique_points: Array[Vector2] = []
	for point in points:
		var duplicate := false
		for existing_point in unique_points:
			if existing_point.is_equal_approx(point):
				duplicate = true
				break
		if not duplicate:
			unique_points.append(point)

	unique_points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		if not is_equal_approx(a.x, b.x):
			return a.x < b.x
		return a.y < b.y
	)

	if unique_points.size() <= 3:
		return unique_points

	var lower: Array[Vector2] = []
	for point in unique_points:
		while lower.size() >= 2 and _cross(lower[lower.size() - 2], lower[lower.size() - 1], point) <= 0.0:
			lower.pop_back()
		lower.append(point)

	var upper: Array[Vector2] = []
	for index in range(unique_points.size() - 1, -1, -1):
		var point: Vector2 = unique_points[index]
		while upper.size() >= 2 and _cross(upper[upper.size() - 2], upper[upper.size() - 1], point) <= 0.0:
			upper.pop_back()
		upper.append(point)

	lower.pop_back()
	upper.pop_back()
	lower.append_array(upper)
	return lower

func _cross(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)

func _polygon_area(points: PackedVector2Array) -> float:
	if points.size() < 3:
		return 0.0
	var total := 0.0
	for index in range(points.size()):
		var next_index := (index + 1) % points.size()
		total += points[index].x * points[next_index].y - points[next_index].x * points[index].y
	return total * 0.5
