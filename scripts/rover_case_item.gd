extends RigidBody3D

## Deployable SAR Expedition Rover Briefcase.
## When unprimed, can be picked up into a regular backpack slot ([E]).
## When thrown/dropped with [G], arms with an escalating bomb-like "tit-tit-tit" alarm,
## explodes (damaging nearby crew if too close!), and deploys a drivable RoverVehicle.

const ARM_DURATION: float = 2.8
const BLAST_RADIUS: float = 6.0
const MAX_BLAST_DAMAGE: float = 64.0
const MIN_BLAST_DAMAGE: float = 12.0

@export var is_armed: bool = false
@export var fuse_remaining: float = ARM_DURATION

var _picked_up: bool = false
var _detonated: bool = false
var _beep_timer: float = 0.02
var _beep_flash: float = 0.0
var _beep_stream: AudioStreamWAV = null
var _boom_stream: AudioStreamWAV = null
var _led_mat: StandardMaterial3D = null

@onready var beacon_light: OmniLight3D = $AlarmBeaconLight
@onready var beep_audio: AudioStreamPlayer3D = $BeepAudio
@onready var case_model: Node3D = $RoverCaseModel


func _ready() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		freeze = true
	_init_audio_streams()
	_init_led_material()
	if not is_armed:
		beacon_light.visible = false
	else:
		_beep_timer = 0.01


func _init_audio_streams() -> void:
	_beep_stream = _make_beep_wav(960.0, 0.068)
	_boom_stream = _make_explosion_wav(0.62)
	if beep_audio != null:
		beep_audio.stream = _beep_stream
		beep_audio.max_distance = 36.0


func _make_beep_wav(freq: float, dur: float) -> AudioStreamWAV:
	var rate := 22050
	var count := maxi(64, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.004) * maxf(0.0, 1.0 - t / dur)
		var wave := sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 2.0 * t) * 0.25
		var sample := clampi(int(wave * env * 22000.0), -32767, 32767)
		pcm.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _make_explosion_wav(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var count := maxi(256, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4099
	for i in range(count):
		var t := float(i) / float(rate)
		var decay := exp(-t * 5.8)
		var sub := sin(TAU * lerpf(135.0, 34.0, minf(1.0, t * 2.5)) * t)
		var noise := rng.randf_range(-1.0, 1.0)
		var mix := (sub * 0.58 + noise * 0.62) * decay
		var sample := clampi(int(clampf(mix, -1.0, 1.0) * 30000.0), -32767, 32767)
		pcm.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _init_led_material() -> void:
	var mesh_node := _find_first_mesh(case_model)
	if mesh_node == null or mesh_node.mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.12)
	mat.emission_energy_multiplier = 2.0
	_led_mat = mat
	var surf_idx := maxi(0, mesh_node.mesh.get_surface_count() - 1)
	mesh_node.set_surface_override_material(surf_idx, mat)


func _find_first_mesh(root: Node) -> MeshInstance3D:
	if root == null:
		return null
	if root is MeshInstance3D:
		return root as MeshInstance3D
	for c in root.get_children():
		var found := _find_first_mesh(c)
		if found != null:
			return found
	return null


func _process(delta: float) -> void:
	if not is_armed or _detonated:
		return
	fuse_remaining = maxf(0.0, fuse_remaining - delta)
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_trigger_beep_pulse()
		# Escalate "tit... tit... tit-tit-tit" alarm tempo as countdown approaches zero
		if fuse_remaining > 1.8:
			_beep_timer = 0.48
		elif fuse_remaining > 0.85:
			_beep_timer = 0.25
		else:
			_beep_timer = 0.11

	_beep_flash = maxf(0.0, _beep_flash - delta * 9.0)
	if beacon_light != null:
		beacon_light.visible = _beep_flash > 0.05
		beacon_light.light_energy = _beep_flash * 4.2
	if _led_mat != null:
		var pulse_col := Color(1.0, 0.18, 0.08) if _beep_flash > 0.05 else Color(0.28, 0.08, 0.05)
		_led_mat.albedo_color = pulse_col
		_led_mat.emission = pulse_col
		_led_mat.emission_energy_multiplier = 0.6 + _beep_flash * 5.2

	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if is_auth and fuse_remaining <= 0.0:
		_detonate_and_deploy()


func _trigger_beep_pulse() -> void:
	_beep_flash = 1.0
	if beep_audio != null and is_inside_tree():
		beep_audio.pitch_scale = 1.28 if fuse_remaining <= 0.85 else (1.12 if fuse_remaining <= 1.8 else 1.0)
		beep_audio.play()


func get_interact_prompt() -> String:
	if is_armed:
		return "DANGER! ROVER DEPLOYING (%.1fs) - STAND BACK!" % maxf(0.1, fuse_remaining)
	return "[E] Pick Up Rover Case ([G] Throw to Deploy)"


func get_interact_prompt_for(interactor: Node) -> String:
	if is_armed:
		return get_interact_prompt()
	if interactor != null and interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason("rover_case")
		if not reason.is_empty():
			return reason
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if is_armed or _picked_up or _detonated or interactor == null:
		return
	if interactor.has_method("get_pickup_block_reason"):
		if not str(interactor.get_pickup_block_reason("rover_case")).is_empty():
			return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_pickup.rpc_id(1, interactor.get_path())
	else:
		_complete_pickup(interactor)


@rpc("any_peer", "call_local", "reliable")
func _rpc_pickup(player_path: NodePath) -> void:
	if is_armed or not multiplayer.is_server() or _picked_up:
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_pickup(player)


func _complete_pickup(player: Node) -> void:
	if _picked_up or is_armed:
		return
	if player.has_method("get_pickup_block_reason"):
		if not str(player.get_pickup_block_reason("rover_case")).is_empty():
			return
	_picked_up = true
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_rover_case"):
		player._rpc_receive_rover_case.rpc_id(player.get_multiplayer_authority())
	elif player.has_method("receive_rover_case"):
		player.receive_rover_case()
	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()


func _detonate_and_deploy() -> void:
	if _detonated:
		return
	_detonated = true

	var blast_pos := global_position
	var deploy_pos := _resolve_deploy_position(blast_pos)
	var yaw := rotation.y
	var deploy_xform := Transform3D(Basis(Vector3.UP, yaw), deploy_pos)

	# Damage & knock back nearby players caught too close to the deployment blast
	for node in get_tree().get_nodes_in_group("radar_astronauts"):
		if not (node is CharacterBody3D) or not node.has_method("take_damage"):
			continue
		if bool(node.get("is_dead")):
			continue
		var p := node as CharacterBody3D
		var dist := p.global_position.distance_to(blast_pos)
		if dist <= BLAST_RADIUS:
			var factor := clampf(1.0 - (dist / BLAST_RADIUS), 0.0, 1.0)
			var dmg := lerpf(MIN_BLAST_DAMAGE, MAX_BLAST_DAMAGE, factor * factor)
			var push_dir := p.global_position - blast_pos
			push_dir.y = 0.0
			push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
			var knock_vec := push_dir * (7.5 * factor) + Vector3.UP * (3.8 * factor)
			if multiplayer != null and multiplayer.has_multiplayer_peer() and p.has_method("_rpc_apply_blast_hit"):
				p._rpc_apply_blast_hit.rpc_id(p.get_multiplayer_authority(), dmg, knock_vec)
			elif p.has_method("apply_blast_hit"):
				p.apply_blast_hit(dmg, knock_vec)
			else:
				p.take_damage(dmg)
				p.velocity += knock_vec

	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_spawn_explosion_fx.rpc(blast_pos)
	else:
		_spawn_explosion_fx(blast_pos)

	var item_mgr := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
	if item_mgr != null and item_mgr.has_method("spawn_rover_vehicle"):
		item_mgr.spawn_rover_vehicle(deploy_xform)

	collision_layer = 0
	if has_node("PickupHitbox"):
		$PickupHitbox.collision_layer = 0
	queue_free()


func _resolve_deploy_position(origin_pos: Vector3) -> Vector3:
	var out := origin_pos
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(origin_pos + Vector3.UP * 2.5, origin_pos + Vector3.DOWN * 8.0, 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			out.y = (hit["position"] as Vector3).y + 0.04
			return out
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	if ws != null and ws.has_method("sample_height"):
		out.y = float(ws.sample_height(out.x, out.z)) + 0.04
	return out


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_explosion_fx(pos: Vector3) -> void:
	_spawn_explosion_fx(pos)


func _spawn_explosion_fx(pos: Vector3) -> void:
	var parent_node := get_parent() if get_parent() != null else get_tree().current_scene
	if parent_node == null:
		return
	var fx_root := Node3D.new()
	fx_root.name = "RoverDeployBlastFX"
	fx_root.position = pos + Vector3.UP * 0.25
	parent_node.add_child(fx_root)

	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.56, 0.16)
	flash.light_energy = 8.5
	flash.omni_range = 13.0
	fx_root.add_child(flash)

	var burst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.10
	sphere.radial_segments = 12
	sphere.rings = 6
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.52, 0.14, 0.85)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.45, 0.10)
	smat.emission_energy_multiplier = 4.2
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = smat
	burst.mesh = sphere
	fx_root.add_child(burst)

	var boom := AudioStreamPlayer3D.new()
	boom.stream = _boom_stream
	boom.max_distance = 55.0
	boom.volume_db = 2.0
	fx_root.add_child(boom)
	boom.play()

	var tw := fx_root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(burst, "scale", Vector3(4.2, 3.2, 4.2), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.38)
	tw.tween_property(flash, "light_energy", 0.0, 0.42)
	tw.chain().tween_interval(0.35)
	tw.tween_callback(fx_root.queue_free)
