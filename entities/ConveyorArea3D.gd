extends Area3D
class_name ConveyorArea3D

@export var horrizontal_speed: float = 1

func _ready() -> void:
	body_entered.connect(_object_entered)
	body_exited.connect(_object_exited)

func _object_entered(obj: Node3D) -> void:
	if "conveyor_velocity" in obj:
		obj.conveyor_velocity = horrizontal_speed

func _object_exited(obj: Node3D) -> void:
	if "conveyor_velocity" in obj:
		obj.conveyor_velocity -= horrizontal_speed
