extends Area3D

## Safe pressurized cabin zone inside DropshipSAR that refills astronaut oxygen.


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.has_method("set_in_cabin"):
		body.set_in_cabin(true)


func _on_body_exited(body: Node3D) -> void:
	if body != null and body.has_method("set_in_cabin"):
		body.set_in_cabin(false)
