extends Area3D

## Dropship SAR front cockpit flight console: initiates planetary ascent and
## transitions into the orbital ending & credits sequence once 6/6 Black Boxes are secured.

const REQUIRE_ALL_BLACK_BOXES: bool = true
const TARGET_BLACK_BOXES: int = 6


func _get_secured_black_boxes() -> int:
	if not is_inside_tree():
		return 0
	var bay := get_tree().get_first_node_in_group("black_box_bays")
	if bay != null and bay.has_method("get_secured_count"):
		return int(bay.call("get_secured_count"))
	return 0


func _get_world_sector() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("world_sector")


func get_interact_prompt() -> String:
	return get_interact_prompt_for(null)


func get_interact_prompt_for(_interactor: Node) -> String:
	var ws := _get_world_sector()
	if ws != null:
		if ws.get("is_dropship_descending") == true:
			return "Flight Console // Atmospheric Descent Active"
		if ws.get("is_dropship_ascending") == true:
			return "Flight Console // Ascending to Orbit..."
	var secured := _get_secured_black_boxes()
	if REQUIRE_ALL_BLACK_BOXES and secured < TARGET_BLACK_BOXES:
		return "Flight Console Locked (%d/%d Black Boxes Required)" % [secured, TARGET_BLACK_BOXES]
	return "[E] Launch Dropship SAR to Orbit (%d/%d Black Boxes)" % [secured, TARGET_BLACK_BOXES]


func interact() -> void:
	interact_with(null)


func interact_with(interactor: Node) -> void:
	if interactor != null and interactor.get("is_dead") == true:
		return
	var ws := _get_world_sector()
	if ws != null and (ws.get("is_dropship_descending") == true or ws.get("is_dropship_ascending") == true):
		return
	if REQUIRE_ALL_BLACK_BOXES and _get_secured_black_boxes() < TARGET_BLACK_BOXES:
		return
	var main_node := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
	if main_node != null and main_node.has_method("request_dropship_departure"):
		main_node.call("request_dropship_departure")
