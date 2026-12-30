extends StaticBody3D

## Orbital Supply Drop Crate summoned by Signal Flare.
## Parachutes from orbit, lands on terrain with beacon & sound, and holds 6-8 rich items.

signal loot_changed

const SURVIVOR_LOOT_HELPER := preload("res://scripts/survivor_lootable.gd")
const MAX_DROP_CAPACITY: int = 8
const MAX_WORLD_CACHE_CAPACITY: int = 4
const DESCEND_SPEED: float = 24.0

@export var drop_seed: int = 1
@export var target_ground_y: float = 0.0
@export var has_landed: bool = false
@export var is_world_cache: bool = false
@export var loot_json: String = "[]"

var loot_items: Array[Dictionary] = []
var _last_synced_json: String = ""
var _pulse_phase: float = 0.0
var _thud_audio: AudioStreamPlayer3D = null

@onready var beacon_light: OmniLight3D = $BeaconLight
@onready var chute_node: Node3D = $ParachuteAssembly
@onready var interact_area: Area3D = $InteractHitbox


func _ready() -> void:
	add_to_group("loot_drop_crates")
	_init_thud_audio()
	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if is_auth and loot_json == "[]":
		if is_world_cache:
			_roll_world_cache_loot(drop_seed)
		else:
			_roll_drop_loot(drop_seed)
	else:
		_refresh_loot_from_json()
	_sync_state_visuals()


func _init_thud_audio() -> void:
	var rate := 22050
	var dur := 0.48
	var count := maxi(256, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6513
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 6.5) * minf(1.0, t / 0.008)
		var boom := sin(TAU * lerpf(118.0, 34.0, minf(1.0, t * 2.8)) * t) * 0.72
		var clang := sin(TAU * 290.0 * t) * 0.25 * exp(-t * 15.0)
		var gravel := rng.randf_range(-1.0, 1.0) * 0.35 * exp(-t * 11.0)
		var mix := clampf((boom + clang + gravel) * env, -1.0, 1.0)
		pcm.encode_s16(i * 2, clampi(int(mix * 30500.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_thud_audio = AudioStreamPlayer3D.new()
	_thud_audio.name = "LandingAudio"
	_thud_audio.stream = wav
	_thud_audio.max_distance = 65.0
	_thud_audio.volume_db = 3.0
	add_child(_thud_audio)


func _roll_weighted_backpack_entry(rng: RandomNumberGenerator) -> Dictionary:
	# Rarity by backpack level: Lv1 (62%) > Lv2 (28%) > Lv3 (10%)
	var roll := rng.randf()
	var lvl: int = 1
	if roll >= 0.90:
		lvl = 3
	elif roll >= 0.62:
		lvl = 2
	return {"kind": "backpack:%d" % lvl, "level": lvl}


func _roll_drop_loot(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(hash("%d:orbital_drop_crate" % seed_val))
	loot_items.clear()

	# Guaranteed rich core expedition supplies + extra random rolls (6..8 total items)
	loot_items.append({"kind": "medkit"})
	loot_items.append({"kind": "oxygen", "level": 100.0})
	loot_items.append({"kind": "water_bottle", "level": 100.0, "is_toxic": false})
	loot_items.append({"kind": "rover_aki"})
	loot_items.append({"kind": "fuel_can"})

	var total := rng.randi_range(6, MAX_DROP_CAPACITY)
	var extra_pool := ["medkit", "antidote", "revival", "battery", "oxygen", "water_bottle", "rover_aki", "fuel_can", "toolbox", "warmer", "radar", "flashlight"]
	if rng.randf() < 0.36:
		loot_items.append({"kind": "rover_case"})
	if rng.randf() < 0.42:
		loot_items.append({"kind": "revival"})
	if loot_items.size() < total and rng.randf() < 0.45:
		loot_items.append(_roll_weighted_backpack_entry(rng))
	while loot_items.size() < total:
		var k: String = extra_pool[rng.randi() % extra_pool.size()]
		if k == "oxygen":
			loot_items.append({"kind": "oxygen", "level": 100.0})
		elif k == "water_bottle":
			loot_items.append({"kind": "water_bottle", "level": 100.0, "is_toxic": false})
		elif k == "radar":
			loot_items.append({"kind": "radar", "battery": 100.0})
		elif k == "flashlight":
			loot_items.append({"kind": "flashlight", "battery": 100.0})
		elif k == "warmer":
			loot_items.append({"kind": "warmer", "battery": 100.0})
		else:
			loot_items.append({"kind": k})

	loot_json = JSON.stringify(loot_items)
	_last_synced_json = loot_json
	loot_changed.emit()


func _roll_world_cache_loot(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(hash("%d:world_loot_box" % seed_val))
	loot_items.clear()

	var total := rng.randi_range(2, MAX_WORLD_CACHE_CAPACITY)
	# Only ~38% of world loot boxes contain a backpack (at most 1, rarity Lv1 > Lv2 > Lv3)
	if rng.randf() < 0.38:
		loot_items.append(_roll_weighted_backpack_entry(rng))
	while loot_items.size() < total:
		var roll := rng.randi_range(0, 99)
		if roll < 15:
			loot_items.append({"kind": "medkit"})
		elif roll < 22:
			loot_items.append({"kind": "antidote"})
		elif roll < 36:
			loot_items.append({"kind": "oxygen", "level": float(rng.randi_range(60, 100))})
		elif roll < 52:
			loot_items.append({"kind": "water_bottle", "level": float(rng.randi_range(1, 2) * 50), "is_toxic": false})
		elif roll < 66:
			loot_items.append({"kind": "battery"})
		elif roll < 76:
			loot_items.append({"kind": "warmer", "battery": float(rng.randi_range(60, 100))})
		elif roll < 82:
			loot_items.append({"kind": "fuel_can"})
		elif roll < 89:
			loot_items.append({"kind": "rover_aki"})
		elif roll < 95:
			loot_items.append({"kind": "toolbox"})
		elif roll < 97:
			loot_items.append({"kind": "flashlight", "battery": float(rng.randi_range(50, 100))})
		elif roll < 98:
			loot_items.append({"kind": "radar", "battery": float(rng.randi_range(50, 100))})
		elif roll < 99:
			loot_items.append({"kind": "revival"})
		else:
			loot_items.append({"kind": "flare_gun"})

	loot_json = JSON.stringify(loot_items)
	_last_synced_json = loot_json
	loot_changed.emit()


func _refresh_loot_from_json() -> void:
	if loot_json == _last_synced_json:
		return
	_last_synced_json = loot_json
	var parsed: Variant = JSON.parse_string(loot_json)
	if parsed is Array:
		loot_items.clear()
		for item in parsed:
			if item is Dictionary:
				loot_items.append(item)
		loot_changed.emit()


func _process(delta: float) -> void:
	if loot_json != _last_synced_json:
		_refresh_loot_from_json()
	_pulse_phase += delta * 4.2
	if beacon_light != null:
		beacon_light.light_color = Color(1.0, 0.76, 0.28) if is_world_cache else Color(0.26, 0.96, 1.0)
		if not has_landed:
			var alt := maxf(0.0, global_position.y - target_ground_y)
			beacon_light.light_energy = clampf(1.0 - (alt - 75.0) / 110.0, 0.0, 1.0) * 4.2
		elif loot_items.is_empty():
			beacon_light.light_energy = 0.15 if is_world_cache else 0.35
		else:
			var base_e := 0.75 if is_world_cache else 1.6
			var amp_e := 0.55 if is_world_cache else 1.4
			beacon_light.light_energy = base_e + amp_e * (0.5 + 0.5 * sin(_pulse_phase))
	_sync_state_visuals()


func _physics_process(delta: float) -> void:
	if has_landed:
		return
	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if not is_auth:
		return
	var dist_left := maxf(0.0, global_position.y - target_ground_y)
	var step_spd := lerpf(8.0, DESCEND_SPEED, clampf(dist_left / 22.0, 0.0, 1.0))
	global_position.y -= step_spd * delta
	if chute_node != null:
		chute_node.rotation.y += delta * 0.45
	if global_position.y <= target_ground_y:
		global_position.y = target_ground_y
		has_landed = true
		_sync_state_visuals()
		if _thud_audio != null and is_inside_tree():
			_thud_audio.play()


func _sync_state_visuals() -> void:
	if chute_node != null:
		chute_node.visible = not has_landed
	if interact_area != null:
		interact_area.collision_layer = 2 if has_landed else 0


func get_loot_capacity() -> int:
	return MAX_WORLD_CACHE_CAPACITY if is_world_cache else MAX_DROP_CAPACITY


func get_loot_menu_title() -> String:
	return "FIELD // LOOT BOX" if is_world_cache else "ORBITAL // SUPPLY DROP"


func get_interact_prompt() -> String:
	_refresh_loot_from_json()
	if not has_landed:
		return "Supply Drop Descending..."
	if loot_items.is_empty():
		return "[E] Loot Box (Empty)" if is_world_cache else "[E] Supply Drop Crate (Empty)"
	if is_world_cache:
		return "[E] Open Loot Box (%d items)" % loot_items.size()
	return "[E] Open Supply Drop (%d items)" % loot_items.size()


func get_interact_prompt_for(_interactor: Node) -> String:
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if not has_landed or interactor == null:
		return
	_refresh_loot_from_json()
	var menu := get_tree().get_first_node_in_group("loot_menu")
	if menu != null and menu.has_method("open_for_container"):
		menu.open_for_container(self, interactor)


func request_take_item(index: int, interactor: Node) -> String:
	if not has_landed or interactor == null:
		return "Unavailable"
	_refresh_loot_from_json()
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
	_refresh_loot_from_json()
	if index < 0 or index >= loot_items.size():
		return
	var entry: Dictionary = loot_items[index]
	if not SURVIVOR_LOOT_HELPER.grant_item_to_player(entry, player):
		return
	loot_items.remove_at(index)
	loot_json = JSON.stringify(loot_items)
	_last_synced_json = loot_json
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_sync_loot.rpc(loot_json)
	else:
		loot_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_loot(json_str: String) -> void:
	loot_json = json_str
	_refresh_loot_from_json()
