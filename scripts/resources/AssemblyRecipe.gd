@tool
class_name AssemblyRecipe extends Resource

@export var recipe_id: StringName
@export var display_name := ""
@export var source_scene: PackedScene          # the assembled .glb
@export var slots: Array[AssemblySlot] = []
@export var result_item: StringName            # or your item Resource, once it exists

func get_slot(part_name: StringName) -> AssemblySlot:
	for s in slots:
		if s.part_name == part_name:
			return s
	return null
