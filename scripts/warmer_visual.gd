extends Node3D

## Shared ON/OFF geometry for held, remote and dropped warmers.
## Only the heating panels emit light in the ON asset; there is no top light.

@onready var powered_model: Node3D = $OnModel
@onready var unpowered_model: Node3D = $OffModel
@onready var broken_model: Node3D = $BrokenModel


func set_power_state(powered: bool, broken: bool = false) -> void:
	if broken_model != null:
		broken_model.visible = broken
	powered_model.visible = (not broken) and powered
	unpowered_model.visible = (not broken) and (not powered)
