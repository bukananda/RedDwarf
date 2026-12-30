extends Node3D

## Lootable component attached to fainted/downed crewmates.
## Rolls 0..4 random survival items per world seed and syncs claims in multiplayer.

signal loot_changed

const MAX_LOOT_ITEMS: int = 4
const CORPSE_GHOST_SCRIPT := preload("res://scripts/corpse_ghost_fx.gd")
const LOOT_POOL := [
	"medkit",
	"antidote",
	"battery",
	"oxygen",
	"water_bottle",
	"flashlight",
	"radar",
	"rover_case",
	"rover_aki",
	"fuel_can",
	"toolbox",
	"flare_gun",
	"warmer",
]

@export var loot_seed_salt: int = 1

var loot_items: Array[Dictionary] = []
var has_been_searched: bool = false
var _last_rolled_seed: int = -1
var _ghost_fx: Node3D = null


func _ready() -> void:
	add_to_group("lootable_survivors")
	var found_ghost: Node3D = null
	for ch in get_children():
		if ch is Node3D and (str(ch.name).begins_with("CorpseGhost") or ch.get_script() == CORPSE_GHOST_SCRIPT):
			if found_ghost == null:
				found_ghost = ch as Node3D
			else:
				remove_child(ch)
				ch.queue_free()
	_ghost_fx = found_ghost
	if _ghost_fx == null:
		var g := CORPSE_GHOST_SCRIPT.new() as Node3D
		if g != null:
			g.name = "CorpseGhost"
			add_child(g)
			_ghost_fx = g
	elif _ghost_fx.has_method("force_refresh_placement"):
		_ghost_fx.call("force_refresh_placement")
	if _last_rolled_seed == -1:
		var world := get_tree().get_first_node_in_group("world_sector")
		var seed_val := int(world.get("world_seed")) if world != null else 104729
		roll_loot(seed_val)


func roll_loot(world_seed: int) -> void:
	_last_rolled_seed = world_seed
	has_been_searched = false
	loot_items.clear()
	if _ghost_fx != null and is_instance_valid(_ghost_fx) and _ghost_fx.has_method("force_refresh_placement"):
		_ghost_fx.call("force_refresh_placement")

	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(hash("%d:%d:%s" % [world_seed, loot_seed_salt, str(name)])))

	# Minimum 0 items (nothing carried), maximum 4 random items (at most 1 rover_case)
	var count := rng.randi_range(0, MAX_LOOT_ITEMS)
	var has_rover_case := false
	for _i in range(count):
		var kind := _pick_weighted_kind(rng, not has_rover_case)
		if kind == "rover_case":
			has_rover_case = true
		loot_items.append(_make_item_entry(rng, kind))
	loot_changed.emit()


func _pick_weighted_kind(rng: RandomNumberGenerator, allow_rover_case: bool = true) -> String:
	var roll := rng.randi_range(0, 99)
	if roll < 15:
		return "medkit"
	if roll < 24:
		return "antidote"
	if roll < 38:
		return "battery"
	if roll < 50:
		return "oxygen"
	if roll < 64:
		return "water_bottle"
	if roll < 72:
		return "flashlight"
	if roll < 72:
		return "radar"
	if roll < 80:
		return "warmer"
	if roll < 86:
		return "rover_aki"
	if roll < 91:
		return "fuel_can"
	if roll < 95:
		return "toolbox"
	if roll < 98:
		return "flare_gun"
	return "rover_case" if allow_rover_case else "warmer"


func _make_item_entry(rng: RandomNumberGenerator, kind: String) -> Dictionary:
	if kind == "oxygen":
		return {"kind": "oxygen", "level": float(rng.randi_range(35, 100))}
	if kind == "water_bottle":
		var lvl := float(rng.randi_range(0, 2) * 50)
		return {"kind": "water_bottle", "level": lvl, "is_toxic": false}
	if kind == "flashlight":
		return {"kind": "flashlight", "battery": float(rng.randi_range(30, 100))}
	if kind == "radar":
		return {"kind": "radar", "battery": float(rng.randi_range(35, 100))}
	return {"kind": kind}


func get_interact_prompt() -> String:
	if has_been_searched and loot_items.is_empty():
		return "[E] Search Fallen Crew (Empty)"
	return "[E] Search Fallen Crew"


func get_interact_prompt_for(_interactor: Node) -> String:
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if interactor == null:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_mark_searched.rpc_id(1)
	else:
		has_been_searched = true
	var menu := get_tree().get_first_node_in_group("loot_menu")
	if menu != null and menu.has_method("open_for_survivor"):
		menu.open_for_survivor(self, interactor)


func request_take_item(index: int, interactor: Node) -> String:
	if interactor == null or index < 0 or index >= loot_items.size():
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
func _rpc_mark_searched() -> void:
	if not multiplayer.is_server():
		return
	_rpc_sync_loot.rpc(JSON.stringify(loot_items), true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_take_item(index: int, player_path: NodePath) -> void:
	if not multiplayer.is_server():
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
	if not grant_item_to_player(entry, player):
		return

	loot_items.remove_at(index)
	has_been_searched = true
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_sync_loot.rpc(JSON.stringify(loot_items), true)
	else:
		loot_changed.emit()


static func grant_item_to_player(entry: Dictionary, player: Node) -> bool:
	if player == null:
		return false
	var kind := str(entry.get("kind", ""))
	if kind.is_empty():
		return false
	if player.has_method("get_pickup_block_reason"):
		if not str(player.get_pickup_block_reason(kind)).is_empty():
			return false

	var mp := player.get_tree().get_multiplayer() if player.is_inside_tree() else null
	var is_net := mp != null and mp.has_multiplayer_peer()
	var auth := player.get_multiplayer_authority() if is_net else 1
	if kind == "medkit":
		if is_net and player.has_method("_rpc_receive_medkit"):
			player._rpc_receive_medkit.rpc_id(auth)
		elif player.has_method("receive_medkit"):
			player.receive_medkit()
		return true
	if kind == "antidote":
		if is_net and player.has_method("_rpc_receive_antidote"):
			player._rpc_receive_antidote.rpc_id(auth)
		elif player.has_method("receive_antidote"):
			player.receive_antidote()
		return true
	if kind == "battery":
		var b_brk := bool(entry.get("is_broken", false))
		var b_shk := 0.0 if b_brk else maxf(0.0, float(entry.get("shock_remaining", 0.0)))
		if is_net and player.has_method("_rpc_receive_battery"):
			player._rpc_receive_battery.rpc_id(auth, b_brk, b_shk)
		elif player.has_method("receive_battery"):
			player.receive_battery(b_brk, b_shk)
		return true
	if kind == "oxygen":
		var lvl := float(entry.get("level", 100.0))
		if is_net and player.has_method("_rpc_receive_oxygen_canister"):
			player._rpc_receive_oxygen_canister.rpc_id(auth, lvl)
		elif player.has_method("receive_oxygen_canister"):
			player.receive_oxygen_canister(lvl)
		return true
	if kind == "water_bottle":
		var wlvl := float(entry.get("level", 0.0))
		var wtox := bool(entry.get("is_toxic", false))
		if is_net and player.has_method("_rpc_receive_water_bottle"):
			player._rpc_receive_water_bottle.rpc_id(auth, wlvl, wtox)
		elif player.has_method("receive_water_bottle"):
			player.receive_water_bottle(wlvl, wtox)
		return true
	if kind == "flashlight":
		var bat := float(entry.get("battery", 100.0))
		var brk := bool(entry.get("is_broken", false))
		var shk := 0.0 if brk else maxf(0.0, float(entry.get("shock_remaining", 0.0)))
		var powered := (not brk) and shk <= 0.0 and bool(entry.get("is_on", false))
		if is_net and player.has_method("_rpc_receive_flashlight"):
			player._rpc_receive_flashlight.rpc_id(auth, powered, bat, brk, shk)
		elif player.has_method("receive_flashlight"):
			player.receive_flashlight(powered, bat, brk, shk)
		return true
	if kind == "radar":
		var rbat := float(entry.get("battery", 100.0))
		var brk := bool(entry.get("is_broken", false))
		var shk := 0.0 if brk else maxf(0.0, float(entry.get("shock_remaining", 0.0)))
		var powered := (not brk) and shk <= 0.0 and bool(entry.get("is_on", true))
		if is_net and player.has_method("_rpc_receive_radar"):
			player._rpc_receive_radar.rpc_id(auth, powered, rbat, brk, shk)
		elif player.has_method("receive_radar"):
			player.receive_radar(powered, rbat, brk, shk)
		return true
	if kind == "black_box":
		if is_net and player.has_method("_rpc_receive_black_box"):
			player._rpc_receive_black_box.rpc_id(auth)
		elif player.has_method("receive_black_box"):
			player.receive_black_box()
		return true
	if kind == "rover_case":
		if is_net and player.has_method("_rpc_receive_rover_case"):
			player._rpc_receive_rover_case.rpc_id(auth)
		elif player.has_method("receive_rover_case"):
			player.receive_rover_case()
		return true
	if kind == "rover_aki":
		var a_lvl := float(entry.get("battery", 100.0))
		var a_brk := bool(entry.get("is_broken", false))
		var a_shk := 0.0 if a_brk else maxf(0.0, float(entry.get("shock_remaining", 0.0)))
		if is_net and player.has_method("_rpc_receive_rover_aki"):
			player._rpc_receive_rover_aki.rpc_id(auth, a_lvl, a_brk, a_shk)
		elif player.has_method("receive_rover_aki"):
			player.receive_rover_aki(a_lvl, a_brk, a_shk)
		return true
	if kind == "fuel_can":
		if is_net and player.has_method("_rpc_receive_fuel_can"):
			player._rpc_receive_fuel_can.rpc_id(auth, float(entry.get("battery", 100.0)))
		elif player.has_method("receive_fuel_can"):
			player.receive_fuel_can(float(entry.get("battery", 100.0)))
		return true
	if kind == "toolbox":
		if is_net and player.has_method("_rpc_receive_toolbox"):
			player._rpc_receive_toolbox.rpc_id(auth)
		elif player.has_method("receive_toolbox"):
			player.receive_toolbox()
		return true
	if kind == "revival":
		if is_net and player.has_method("_rpc_receive_revival"):
			player._rpc_receive_revival.rpc_id(auth)
		elif player.has_method("receive_revival"):
			player.receive_revival()
		return true
	if kind == "flare_gun":
		if is_net and player.has_method("_rpc_receive_flare_gun"):
			player._rpc_receive_flare_gun.rpc_id(auth)
		elif player.has_method("receive_flare_gun"):
			player.receive_flare_gun()
		return true
	if kind == "warmer":
		var wbat := float(entry.get("battery", 100.0))
		var brk := bool(entry.get("is_broken", false))
		var shk := 0.0 if brk else maxf(0.0, float(entry.get("shock_remaining", 0.0)))
		var powered := (not brk) and shk <= 0.0 and bool(entry.get("is_on", false))
		if is_net and player.has_method("_rpc_receive_warmer"):
			player._rpc_receive_warmer.rpc_id(auth, powered, wbat, brk, shk)
		elif player.has_method("receive_warmer"):
			player.receive_warmer(powered, wbat, brk, shk)
		return true
	if kind == "backpack" or kind.begins_with("backpack:"):
		var bag_lvl: int = int(kind.split(":")[1]) if kind.contains(":") else int(entry.get("level", 1))
		bag_lvl = clampi(bag_lvl, 1, 3)
		if is_net and player.has_method("_rpc_receive_backpack"):
			player._rpc_receive_backpack.rpc_id(auth, bag_lvl)
		elif player.has_method("receive_backpack"):
			player.receive_backpack(bag_lvl)
		return true
	return false


@rpc("authority", "call_local", "reliable")
func _rpc_sync_loot(json_str: String, searched: bool) -> void:
	has_been_searched = searched
	var parsed: Variant = JSON.parse_string(json_str)
	if parsed is Array:
		loot_items.clear()
		for item in parsed:
			if item is Dictionary:
				loot_items.append(item)
	loot_changed.emit()
