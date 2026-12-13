class_name Casting extends Node3D

@export var _stencil : Sprite2D;
@export var _player_drawing: SubViewport;
@export var _paint_brush : Node2D;

const REQUIRED_COVERAGE := 0.8
const MAX_SPILL := 0.25
const STEP := 2 # check every 2nd pixel, for speed


func _ready() -> void:
	var vp: SubViewport = $SubViewportContainer/SubViewport
	$ColorRect.material.set_shader_parameter("mask", vp.get_texture())
	_paint_brush.stroke_finished.connect(_compare_images)

func _compare_images() -> void:
	# wait until the latest stroke has been rendered
	await RenderingServer.frame_post_draw

	var stencil: Image = _stencil.texture.get_image()
	if stencil.is_compressed():
		stencil.decompress()
	var drawing: Image = _player_drawing.get_texture().get_image()

	var rect := _stencil.get_rect()
	var to_screen := get_viewport().get_visible_rect().size / Vector2(drawing.get_size())

	var target := 0
	var hit := 0
	var painted_total := 0

	for y in range(0, drawing.get_height(), STEP):
		for x in range(0, drawing.get_width(), STEP):
			var painted := drawing.get_pixel(x, y).r > 0.5

			# where is this screen pixel on the stencil?
			var p := _stencil.to_local(Vector2(x, y) * to_screen) - rect.position
			var inside := false
			if p.x >= 0 and p.y >= 0 and p.x < stencil.get_width() and p.y < stencil.get_height():
				inside = stencil.get_pixelv(Vector2i(p)).r < 0.5

			if painted:
				painted_total += 1
			if inside:
				target += 1
				if painted:
					hit += 1

	var coverage := float(hit) / maxi(target, 1)
	var spill := float(painted_total - hit) / maxi(painted_total, 1)
	print("coverage: %d%%, spill: %d%%" % [coverage * 100, spill * 100])

	if coverage >= REQUIRED_COVERAGE and spill <= MAX_SPILL:
		print("Stencil complete!")
	elif spill >= MAX_SPILL:
		print("you fucking retard you fucked up and now I will have to fuck your mom to fix this")
