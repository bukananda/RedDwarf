extends Area3D

## Slows astronauts wading through alien pond basins.


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body != null and body.has_method("set_in_water"):
		body.set_in_water(true)


func _on_body_exited(body: Node) -> void:
	if body != null and body.has_method("set_in_water"):
		body.set_in_water(false)
