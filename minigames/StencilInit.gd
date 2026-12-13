extends Sprite2D

@export var _mask : SubViewport;
func _ready():
	material.set_shader_parameter(
		"paint_mask",_mask.get_texture())
