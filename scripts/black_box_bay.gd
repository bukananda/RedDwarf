extends Area3D

## Dropship SAR Recovery Bay for securing Flight Data Black Boxes (0/6 .. 6/6).

signal secured_count_changed(new_count: int)

const TARGET_BLACK_BOXES: int = 6
const BLACK_BOX_MESH := preload("res://assets/models/prop_black_box.glb")

@export var secured_count: int = 0

var _slot_meshes: Array[Node3D] = []
var _slot_lamps: Array[MeshInstance3D] = []
var _lock_audio: AudioStreamPlayer3D = null


func _ready() -> void:
	add_to_group("black_box_bays")
	_build_bay_visuals()
	_init_audio()
	_sync_bay_visuals()


func _build_bay_visuals() -> void:
	# Base rack frame on the right bench (faces aisle -X when rotated in DropshipSAR)
	var base := MeshInstance3D.new()
	base.name = "BayFrameMesh"
	var box_m := BoxMesh.new()
	box_m.size = Vector3(1.56, 0.08, 0.62)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.14, 0.17, 0.21)
	frame_mat.metallic = 0.65
	frame_mat.roughness = 0.45
	box_m.material = frame_mat
	base.mesh = box_m
	base.position = Vector3(0.0, 0.04, 0.0)
	add_child(base)

	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color(0.18, 0.86, 0.96)
	strip_mat.emission_enabled = true
	strip_mat.emission = Color(0.18, 0.86, 0.96)
	strip_mat.emission_energy_multiplier = 1.4

	# Two rows of 3 cradle slots on the bay rack
	_slot_meshes.clear()
	_slot_lamps.clear()
	for i in range(TARGET_BLACK_BOXES):
		var col := i % 3
		var row := i / 3
		var sx := -0.48 + float(col) * 0.48
		var sz := -0.14 + float(row) * 0.28
		var prop := BLACK_BOX_MESH.instantiate() as Node3D
		prop.name = "SecuredBox_%d" % i
		prop.position = Vector3(sx, 0.19, sz)
		prop.scale = Vector3(0.52, 0.52, 0.52)
		prop.visible = false
		add_child(prop)
		_slot_meshes.append(prop)

		var led := MeshInstance3D.new()
		led.name = "SlotLed_%d" % i
		var led_m := BoxMesh.new()
		led_m.size = Vector3(0.14, 0.025, 0.04)
		var lmat := strip_mat.duplicate() as StandardMaterial3D
		led_m.material = lmat
		led.mesh = led_m
		led.position = Vector3(sx, 0.09, sz + 0.11)
		add_child(led)
		_slot_lamps.append(led)


func _init_audio() -> void:
	var rate := 22050
	var dur := 0.28
	var count := int(rate * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.006) * exp(-t * 9.0)
		var f := 520.0 if t < 0.10 else 780.0
		var s := sin(TAU * f * t) * 0.5 * env
		pcm.encode_s16(i * 2, clampi(int(s * 32000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_lock_audio = AudioStreamPlayer3D.new()
	_lock_audio.name = "BayLockAudio"
	_lock_audio.stream = wav
	_lock_audio.max_distance = 18.0
	add_child(_lock_audio)


func reset_bay() -> void:
	secured_count = 0
	_sync_bay_visuals()
	secured_count_changed.emit(secured_count)


func get_secured_count() -> int:
	return secured_count


func _interactor_has_black_box(interactor: Node) -> bool:
	if interactor == null:
		return false
	return bool(interactor.get("has_black_box")) or str(interactor.get("stowed_heavy_item")) == "black_box"


func get_interact_prompt() -> String:
	if secured_count >= TARGET_BLACK_BOXES:
		return "Black Box Bay FULL (%d/%d Secured!)" % [secured_count, TARGET_BLACK_BOXES]
	return "Black Box Recovery Bay (%d/%d)" % [secured_count, TARGET_BLACK_BOXES]


func get_interact_prompt_for(interactor: Node) -> String:
	if secured_count >= TARGET_BLACK_BOXES:
		return "Black Box Bay FULL (%d/%d Secured!)" % [secured_count, TARGET_BLACK_BOXES]
	if _interactor_has_black_box(interactor):
		return "[E] Secure Black Box in Ship Bay (%d/%d)" % [secured_count, TARGET_BLACK_BOXES]
	return "Black Box Recovery Bay: %d/%d Secured" % [secured_count, TARGET_BLACK_BOXES]


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if interactor == null or secured_count >= TARGET_BLACK_BOXES:
		return
	if not _interactor_has_black_box(interactor):
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_deposit.rpc_id(1, interactor.get_path())
	else:
		_complete_deposit(interactor)


@rpc("any_peer", "call_local", "reliable")
func _rpc_deposit(player_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_deposit(player)


func _complete_deposit(player: Node) -> void:
	if secured_count >= TARGET_BLACK_BOXES or not _interactor_has_black_box(player):
		return
	var peer_id := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_consume_black_box"):
		player._rpc_consume_black_box.rpc_id(peer_id)
	elif player.has_method("consume_black_box"):
		player.consume_black_box()
	secured_count = mini(TARGET_BLACK_BOXES, secured_count + 1)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty():
		_rpc_sync_secured.rpc(secured_count)
	_apply_deposit_feedback()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_secured(new_count: int) -> void:
	secured_count = clampi(new_count, 0, TARGET_BLACK_BOXES)
	_apply_deposit_feedback()


func _apply_deposit_feedback() -> void:
	_sync_bay_visuals()
	if _lock_audio != null and is_inside_tree():
		_lock_audio.play()
	secured_count_changed.emit(secured_count)


func _sync_bay_visuals() -> void:
	for i in range(_slot_meshes.size()):
		var filled := i < secured_count
		_slot_meshes[i].visible = filled
		if i < _slot_lamps.size() and _slot_lamps[i].mesh != null:
			var smat := _slot_lamps[i].mesh.surface_get_material(0) as StandardMaterial3D
			if smat != null:
				var c := Color(1.0, 0.56, 0.16) if filled else Color(0.18, 0.86, 0.96)
				smat.albedo_color = c
				smat.emission = c
