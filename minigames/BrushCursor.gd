extends Node2D

@export var brush: Node2D   # drag the PaintBrush node in here via the Inspector

var _radius: float = 7.0

func _ready() -> void:
	_radius = brush.brush_size * 0.5
	brush.brush_size_changed.connect(_on_brush_size_changed)

func _process(_delta: float) -> void:
	global_position = get_global_mouse_position()

func _on_brush_size_changed(new_size: float) -> void:
	_radius = new_size * 0.5
	queue_redraw()

func _draw() -> void:
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color.BLACK, 3.0, true)
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color.WHITE, 1.5, true)