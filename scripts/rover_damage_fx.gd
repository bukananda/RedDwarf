extends Node3D

## Visual-only effects. Damage, burn timer and explosion authority live in rover_vehicle.gd.
var smoke: GPUParticles3D
var flames: GPUParticles3D
var embers: GPUParticles3D
var fire_light: OmniLight3D
var _phase: float = 0.0
var _burning: bool = false


func _ready() -> void:
	smoke = _make_plume("EngineSmoke", 72, 3.8, Vector2(0.65, 0.65), false)
	smoke.position = Vector3(-0.28, 0.83, -0.94)
	var smoke_pm := smoke.process_material as ParticleProcessMaterial
	smoke_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	smoke_pm.emission_box_extents = Vector3(0.18, 0.10, 0.20)
	smoke_pm.direction = Vector3(-0.10, 1.0, 0.10).normalized()
	smoke_pm.initial_velocity_min = 0.75
	smoke_pm.initial_velocity_max = 1.45
	smoke_pm.gravity = Vector3(0.15, 0.35, 0.08)
	smoke_pm.scale_min = 0.70
	smoke_pm.scale_max = 1.35
	smoke_pm.scale_curve = _scale_texture([Vector2(0.0, 0.45), Vector2(0.35, 1.2), Vector2(1.0, 2.6)])
	smoke_pm.color_ramp = _ramp([0.0, 0.16, 0.55, 1.0], [Color(0.18, 0.17, 0.16, 0.0), Color(0.23, 0.22, 0.22, 0.70), Color(0.14, 0.13, 0.13, 0.48), Color(0.16, 0.15, 0.15, 0.0)])
	smoke.amount_ratio = 0.65
	add_child(smoke)

	flames = _make_plume("EngineFlames", 84, 0.95, Vector2(0.62, 0.84), true)
	flames.position = Vector3(0.0, 0.71, -0.95)
	var flame_pm := flames.process_material as ParticleProcessMaterial
	flame_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flame_pm.emission_box_extents = Vector3(0.37, 0.05, 0.24)
	flame_pm.initial_velocity_min = 0.75
	flame_pm.initial_velocity_max = 2.1
	flame_pm.gravity = Vector3(0, 1.0, 0)
	flame_pm.scale_min = 0.65
	flame_pm.scale_max = 1.15
	flame_pm.scale_curve = _scale_texture([Vector2(0.0, 0.8), Vector2(0.32, 1.1), Vector2(1.0, 0.1)])
	flame_pm.color_ramp = _ramp([0.0, 0.16, 0.55, 1.0], [Color(1.0, 0.93, 0.43, 0.95), Color(1.0, 0.60, 0.08, 0.95), Color(1.0, 0.15, 0.02, 0.78), Color(0.55, 0.025, 0.0, 0.0)])
	add_child(flames)

	embers = _make_plume("FireEmbers", 22, 1.4, Vector2(0.06, 0.06), true)
	embers.position = flames.position
	var ember_pm := embers.process_material as ParticleProcessMaterial
	ember_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ember_pm.emission_box_extents = Vector3(0.25, 0.06, 0.18)
	ember_pm.spread = 45.0
	ember_pm.initial_velocity_min = 1.6
	ember_pm.initial_velocity_max = 3.6
	ember_pm.gravity = Vector3(0, -1.0, 0)
	ember_pm.color_ramp = _ramp([0.0, 0.7, 1.0], [Color(1, 0.8, 0.22, 1), Color(1, 0.20, 0.03, 0.8), Color(0.5, 0.04, 0, 0)])
	add_child(embers)

	fire_light = OmniLight3D.new()
	fire_light.name = "FireLight"
	fire_light.position = Vector3(0, 0.95, -0.88)
	fire_light.light_color = Color(1.0, 0.37, 0.08)
	fire_light.light_energy = 2.0
	fire_light.omni_range = 6.5
	fire_light.visible = false
	add_child(fire_light)


func set_damage_state(health: float, burning: bool, wreck_smoke: bool) -> void:
	_burning = burning
	var smoking := (health > 0.0 and health < 20.0) or burning or wreck_smoke
	var smoke_ratio := 1.0 if burning else (0.35 if wreck_smoke else 0.65)
	if not is_equal_approx(smoke.amount_ratio, smoke_ratio):
		smoke.amount_ratio = smoke_ratio
	if smoke.emitting != smoking:
		smoke.emitting = smoking
	if flames.emitting != burning:
		flames.emitting = burning
	if embers.emitting != burning:
		embers.emitting = burning
	fire_light.visible = burning


func _process(delta: float) -> void:
	if not _burning:
		return
	_phase += delta
	fire_light.light_energy = 2.1 + 0.55 * sin(_phase * 17.3) + 0.38 * sin(_phase * 7.7)


static func _ramp(offsets: Array, colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


static func _scale_texture(points: Array) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 4.0
	for point in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


static func _sprite_material(additive: bool) -> StandardMaterial3D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.28, 0.65, 1.0])
	gradient.colors = PackedColorArray([Color(1,1,1,1), Color(1,1,1,0.86), Color(1,1,1,0.25), Color(1,1,1,0)])
	var radial := GradientTexture2D.new()
	radial.gradient = gradient
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.5)
	radial.fill_to = Vector2(0.5, 0.0)
	radial.width = 64
	radial.height = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = radial
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	return mat


static func _make_plume(node_name: String, count: int, life: float, sprite_size: Vector2, additive: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = count
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-12, -5, -12), Vector3(24, 24, 24))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 23.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -30.0
	pm.angular_velocity_max = 30.0
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = sprite_size
	quad.material = _sprite_material(additive)
	p.draw_pass_1 = quad
	return p


static func spawn_explosion(parent: Node, world_pos: Vector3) -> Node3D:
	var fx := Node3D.new()
	fx.name = "RoverExplosionFX"
	parent.add_child(fx)
	fx.global_position = world_pos

	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.55, 0.14)
	flash.light_energy = 13.0
	flash.omni_range = 21.0
	fx.add_child(flash)

	# Burst of hot gases, followed by a larger, darker smoke plume.
	var fireball := _make_plume("ExplosionFireball", 54, 1.15, Vector2(1.4, 1.4), true)
	fireball.one_shot = true
	fireball.explosiveness = 1.0
	var fp := fireball.process_material as ParticleProcessMaterial
	fp.spread = 180.0
	fp.initial_velocity_min = 2.2
	fp.initial_velocity_max = 6.0
	fp.gravity = Vector3(0, 2.4, 0)
	fp.scale_min = 0.7
	fp.scale_max = 1.4
	fp.color_ramp = _ramp([0.0,0.16,0.56,1.0], [Color(1,0.98,0.68,1),Color(1,0.52,0.08,0.96),Color(0.85,0.11,0.015,0.65),Color(0.4,0.03,0,0)])
	fp.scale_curve = _scale_texture([Vector2(0,0.45),Vector2(0.18,1.4),Vector2(1,1.85)])
	fx.add_child(fireball)
	fireball.emitting = true

	var cloud := _make_plume("BlastSmoke", 42, 3.4, Vector2(1.8,1.8), false)
	cloud.one_shot = true
	cloud.explosiveness = 0.93
	var cp := cloud.process_material as ParticleProcessMaterial
	cp.spread = 100.0
	cp.initial_velocity_min = 1.5
	cp.initial_velocity_max = 4.1
	cp.gravity = Vector3(0,0.75,0)
	cp.scale_curve = _scale_texture([Vector2(0,0.35),Vector2(0.3,1.35),Vector2(1,2.4)])
	cp.color_ramp = _ramp([0.0,0.15,0.6,1.0], [Color(0.22,0.19,0.16,0.0),Color(0.14,0.13,0.12,0.72),Color(0.21,0.20,0.19,0.44),Color(0.23,0.22,0.21,0.0)])
	fx.add_child(cloud)
	cloud.emitting = true

	var debris := GPUParticles3D.new()
	debris.name = "BlastDebris"
	debris.amount = 26
	debris.lifetime = 2.2
	debris.one_shot = true
	debris.explosiveness = 1.0
	debris.local_coords = false
	debris.emitting = false
	debris.visibility_aabb = AABB(Vector3(-18,-10,-18),Vector3(36,30,36))
	var dp := ParticleProcessMaterial.new()
	dp.direction = Vector3.UP
	dp.spread = 87.0
	dp.gravity = Vector3(0,-9.8,0)
	dp.initial_velocity_min = 2.5
	dp.initial_velocity_max = 6.5
	dp.angular_velocity_min = -280
	dp.angular_velocity_max = 280
	dp.scale_min = 0.45
	dp.scale_max = 1.6
	debris.process_material = dp
	var chunk := BoxMesh.new()
	chunk.size = Vector3(0.08, 0.045, 0.14)
	var chunk_mat := StandardMaterial3D.new()
	chunk_mat.albedo_color = Color(0.16, 0.10, 0.06)
	chunk_mat.metallic = 0.6
	chunk.material = chunk_mat
	debris.draw_pass_1 = chunk
	fx.add_child(debris)
	debris.emitting = true

	var boom := AudioStreamPlayer3D.new()
	boom.stream = _make_boom()
	boom.max_distance = 90.0
	boom.volume_db = 3.0
	fx.add_child(boom)
	boom.play()
	var tw := fx.create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.7)
	tw.tween_callback(fx.queue_free)
	return fx


static func _make_boom() -> AudioStreamWAV:
	var rate := 22050
	var duration := 1.15
	var count := int(rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19421
	var low_noise := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var noise := rng.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, noise, 0.12)
		var attack := minf(1.0, t / 0.004)
		var body := sin(TAU * (72.0 * t - 18.0 * t * t)) * 0.48 + low_noise * 1.2
		var transient := noise * exp(-t * 22.0) * 0.44
		var sample := (body * exp(-t * 4.3) + transient) * attack
		pcm.encode_s16(i * 2, clampi(int(sample * 30000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
