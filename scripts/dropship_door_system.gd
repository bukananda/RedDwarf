extends Node3D

## Multiplayer-synchronized hydraulic blast door system for the SAR Dropship.

const DOOR_Y: float = 0.725
const DOOR_Z: float = 7.08
const CLOSED_OFFSET_X: float = 0.705
const OPEN_OFFSET_X: float = 2.08
const SLIDE_SPEED: float = 3.8

@export var is_door_open: bool = true

@onready var door_left: Node3D = $DoorLeft
@onready var door_right: Node3D = $DoorRight
@onready var switch_light: OmniLight3D = $DoorSwitch/SwitchLedLight


func _ready() -> void:
	var target_x := OPEN_OFFSET_X if is_door_open else CLOSED_OFFSET_X
	door_left.position = Vector3(-target_x, DOOR_Y, DOOR_Z)
	door_right.position = Vector3(target_x, DOOR_Y, DOOR_Z)
	_update_switch_visual()


func _process(delta: float) -> void:
	var target_x := OPEN_OFFSET_X if is_door_open else CLOSED_OFFSET_X
	door_left.position.x = move_toward(door_left.position.x, -target_x, SLIDE_SPEED * delta)
	door_right.position.x = move_toward(door_right.position.x, target_x, SLIDE_SPEED * delta)
	_update_switch_visual()


func request_toggle() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_toggle_door.rpc_id(1)
	else:
		is_door_open = not is_door_open


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_door() -> void:
	if multiplayer.is_server():
		is_door_open = not is_door_open


func get_prompt_text() -> String:
	return "[E] Close Ship Door" if is_door_open else "[E] Open Ship Door"


func _update_switch_visual() -> void:
	if switch_light != null:
		switch_light.light_color = Color(0.15, 0.95, 0.45) if is_door_open else Color(1.0, 0.22, 0.12)
