extends CanvasLayer
## Popup for text-based dilemma events with player choices.

signal presentation_opened
signal presentation_closed

var panel: PanelContainer
var content: VBoxContainer
var current_dilemma_id: String = ""
var _presentation_generation: int = 0

func _ready() -> void:
	layer = 15
	visible = false
	EventBus.dilemma_triggered.connect(_show_dilemma)
	EventBus.new_game_requested.connect(_dismiss)
	EventBus.game_loaded.connect(_on_game_loaded)
	_build_ui()

func _on_game_loaded(_slot: int) -> void:
	_dismiss()

func _build_ui() -> void:
	# Dimming overlay
	var overlay := ColorRect.new()
	overlay.name = "DilemmaOverlay"
	overlay.anchor_right = 1
	overlay.anchor_bottom = 1
	overlay.color = Color(0, 0, 0, 0.7)
	add_child(overlay)

	panel = PanelContainer.new()
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.15
	panel.anchor_bottom = 0.85

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.1, 0.18, 0.97)
	style.corner_radius_top_left = 16
	style.corner_radius_top_right = 16
	style.corner_radius_bottom_left = 16
	style.corner_radius_bottom_right = 16
	style.border_color = Color(0.6, 0.4, 0.2)
	style.border_width_top = 3
	style.border_width_bottom = 3
	style.border_width_left = 3
	style.border_width_right = 3
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 25
	style.content_margin_bottom = 25
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

func _show_dilemma(dilemma: Dictionary) -> void:
	_presentation_generation += 1
	call_deferred("_show_dilemma_deferred", dilemma, _presentation_generation)

func _show_dilemma_deferred(dilemma: Dictionary, generation: int) -> void:
	if generation != _presentation_generation:
		return
	for child in content.get_children():
		child.queue_free()

	current_dilemma_id = dilemma.get("id", "")
	visible = true
	presentation_opened.emit()

	# Icon + Title
	var title := Label.new()
	title.text = "⚖ %s" % dilemma.get("title", "Дилемма")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(title)

	var sep := HSeparator.new()
	content.add_child(sep)

	# Description
	var desc := RichTextLabel.new()
	desc.bbcode_enabled = true
	desc.text = dilemma.get("description", "")
	desc.fit_content = true
	desc.custom_minimum_size = Vector2(0, 60)
	desc.add_theme_font_size_override("normal_font_size", 16)
	desc.add_theme_color_override("default_color", Color(0.8, 0.8, 0.85))
	content.add_child(desc)

	var sep2 := HSeparator.new()
	content.add_child(sep2)

	# Choices label
	var choices_header := Label.new()
	choices_header.text = "Ваш выбор:"
	choices_header.add_theme_font_size_override("font_size", 16)
	choices_header.add_theme_color_override("font_color", Color(0.7, 0.7, 0.5))
	content.add_child(choices_header)

	# Choice buttons
	var choices: Array = dilemma.get("choices", [])
	for i in range(choices.size()):
		var choice: Dictionary = choices[i]
		var btn := Button.new()
		btn.text = choice.get("text", "...")
		btn.custom_minimum_size = Vector2(0, 45)
		btn.add_theme_font_size_override("font_size", 15)

		# Style
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color(0.18, 0.2, 0.28, 0.9)
		btn_style.corner_radius_top_left = 8
		btn_style.corner_radius_top_right = 8
		btn_style.corner_radius_bottom_left = 8
		btn_style.corner_radius_bottom_right = 8
		btn_style.border_color = Color(0.4, 0.4, 0.5)
		btn_style.border_width_top = 1
		btn_style.border_width_bottom = 1
		btn_style.border_width_left = 1
		btn_style.border_width_right = 1
		btn_style.content_margin_left = 15
		btn_style.content_margin_right = 15
		btn.add_theme_stylebox_override("normal", btn_style)

		var hover_style := btn_style.duplicate()
		hover_style.bg_color = Color(0.25, 0.3, 0.4, 0.95)
		hover_style.border_color = Color.GOLD
		btn.add_theme_stylebox_override("hover", hover_style)

		if choice.get("disabled", false):
			btn.disabled = true
			btn.text += " (недостаточно средств)"

		# Effects preview
		var effects: Dictionary = choice.get("effects", {})
		var effect_hints: PackedStringArray = []
		if effects.has("gold"):
			var g: int = int(effects.gold)
			effect_hints.append(("%+d💰" % g))
		for fid in ["council", "guild", "church", "thieves"]:
			if effects.has(fid):
				var names := {"council": "Совет", "guild": "Гильдия", "church": "Церковь", "thieves": "Воры"}
				effect_hints.append("%s %+.0f" % [names.get(fid, fid), float(effects[fid])])
		if effects.has("reputation"):
			effect_hints.append("Репутация %+.0f" % float(effects.reputation))
		if effects.has("morale"):
			effect_hints.append("Мораль %+.0f" % float(effects.morale))

		if not effect_hints.is_empty():
			btn.tooltip_text = " | ".join(effect_hints)

		var idx := i
		btn.pressed.connect(_on_choice_pressed.bind(idx))
		content.add_child(btn)

func _on_choice_pressed(choice_index: int) -> void:
	var dilemma_id := current_dilemma_id
	EventBus.dilemma_resolved.emit(dilemma_id, choice_index)
	visible = false
	current_dilemma_id = ""
	presentation_closed.emit()

func _dismiss() -> void:
	_presentation_generation += 1
	var was_visible := visible
	visible = false
	current_dilemma_id = ""
	if content:
		for child in content.get_children():
			child.queue_free()
	if was_visible:
		presentation_closed.emit()
