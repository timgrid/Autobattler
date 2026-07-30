extends CanvasLayer
## Blocking combat planning and replay surface. Campaign state remains in CombatManager.

signal presentation_opened
signal presentation_closed

const CELL_SIZE := Vector2(34, 34)
const REPLAY_FRAME_SECONDS := 0.32

var current_encounter_id: int = -1
var _root: Control
var _title: Label
var _subtitle: Label
var _intel_label: Label
var _tactic_picker: OptionButton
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
	left.add_child(HSeparator.new())
	left.add_child(_section_label("ТАКТИКА"))
	_tactic_picker = OptionButton.new()
	_tactic_picker.name = "TacticPicker"
	_tactic_picker.add_item("Штурм", CombatEncounter.Tactic.ASSAULT)
	_tactic_picker.add_item("Оцепление", CombatEncounter.Tactic.CORDON)
	_tactic_picker.add_item("Засада", CombatEncounter.Tactic.AMBUSH)
	_tactic_picker.add_item("Осторожно", CombatEncounter.Tactic.CAUTIOUS)
	left.add_child(_tactic_picker)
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
			var cell := Button.new()
			cell.name = "Cell_%d_%d" % [x, y]
			cell.custom_minimum_size = CELL_SIZE
			cell.focus_mode = Control.FOCUS_ALL
			cell.add_theme_font_size_override("font_size", 11)
			cell.pressed.connect(_on_cell_pressed.bind(Vector2i(x, y)))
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
	_select_tactic(encounter.tactic)
	_result_label.text = ""
	_event_label.text = "Расставьте отряд и выберите тактику."
	_update_header(encounter)
	_render_intel(encounter)
	_render_roster(encounter)
	_render_planning_board(encounter)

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
		var button := _button(
			"%s  %s\nHP %d · ATK %d · DEF %d" % [
				_initials(String(guard_actor.get("display_name", "?"))),
				String(guard_actor.get("display_name", "Стражник")),
				int(guard_actor.get("hp", 0)),
				int(guard_actor.get("attack", 0)),
				int(guard_actor.get("defense", 0)),
			],
			_select_guard.bind(guard_id)
		)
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
			if arena.is_blocked(cell):
				button.text = "■"
				_apply_cell_style(button, Color("252a33"), Color("343b48"))
			elif arena.is_guard_deployment_cell(cell):
				_apply_cell_style(button, Color("1c3042"), Color("315c7a"))
			elif arena.is_enemy_deployment_cell(cell):
				_apply_cell_style(button, Color("351f27"), Color("5c333d"))
			else:
				_apply_cell_style(button, Color("202632"), Color("384252"))

func _on_cell_pressed(cell: Vector2i) -> void:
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
	if not CombatManager.set_plan(encounter.id, tactic, _placements):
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
	_select_tactic(encounter.tactic)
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
					target["hp"] = maxi(0, int(target.get("hp", 0)) - int(action.get("value", 0)))
					messages.append("%s наносит %d урона" % [_actor_name(actor), int(action.get("value", 0))])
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
			"escape":
				if not actor.is_empty():
					actor["active"] = false
					messages.append("%s покидает поле" % _actor_name(actor))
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
		var guards: bool = actor.get("team") == "guards"
		button.text = _initials(String(actor.get("display_name", "С"))) if guards else "В"
		button.tooltip_text = "%s · HP %d/%d" % [
			_actor_name(actor),
			int(actor.get("hp", 0)),
			int(actor.get("max_hp", 1)),
		]
		_apply_cell_style(
			button,
			Color("315b7d") if guards else Color("6b3038"),
			Color("73b8e6") if guards else Color("d16c78")
		)

func _show_result(encounter: CombatEncounter) -> void:
	_replay_playing = false
	set_process(false)
	_close_button.disabled = false
	if encounter.result == null:
		return
	_event_label.text = "Бой завершён за %d тиков." % encounter.result.elapsed_ticks
	_result_label.text = "%s\nЗадержано: %d\nСбежало: %d\nРанено стражников: %d\nПогибло: %d\nОпыт: %d" % [
		_outcome_name(encounter.result.outcome),
		encounter.result.criminals_caught,
		encounter.result.criminals_escaped,
		encounter.result.guards_injured,
		encounter.result.guards_killed,
		encounter.result.xp_earned,
	]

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
		or event.keycode != KEY_ESCAPE
	):
		return
	var encounter: CombatEncounter = CombatManager.get_encounter(current_encounter_id)
	if encounter and encounter.state != CombatEncounter.State.AWAITING_ORDER:
		close()
	get_viewport().set_input_as_handled()

func _select_tactic(tactic: int) -> void:
	for index in range(_tactic_picker.item_count):
		if _tactic_picker.get_item_id(index) == tactic:
			_tactic_picker.select(index)
			return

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
