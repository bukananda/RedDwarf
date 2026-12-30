extends Node3D

## Two-state Spora Getar alien flora:
## - Normal state: closed amber-veined spore sacs guarded by chitin thorns.
## - Released state: ruptured sacs & splayed thorns triggered on fast impact
##   (e.g. Rover ramming at speed), erupting a toxic spore cloud that inflicts
##   nausea and reduces player health.

const ROVER_RAM_MIN_SPEED: float = 5.0
const PLAYER_RAM_MIN_SPEED: float = 6.8
const SPORE_CLOUD_DURATION: float = 14.0
const SPORE_CLOUD_RADIUS: float = 6.2
const SPORE_INITIAL_DAMAGE: float = 7.5
const SPORE_CLOUD_DPS: float = 4.5
const SPORE_NAUSEA_LEVEL: float = 0.72

@export_range(1, 2) var variant: int = 1

var is_releasing_spores: bool = false
var spore_timer: float = 0.0
var _burst_shocked_ids: Dictionary = {}
var _mist_phase: float = 0.0

@onready var normal_model: Node3D = $NormalModel
@onready var released_model: Node3D = $ReleasedModel
@onready var impact_sensor: Area3D = $ImpactSensor
@onready var spore_cloud_particles: GPUParticles3D = $SporeCloudParticles
@onready var spore_eject_particles: GPUParticles3D = $SporeEjectParticles
@onready var spore_light: OmniLight3D = $SporeMistLight
@onready var rupture_audio: AudioStreamPlayer3D = $RuptureAudio


func _ready() -> void:
	add_to_group("flora_spora_getar")
	_tag_descendant_bodies(normal_model)
	_apply_visual_state(false)
	_init_particle_resources()
	_init_audio()
	if impact_sensor != null:
		impact_sensor.body_entered.connect(_on_sensor_body_entered)


func _tag_descendant_bodies(root: Node) -> void:
	if root == null:
		return
	if root is CollisionObject3D:
		root.add_to_group("flora_spora_collider")
		root.set_meta("flora_spora_root", self)
	for child in root.get_children():
		_tag_descendant_bodies(child)


func _set_model_collision_enabled(root: Node, enabled: bool) -> void:
	if root == null:
		return
	if root is CollisionObject3D:
		var co := root as CollisionObject3D
		co.collision_layer = 1 if enabled else 0
	elif root is CollisionShape3D:
		(root as CollisionShape3D).set_deferred("disabled", not enabled)
	for child in root.get_children():
		_set_model_collision_enabled(child, enabled)


func _apply_visual_state(released: bool) -> void:
	if normal_model != null:
		normal_model.visible = not released
		_set_model_collision_enabled(normal_model, not released)
	if released_model != null:
		released_model.visible = released
	if spore_light != null:
		spore_light.visible = released and spore_timer > 0.0
	if spore_cloud_particles != null:
		spore_cloud_particles.emitting = released and spore_timer > 0.0


func _init_particle_resources() -> void:
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 0.24
	sphere_mesh.height = 0.44
	sphere_mesh.radial_segments = 8
	sphere_mesh.rings = 4

	var puff_mat := StandardMaterial3D.new()
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	puff_mat.no_depth_test = false
	sphere_mesh.material = puff_mat

	var cloud_grad := Gradient.new()
	cloud_grad.set_color(0, Color(0.95, 0.56, 0.14, 0.0))
	cloud_grad.add_point(0.14, Color(0.94, 0.62, 0.16, 0.62))
	cloud_grad.add_point(0.55, Color(0.68, 0.78, 0.18, 0.44))
	cloud_grad.set_color(cloud_grad.get_point_count() - 1, Color(0.45, 0.55, 0.15, 0.0))
	var cloud_col_ramp := GradientTexture1D.new()
	cloud_col_ramp.gradient = cloud_grad

	var cloud_scale := Curve.new()
	cloud_scale.add_point(Vector2(0.0, 0.45))
	cloud_scale.add_point(Vector2(0.35, 1.45))
	cloud_scale.add_point(Vector2(1.0, 2.25))
	var cloud_scale_tex := CurveTexture.new()
	cloud_scale_tex.curve = cloud_scale

	if spore_cloud_particles != null:
		spore_cloud_particles.draw_pass_1 = sphere_mesh
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.75
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 82.0
		pm.initial_velocity_min = 0.9
		pm.initial_velocity_max = 2.6
		pm.gravity = Vector3(0.0, 0.38, 0.0)
		pm.damping_min = 0.75
		pm.damping_max = 1.4
		pm.scale_min = 0.75
		pm.scale_max = 1.35
		pm.scale_curve = cloud_scale_tex
		pm.color_ramp = cloud_col_ramp
		spore_cloud_particles.process_material = pm

	if spore_eject_particles != null:
		var grain_mesh := SphereMesh.new()
		grain_mesh.radius = 0.12
		grain_mesh.height = 0.24
		grain_mesh.radial_segments = 6
		grain_mesh.rings = 3
		grain_mesh.material = puff_mat
		spore_eject_particles.draw_pass_1 = grain_mesh

		var em := ParticleProcessMaterial.new()
		em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		em.emission_sphere_radius = 0.45
		em.direction = Vector3(0.0, 1.0, 0.0)
		em.spread = 68.0
		em.initial_velocity_min = 2.8
		em.initial_velocity_max = 6.2
		em.gravity = Vector3(0.0, -2.4, 0.0)
		em.damping_min = 1.2
		em.damping_max = 2.2
		em.color_ramp = cloud_col_ramp
		spore_eject_particles.process_material = em


func _init_audio() -> void:
	if rupture_audio == null:
		return
	var rate := 22050
	var dur := 0.95
	var count := int(rate * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4291
	for i in range(count):
		var t := float(i) / float(rate)
		var pop := sin(TAU * lerpf(165.0, 52.0, minf(1.0, t * 8.0)) * t) * exp(-t * 14.0) * 0.72
		var hiss_env := minf(1.0, t / 0.04) * exp(-maxf(0.0, t - 0.04) * 3.1)
		var hiss := rng.randf_range(-1.0, 1.0) * hiss_env * 0.48
		pcm.encode_s16(i * 2, clampi(int(clampf(pop + hiss, -1.0, 1.0) * 28000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	rupture_audio.stream = wav
	rupture_audio.max_distance = 32.0


func _get_body_horizontal_speed(body: Node) -> float:
	if body == null:
		return 0.0
	var horiz_speed := 0.0
	if body.is_in_group("rovers"):
		horiz_speed = absf(float(body.get("forward_speed")))
	if body is CharacterBody3D:
		var vel: Vector3 = (body as CharacterBody3D).velocity
		horiz_speed = maxf(horiz_speed, Vector2(vel.x, vel.z).length())
	return horiz_speed


func _is_fast_ram(body: Node) -> bool:
	if body == null or is_releasing_spores:
		return false
	if body.is_in_group("rovers"):
		if body.get("rover_exploded") == true:
			return false
		return _get_body_horizontal_speed(body) >= ROVER_RAM_MIN_SPEED
	if body.is_in_group("radar_astronauts") or body.is_in_group("players"):
		if body.get("is_dead") == true:
			return false
		return _get_body_horizontal_speed(body) >= PLAYER_RAM_MIN_SPEED
	return false


func _on_sensor_body_entered(body: Node) -> void:
	if is_releasing_spores:
		return
	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if not is_auth:
		return
	if _is_fast_ram(body):
		trigger_spore_burst(body)


func trigger_spore_burst(_rammer: Node = null) -> void:
	if is_releasing_spores:
		return
	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if not is_auth:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_activate_spore_state.rpc()
	else:
		_activate_spore_state()


@rpc("authority", "call_local", "reliable")
func _rpc_activate_spore_state() -> void:
	_activate_spore_state()


func _activate_spore_state() -> void:
	if is_releasing_spores:
		return
	is_releasing_spores = true
	spore_timer = SPORE_CLOUD_DURATION
	_burst_shocked_ids.clear()
	_apply_visual_state(true)
	if spore_eject_particles != null:
		spore_eject_particles.restart()
		spore_eject_particles.emitting = true
	if spore_cloud_particles != null:
		spore_cloud_particles.restart()
		spore_cloud_particles.emitting = true
	if rupture_audio != null and is_inside_tree():
		rupture_audio.play()


func _physics_process(delta: float) -> void:
	if not is_releasing_spores:
		# Catch fast bodies already overlapping ImpactSensor that accelerated inside it.
		var is_auth_idle := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
		if is_auth_idle and impact_sensor != null:
			for b in impact_sensor.get_overlapping_bodies():
				if _is_fast_ram(b):
					trigger_spore_burst(b)
					break
		return

	if spore_timer <= 0.0:
		return

	spore_timer = maxf(0.0, spore_timer - delta)
	_mist_phase += delta * 5.2
	var fade := clampf(spore_timer / 3.0, 0.0, 1.0)
	if spore_light != null:
		spore_light.visible = spore_timer > 0.0
		spore_light.light_energy = (1.65 + sin(_mist_phase) * 0.45) * fade
	if spore_cloud_particles != null and spore_timer <= 0.0:
		spore_cloud_particles.emitting = false

	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if not is_auth or not is_inside_tree():
		return

	var cloud_center := global_position + Vector3.UP * 0.85
	for node in get_tree().get_nodes_in_group("radar_astronauts"):
		if not (node is Node3D) or not node.has_method("apply_spore_nausea"):
			continue
		if node.get("is_dead") == true:
			continue
		var p_node := node as Node3D
		if p_node.global_position.distance_to(cloud_center) > SPORE_CLOUD_RADIUS:
			continue
		var pid := p_node.get_instance_id()
		var initial_hit := 0.0
		if not _burst_shocked_ids.has(pid):
			_burst_shocked_ids[pid] = true
			initial_hit = SPORE_INITIAL_DAMAGE
		var tick_dmg := initial_hit + SPORE_CLOUD_DPS * delta
		if multiplayer != null and multiplayer.has_multiplayer_peer() and p_node.has_method("_rpc_apply_spore_nausea"):
			p_node._rpc_apply_spore_nausea.rpc_id(p_node.get_multiplayer_authority(), SPORE_NAUSEA_LEVEL, tick_dmg)
		elif p_node.has_method("apply_spore_nausea"):
			p_node.apply_spore_nausea(SPORE_NAUSEA_LEVEL, tick_dmg)
