extends Node3D

## Interactable wrapper attached to the Dropship Door Switch node.


func get_interact_prompt() -> String:
	var door_system := get_parent()
	if door_system != null and door_system.has_method("get_prompt_text"):
		return door_system.get_prompt_text()
	return "[E] Gunakan Saklar"


func interact() -> void:
	var door_system := get_parent()
	if door_system != null and door_system.has_method("request_toggle"):
		door_system.request_toggle()
