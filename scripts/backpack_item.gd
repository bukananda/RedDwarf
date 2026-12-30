extends RigidBody3D

## Physical SAR Expedition Backpack (Levels 1-3).
## Can be worn, removed (detaching carried items into this dropped bag),
## and looted with the same LootMenu UI as fainted astronauts.

signal loot_changed

const SURVIVOR_LOOT_HELPER := preload("res://scripts/survivor_lootable.gd")
const BAG_MODEL_SCENES := {
	1: preload("res://assets/models/prop_backpack.glb"),
	2: preload("res://assets/models/prop_backpack_lv2.glb"),
	3: preload("res://assets/models/prop_backpack_lv3.glb"),
}

@export var backpack_level: int = 1:
	set(v):
		var clamped := clampi(v, 1, 3)
		if backpack_level == clamped:
			return
		backpack_level = clamped
		if is_node_ready():
			_refresh_bag_visual()

@export var loot_json: String = "[]":
	set(v):
		loot_json = v
		_refresh_loot_from_json()

var loot_items: Array[Dictionary] = []
var _picked_up: bool = false


func _ready() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true
	_refresh_loot_from_json()
	_refresh_bag_visual()


func _refresh_loot_from_json() -> void:
	var parsed: Variant = JSON.parse_string(loot_json)
	loot_items.clear()
	if parsed is Array:
		for item in parsed:
			if item is Dictionary:
				loot_items.append(item)
	loot_changed.emit()


func _refresh_bag_visual() -> void:
	var old_model := get_node_or_null("BackpackModel")
	var xform := Transform3D.IDENTITY
	if old_model != null:
		if old_model is Node3D:
			xform = (old_model as Node3D).transform
		old_model.queue_free()
		remove_child(old_model)
	var scene: PackedScene = BAG_MODEL_SCENES.get(clampi(backpack_level, 1, 3), BAG_MODEL_SCENES[1])
	var inst := scene.instantiate() as Node3D
	inst.name = "BackpackModel"
	inst.transform = xform
	add_child(inst)


func get_slot_summary_text() -> String:
	if backpack_level == 2:
		return "6 Slots"
	if backpack_level >= 3:
		return "7 + 1 Heavy Slots"
	return "4 Slots"


func get_loot_menu_title() -> String:
	return "BACKPACK LV.%d // CONTENTS" % backpack_level


func get_loot_capacity() -> int:
	if backpack_level == 2:
		return 5
	if backpack_level >= 3:
		return 7
	return 3


func is_backpack_container() -> bool:
	return true


func get_interact_prompt() -> String:
	if not loot_items.is_empty():
		return "[E] Loot Backpack Lv.%d (%d items)" % [backpack_level, loot_items.size()]
	return "[E] Equip Backpack Lv.%d (%s)" % [backpack_level, get_slot_summary_text()]


func get_interact_prompt_for(interactor: Node) -> String:
	if interactor != null and bool(interactor.get("has_black_box")):
		return "Drop Black Box first ([G] Drop)"
	if not loot_items.is_empty():
		return get_interact_prompt()
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("backpack:%d" % backpack_level)
		if not reason.is_empty():
			return reason
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if _picked_up or interactor == null:
		return
	if bool(interactor.get("has_black_box")):
		return
	if not loot_items.is_empty():
		var menu := get_tree().get_first_node_in_group("loot_menu")
		if menu != null:
			if menu.has_method("open_for_container"):
				menu.open_for_container(self, interactor)
			elif menu.has_method("open_for_survivor"):
				menu.open_for_survivor(self, interactor)
		return
	request_equip_bag(interactor)


func request_take_item(index: int, interactor: Node) -> String:
	if _picked_up or interactor == null:
		return "Unavailable"
	if index < 0 or index >= loot_items.size():
		return "Item no longer available"
	var entry: Dictionary = loot_items[index]
	var kind := str(entry.get("kind", ""))
	if interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason(kind)
		if not reason.is_empty():
			return reason
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_take_item.rpc_id(1, index, interactor.get_path())
	else:
		_complete_take(index, interactor)
	return ""


@rpc("any_peer", "call_local", "reliable")
func _rpc_take_item(index: int, player_path: NodePath) -> void:
	if not multiplayer.is_server() or _picked_up:
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_take(index, player)


func _complete_take(index: int, player: Node) -> void:
	if index < 0 or index >= loot_items.size():
		return
	var entry: Dictionary = loot_items[index]
	if not SURVIVOR_LOOT_HELPER.grant_item_to_player(entry, player):
		return
	loot_items.remove_at(index)
	loot_json = JSON.stringify(loot_items)
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_sync_loot.rpc(loot_json)
	else:
		loot_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_loot(json_str: String) -> void:
	loot_json = json_str


func request_equip_bag(interactor: Node) -> String:
	if _picked_up or interactor == null:
		return "Unavailable"
	if interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("backpack:%d" % backpack_level)
		if not reason.is_empty():
			return reason
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_pickup.rpc_id(1, interactor.get_path())
	else:
		_complete_pickup(interactor)
	return ""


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
		if not str(player.get_pickup_block_reason("backpack:%d" % backpack_level)).is_empty():
			return
	_picked_up = true
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_backpack"):
		player._rpc_receive_backpack.rpc_id(player.get_multiplayer_authority(), backpack_level)
	elif player.has_method("receive_backpack"):
		player.receive_backpack(backpack_level)

	# Transfer any remaining detached items into the newly worn bag cleanly; drop overflow next to bag
	var overflow: Array[Dictionary] = []
	for entry in loot_items:
		if not SURVIVOR_LOOT_HELPER.grant_item_to_player(entry, player):
			overflow.append(entry)
	loot_items.clear()
	loot_json = "[]"
	for idx in range(overflow.size()):
		var entry: Dictionary = overflow[idx]
		if player.has_method("_spawn_world_item"):
			var off := Vector3(0.24 * float(idx + 1), 0.25, 0.16)
			var xf := Transform3D(Basis.IDENTITY, global_position + off)
			var is_on := bool(entry.get("is_toxic", true))
			var val := float(entry.get("battery", entry.get("level", 100.0)))
			player._spawn_world_item(str(entry.get("kind", "")), xf, Vector3.ZERO, Vector3.ZERO, is_on, val)

	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	loot_changed.emit()
	queue_free()
