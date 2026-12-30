extends Area3D

## Interaction proxy Area3D on RoverVehicle for either Driver Seat or Rear Heavy Cargo Bay.

@export_enum("driver", "cargo", "aki") var role: String = "driver"


func get_interact_prompt() -> String:
	var rover := _find_rover()
	if rover != null and rover.has_method("get_role_prompt"):
		return str(rover.call("get_role_prompt", role, null))
	return ""


func get_interact_prompt_for(interactor: Node) -> String:
	var rover := _find_rover()
	if rover != null and rover.has_method("get_role_prompt"):
		return str(rover.call("get_role_prompt", role, interactor))
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	var rover := _find_rover()
	if rover != null and rover.has_method("interact_role_with"):
		rover.call("interact_role_with", role, interactor)


func _find_rover() -> Node:
	var node := get_parent()
	while node != null and not node.has_method("get_role_prompt"):
		node = node.get_parent()
	return node
