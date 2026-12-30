extends RigidBody3D

## Physical world/rack SAR Bio-Radar pickup with persistent battery & rack recharge.

const ElectricSparkFX := preload("res://scripts/electric_spark_fx.gd")
const RADAR_DRAIN_PER_SEC: float = 0.48
const RACK_RECHARGE_PER_SEC: float = 12.0
const PICKUP_ZAP_DAMAGE: float = 8.0

@export var is_on: bool = true
@export var battery: float = 100.0
@export var is_broken: bool = false
@export var shock_remaining: float = 0.0

var _water_zone_count: int = 0
var _spark_fx: Node3D = null
var _picked_up: bool = false

@onready var radar_device: Node3D = $RadarDevice


func _ready() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true
	_spark_fx = ElectricSparkFX.ensure_fx(self, Vector3.ZERO, 0.9)
	if is_broken or shock_remaining > 0.0:
		is_on = false
	if radar_device != null and radar_device.has_method("set_power_state"):
		radar_device.set_power_state(is_on and not is_broken and shock_remaining <= 0.0, battery, is_broken)


func set_in_water(inside: bool) -> void:
	_water_zone_count = maxi(0, _water_zone_count + (1 if inside else -1))


func is_in_water() -> bool:
	return _water_zone_count > 0 or ElectricSparkFX.is_in_pond_bounds(self)


func _process(delta: float) -> void:
	var is_srv := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	var hz: Dictionary = ElectricSparkFX.step_world_hazard(self, _water_zone_count, is_broken, shock_remaining, delta, is_srv)
	is_broken = bool(hz["is_broken"])
	shock_remaining = float(hz["shock_remaining"])
	if is_srv:
		if is_broken or shock_remaining > 0.0:
			is_on = false
		elif _is_docked_on_rack():
			battery = minf(100.0, battery + RACK_RECHARGE_PER_SEC * delta)
		elif is_on and radar_device != null and radar_device.display.tracked_owner != null:
			battery = maxf(0.0, battery - RADAR_DRAIN_PER_SEC * delta)
			if battery <= 0.0:
				is_on = false
	if radar_device != null and radar_device.has_method("set_power_state"):
		radar_device.set_power_state(is_on and not is_broken and shock_remaining <= 0.0, battery, is_broken)
	ElectricSparkFX.update_fx(_spark_fx, (not is_broken) and shock_remaining > 0.0, delta)


func _is_docked_on_rack() -> bool:
	for s in get_tree().get_nodes_in_group("rack_radar_slots"):
		if s is Node3D and global_position.distance_to((s as Node3D).global_position) <= 0.16:
			return true
	return false


func get_interact_prompt() -> String:
	if is_broken:
		return "[E] Pick Up Broken Radar"
	if shock_remaining > 0.0:
		return "[E] WARNING: LIVE SHORT! Pick Up Radar"
	return "[E] Pick Up Radar (%d%%)" % ceili(battery)


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("radar")
		if not reason.is_empty():
			return reason
	elif interactor != null and bool(interactor.get("has_radar")):
		return "Already Carrying Radar"
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if _picked_up or interactor == null:
		return
	if interactor.has_method("get_pickup_block_reason"):
		if not str(interactor.get_pickup_block_reason("radar")).is_empty():
			return
	elif bool(interactor.get("has_radar")):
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
		if not str(player.get_pickup_block_reason("radar")).is_empty():
			return
	elif bool(player.get("has_radar")):
		return
	_picked_up = true
	if shock_remaining > 0.0 and not is_broken and player.has_method("apply_electric_shock_damage"):
		player.apply_electric_shock_damage(PICKUP_ZAP_DAMAGE)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_radar"):
		player._rpc_receive_radar.rpc_id(player.get_multiplayer_authority(), is_on and not is_broken and shock_remaining <= 0.0, battery, is_broken, 0.0 if is_broken else shock_remaining)
	elif player.has_method("receive_radar"):
		player.receive_radar(is_on and not is_broken and shock_remaining <= 0.0, battery, is_broken, 0.0 if is_broken else shock_remaining)
	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()
