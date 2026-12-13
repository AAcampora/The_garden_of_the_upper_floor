extends Node2D

signal brush_size_changed(new_size: float)

const MIN_SIZE := 4.0
const MAX_SIZE := 60.0
const SIZE_STEP := 2.0

@onready var _lines : Line2D = $Line2D

var brush_size: float = 14.0
var _current_line: Line2D = null
var _pressed: bool = false

signal stroke_finished

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pressed = event.pressed

			if _pressed:
				_current_line = Line2D.new()
				_current_line.default_color = Color.WHITE
				_current_line.width = brush_size
				_current_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
				_current_line.end_cap_mode = Line2D.LINE_CAP_ROUND
				_current_line.joint_mode = Line2D.LINE_JOINT_ROUND
				_current_line.round_precision = 16
				_current_line.antialiased = true
				_lines.add_child(_current_line)
				_current_line.add_point(event.position)
			else: 
				stroke_finished.emit()

		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_brush_size(brush_size + SIZE_STEP)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_brush_size(brush_size - SIZE_STEP)

	elif event is InputEventMouseMotion and _pressed:
		var p: Vector2 = event.position
		if p.distance_to(_current_line.points[-1]) > 4.0:
			_current_line.add_point(p)

func _set_brush_size(new_size: float) -> void:
	brush_size = clampf(new_size, MIN_SIZE, MAX_SIZE)
	brush_size_changed.emit(brush_size)
