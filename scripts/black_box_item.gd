extends RigidBody3D

## Heavy SAR Flight Data Recorder (Black Box); slows carrier and cannot fit in backpack.

@export var source_outpost_path: NodePath = NodePath("")

var _picked_up: bool = false


func _ready() -> void:
	add_to_group("black_boxes")
	if not source_outpost_path.is_empty():
		var op := get_node_or_null(source_outpost_path)
		if op != null:
			op.set_meta("has_uncollected_black_box", true)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true


func get_interact_prompt() -> String:
	return "[E] Pick Up Black Box (Heavy)"


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("black_box")
		if not reason.is_empty():
			return reason
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if _picked_up or interactor == null:
		return
	if interactor.has_method("get_pickup_block_reason"):
		if not str(interactor.get_pickup_block_reason("black_box")).is_empty():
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
		if not str(player.get_pickup_block_reason("black_box")).is_empty():
			return
	_picked_up = true
	var op_path := source_outpost_path
	var pickup_pos := global_position
	if not op_path.is_empty():
		var op := get_node_or_null(op_path)
		if op != null:
			op.set_meta("has_uncollected_black_box", false)
	for panel in get_tree().get_nodes_in_group("bts_wiring_panels"):
		if is_instance_valid(panel) and panel.has_method("notify_black_box_collected"):
			panel.notify_black_box_collected(op_path, pickup_pos)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_black_box"):
		player._rpc_receive_black_box.rpc_id(player.get_multiplayer_authority())
	elif player.has_method("receive_black_box"):
		player.receive_black_box()
	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()
