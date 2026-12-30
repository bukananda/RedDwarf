extends Node3D

## Volatile alien spore-bomb flora.
## When touched by a player or rover, arms with an escalating ticking alarm
## before detonating and dealing radial blast damage to both players and rovers.

const FUSE_DURATION: float = 2.4
const BLAST_RADIUS: float = 7.5
const MAX_PLAYER_DAMAGE: float = 65.0
const MIN_PLAYER_DAMAGE: float = 10.0
const MAX_ROVER_DAMAGE: float = 48.0
const MIN_ROVER_DAMAGE: float = 12.0

var is_armed: bool = false
var fuse_remaining: float = FUSE_DURATION
var _detonated: bool = false
var _beep_timer: float = 0.02
var _beep_flash: float = 0.0
var _beep_stream: AudioStreamWAV = null
var _boom_stream: AudioStreamWAV = null
var _core_mat: StandardMaterial3D = null
var _base_scale: Vector3 = Vector3.ONE

@onready var model_node: Node3D = $FloraBombModel
@onready var trigger_zone: Area3D = $TriggerZone
@onready var fuse_light: OmniLight3D = $FuseLight
@onready var beep_audio: AudioStreamPlayer3D = $BeepAudio


func _ready() -> void:
	add_to_group("flora_bomb_pods")
	_base_scale = model_node.scale if model_node != null else Vector3.ONE
	_init_audio_streams()
	_init_core_material()
	if fuse_light != null:
		fuse_light.visible = false
	if trigger_zone != null:
		trigger_zone.body_entered.connect(_on_trigger_body_entered)


func _init_audio_streams() -> void:
	_beep_stream = _make_beep_wav(860.0, 0.065)
	_boom_stream = _make_explosion_wav(0.68)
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
		var wave := sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 1.9 * t) * 0.28
		pcm.encode_s16(i * 2, clampi(int(wave * env * 22000.0), -32767, 32767))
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
	rng.seed = 6173
	for i in range(count):
		var t := float(i) / float(rate)
		var decay := exp(-t * 5.2)
		var sub := sin(TAU * lerpf(125.0, 32.0, minf(1.0, t * 2.5)) * t)
		var noise := rng.randf_range(-1.0, 1.0)
		var mix := (sub * 0.56 + noise * 0.65) * decay
		pcm.encode_s16(i * 2, clampi(int(clampf(mix, -1.0, 1.0) * 30000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _init_core_material() -> void:
	var mesh_node := _find_first_mesh(model_node)
	if mesh_node == null or mesh_node.mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.42, 0.08)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.36, 0.06)
	mat.emission_energy_multiplier = 1.6
	_core_mat = mat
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


func _is_trigger_target(body: Node) -> bool:
	if body == null:
		return false
	if body.is_in_group("rovers"):
		return body.get("rover_exploded") != true
	if body.is_in_group("radar_astronauts") or body.is_in_group("players"):
		return body.get("is_dead") != true
	return false


func _on_trigger_body_entered(body: Node) -> void:
	if is_armed or _detonated:
		return
	if not _is_trigger_target(body):
		return
	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if not is_auth:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_arm_pod.rpc()
	else:
		arm_pod()


@rpc("authority", "call_local", "reliable")
func _rpc_arm_pod() -> void:
	arm_pod()


func arm_pod() -> void:
	if is_armed or _detonated:
		return
	is_armed = true
	fuse_remaining = FUSE_DURATION
	_beep_timer = 0.01


func _process(delta: float) -> void:
	if not is_armed or _detonated:
		return
	fuse_remaining = maxf(0.0, fuse_remaining - delta)
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_trigger_beep_pulse()
		if fuse_remaining > 1.5:
			_beep_timer = 0.42
		elif fuse_remaining > 0.7:
			_beep_timer = 0.22
		else:
			_beep_timer = 0.095

	_beep_flash = maxf(0.0, _beep_flash - delta * 8.5)
	if fuse_light != null:
		fuse_light.visible = _beep_flash > 0.05
		fuse_light.light_energy = _beep_flash * 5.0
	if _core_mat != null:
		var pulse_col := Color(1.0, 0.22, 0.06) if _beep_flash > 0.05 else Color(0.55, 0.14, 0.05)
		_core_mat.albedo_color = pulse_col
		_core_mat.emission = pulse_col
		_core_mat.emission_energy_multiplier = 1.2 + _beep_flash * 6.0
	if model_node != null:
		var swell := 1.0 + _beep_flash * 0.12 + (1.0 - clampf(fuse_remaining / FUSE_DURATION, 0.0, 1.0)) * 0.12
		model_node.scale = _base_scale * swell

	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if is_auth and fuse_remaining <= 0.0:
		detonate()


func _trigger_beep_pulse() -> void:
	_beep_flash = 1.0
	if beep_audio != null and is_inside_tree():
		beep_audio.pitch_scale = 1.48 if fuse_remaining <= 0.7 else (1.20 if fuse_remaining <= 1.5 else 0.96)
		beep_audio.play()


func detonate() -> void:
	if _detonated:
		return
	_detonated = true
	var blast_pos := global_position + Vector3.UP * 0.55

	# 1. Damage & knock back nearby players
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("radar_astronauts"):
			if not (node is CharacterBody3D) or not node.has_method("take_damage"):
				continue
			if bool(node.get("is_dead")):
				continue
			var p := node as CharacterBody3D
			var dist := p.global_position.distance_to(blast_pos)
			if dist <= BLAST_RADIUS:
				var factor := clampf(1.0 - (dist / BLAST_RADIUS), 0.0, 1.0)
				var dmg := lerpf(MIN_PLAYER_DAMAGE, MAX_PLAYER_DAMAGE, pow(factor, 1.15))
				var push_dir := p.global_position - blast_pos
				push_dir.y = 0.0
				push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
				var knock_vec := push_dir * (8.5 * factor) + Vector3.UP * (4.2 * factor)
				if multiplayer != null and multiplayer.has_multiplayer_peer() and p.has_method("_rpc_apply_blast_hit"):
					p._rpc_apply_blast_hit.rpc_id(p.get_multiplayer_authority(), dmg, knock_vec)
				elif p.has_method("apply_blast_hit"):
					p.apply_blast_hit(dmg, knock_vec)
				else:
					p.take_damage(dmg)
					p.velocity += knock_vec

		# 2. Damage nearby rovers
		for rv in get_tree().get_nodes_in_group("rovers"):
			if not (rv is Node3D) or not rv.has_method("take_rover_damage"):
				continue
			if bool(rv.get("rover_exploded")):
				continue
			var rv_node := rv as Node3D
			var r_dist := rv_node.global_position.distance_to(blast_pos)
			if r_dist <= BLAST_RADIUS + 1.2:
				var r_factor := clampf(1.0 - (r_dist / (BLAST_RADIUS + 1.2)), 0.0, 1.0)
				var r_dmg := lerpf(MIN_ROVER_DAMAGE, MAX_ROVER_DAMAGE, pow(r_factor, 0.9))
				rv_node.take_rover_damage(r_dmg)

	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_spawn_explosion_fx.rpc(blast_pos)
	else:
		_spawn_explosion_fx(blast_pos)

	if trigger_zone != null:
		trigger_zone.monitoring = false
	queue_free()


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_explosion_fx(pos: Vector3) -> void:
	_spawn_explosion_fx(pos)


func _spawn_explosion_fx(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var parent_node := get_parent() if get_parent() != null else get_tree().current_scene
	if parent_node == null:
		return
	var fx_root := Node3D.new()
	fx_root.name = "FloraBombBlastFX"
	fx_root.position = pos
	parent_node.add_child(fx_root)

	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.45, 0.12)
	flash.light_energy = 9.0
	flash.omni_range = 14.0
	fx_root.add_child(flash)

	var burst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.65
	sphere.height = 1.30
	sphere.radial_segments = 12
	sphere.rings = 6
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.46, 0.12, 0.88)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.36, 0.08)
	smat.emission_energy_multiplier = 4.6
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = smat
	burst.mesh = sphere
	fx_root.add_child(burst)

	var boom := AudioStreamPlayer3D.new()
	boom.stream = _boom_stream
	boom.max_distance = 58.0
	boom.volume_db = 2.5
	fx_root.add_child(boom)
	boom.play()

	var tw := fx_root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(burst, "scale", Vector3(4.6, 3.4, 4.6), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(smat, "albedo_color:a", 0.0, 0.40)
	tw.tween_property(flash, "light_energy", 0.0, 0.44)
	tw.chain().tween_interval(0.35)
	tw.tween_callback(fx_root.queue_free)
