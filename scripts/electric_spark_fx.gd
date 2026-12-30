extends Node3D

## Reusable short-circuit electric arc, spark particle, flickering light, and
## contact electrocution helper shared across handheld tools and world pickups.

const ZAP_INTERVAL: float = 0.048
const AUDIO_INTERVAL: float = 0.24
const CONTACT_SHOCK_RADIUS: float = 1.15
const SHORT_CIRCUIT_DURATION: float = 3.0
const WORLD_SHOCK_DPS: float = 9.0


static func step_world_hazard(item: Node3D, water_zone_count: int, is_broken: bool, shock_remaining: float, delta: float, is_server: bool) -> Dictionary:
	var brk := is_broken
	var shock := shock_remaining
	var started := false
	if is_server:
		if (not brk) and shock <= 0.0 and (water_zone_count > 0 or is_in_pond_bounds(item)):
			shock = SHORT_CIRCUIT_DURATION
			started = true
		if (not brk) and shock > 0.0:
			shock_nearby_players(item, WORLD_SHOCK_DPS, delta)
			shock = maxf(0.0, shock - delta)
			if shock <= 0.0:
				shock = 0.0
				brk = true
	return {"is_broken": brk, "shock_remaining": shock, "started": started}


static func ensure_fx(parent: Node3D, local_offset: Vector3 = Vector3.ZERO, fx_scale: float = 1.0) -> Node3D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null("ElectricSparkFX") as Node3D
	if existing != null:
		return existing

	var root := Node3D.new()
	root.name = "ElectricSparkFX"
	root.position = local_offset
	root.scale = Vector3.ONE * fx_scale
	root.visible = false

	var light := OmniLight3D.new()
	light.name = "SparkLight"
	light.light_color = Color(0.40, 0.88, 1.0)
	light.light_energy = 0.0
	light.omni_range = 3.2
	light.shadow_enabled = false
	root.add_child(light)

	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.albedo_color = Color(0.75, 0.96, 1.0)
	arc_mat.emission_enabled = true
	arc_mat.emission = Color(0.35, 0.88, 1.0)
	arc_mat.emission_energy_multiplier = 4.2
	arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for i in range(4):
		var seg := MeshInstance3D.new()
		seg.name = "Arc_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.012, 0.012, 0.14)
		seg.mesh = box
		seg.material_override = arc_mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(seg)

	var sparks := CPUParticles3D.new()
	sparks.name = "SparkParticles"
	sparks.emitting = false
	sparks.amount = 22
	sparks.lifetime = 0.34
	sparks.one_shot = false
	sparks.explosiveness = 0.2
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.06
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 0.85
	sparks.initial_velocity_max = 2.4
	sparks.gravity = Vector3(0.0, -4.5, 0.0)
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(0.014, 0.014, 0.014)
	sparks.mesh = pmesh
	sparks.color = Color(0.55, 0.94, 1.0, 1.0)
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.albedo_color = Color(0.75, 0.96, 1.0)
	p_mat.emission_enabled = true
	p_mat.emission = Color(0.40, 0.90, 1.0)
	p_mat.emission_energy_multiplier = 3.5
	sparks.material_override = p_mat
	root.add_child(sparks)

	var zap_audio := AudioStreamPlayer3D.new()
	zap_audio.name = "ZapAudio"
	zap_audio.max_distance = 18.0
	zap_audio.volume_db = -3.0
	zap_audio.stream = _build_zap_stream()
	root.add_child(zap_audio)

	root.set_meta("_zap_t", 0.0)
	root.set_meta("_aud_t", 0.0)
	parent.add_child(root)
	return root


static func update_fx(fx: Node3D, active: bool, delta: float) -> void:
	if fx == null:
		return
	var light := fx.get_node_or_null("SparkLight") as OmniLight3D
	var sparks := fx.get_node_or_null("SparkParticles") as CPUParticles3D
	var aud := fx.get_node_or_null("ZapAudio") as AudioStreamPlayer3D
	if not active:
		fx.visible = false
		if light != null:
			light.light_energy = 0.0
		if sparks != null:
			sparks.emitting = false
		return

	fx.visible = true
	if sparks != null and not sparks.emitting:
		sparks.emitting = true

	var zap_t := float(fx.get_meta("_zap_t", 0.0)) - delta
	if zap_t <= 0.0:
		zap_t = ZAP_INTERVAL
		if light != null:
			light.light_energy = randf_range(1.8, 5.4)
		for i in range(4):
			var arc := fx.get_node_or_null("Arc_%d" % i) as MeshInstance3D
			if arc != null:
				arc.visible = randf() < 0.85
				arc.position = Vector3(randf_range(-0.07, 0.07), randf_range(-0.06, 0.06), randf_range(-0.07, 0.07))
				arc.rotation = Vector3(randf_range(-PI, PI), randf_range(-PI, PI), randf_range(-PI, PI))
				arc.scale = Vector3(randf_range(0.6, 1.3), randf_range(0.6, 1.3), randf_range(0.7, 1.6))
	fx.set_meta("_zap_t", zap_t)

	var aud_t := float(fx.get_meta("_aud_t", 0.0)) - delta
	if aud_t <= 0.0:
		aud_t = randf_range(AUDIO_INTERVAL * 0.75, AUDIO_INTERVAL * 1.25)
		if aud != null and fx.is_inside_tree():
			aud.pitch_scale = randf_range(0.85, 1.30)
			aud.play()
	fx.set_meta("_aud_t", aud_t)


static func is_in_pond_bounds(node: Node3D) -> bool:
	if node == null or not node.is_inside_tree():
		return false
	var tree := node.get_tree()
	if tree == null:
		return false
	var ws := tree.get_first_node_in_group("world_sector")
	if ws == null:
		return false
	var ponds_var: Variant = ws.get("ponds")
	if not (ponds_var is Array):
		return false
	var pos := node.global_position
	for entry in (ponds_var as Array):
		if not (entry is Dictionary):
			continue
		var p: Dictionary = entry
		var center: Vector2 = p.get("pos", Vector2.ZERO)
		var rad: float = float(p.get("radius", 0.0)) * 0.84
		var water_y: float = float(p.get("water_y", -0.5))
		if Vector2(pos.x, pos.z).distance_to(center) <= rad and pos.y <= water_y + 0.55 and pos.y >= water_y - 2.6:
			return true
	return false


static func shock_nearby_players(world_item: Node3D, shock_dps: float, delta: float, radius: float = CONTACT_SHOCK_RADIUS) -> void:
	if world_item == null or not world_item.is_inside_tree():
		return
	var tree := world_item.get_tree()
	if tree == null:
		return
	for p in tree.get_nodes_in_group("players"):
		if not (p is Node3D) or bool(p.get("is_dead")):
			continue
		var player_node := p as Node3D
		var feet_dist := player_node.global_position.distance_to(world_item.global_position)
		var chest_dist := (player_node.global_position + Vector3(0.0, 0.85, 0.0)).distance_to(world_item.global_position)
		if minf(feet_dist, chest_dist) <= radius:
			var p_mp: MultiplayerAPI = p.multiplayer
			if p_mp != null and p_mp.has_multiplayer_peer() and not p.is_multiplayer_authority():
				continue
			if p.has_method("apply_electric_shock_damage"):
				p.call("apply_electric_shock_damage", shock_dps * delta)
			elif p.has_method("take_damage"):
				p.call("take_damage", shock_dps * delta)


static func _build_zap_stream() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.22
	var count := int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6731
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 7.5)
		var buzz := sin(TAU * 120.0 * t) * 0.28 + sin(TAU * 460.0 * t) * 0.22
		var crackle := (rng.randf_range(-1.0, 1.0) if rng.randf() < 0.42 else 0.0) * 0.72
		var sample := clampf((buzz + crackle) * env, -1.0, 1.0)
		pcm.encode_s16(i * 2, clampi(int(sample * 28000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
