extends Area3D

## Trapping quicksand zone that slows movement and sinks astronauts into dark mire.


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node) -> void:
	if body != null and body.has_method("set_in_quicksand"):
		body.set_in_quicksand(true)


func _on_body_exited(body: Node) -> void:
	if body != null and body.has_method("set_in_quicksand"):
		body.set_in_quicksand(false)
