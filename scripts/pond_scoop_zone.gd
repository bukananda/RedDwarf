extends Area3D

## Shallow water-surface interactable zone allowing players holding a Water Bottle
## to scoop alien pond water directly into their bottle.


func get_interact_prompt() -> String:
	return ""


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor == null or str(interactor.get("active_item")) != "water_bottle":
		return ""
	if interactor.has_method("get_active_bottle_water") and float(interactor.get_active_bottle_water()) >= 99.5:
		return "Water Bottle Full"
	return "[E] Scoop Pond Water"


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if interactor == null or str(interactor.get("active_item")) != "water_bottle":
		return
	if interactor.has_method("scoop_pond_water"):
		interactor.scoop_pond_water()
