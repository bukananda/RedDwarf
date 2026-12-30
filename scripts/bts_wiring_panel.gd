extends Area3D
## Shared, server-authoritative wiring state attached to each BTS cabinet.
## Future mission code can listen to repair_completed or query is_repaired().

signal wiring_changed
signal repair_completed(site_id: int)

const Puzzle := preload("res://scripts/bts_wiring_puzzle.gd")
const USE_DISTANCE := 3.8
const BLACK_BOX_PING_DURATION: float = 45.0
const OFFLINE_COLOR := Color(1.0, 0.23, 0.12)
const ONLINE_COLOR := Color(0.18, 1.0, 0.48)

var puzzle := Puzzle.new()
var site_id := 1
var world_seed := 104729
var synchronized := true
var _revision := 0
var _sync_timer := 0.0
var _was_client := false
var _lamp_material: StandardMaterial3D
var ping_active := false
var ping_target_pos := Vector3.ZERO
var ping_target_outpost_path := NodePath("")
var ping_remaining := 0.0


func configure(seed_value: int, number: int) -> void:
	world_seed = seed_value
	site_id = number
	puzzle.generate(hash("%d:bts_wiring:%d" % [world_seed, site_id]))
	_revision = 0
	ping_active = false
	ping_target_pos = Vector3.ZERO
	ping_target_outpost_path = NodePath("")
	ping_remaining = 0.0
	synchronized = false if _is_client() else true
	_update_indicator()


func _ready() -> void:
	add_to_group("bts_wiring_panels")
	if puzzle.masks.is_empty():
		configure(world_seed, site_id)
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.emission_enabled = true
	_lamp_material.emission_energy_multiplier = 1.6
	$StatusLamp.material_override = _lamp_material
	_update_indicator()


func _is_client() -> bool:
	return multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server()


func _process(delta: float) -> void:
	if ping_active and ping_remaining > 0.0:
		ping_remaining = maxf(0.0, ping_remaining - delta)
		if ping_remaining <= 0.0:
			ping_active = false
			_update_indicator()

	var client := _is_client()
	if client and not _was_client:
		synchronized = false
		_sync_timer = 0.7
	_was_client = client
	if not client:
		return
	# Late joiners receive the current state even when they have not opened
	# the panel yet. Wait for the locally spawned player and world seed.
	if synchronized or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_sync_timer -= delta
	if _sync_timer > 0.0 or _player_for_peer(multiplayer.get_unique_id()) == null:
		return
	_sync_timer = 2.0
	_rpc_request_snapshot.rpc_id(1, world_seed)


func is_repaired() -> bool:
	return synchronized and puzzle.is_solved()


func get_black_box_ping_info() -> Dictionary:
	return {
		"active": ping_active and ping_remaining > 0.0,
		"target": ping_target_pos,
		"remaining": ping_remaining,
		"duration": BLACK_BOX_PING_DURATION,
		"site_id": site_id,
	}


func get_interact_prompt() -> String:
	if is_repaired():
		if ping_active and ping_remaining > 0.0:
			return "BTS Relay ONLINE | Outpost Signal: %ds" % ceili(ping_remaining)
		return "BTS Relay LOW POWER (Signal Ended)"
	return "[E] Repair BTS Wiring"


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if not can_use(interactor):
		return
	var menu := get_tree().get_first_node_in_group("bts_wiring_menu")
	if menu != null:
		menu.open_panel(self, interactor)


func is_within_range_and_alive(player: Node) -> bool:
	return is_instance_valid(player) and player.is_inside_tree() and player is Node3D and not bool(player.get("is_dead")) and not bool(player.get("is_driving_rover")) and not bool(player.get("is_passenger_rover")) and (player as Node3D).global_position.distance_to(global_position) <= USE_DISTANCE


func can_use(player: Node) -> bool:
	return not is_repaired() and is_within_range_and_alive(player)


func request_rotate(cell: int, turns: int, player: Node) -> void:
	if not synchronized or not can_use(player):
		return
	if _is_client():
		_rpc_rotate.rpc_id(1, world_seed, cell, turns)
	else:
		_rotate_authoritative(cell, turns)


func _player_for_peer(peer_id: int) -> Node:
	for player in get_tree().get_nodes_in_group("players"):
		if player.get_multiplayer_authority() == peer_id:
			return player
	return null


func _find_nearest_black_box_outpost() -> Dictionary:
	if not is_inside_tree():
		return {}
	var best_pos := Vector3.ZERO
	var best_path := NodePath("")
	var best_dist_sq: float = INF
	var seen_outposts := {}
	for node in get_tree().get_nodes_in_group("black_boxes"):
		if not (node is Node3D) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if bool(node.get("_picked_up")):
			continue
		var op_path: NodePath = node.get("source_outpost_path") if node.get("source_outpost_path") is NodePath else NodePath("")
		if op_path.is_empty():
			continue
		var op_node := get_node_or_null(op_path) as Node3D
		if op_node == null or not is_instance_valid(op_node):
			continue
		if not bool(op_node.get_meta("has_uncollected_black_box", true)):
			continue
		var key := str(op_path)
		if seen_outposts.has(key):
			continue
		seen_outposts[key] = true
		var p := op_node.global_position
		var d_sq := global_position.distance_squared_to(p)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_pos = p
			best_path = op_path
	if best_path.is_empty():
		return {}
	return {"pos": best_pos, "outpost_path": best_path}


func notify_black_box_collected(collected_outpost_path: NodePath, bb_pos: Vector3) -> void:
	if not ping_active or ping_remaining <= 0.0:
		return
	var same_outpost := (not ping_target_outpost_path.is_empty()) and (ping_target_outpost_path == collected_outpost_path)
	var same_area := ping_target_pos.distance_to(bb_pos) <= 22.0
	if not same_outpost and not same_area:
		return
	ping_active = false
	ping_remaining = 0.0
	ping_target_pos = Vector3.ZERO
	ping_target_outpost_path = NodePath("")
	_revision += 1
	_update_indicator()
	wiring_changed.emit()
	if multiplayer != null and multiplayer.has_multiplayer_peer() and multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_rpc_snapshot.rpc(world_seed, _revision, puzzle.masks, ping_active, ping_target_pos, ping_remaining)


func _rotate_authoritative(cell: int, turns: int) -> void:
	if not puzzle.rotate_tile(cell, turns):
		return
	_revision += 1
	var solved_now := puzzle.is_solved()
	if solved_now:
		var found := _find_nearest_black_box_outpost()
		if not found.is_empty():
			ping_active = true
			ping_target_pos = found["pos"] as Vector3
			ping_target_outpost_path = found["outpost_path"] as NodePath
			ping_remaining = BLACK_BOX_PING_DURATION
		else:
			ping_active = false
			ping_target_pos = Vector3.ZERO
			ping_target_outpost_path = NodePath("")
			ping_remaining = 0.0
	_update_indicator()
	wiring_changed.emit()
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_rpc_snapshot.rpc(world_seed, _revision, puzzle.masks, ping_active, ping_target_pos, ping_remaining)
	if solved_now:
		repair_completed.emit(site_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_rotate(seed_value: int, cell: int, turns: int) -> void:
	if not multiplayer.is_server() or seed_value != world_seed:
		return
	if can_use(_player_for_peer(multiplayer.get_remote_sender_id())):
		_rotate_authoritative(cell, turns)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_snapshot(seed_value: int) -> void:
	if not multiplayer.is_server() or seed_value != world_seed:
		return
	_rpc_snapshot.rpc_id(multiplayer.get_remote_sender_id(), world_seed, _revision, puzzle.masks, ping_active, ping_target_pos, ping_remaining)


@rpc("authority", "call_remote", "reliable")
func _rpc_snapshot(seed_value: int, revision: int, new_masks: PackedInt32Array, p_active: bool = false, p_pos: Vector3 = Vector3.ZERO, p_rem: float = 0.0) -> void:
	if seed_value != world_seed or revision < _revision or not puzzle.apply_snapshot(new_masks):
		return
	_revision = revision
	ping_active = p_active and p_rem > 0.0
	ping_target_pos = p_pos
	ping_remaining = p_rem if ping_active else 0.0
	synchronized = true
	_update_indicator()
	wiring_changed.emit()


func _update_indicator() -> void:
	if not is_instance_valid(_lamp_material):
		return
	var online := is_repaired()
	var depleted := online and not (ping_active and ping_remaining > 0.0) and _revision > 0
	var col := Color(1.0, 0.56, 0.14) if depleted else (ONLINE_COLOR if online else OFFLINE_COLOR)
	_lamp_material.albedo_color = col
	_lamp_material.emission = col
	$StatusLabel.text = "LOW POWER" if depleted else ("ONLINE" if online else "WIRING FAULT")
	$StatusLabel.modulate = col
