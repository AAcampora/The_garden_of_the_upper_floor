@tool
class_name RivetConnection extends Connection

@export var hits_needed := 5

func _init() -> void:
	required_tool = &"hammer"
	
