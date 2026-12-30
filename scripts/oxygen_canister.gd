extends RigidBody3D

## Physical SAR Oxygen Canister pickup; players carry it in inventory and retain empty tanks after use.

@export var oxygen_level: float = 100.0

var _picked_up: bool = false


func _ready() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true


func get_interact_prompt() -> String:
	if oxygen_level <= 0.0:
		return "[E] Pick Up Oxygen Tank (Empty)"
	return "[E] Pick Up Oxygen Tank (%d%%)" % ceili(oxygen_level)


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("oxygen")
		if not reason.is_empty():
			return reason
	elif interactor != null and bool(interactor.get("has_oxygen_canister")):
		return "Already Carrying O2 Canister"
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if _picked_up or interactor == null:
		return
	if interactor.has_method("get_pickup_block_reason"):
		if not str(interactor.get_pickup_block_reason("oxygen")).is_empty():
			return
	elif bool(interactor.get("has_oxygen_canister")):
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
		if not str(player.get_pickup_block_reason("oxygen")).is_empty():
			return
	elif bool(player.get("has_oxygen_canister")):
		return
	_picked_up = true
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_oxygen_canister"):
		player._rpc_receive_oxygen_canister.rpc_id(player.get_multiplayer_authority(), oxygen_level)
	elif player.has_method("receive_oxygen_canister"):
		player.receive_oxygen_canister(oxygen_level)
	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()
