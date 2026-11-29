extends RigidBody3D

var conveyor_velocity : float = 0.0


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	linear_velocity.z = conveyor_velocity
