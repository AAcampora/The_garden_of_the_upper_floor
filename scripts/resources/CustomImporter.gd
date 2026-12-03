@tool
extends EditorScript

const SRC := "res://assets/export/tongs.glb"
const OUT := "res://assets/recipes/tongs.tres"

func _run() -> void:
	var packed: PackedScene = load(SRC)
	var root: Node3D = packed.instantiate()

	var recipe := AssemblyRecipe.new()
	recipe.recipe_id = &"tongs"
	recipe.source_scene = packed

	for child in root.get_children():
		if not child is Node3D:
			continue
		var slot := AssemblySlot.new()
		slot.part_name = child.name
		slot.final_transform = child.transform
		slot.pos_tolerance = child.get_meta("tolerance", 0.03)
		slot.angle_tolerance_deg = child.get_meta("angle_tolerance", 15.0)
		slot.symmetry_steps = child.get_meta("symmetry", 1)
		slot.ignore_rotation = child.get_meta("ignore_rotation", false)
		
		var req: String = child.get_meta("requires", "")
		for n in req.split(",", false):
			slot.requires.append(StringName(n.strip_edges()))

		match child.get_meta("connection", "snap"):
			"rivet":
				var r := RivetConnection.new()
				r.hits_required = child.get_meta("hits", 5)
				slot.connection = r
			_:
				slot.connection = SnapConnection.new()
			
		recipe.slots.append(slot)

	var err := ResourceSaver.save(recipe, OUT)
	print("Saved recipe: ", OUT, " (", error_string(err), ")")
	root.queue_free()
