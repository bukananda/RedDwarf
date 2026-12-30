extends Area3D

## Interactive optical telescope mounted on high-altitude Lookout Outposts.
## Lets players peer across the 2 km valley while rotating the mounted ScopePivot
## to match their exact viewing direction.

@export var telescope_eye_offset := Vector3(0.0, 1.38, -0.58)
@export var interact_prompt: String = "[E] Use Lookout Telescope"

var _scope_pivot: Node3D = null


func get_interact_prompt() -> String:
	return interact_prompt


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and bool(interactor.get("is_using_telescope")):
		return "[E] Exit Telescope"
	return interact_prompt


func interact() -> void:
	pass


func get_scope_pivot() -> Node3D:
	if _scope_pivot != null and is_instance_valid(_scope_pivot):
		return _scope_pivot
	var telescope_node := get_parent() as Node3D
	if telescope_node == null:
		return null
	_scope_pivot = telescope_node.find_child("ScopePivot", true, false) as Node3D
	return _scope_pivot


func get_aim_direction() -> Vector3:
	var pivot := get_scope_pivot()
	if pivot != null:
		return pivot.global_transform.basis.z.normalized()
	var telescope_node := get_parent() as Node3D
	var b := telescope_node.global_transform.basis if telescope_node != null else global_transform.basis
	return b.z.normalized()


func get_lens_eye_world(aim_dir: Vector3) -> Vector3:
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else get_aim_direction()
	var pivot := get_scope_pivot()
	if pivot != null:
		return pivot.global_position + dir * 0.72
	var telescope_node := get_parent() as Node3D
	if telescope_node != null:
		return telescope_node.global_position + Vector3(0.0, 1.28, 0.0) + dir * 0.72
	return global_position + dir * 0.72


func set_aim_direction(world_dir: Vector3) -> void:
	if world_dir.length_squared() < 0.0001:
		return
	var dir := world_dir.normalized()
	var horiz_len := Vector2(dir.x, dir.z).length()
	if horiz_len < 0.15:
		var flat := Vector2(dir.x, dir.z)
		flat = Vector2(0.0, 1.0) if flat.length_squared() < 0.0001 else flat.normalized()
		var sign_y := 1.0 if dir.y >= 0.0 else -1.0
		dir = Vector3(flat.x * 0.25, sign_y * 0.968, flat.y * 0.25).normalized()
	var pivot := get_scope_pivot()
	if pivot != null:
		var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
		pivot.look_at(pivot.global_position + dir, up, true)


func interact_with(interactor: Node) -> void:
	if interactor == null:
		return
	var telescope_node := get_parent() as Node3D
	var eye_world := (telescope_node.to_global(telescope_eye_offset)) if telescope_node != null else global_position + Vector3(0.0, 1.38, 0.0)
	var look_dir := get_aim_direction()
	if interactor.has_method("toggle_telescope"):
		interactor.toggle_telescope(eye_world, look_dir, self)
