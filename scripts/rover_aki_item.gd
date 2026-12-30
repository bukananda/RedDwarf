extends RigidBody3D

## Reusable physical rover supply; level_pct survives pickup, loot, and dropping.
const Supply := preload("res://scripts/rover_supply_config.gd")
const ElectricSparkFX := preload("res://scripts/electric_spark_fx.gd")
const PICKUP_ZAP_DAMAGE: float = 8.0

@export var level_pct: float = 100.0
@export var is_broken: bool = false
@export var shock_remaining: float = 0.0

var _water_zone_count: int = 0
var _last_broken: bool = false
var _spark_fx: Node3D = null
var _picked_up: bool = false

@onready var aki_model: Node3D = $RoverAkiModel
@onready var broken_model: Node3D = $BrokenModel


func _ready() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true
	_spark_fx = ElectricSparkFX.ensure_fx(self, Vector3(0.0, 0.05, 0.0), 1.15)
	_last_broken = is_broken
	_apply_visuals()


func set_in_water(inside: bool) -> void:
	_water_zone_count = maxi(0, _water_zone_count + (1 if inside else -1))


func is_in_water() -> bool:
	return _water_zone_count > 0 or ElectricSparkFX.is_in_pond_bounds(self)


func _physics_process(delta: float) -> void:
	var is_srv := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	var hz: Dictionary = ElectricSparkFX.step_world_hazard(self, _water_zone_count, is_broken, shock_remaining, delta, is_srv)
	is_broken = bool(hz["is_broken"])
	shock_remaining = float(hz["shock_remaining"])
	if _last_broken != is_broken:
		_last_broken = is_broken
		_apply_visuals()
	ElectricSparkFX.update_fx(_spark_fx, (not is_broken) and shock_remaining > 0.0, delta)
	if not is_srv or is_broken or shock_remaining > 0.0:
		return
	for slot in get_tree().get_nodes_in_group("rack_aki_slots"):
		if slot is Node3D and global_position.distance_to(slot.global_position) <= 0.13:
			freeze = true
			global_transform = slot.global_transform
			level_pct = minf(100.0, level_pct + Supply.AKI_CHARGE_PER_SEC * delta)
			return


func _apply_visuals() -> void:
	if aki_model != null:
		aki_model.visible = not is_broken
	if broken_model != null:
		broken_model.visible = is_broken


func get_interact_prompt() -> String:
	if is_broken:
		return "[E] Pick Up Broken Rover Aki"
	if shock_remaining > 0.0:
		return "[E] WARNING: LIVE SHORT! Pick Up Rover Aki"
	var charging := false
	for slot in get_tree().get_nodes_in_group("rack_aki_slots"):
		if slot is Node3D and global_position.distance_to(slot.global_position) <= 0.13 and level_pct < 100.0:
			charging = true
			break
	return "[E] Pick Up Rover Aki (%d%%)%s" % [ceili(level_pct), " | CHARGING" if charging else ""]


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("rover_aki")
		if not reason.is_empty():
			return reason
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if _picked_up or interactor == null:
		return
	if interactor.has_method("get_pickup_block_reason"):
		if not str(interactor.get_pickup_block_reason("rover_aki")).is_empty():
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
		if not str(player.get_pickup_block_reason("rover_aki")).is_empty():
			return
	_picked_up = true
	if shock_remaining > 0.0 and not is_broken and player.has_method("apply_electric_shock_damage"):
		player.apply_electric_shock_damage(PICKUP_ZAP_DAMAGE)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_rover_aki"):
		player._rpc_receive_rover_aki.rpc_id(player.get_multiplayer_authority(), level_pct, is_broken, 0.0 if is_broken else shock_remaining)
	elif player.has_method("receive_rover_aki"):
		player.receive_rover_aki(level_pct, is_broken, 0.0 if is_broken else shock_remaining)
	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()
