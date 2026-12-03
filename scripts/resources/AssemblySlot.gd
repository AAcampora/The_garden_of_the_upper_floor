@tool
class_name AssemblySlot extends Resource

@export var part_name: StringName          # matches the node name in the .glb
@export var final_transform: Transform3D   # read from the .glb by the importer
@export var pos_tolerance := 0.03          # metres
@export var angle_tolerance_deg := 15.0
@export var ignore_rotation := false

# Symmetry: 1 = none, n = n-fold (e.g. 2 for a part that fits flipped 180°),
# 0 = fully round (ignore twist around the axis, e.g. rivets and pins).
@export var symmetry_axis := Vector3.UP
@export var symmetry_steps := 1

# Names of slots that must be filled before this one will accept a part.
@export var requires: Array[StringName] = []

@export var connection: Connection
