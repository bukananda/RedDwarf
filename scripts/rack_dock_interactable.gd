extends Area3D

## Generic Equipment Rack charging/storage dock for placing Flashlight, Radar, or Oxygen Canisters.

const SLOT_OCCUPIED_RADIUS: float = 0.16

@export var item_kind: String = "flashlight"
@export var slot_group: StringName = &"rack_flashlight_slots"
@export var has_flag_property: StringName = &"has_flashlight"
@export var place_prompt: String = "[E] Place Flashlight on Rack"
@export var full_prompt: String = "Flashlight Rack Full"


func get_interact_prompt() -> String:
	return ""


func get_interact_prompt_for(interactor: Node) -> String:
	if not _can_dock_from(interactor):
		return ""
	if _find_free_slot() == null:
		return full_prompt
	return place_prompt


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if not _can_dock_from(interactor):
		return
	var free_slot := _find_free_slot()
	if free_slot == null:
		return
	if interactor.has_method("dock_item_at"):
		interactor.dock_item_at(item_kind, free_slot.global_transform)


func _can_dock_from(interactor: Node) -> bool:
	if interactor == null:
		return false
	if interactor.get(has_flag_property) != true:
		return false
	return str(interactor.get("active_item")) == item_kind


func _find_free_slot() -> Node3D:
	var slots := get_tree().get_nodes_in_group(slot_group)
	var items := _get_world_items()
	for s in slots:
		var slot := s as Node3D
		if slot == null:
			continue
		if not _is_slot_occupied(slot.global_position, items):
			return slot
	return null


func _is_slot_occupied(slot_pos: Vector3, items: Array[Node]) -> bool:
	for item in items:
		if item is Node3D and is_instance_valid(item):
			if (item as Node3D).global_position.distance_to(slot_pos) <= SLOT_OCCUPIED_RADIUS:
				return true
	return false


func _get_world_items() -> Array[Node]:
	var mgr := get_tree().get_first_node_in_group("world_item_manager")
	if mgr != null:
		var root_node := mgr.get_node_or_null("WorldItems")
		if root_node != null:
			return root_node.get_children()
	return []
