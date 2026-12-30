extends Node3D

## Procedural eerie floating & tendril-swaying animation for the Drift Stalker predator.

@onready var body: Node3D = $StalkerRoot/StalkerBody
@onready var tendrils: Array[Node3D] = [
	$StalkerRoot/StalkerBody/TendrilFrontL,
	$StalkerRoot/StalkerBody/TendrilFrontR,
	$StalkerRoot/StalkerBody/TendrilMidL,
	$StalkerRoot/StalkerBody/TendrilMidR,
	$StalkerRoot/StalkerBody/TendrilRearL,
	$StalkerRoot/StalkerBody/TendrilRearR,
]

var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	if body != null:
		body.position.y = sin(_t * 1.45) * 0.16
		body.rotation.z = sin(_t * 0.85) * 0.05
		body.rotation.x = cos(_t * 1.1) * 0.04

	for i in range(tendrils.size()):
		var tendril := tendrils[i]
		if tendril == null:
			continue
		var phase := _t * 1.9 + float(i) * 1.15
		tendril.rotation.x = sin(phase) * 0.16
		tendril.rotation.z = cos(phase * 0.82) * 0.14
