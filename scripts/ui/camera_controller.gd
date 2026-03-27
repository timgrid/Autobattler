extends Camera2D
## Camera with pan (WASD / middle-mouse drag) and zoom (scroll wheel).

const ZOOM_SPEED: float = 0.1
const ZOOM_MIN: float = 0.3
const ZOOM_MAX: float = 3.0
const PAN_SPEED: float = 400.0
const DRAG_SMOOTHING: float = 0.9

var _is_dragging: bool = false
var _drag_start: Vector2 = Vector2.ZERO

func _ready() -> void:
	zoom = Vector2(0.8, 0.8)
	position = Vector2(350, 300)

func _process(delta: float) -> void:
	# Keyboard pan
	var input_dir := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		input_dir.x -= 1
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		input_dir.x += 1
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		input_dir.y -= 1
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		input_dir.y += 1

	if input_dir != Vector2.ZERO:
		position += input_dir.normalized() * PAN_SPEED * delta / zoom.x

func _unhandled_input(event: InputEvent) -> void:
	# Zoom with scroll wheel
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom_at(mb.position, ZOOM_SPEED)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_at(mb.position, -ZOOM_SPEED)
			elif mb.button_index == MOUSE_BUTTON_MIDDLE:
				_is_dragging = true
				_drag_start = mb.position
		else:
			if mb.button_index == MOUSE_BUTTON_MIDDLE:
				_is_dragging = false

	# Pan with middle mouse drag
	if event is InputEventMouseMotion and _is_dragging:
		var motion := event as InputEventMouseMotion
		position -= motion.relative / zoom.x

func _zoom_at(mouse_pos: Vector2, factor: float) -> void:
	var old_zoom := zoom
	var new_zoom_val := clampf(zoom.x + factor, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(new_zoom_val, new_zoom_val)

	# Zoom towards mouse position
	var viewport_size := get_viewport_rect().size
	var mouse_offset := (mouse_pos - viewport_size / 2.0)
	position += mouse_offset * (1.0 / old_zoom.x - 1.0 / zoom.x)
