extends Node3D


func _ready() -> void:
	var vp: SubViewport = $SubViewportContainer/SubViewport
	$ColorRect.material.set_shader_parameter("mask", vp.get_texture())