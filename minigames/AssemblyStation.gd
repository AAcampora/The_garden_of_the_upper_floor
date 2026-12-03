class_name AssemblyStation extends Node3D

signal finished(recipe: AssemblyRecipe)

@export var recipe: AssemblyRecipe          # set in the inspector for testing
@export var spawn_size := Vector2(1.0, 0.5) # x/z extent of the scatter area
@export var min_part_spacing := 0.12
@export var ghost_color := Color(0.4, 0.8, 1.0, 0.3)
var ghost_mat: StandardMaterial3D

@onready var ghost_anchor: Marker3D = $GhostAnchor
@onready var spawn_area: Marker3D = $SpawnArea
@onready var parts_root: Node3D = $Parts

var ghost: Node3D
var parts: Dictionary = {}   # part_name -> Node3D (loose part)
var filled: Dictionary = {}  # part_name -> bool, used in later steps

const PICK_LAYER := 1 << 1   # physics layer 2, used only for part picking

@export var hold_height := 0.08      # how far a held part floats above the bench
@export var rotate_speed := 3.0      # radians/sec for Q/E
@export var wheel_step_deg := 15.0   # degrees per mouse wheel notch

@onready var camera: Camera3D = $Camera3D

var held: Node3D
var grab_offset := Vector3.ZERO

@onready var debug_label: Label = get_node_or_null("DebugLabel")

@export var flip_step_deg := 90.0   # set to 180 if you only want true flips

func _is_aligned(part: Node3D, slot: AssemblySlot) -> bool:
	var target := get_slot_world_transform(slot)
	var d := part.global_position - target.origin
	# Ignore height: held parts float above the bench, the ghost doesn't
	if Vector2(d.x, d.z).length() > slot.pos_tolerance:
		return false
	if slot.ignore_rotation:
		return true
	return _angle_error_deg(part, slot, target) <= slot.angle_tolerance_deg

func _angle_error_deg(part: Node3D, slot: AssemblySlot, target: Transform3D) -> float:
	var pb := part.global_basis.orthonormalized()
	var tb := target.basis.orthonormalized()
	var axis := slot.symmetry_axis.normalized()

	if slot.symmetry_steps == 0:
		# Fully round (rivets, pins): only the axis direction matters
		return rad_to_deg((pb * axis).angle_to(tb * axis))

	var steps := maxi(slot.symmetry_steps, 1)
	var best := INF
	for k in steps:
		var spin := Basis(axis, TAU * k / steps)
		var candidate := tb * spin
		var err := pb.get_rotation_quaternion().angle_to(candidate.get_rotation_quaternion())
		best = minf(best, err)
	return rad_to_deg(best)

func _requirements_met(slot: AssemblySlot) -> bool:
	for r in slot.requires:
		if not filled.get(r, false):
			return false
	return true

func _ready() -> void:
	if recipe:
		start(recipe)

func start(new_recipe: AssemblyRecipe) -> void:
	_clear()
	recipe = new_recipe
	_build_ghost()
	_spawn_loose_parts()

func _clear() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	for p in parts_root.get_children():
		p.queue_free()
	parts.clear()
	filled.clear()

func _build_ghost() -> void:
	ghost = recipe.source_scene.instantiate()
	ghost_anchor.add_child(ghost)

	var mat := StandardMaterial3D.new()
	ghost_mat = mat
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ghost_color

	for mi in ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat

func _dismiss_ghost() -> void:
	if ghost == null or ghost_mat == null:
		return
	var g := ghost
	ghost = null   # stop other code from using it
	var t := create_tween()
	t.tween_property(ghost_mat, "albedo_color:a", 0.0, 0.4)
	t.finished.connect(g.queue_free)

func _spawn_loose_parts() -> void:
	var source: Node3D = recipe.source_scene.instantiate()
	var placed: Array[Vector3] = []

	for slot in recipe.slots:
		var part := source.get_node_or_null(NodePath(slot.part_name)) as Node3D
		if part == null:
			push_warning("Part not found in scene: %s" % slot.part_name)
			continue

		source.remove_child(part)
		parts_root.add_child(part)

		var pos := _random_spot(placed)
		placed.append(pos)
		part.global_position = pos
		part.global_rotate(Vector3.UP, randf() * TAU)
		part.set_meta("rest_y", part.global_position.y)
		_add_pick_body(part)

		parts[slot.part_name] = part
		filled[slot.part_name] = false

	source.queue_free() # the leftover shell of the model

func _add_pick_body(part: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	if part is MeshInstance3D:
		meshes.append(part)
	for mi in part.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mi)

	if meshes.is_empty():
		push_warning("No meshes found for pick body: %s" % part.name)
		return

	var to_part := part.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi in meshes:
		var a: AABB = (to_part * mi.global_transform) * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false

	var body := StaticBody3D.new()
	body.collision_layer = PICK_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	shape.shape = bs
	shape.position = box.get_center()
	body.add_child(shape)
	part.add_child(body)
	
func _random_spot(placed: Array[Vector3]) -> Vector3:
	var base := spawn_area.global_position
	var pos := base
	for attempt in 20:
		pos = base + Vector3(
			randf_range(-spawn_size.x, spawn_size.x) * 0.5,
			0.0,
			randf_range(-spawn_size.y, spawn_size.y) * 0.5)
		var clear := true
		for other in placed:
			if pos.distance_to(other) < min_part_spacing:
				clear = false
				break
		if clear:
			return pos
	return pos

## World-space target transform for a slot (used by the alignment check in step 6)
func get_slot_world_transform(slot: AssemblySlot) -> Transform3D:
	return ghost.global_transform * slot.final_transform

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_try_grab(event.position)
			else:
				_release()
		elif held and event.pressed:
			var axis := Vector3.BACK if event.shift_pressed else Vector3.RIGHT
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				held.global_rotate(axis, deg_to_rad(wheel_step_deg))
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				held.global_rotate(axis, -deg_to_rad(wheel_step_deg))
		
	if event is InputEventKey and event.pressed and not event.echo and held:
		if event.keycode == KEY_R:
			held.global_rotate(Vector3.RIGHT, deg_to_rad(flip_step_deg))
		elif event.keycode == KEY_F:
			held.global_rotate(Vector3.BACK, deg_to_rad(flip_step_deg))

func _process(delta: float) -> void:
	if held == null:
		if debug_label:
			debug_label.text = ""
		return

	# Drag
	var plane_y: float = float(held.get_meta("rest_y")) + hold_height
	var hit = _mouse_on_plane(plane_y)
	if hit != null:
		held.global_position = Vector3(
			hit.x + grab_offset.x, plane_y, hit.z + grab_offset.z)

	# Rotate (world-space, so it stays relative to the camera view)
	if Input.is_physical_key_pressed(KEY_Q):
		held.global_rotate(Vector3.UP, rotate_speed * delta)
	if Input.is_physical_key_pressed(KEY_E):
		held.global_rotate(Vector3.UP, -rotate_speed * delta)

	# Debug readout
	if debug_label:
		var slot := recipe.get_slot(held.name)
		if slot:
			var target := get_slot_world_transform(slot)
			var d := held.global_position - target.origin
			debug_label.text = "dist %.3f / %.3f   angle %.1f / %.1f   req %s" % [
				Vector2(d.x, d.z).length(), slot.pos_tolerance,
				_angle_error_deg(held, slot, target), slot.angle_tolerance_deg,
				_requirements_met(slot)]

func _try_grab(screen_pos: Vector2) -> void:
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, PICK_LAYER)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return
	var part := (result.collider as Node).get_parent() as Node3D
	if part == null or filled.get(part.name, false):
		return

	held = part
	var plane_y: float = float(part.get_meta("rest_y")) + hold_height
	var hit = _mouse_on_plane(plane_y)
	if hit != null:
		grab_offset = part.global_position - Vector3(hit.x, plane_y, hit.z)
		grab_offset.y = 0.0

func _release() -> void:
	if held == null:
		return
	var drop := held
	held = null

	var slot := recipe.get_slot(drop.name)
	if slot and _requirements_met(slot) and _is_aligned(drop, slot):
		_snap(drop, slot)
	else:
		var t := create_tween()
		t.tween_property(drop, "global_position:y", float(drop.get_meta("rest_y")), 0.08)

func _snap(part: Node3D, slot: AssemblySlot) -> void:
	filled[slot.part_name] = true
	if ghost:
		var g := ghost.get_node_or_null(NodePath(slot.part_name)) as Node3D
		if g:
			g.visible = false
	for child in part.get_children():
		if child is StaticBody3D:
			child.collision_layer = 0
	var t := create_tween()
	t.tween_property(part, "global_transform", get_slot_world_transform(slot), 0.1)
	t.finished.connect(_check_complete)

func _check_complete() -> void:
	for v in filled.values():
		if not v:
			return
	_dismiss_ghost()
	print("All parts placed")
	finished.emit(recipe)
	
func _mouse_on_plane(y: float) -> Variant:
	var m := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(m)
	var dir := camera.project_ray_normal(m)
	return Plane(Vector3.UP, y).intersects_ray(from, dir)
