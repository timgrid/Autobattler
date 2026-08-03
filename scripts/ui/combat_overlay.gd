extends CanvasLayer
## Blocking combat planning and replay surface. Campaign state remains in CombatManager.

signal presentation_opened
signal presentation_closed

const CELL_SIZE := Vector2(34, 34)
const COMPACT_CELL_SIZE := Vector2(30, 30)
const COMPACT_VIEWPORT_WIDTH := 1152.0
const REPLAY_FRAME_SECONDS := 0.32
const COMBAT_DRAG_TOKEN = preload("res://scripts/ui/combat_drag_token.gd")
const COMBAT_DROP_CELL = preload("res://scripts/ui/combat_drop_cell.gd")

var current_encounter_id: int = -1
var _root: Control
var _title: Label
var _subtitle: Label
var _intel_label: Label
var _objective_label: Label
var _tactic_picker: OptionButton
var _force_picker: OptionButton
var _forecast_label: Label
var _roster: VBoxContainer
var _board: GridContainer
var _enemy_info: VBoxContainer
var _event_label: Label
var _result_label: Label
var _start_button: Button
var _close_button: Button
var _replay_controls: HBoxContainer
var _cell_buttons: Dictionary = {}
var _placements: Dictionary = {}
var _selected_guard_id: int = -1
var _actor_states: Dictionary = {}
var _replay_frames: Array = []
var _replay_index: int = 0
var _replay_accumulator: float = 0.0
var _replay_speed: float = 1.0
var _replay_playing: bool = false

func _ready() -> void:
	layer = 25
	_build_ui()
	EventBus.combat_encounter_requested.connect(open_encounter)
	EventBus.combat_resolved.connect(_on_combat_resolved)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.new_game_requested.connect(_dismiss)
	set_process(false)

func open_encounter(encounter_id: int) -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(encounter_id)
	if encounter == null:
		return
	var was_open := is_open()
	current_encounter_id = encounter_id
	_root.visible = true
	if not was_open:
		presentation_opened.emit()
	if encounter.state == CombatEncounter.State.AWAITING_ORDER:
		_show_planning(encounter)
	else:
		_begin_replay(encounter)

func is_open() -> bool:
	return _root != null and _root.visible

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "CombatRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.025, 0.03, 0.045, 0.94)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "CombatPanel"
	panel.anchor_left = 0.02
	panel.anchor_right = 0.98
	panel.anchor_top = 0.035
	panel.anchor_bottom = 0.965
	panel.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	layout.add_child(header)
	var header_text := VBoxContainer.new()
	header_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_text)
	_title = _label("БОЕВАЯ ОПЕРАЦИЯ", 22, Color("f0cf78"))
	header_text.add_child(_title)
	_subtitle = _label("", 13, Color("aeb8cc"))
	header_text.add_child(_subtitle)
	_close_button = _button("ЗАКРЫТЬ", close)
	_close_button.custom_minimum_size = Vector2(112, 38)
	header.add_child(_close_button)

	layout.add_child(HSeparator.new())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	layout.add_child(body)

	var left := VBoxContainer.new()
	left.name = "PlanningColumn"
	left.custom_minimum_size.x = 190
	left.add_theme_constant_override("separation", 7)
	body.add_child(left)
	left.add_child(_section_label("РАЗВЕДДАННЫЕ"))
	_intel_label = _label("", 12, Color("cad2df"))
	_intel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_intel_label)
	_objective_label = _label("", 11, Color("f0cf78"))
	_objective_label.name = "ObjectiveSummary"
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_objective_label)
	left.add_child(HSeparator.new())
	left.add_child(_section_label("ТАКТИКА"))
	_tactic_picker = OptionButton.new()
	_tactic_picker.name = "TacticPicker"
	_tactic_picker.fit_to_longest_item = false
	_tactic_picker.clip_text = true
	_tactic_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tactic_picker.add_item("Штурм", CombatEncounter.Tactic.ASSAULT)
	_tactic_picker.add_item("Оцепление", CombatEncounter.Tactic.CORDON)
	_tactic_picker.add_item("Засада", CombatEncounter.Tactic.AMBUSH)
	_tactic_picker.add_item("Осторожно", CombatEncounter.Tactic.CAUTIOUS)
	_tactic_picker.set_item_tooltip(0, "+10% атаки, −10% защиты; приоритет опасной цели.")
	_tactic_picker.set_item_tooltip(1, "Приоритет выходов и беглецов; усиленное давление на мораль.")
	_tactic_picker.set_item_tooltip(2, "Преимущество инициативы и атаки в первые 30 тиков, зависит от разведки.")
	_tactic_picker.set_item_tooltip(3, "+15% защиты; отряд раньше отступает при тяжёлых потерях.")
	_tactic_picker.item_selected.connect(_on_plan_option_changed)
	left.add_child(_tactic_picker)
	left.add_child(_section_label("ПРИМЕНЕНИЕ СИЛЫ"))
	_force_picker = OptionButton.new()
	_force_picker.name = "ForcePolicyPicker"
	_force_picker.fit_to_longest_item = false
	_force_picker.clip_text = true
	_force_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_force_picker.add_item("Задержание прежде всего", CombatEncounter.ForcePolicy.ARREST_FIRST)
	_force_picker.add_item("Соразмерная сила", CombatEncounter.ForcePolicy.PROPORTIONAL)
	_force_picker.add_item("Смертельная сила", CombatEncounter.ForcePolicy.LETHAL)
	_force_picker.set_item_tooltip(0, "Меньше физического урона, больше давления на мораль и задержаний.")
	_force_picker.set_item_tooltip(1, "Нелетально против обычных подозреваемых, летально против опасной цели.")
	_force_picker.set_item_tooltip(2, "Быстрая нейтрализация ценой большего числа смертей и последствий.")
	_force_picker.item_selected.connect(_on_plan_option_changed)
	left.add_child(_force_picker)
	_forecast_label = _label("", 10, Color("aeb8cc"))
	_forecast_label.name = "RiskForecast"
	_forecast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_forecast_label)
	left.add_child(HSeparator.new())
	left.add_child(_section_label("СТРАЖНИКИ"))
	var roster_scroll := ScrollContainer.new()
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(roster_scroll)
	_roster = VBoxContainer.new()
	_roster.name = "GuardRoster"
	_roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster.add_theme_constant_override("separation", 4)
	roster_scroll.add_child(_roster)
	var placement_hint := _label(
		"Выберите стражника, затем клетку в синей зоне. Повторный выбор занятой клетки меняет бойцов местами.",
		10,
		Color("8390a6")
	)
	placement_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(placement_hint)

	var center := VBoxContainer.new()
	center.name = "ArenaColumn"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(center)
	var board_header := _section_label("ПОЛЕ 14 × 8")
	board_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(board_header)
	_board = GridContainer.new()
	_board.name = "CombatBoard"
	_board.columns = CombatArenaData.WIDTH
	_board.add_theme_constant_override("h_separation", 2)
	_board.add_theme_constant_override("v_separation", 2)
	_board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(_board)
	for y in range(CombatArenaData.HEIGHT):
		for x in range(CombatArenaData.WIDTH):
			var cell = COMBAT_DROP_CELL.new()
			cell.name = "Cell_%d_%d" % [x, y]
			cell.configure(Vector2i(x, y))
			cell.custom_minimum_size = CELL_SIZE
			cell.focus_mode = Control.FOCUS_ALL
			cell.add_theme_font_size_override("font_size", 11)
			cell.pressed.connect(_on_cell_pressed.bind(Vector2i(x, y)))
			cell.guard_dropped.connect(_on_guard_dropped)
			_board.add_child(cell)
			_cell_buttons[_cell_key(Vector2i(x, y))] = cell

	var right := VBoxContainer.new()
	right.name = "IntelColumn"
	right.custom_minimum_size.x = 200
	right.add_theme_constant_override("separation", 7)
	body.add_child(right)
	right.add_child(_section_label("ПРОТИВНИК"))
	_enemy_info = VBoxContainer.new()
	_enemy_info.name = "EnemyIntel"
	_enemy_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_enemy_info)
	right.add_child(HSeparator.new())
	right.add_child(_section_label("ХОД БОЯ"))
	_event_label = _label("Ожидание приказа.", 12, Color("cbd4e5"))
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_label.custom_minimum_size.y = 55
	right.add_child(_event_label)
	_result_label = _label("", 12, Color("f0cf78"))
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_result_label)
	_replay_controls = HBoxContainer.new()
	_replay_controls.name = "ReplayControls"
	_replay_controls.add_theme_constant_override("separation", 4)
	right.add_child(_replay_controls)
	_replay_controls.add_child(_button("×1", _set_replay_speed.bind(1.0)))
	_replay_controls.add_child(_button("×2", _set_replay_speed.bind(2.0)))
	_replay_controls.add_child(_button("×4", _set_replay_speed.bind(4.0)))
	_replay_controls.add_child(_button("↺", _restart_replay))
	_replay_controls.add_child(_button("ИТОГ", skip_to_result))

	layout.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(footer)
	_start_button = _button("НАЧАТЬ БОЙ", _start_combat)
	_start_button.name = "StartCombat"
	_start_button.custom_minimum_size = Vector2(220, 42)
	footer.add_child(_start_button)

	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()

func _apply_responsive_layout() -> void:
	var planning_column := _root.find_child("PlanningColumn", true, false) as Control
	var intel_column := _root.find_child("IntelColumn", true, false) as Control
	if planning_column == null or intel_column == null:
		return
	var compact := get_viewport().get_visible_rect().size.x <= COMPACT_VIEWPORT_WIDTH
	planning_column.custom_minimum_size.x = 170.0 if compact else 190.0
	intel_column.custom_minimum_size.x = 175.0 if compact else 200.0
	var cell_size := COMPACT_CELL_SIZE if compact else CELL_SIZE
	for cell in _cell_buttons.values():
		if is_instance_valid(cell):
			cell.custom_minimum_size = cell_size

func _show_planning(encounter: CombatEncounter) -> void:
	_replay_playing = false
	set_process(false)
	_placements = encounter.placements.duplicate(true)
	_selected_guard_id = -1
	_actor_states.clear()
	_replay_frames.clear()
	_replay_index = 0
	_start_button.visible = true
	_start_button.disabled = false
	_close_button.disabled = true
	_replay_controls.visible = false
	_tactic_picker.disabled = false
	_force_picker.disabled = false
	_select_tactic(encounter.tactic)
	_select_force_policy(encounter.force_policy)
	_result_label.text = ""
	_event_label.text = "Расставьте отряд и выберите тактику."
	_update_header(encounter)
	_render_intel(encounter)
	_render_roster(encounter)
	_render_planning_board(encounter)
	_refresh_forecast(encounter)

func _update_header(encounter: CombatEncounter) -> void:
	var snapshot := encounter.snapshot
	_title.text = String(snapshot.get("source_title", "Боевая операция")).to_upper()
	var squad: SquadData = SquadManager.get_squad(encounter.squad_id)
	_subtitle.text = "%s · %s · seed %d" % [
		squad.squad_name if squad else "Неизвестный отряд",
		String(snapshot.get("arena_name", encounter.arena_id)),
		encounter.seed,
	]

func _render_intel(encounter: CombatEncounter) -> void:
	_objective_label.text = "%s\n%s" % [
		String(encounter.snapshot.get("objective_title", _objective_name(encounter.objective_type))),
		String(encounter.snapshot.get("objective_description", "")),
	]
	match encounter.intel_level:
		CombatEncounter.IntelLevel.LOW:
			_intel_label.text = "Низкая точность: известен только примерный масштаб угрозы. Позиции и состав скрыты."
		CombatEncounter.IntelLevel.MEDIUM:
			_intel_label.text = "Средняя точность: позиции замечены, но характеристики противника неизвестны."
		_:
			_intel_label.text = "Высокая точность: позиции, типы и состояние противника раскрыты."
	_clear_children(_enemy_info)
	var enemies := _snapshot_actors(encounter.snapshot, "enemies")
	if encounter.intel_level == CombatEncounter.IntelLevel.LOW:
		_enemy_info.add_child(_label("Численность: %d–%d" % [
			maxi(1, enemies.size() - 1),
			enemies.size() + 1,
		], 12, Color("d8a66d")))
		return
	for enemy in enemies:
		var text := "Неизвестная цель"
		if encounter.intel_level == CombatEncounter.IntelLevel.HIGH:
			text = "%s · HP %d · атака %d" % [
				String(enemy.get("display_name", "Противник")),
				int(enemy.get("hp", 0)),
				int(enemy.get("attack", 0)),
			]
		_enemy_info.add_child(_label(text, 11, Color("d7a0a0")))

func _render_roster(encounter: CombatEncounter) -> void:
	_clear_children(_roster)
	var guards := _snapshot_actors(encounter.snapshot, "guards")
	for guard_actor in guards:
		var guard_id := int(guard_actor.get("persistent_id", -1))
		if _selected_guard_id < 0:
			_selected_guard_id = guard_id
		var button = COMBAT_DRAG_TOKEN.new()
		button.text = (
			"%s  %s\nHP %d · ATK %d · DEF %d" % [
				_initials(String(guard_actor.get("display_name", "?"))),
				String(guard_actor.get("display_name", "Стражник")),
				int(guard_actor.get("hp", 0)),
				int(guard_actor.get("attack", 0)),
				int(guard_actor.get("defense", 0)),
			]
		)
		button.configure(guard_id)
		button.pressed.connect(_select_guard.bind(guard_id))
		button.name = "Guard_%d" % guard_id
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 50
		button.tooltip_text = "Выбрать для расстановки"
		_roster.add_child(button)

func _render_planning_board(encounter: CombatEncounter) -> void:
	var arena := CombatArenaData.create_for_id(encounter.arena_id)
	_paint_arena_base(arena)
	var enemies := _snapshot_actors(encounter.snapshot, "enemies")
	if encounter.intel_level != CombatEncounter.IntelLevel.LOW:
		for enemy in enemies:
			var cell := _cell_from_variant(enemy.get("position", {}))
			var button: Button = _cell_buttons.get(_cell_key(cell))
			if button:
				button.text = "?" if encounter.intel_level == CombatEncounter.IntelLevel.MEDIUM else "В"
				button.tooltip_text = (
					"Замеченный противник"
					if encounter.intel_level == CombatEncounter.IntelLevel.MEDIUM
					else String(enemy.get("display_name", "Противник"))
				)
				_apply_cell_style(button, Color("5b2c34"), Color("b25c68"))
	for guard_id_key in _placements:
		var guard_id := int(guard_id_key)
		var cell := _cell_from_variant(_placements[guard_id_key])
		var button: Button = _cell_buttons.get(_cell_key(cell))
		var guard: GuardData = GuardManager.get_guard(guard_id)
		if button:
			button.text = _initials(guard.guard_name if guard else str(guard_id))
			button.tooltip_text = guard.guard_name if guard else "Стражник %d" % guard_id
			var color := Color("315b7d") if guard_id != _selected_guard_id else Color("3f7fab")
			_apply_cell_style(button, color, Color("73b8e6"))

func _paint_arena_base(arena: CombatArenaData) -> void:
	for y in range(CombatArenaData.HEIGHT):
		for x in range(CombatArenaData.WIDTH):
			var cell := Vector2i(x, y)
			var button: Button = _cell_buttons.get(_cell_key(cell))
			button.text = ""
			button.tooltip_text = "%d, %d" % [x + 1, y + 1]
			button.disabled = arena.is_blocked(cell)
			button.set(
				"deployment_enabled",
				not _tactic_picker.disabled and arena.is_guard_deployment_cell(cell)
			)
			if arena.is_blocked(cell):
				button.text = "■"
				_apply_cell_style(button, Color("252a33"), Color("343b48"))
			elif arena.is_objective_cell(cell):
				button.text = "◆"
				button.tooltip_text = "Зона цели"
				_apply_cell_style(button, Color("4a3c1d"), Color("b89545"))
			elif arena.is_half_cover(cell):
				button.text = "▰"
				button.tooltip_text = "Укрытие: −30% дальнего урона"
				_apply_cell_style(button, Color("2e343e"), Color("687587"))
			elif arena.is_difficult(cell):
				button.text = "≈"
				button.tooltip_text = "Сложная местность: движение медленнее"
				_apply_cell_style(button, Color("303427"), Color("68724d"))
			elif arena.is_guard_deployment_cell(cell):
				_apply_cell_style(button, Color("1c3042"), Color("315c7a"))
			elif arena.is_enemy_deployment_cell(cell):
				_apply_cell_style(button, Color("351f27"), Color("5c333d"))
			else:
				_apply_cell_style(button, Color("202632"), Color("384252"))

func _on_cell_pressed(cell: Vector2i) -> void:
	_place_selected_guard(cell)

func _on_guard_dropped(guard_id: int, cell: Vector2i) -> void:
	_selected_guard_id = guard_id
	_place_selected_guard(cell)

func _place_selected_guard(cell: Vector2i) -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter == null or encounter.state != CombatEncounter.State.AWAITING_ORDER:
		return
	var arena := CombatArenaData.create_for_id(encounter.arena_id)
	if _selected_guard_id < 0 or not arena.is_guard_deployment_cell(cell):
		return
	var selected_key := str(_selected_guard_id)
	var previous = _placements.get(selected_key, null)
	var occupied_key := ""
	for guard_key in _placements:
		if _cell_from_variant(_placements[guard_key]) == cell:
			occupied_key = str(guard_key)
			break
	if not occupied_key.is_empty() and occupied_key != selected_key and previous is Dictionary:
		_placements[occupied_key] = previous.duplicate(true)
	_placements[selected_key] = {"x": cell.x, "y": cell.y}
	_render_planning_board(encounter)
	_refresh_forecast(encounter)

func _select_guard(guard_id: int) -> void:
	_selected_guard_id = guard_id
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter:
		_render_planning_board(encounter)

func _start_combat() -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter == null:
		return
	var tactic := _tactic_picker.get_selected_id()
	var force_policy := _force_picker.get_selected_id()
	if not CombatManager.set_plan(encounter.id, tactic, _placements, force_policy):
		_event_label.text = "Расстановка недействительна: каждый стражник должен занимать отдельную синюю клетку."
		return
	_start_button.disabled = true
	CombatManager.resolve_encounter(encounter.id)

func _on_combat_resolved(encounter_id: int, _result: CombatResult) -> void:
	if encounter_id != current_encounter_id or not is_open():
		return
	var encounter: CombatEncounter = CombatManager.get_encounter(encounter_id)
	if encounter:
		_begin_replay(encounter)

func _begin_replay(encounter: CombatEncounter) -> void:
	_update_header(encounter)
	_render_intel(encounter)
	_clear_children(_roster)
	_roster.add_child(_label("Построение зафиксировано в боевом журнале.", 11, Color("93a1b8")))
	_tactic_picker.disabled = true
	_force_picker.disabled = true
	_select_tactic(encounter.tactic)
	_select_force_policy(encounter.force_policy)
	_start_button.visible = false
	_close_button.disabled = true
	_replay_controls.visible = true
	_result_label.text = ""
	_event_label.text = "Бой начался."
	_actor_states.clear()
	for actor in encounter.snapshot.get("actors", []):
		var actor_copy: Dictionary = actor.duplicate(true)
		actor_copy["position"] = _cell_from_variant(actor_copy.get("position", {}))
		actor_copy["active"] = true
		_actor_states[String(actor_copy.get("id", ""))] = actor_copy
	_replay_frames = encounter.action_log.duplicate(true)
	_replay_index = 0
	_replay_accumulator = 0.0
	_replay_speed = 1.0
	_replay_playing = not _replay_frames.is_empty()
	set_process(_replay_playing)
	_render_replay_board(encounter)
	if not _replay_playing:
		_show_result(encounter)

func _process(delta: float) -> void:
	if not _replay_playing:
		return
	_replay_accumulator += delta * _replay_speed
	while _replay_accumulator >= REPLAY_FRAME_SECONDS and _replay_playing:
		_replay_accumulator -= REPLAY_FRAME_SECONDS
		_apply_next_replay_frame()

func _apply_next_replay_frame() -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter == null or _replay_index >= _replay_frames.size():
		_replay_playing = false
		set_process(false)
		if encounter:
			_show_result(encounter)
		return
	var frame: Dictionary = _replay_frames[_replay_index]
	_replay_index += 1
	var messages: PackedStringArray = []
	for action in frame.get("actions", []):
		var actor_id := String(action.get("actor_id", ""))
		var actor: Dictionary = _actor_states.get(actor_id, {})
		match String(action.get("type", "")):
			"move":
				if not actor.is_empty():
					actor["position"] = _cell_from_variant(action.get("to", {}))
					messages.append("%s перемещается" % _actor_name(actor))
			"attack":
				var target_id := String(action.get("target_id", ""))
				var target: Dictionary = _actor_states.get(target_id, {})
				if not target.is_empty():
					if action.has("value"):
						target["hp"] = maxi(0, int(target.get("hp", 0)) - int(action.get("value", 0)))
						messages.append("%s наносит %d урона" % [_actor_name(actor), int(action.get("value", 0))])
					else:
						messages.append("%s атакует %s" % [_actor_name(actor), _actor_name(target)])
			"damage":
				var target_id := String(action.get("target_id", ""))
				var target: Dictionary = _actor_states.get(target_id, {})
				if not target.is_empty():
					target["hp"] = maxi(0, int(target.get("hp", 0)) - int(action.get("value", 0)))
					messages.append("%s получает %d урона" % [_actor_name(target), int(action.get("value", 0))])
			"miss":
				messages.append("%s промахивается" % _actor_name(actor))
			"morale":
				var target: Dictionary = _actor_states.get(String(action.get("target_id", "")), {})
				if not target.is_empty():
					target["morale"] = maxf(0.0, float(target.get("morale", 0.0)) - float(action.get("value", 0.0)))
			"heal":
				var target_id := String(action.get("target_id", ""))
				var target: Dictionary = _actor_states.get(target_id, {})
				if not target.is_empty():
					target["hp"] = mini(
						int(target.get("max_hp", 1)),
						int(target.get("hp", 0)) + int(action.get("value", 0))
					)
					messages.append("%s оказывает помощь" % _actor_name(actor))
			"downed":
				if not actor.is_empty():
					actor["active"] = false
					messages.append("%s выведен из строя" % _actor_name(actor))
			"death":
				if not actor.is_empty():
					actor["active"] = false
					messages.append("%s погибает" % _actor_name(actor))
			"surrender":
				if not actor.is_empty():
					actor["status"] = "surrendered"
					messages.append("%s сдаётся" % _actor_name(actor))
			"restrain":
				var target: Dictionary = _actor_states.get(String(action.get("target_id", "")), {})
				if not target.is_empty():
					target["active"] = false
					messages.append("%s задержан" % _actor_name(target))
			"objective":
				if String(action.get("status", "")) == "rescued" and not actor.is_empty():
					actor["active"] = false
					messages.append("%s выведен в безопасную зону" % _actor_name(actor))
				else:
					messages.append("Цель операции обеспечена")
			"escape":
				if not actor.is_empty():
					actor["active"] = false
					messages.append("%s покидает поле" % _actor_name(actor))
		_pulse_action_cell(action)
	_event_label.text = "Тик %d · %s" % [
		int(frame.get("tick", 0)),
		"; ".join(messages) if not messages.is_empty() else "перегруппировка",
	]
	_render_replay_board(encounter)
	if _replay_index >= _replay_frames.size():
		_replay_playing = false
		set_process(false)
		_show_result(encounter)

func _render_replay_board(encounter: CombatEncounter) -> void:
	var arena := CombatArenaData.create_for_id(encounter.arena_id)
	_paint_arena_base(arena)
	for actor_id in _actor_states:
		var actor: Dictionary = _actor_states[actor_id]
		if not bool(actor.get("active", true)):
			continue
		var cell: Vector2i = actor.get("position", Vector2i.ZERO)
		var button: Button = _cell_buttons.get(_cell_key(cell))
		if button == null:
			continue
		var team := String(actor.get("team", ""))
		var guards := team == "guards"
		var civilians := team == "civilians"
		button.text = (
			_initials(String(actor.get("display_name", "С")))
			if guards
			else ("Г" if civilians else ("С" if actor.get("status") == "surrendered" else "В"))
		)
		button.tooltip_text = "%s · HP %d/%d" % [
			_actor_name(actor),
			int(actor.get("hp", 0)),
			int(actor.get("max_hp", 1)),
		]
		_apply_cell_style(
			button,
			Color("315b7d") if guards else (Color("5b5630") if civilians else Color("6b3038")),
			Color("73b8e6") if guards else (Color("d7c56d") if civilians else Color("d16c78"))
		)

func _pulse_action_cell(action: Dictionary) -> void:
	var cell := _cell_from_variant(action.get("to", {}))
	var button: Button = _cell_buttons.get(_cell_key(cell))
	if button == null:
		return
	button.modulate = Color(1.35, 1.18, 0.82, 1.0)
	var tween := create_tween()
	tween.tween_property(button, "modulate", Color.WHITE, 0.18 / maxf(_replay_speed, 1.0))

func _show_result(encounter: CombatEncounter) -> void:
	_replay_playing = false
	set_process(false)
	_close_button.disabled = false
	if encounter.result == null:
		return
	_event_label.text = "Бой завершён за %d тиков." % encounter.result.elapsed_ticks
	var lines := PackedStringArray([
		_outcome_name(encounter.result.outcome),
		"Цель: %s" % _objective_status_name(encounter.result),
		"Задержано: %d · сбежало: %d · погибло: %d" % [
			encounter.result.criminals_caught,
			encounter.result.criminals_escaped,
			encounter.result.criminals_killed,
		],
		"Стража — ранено: %d · погибло: %d" % [
			encounter.result.guards_injured,
			encounter.result.guards_killed,
		],
	])
	if encounter.result.civilians_total > 0:
		lines.append("Гражданские — спасено: %d/%d · пострадало: %d · погибло: %d" % [
			encounter.result.civilians_rescued,
			encounter.result.civilians_total,
			encounter.result.civilians_injured,
			encounter.result.civilians_killed,
		])
	if encounter.result.objective_type == CombatEncounter.ObjectiveType.SECURE:
		lines.append("Улики: %s" % ("изъяты" if encounter.result.evidence_secured else "не обеспечены"))
	lines.append("Опыт: %d · политика: %s" % [
		encounter.result.xp_earned,
		_force_policy_name(encounter.result.force_policy),
	])
	if not is_zero_approx(encounter.result.reputation_delta):
		lines.append("Общественный эффект: %+.1f репутации" % encounter.result.reputation_delta)
	_result_label.text = "\n".join(lines)

func skip_to_result() -> void:
	while _replay_index < _replay_frames.size():
		_apply_next_replay_frame()
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter:
		_show_result(encounter)

func _restart_replay() -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter and encounter.state != CombatEncounter.State.AWAITING_ORDER:
		_begin_replay(encounter)

func _set_replay_speed(speed: float) -> void:
	_replay_speed = speed

func close() -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter and encounter.state == CombatEncounter.State.AWAITING_ORDER:
		_event_label.text = "Сначала завершите обязательный бой."
		return
	if encounter:
		CombatManager.mark_presented(encounter.id)
	_dismiss()
	call_deferred("_request_next_pending")

func _dismiss() -> void:
	if _root == null:
		return
	var was_open := _root.visible
	_root.visible = false
	current_encounter_id = -1
	_replay_playing = false
	set_process(false)
	if was_open:
		presentation_closed.emit()

func _request_next_pending() -> void:
	CombatManager.request_pending_presentation()

func _on_game_loaded(_slot: int) -> void:
	_dismiss()
	call_deferred("_request_next_pending")

func _unhandled_input(event: InputEvent) -> void:
	if (
		not is_open()
		or not event is InputEventKey
		or not event.pressed
		or event.echo
	):
		return
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	if encounter == null or encounter.state != CombatEncounter.State.AWAITING_ORDER:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_start_combat()
		get_viewport().set_input_as_handled()
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		var guards := _snapshot_actors(encounter.snapshot, "guards")
		var index := int(event.keycode - KEY_1)
		if index < guards.size():
			_select_guard(int(guards[index].get("persistent_id", -1)))
			get_viewport().set_input_as_handled()
		return
	var delta := Vector2i.ZERO
	match event.keycode:
		KEY_LEFT:
			delta = Vector2i.LEFT
		KEY_RIGHT:
			delta = Vector2i.RIGHT
		KEY_UP:
			delta = Vector2i.UP
		KEY_DOWN:
			delta = Vector2i.DOWN
	if delta == Vector2i.ZERO or _selected_guard_id < 0:
		return
	var current := _cell_from_variant(_placements.get(str(_selected_guard_id), {}))
	_place_selected_guard(current + delta)
	get_viewport().set_input_as_handled()

func _select_tactic(tactic: int) -> void:
	for index in range(_tactic_picker.item_count):
		if _tactic_picker.get_item_id(index) == tactic:
			_tactic_picker.select(index)
			return

func _select_force_policy(force_policy: int) -> void:
	for index in range(_force_picker.item_count):
		if _force_picker.get_item_id(index) == force_policy:
			_force_picker.select(index)
			return

func _on_plan_option_changed(_index: int) -> void:
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter and encounter.state == CombatEncounter.State.AWAITING_ORDER:
		_refresh_forecast(encounter)

func _refresh_forecast(encounter: CombatEncounter) -> void:
	var forecast := CombatManager.get_risk_forecast(
		encounter.id,
		_tactic_picker.get_selected_id(),
		_placements,
		_force_picker.get_selected_id()
	)
	if not bool(forecast.get("available", false)):
		_forecast_label.text = "Прогноз недоступен: проверьте расстановку."
		return
	_forecast_label.text = "Оценка риска\nПровал: %s · потери: %s\nПобег: %s · гражданские: %s" % [
		_risk_name(String(forecast.get("outcome_risk", "unknown"))),
		_risk_name(String(forecast.get("guard_risk", "unknown"))),
		_risk_name(String(forecast.get("escape_risk", "unknown"))),
		_risk_name(String(forecast.get("civilian_risk", "unknown"))),
	]

func _risk_name(band: String) -> String:
	match band:
		"low":
			return "низкий"
		"medium":
			return "средний"
		"high":
			return "высокий"
		"extreme":
			return "критический"
		_:
			return "неизвестно"

func _objective_name(objective_type: int) -> String:
	match objective_type:
		CombatEncounter.ObjectiveType.PROTECT:
			return "Защитить"
		CombatEncounter.ObjectiveType.SECURE:
			return "Захватить улики"
		CombatEncounter.ObjectiveType.NEUTRALIZE:
			return "Нейтрализовать цель"
		_:
			return "Задержать подозреваемых"

func _snapshot_actors(snapshot: Dictionary, team: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for actor in snapshot.get("actors", []):
		if actor is Dictionary and actor.get("team") == team:
			result.append(actor)
	return result

func _cell_from_variant(raw: Variant) -> Vector2i:
	if raw is Vector2i:
		return raw
	if raw is Dictionary:
		return Vector2i(int(raw.get("x", -1)), int(raw.get("y", -1)))
	return Vector2i(-1, -1)

func _cell_key(cell: Vector2i) -> String:
	return "%d:%d" % [cell.x, cell.y]

func _actor_name(actor: Dictionary) -> String:
	return String(actor.get("display_name", actor.get("id", "Участник")))

func _initials(value: String) -> String:
	var words := value.split(" ", false)
	var result := ""
	for word in words:
		if not word.is_empty():
			result += word.left(1).to_upper()
		if result.length() >= 2:
			break
	return result if not result.is_empty() else "?"

func _outcome_name(outcome: CombatResult.Outcome) -> String:
	match outcome:
		CombatResult.Outcome.DECISIVE_VICTORY:
			return "РЕШИТЕЛЬНАЯ ПОБЕДА"
		CombatResult.Outcome.VICTORY:
			return "ПОБЕДА"
		CombatResult.Outcome.PYRRHIC_VICTORY:
			return "ТЯЖЁЛАЯ ПОБЕДА"
		CombatResult.Outcome.RETREAT:
			return "ОТСТУПЛЕНИЕ"
		_:
			return "ПОРАЖЕНИЕ"

func _objective_status_name(result: CombatResult) -> String:
	if result.simulation_version < 2:
		return "выполнена" if result.is_success() else "провалена"
	match result.objective_status:
		CombatResult.ObjectiveStatus.FULL:
			return "выполнена полностью"
		CombatResult.ObjectiveStatus.PARTIAL:
			return "частичный успех"
		_:
			return "провалена"

func _force_policy_name(force_policy: int) -> String:
	match force_policy:
		CombatEncounter.ForcePolicy.ARREST_FIRST:
			return "задержание"
		CombatEncounter.ForcePolicy.LETHAL:
			return "смертельная сила"
		_:
			return "соразмерная сила"

func _clear_children(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _section_label(text: String) -> Label:
	return _label(text, 12, Color("8795ad"))

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("10151f")
	style.border_color = Color("ad8448")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

func _apply_cell_style(button: Button, background: Color, border: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = background
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = background.lightened(0.16)
	hover.border_color = border.lightened(0.20)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = background.lightened(0.24)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", normal)
