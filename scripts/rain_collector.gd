extends StaticBody3D

## Industrial SAR Rainwater Collector placed at low and high Sector 01 outposts.
## Starts empty before rain, harvests clean non-toxic rainwater during Rain &
## Thunderstorm weather (up to 3 full Water Bottles = 300.0 units), and refills
## held Water Bottles cleanly.

const MAX_BOTTLES: float = 3.0
const WATER_PER_BOTTLE: float = 100.0
const MAX_WATER_UNITS: float = MAX_BOTTLES * WATER_PER_BOTTLE
const RAIN_FILL_PER_SEC: float = 2.0
const THUNDERSTORM_FILL_PER_SEC: float = 3.4
const SYNC_INTERVAL_SEC: float = 2.0

@export var water_units: float = 0.0

var _sync_timer: float = 0.0
var _pour_audio: AudioStreamPlayer3D = null
var _pour_stream: AudioStreamWAV = null
var _last_visual_ratio: float = -1.0

@onready var water_surface: MeshInstance3D = $WaterLevelMesh
@onready var sight_glass_fill: MeshInstance3D = $SightGlassFill
@onready var status_led: MeshInstance3D = $StatusLed


func _ready() -> void:
	add_to_group("rain_collectors")
	if status_led != null:
		var s_mat := status_led.get_active_material(0)
		if s_mat != null:
			status_led.material_override = s_mat.duplicate()
	_init_audio()
	_update_water_visuals(true)


func _init_audio() -> void:
	var rate := 22050
	var count := int(rate * 0.34)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 4081
	for i in range(count):
		var u := float(i) / float(count)
		var env := minf(1.0, u / 0.12) * exp(-u * 3.4)
		var bubble := sin(TAU * lerpf(420.0, 760.0, u) * (float(i) / float(rate))) * 0.34
		var rush := r.randf_range(-1.0, 1.0) * 0.45
		pcm.encode_s16(i * 2, clampi(int(clampf((bubble + rush) * env, -1.0, 1.0) * 26000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_pour_stream = wav

	_pour_audio = AudioStreamPlayer3D.new()
	_pour_audio.name = "PourAudio"
	_pour_audio.max_distance = 18.0
	_pour_audio.volume_db = -3.0
	add_child(_pour_audio)


func reset_empty() -> void:
	water_units = 0.0
	_sync_timer = 0.0
	_update_water_visuals(true)


func get_bottle_count() -> float:
	return clampf(water_units / WATER_PER_BOTTLE, 0.0, MAX_BOTTLES)


func _is_match_active() -> bool:
	if not is_inside_tree():
		return false
	var mgr := get_tree().get_first_node_in_group("world_item_manager")
	if mgr == null:
		return true
	var started: Variant = mgr.get("_match_started")
	if started is bool:
		return bool(started)
	return true


func _process(delta: float) -> void:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	if ws != null and _is_match_active() and ws.get("is_dropship_descending") != true:
		var rain_w := 0.0
		var storm_w := 0.0
		if ws.has_method("get_weather_weight"):
			rain_w = maxf(0.0, float(ws.call("get_weather_weight", 2)))
			storm_w = maxf(0.0, float(ws.call("get_weather_weight", 3)))
		var fill_rate := rain_w * RAIN_FILL_PER_SEC + storm_w * THUNDERSTORM_FILL_PER_SEC
		if fill_rate > 0.001 and water_units < MAX_WATER_UNITS:
			water_units = minf(MAX_WATER_UNITS, water_units + fill_rate * maxf(0.0, delta))
			var is_srv := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
			if is_srv and multiplayer != null and multiplayer.has_multiplayer_peer():
				_sync_timer += delta
				if _sync_timer >= SYNC_INTERVAL_SEC:
					_sync_timer = 0.0
					_rpc_sync_water.rpc(water_units)
	_update_water_visuals(false)


func _update_water_visuals(force: bool) -> void:
	var ratio := clampf(water_units / MAX_WATER_UNITS, 0.0, 1.0)
	if not force and absf(ratio - _last_visual_ratio) < 0.004:
		return
	_last_visual_ratio = ratio

	if water_surface != null:
		water_surface.visible = ratio > 0.015
		if water_surface.visible:
			water_surface.position.y = lerpf(1.13, 1.29, ratio)
			water_surface.scale = Vector3(lerpf(0.84, 1.0, ratio), 1.0, lerpf(0.84, 1.0, ratio))

	if sight_glass_fill != null:
		sight_glass_fill.visible = ratio > 0.01
		if sight_glass_fill.visible:
			var h_scale := maxf(0.02, ratio)
			sight_glass_fill.scale = Vector3(1.0, h_scale, 1.0)
			sight_glass_fill.position.y = 0.38 + 0.30 * h_scale

	if status_led != null:
		var mat := status_led.get_active_material(0) as StandardMaterial3D
		if mat != null:
			if water_units >= 1.0:
				mat.albedo_color = Color(0.18, 0.88, 1.0)
				mat.emission = Color(0.18, 0.88, 1.0)
				mat.emission_energy_multiplier = 2.2
			else:
				mat.albedo_color = Color(0.85, 0.42, 0.14)
				mat.emission = Color(0.85, 0.38, 0.10)
				mat.emission_energy_multiplier = 0.9


func get_interact_prompt() -> String:
	return get_interact_prompt_for(null)


func get_interact_prompt_for(interactor: Node) -> String:
	var bottles_avail := get_bottle_count()
	if water_units < 1.0:
		return "Rain Collector: Empty (0.0/%d Bottles Clean) - Fills in Rain" % int(MAX_BOTTLES)

	if interactor != null:
		var active_item := str(interactor.get("active_item"))
		var has_wb := bool(interactor.get("has_water_bottle"))
		if active_item == "water_bottle" and has_wb:
			var cur_lvl := float(interactor.call("get_active_bottle_water")) if interactor.has_method("get_active_bottle_water") else 0.0
			var is_tox := bool(interactor.call("get_active_bottle_toxic")) if interactor.has_method("get_active_bottle_toxic") else false
			if cur_lvl > 0.5 and is_tox:
				return "Cannot Mix Pond Water (%.1f/%d Clean Bottles Ready)" % [bottles_avail, int(MAX_BOTTLES)]
			if cur_lvl >= 99.5:
				return "Water Bottle Full (%.1f/%d Bottles Clean Available)" % [bottles_avail, int(MAX_BOTTLES)]
			return "[E] Fill Clean Water Bottle (%.1f/%d Bottles Left)" % [bottles_avail, int(MAX_BOTTLES)]

	return "Rain Collector: %.1f/%d Bottles Clean (Hold Water Bottle)" % [bottles_avail, int(MAX_BOTTLES)]


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if interactor == null or water_units < 1.0:
		return
	var active_item := str(interactor.get("active_item"))
	if active_item != "water_bottle" or not bool(interactor.get("has_water_bottle")):
		return
	var cur_lvl := float(interactor.call("get_active_bottle_water")) if interactor.has_method("get_active_bottle_water") else 0.0
	var is_tox := bool(interactor.call("get_active_bottle_toxic")) if interactor.has_method("get_active_bottle_toxic") else false
	if (cur_lvl > 0.5 and is_tox) or cur_lvl >= 99.5:
		return

	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_draw_water.rpc_id(1, interactor.get_path())
	else:
		_complete_draw(interactor)


@rpc("any_peer", "call_local", "reliable")
func _rpc_draw_water(player_path: NodePath) -> void:
	if not multiplayer.is_server() or water_units < 1.0:
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_draw(player)


func _complete_draw(player: Node) -> void:
	if water_units < 1.0 or player == null:
		return
	if str(player.get("active_item")) != "water_bottle" or not bool(player.get("has_water_bottle")):
		return
	var cur_lvl := float(player.call("get_active_bottle_water")) if player.has_method("get_active_bottle_water") else 0.0
	var is_tox := bool(player.call("get_active_bottle_toxic")) if player.has_method("get_active_bottle_toxic") else false
	if (cur_lvl > 0.5 and is_tox) or cur_lvl >= 99.5:
		return

	var needed := maxf(0.0, WATER_PER_BOTTLE - cur_lvl)
	var take := minf(needed, water_units)
	if take <= 0.1:
		return
	var new_lvl := clampf(cur_lvl + take, 0.0, WATER_PER_BOTTLE)
	water_units = maxf(0.0, water_units - take)
	_update_water_visuals(true)

	if multiplayer != null and multiplayer.has_multiplayer_peer():
		if player.has_method("_rpc_fill_held_clean_water"):
			player._rpc_fill_held_clean_water.rpc_id(player.get_multiplayer_authority(), new_lvl)
		_rpc_sync_water.rpc(water_units)
		_rpc_play_pour_sfx.rpc()
	else:
		if player.has_method("fill_held_clean_water"):
			player.fill_held_clean_water(new_lvl)
		_play_pour_sfx_local()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_water(new_units: float) -> void:
	water_units = clampf(new_units, 0.0, MAX_WATER_UNITS)
	_update_water_visuals(true)


@rpc("authority", "call_local", "unreliable")
func _rpc_play_pour_sfx() -> void:
	_play_pour_sfx_local()


func _play_pour_sfx_local() -> void:
	if _pour_audio != null and _pour_stream != null and is_inside_tree():
		_pour_audio.stream = _pour_stream
		_pour_audio.play()
