extends RigidBody3D

## Reusable physical rover supply; level_pct survives pickup, loot, and dropping.
const Supply := preload("res://scripts/rover_supply_config.gd")
@export var level_pct: float = 100.0

var _picked_up: bool = false


func _ready() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true


func get_interact_prompt() -> String:
	return "[E] Pick Up Fuel Can (%.1f/%.0f L)" % [Supply.can_liters(level_pct), Supply.CAN_LITERS]


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("fuel_can")
		if not reason.is_empty():
			return reason
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if _picked_up or interactor == null:
		return
	if interactor.has_method("get_pickup_block_reason"):
		if not str(interactor.get_pickup_block_reason("fuel_can")).is_empty():
			return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_pickup.rpc_id(1, interactor.get_path())
	else:
		_complete_pickup(interactor)


@rpc("any_peer", "call_local", "reliable")
func _rpc_pickup(player_path: NodePath) -> void:
	if not multiplayer.is_server() or _picked_up:
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_pickup(player)


func _complete_pickup(player: Node) -> void:
	if _picked_up:
		return
	if player.has_method("get_pickup_block_reason"):
		if not str(player.get_pickup_block_reason("fuel_can")).is_empty():
			return
	_picked_up = true
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_fuel_can"):
		player._rpc_receive_fuel_can.rpc_id(player.get_multiplayer_authority(), level_pct)
	elif player.has_method("receive_fuel_can"):
		player.receive_fuel_can(level_pct)
	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()
