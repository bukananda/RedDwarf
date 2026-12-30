extends Node3D

## Planetary sky Red Dwarf supernova sequence triggered when exiting from the Lobby.
## Places the collapsing star above the horizon in LobbyCamera's sky view, drives
## flare beams, dual shockwave rings, radial debris, and coordinates with WorldSector01 atmosphere.

const PHASE_COLLAPSE_END: float = 1.05
const PHASE_WHITEOUT_START: float = 2.05
const PHASE_WHITEOUT_FULL: float = 3.25
const EXIT_TOTAL_DURATION: float = 3.75
const STAR_DISTANCE: float = 2250.0
const RED_DWARF_GLOW_SHADER := preload("res://assets/shaders/red_dwarf_glow.gdshader")

var _elapsed: float = 0.0
var _star_pos: Vector3 = Vector3.ZERO
var _cam_base_xf: Transform3D = Transform3D.IDENTITY
var _blast_triggered: bool = false
var _current_hour: float = 6.0

var _star_core: MeshInstance3D = null
var _star_halo: MeshInstance3D = null
var _blast_sphere: MeshInstance3D = null
var _shock_ring: MeshInstance3D = null
var _inner_ring: MeshInstance3D = null
var _flare_root: Node3D = null
var _flare_beams: Array[MeshInstance3D] = []
var _flare_mats: Array[ShaderMaterial] = []
var _inner_ring_mat: ShaderMaterial = null
var _debris_mm: MultiMeshInstance3D = null
var _debris_dirs: Array[Vector3] = []
var _debris_speeds: PackedFloat32Array = PackedFloat32Array()
var _debris_scales: PackedFloat32Array = PackedFloat32Array()
var _sfx_player: AudioStreamPlayer = null


func setup(lobby_cam: Camera3D, initial_hour: float = 6.0, world_sector: Node = null) -> void:
	if lobby_cam != null:
		_cam_base_xf = lobby_cam.global_transform
	else:
		_cam_base_xf = Transform3D(Basis.IDENTITY, Vector3(16.5, 5.2, 23.5))
	_build_meshes()
	reset_idle(initial_hour, world_sector)


func update_time_of_day(hour: float, world_sector: Node = null) -> void:
	_current_hour = clampf(hour, 0.0, 24.0)
	var sun_dir: Vector3
	if world_sector != null and world_sector.has_method("get_sun_direction"):
		sun_dir = world_sector.call("get_sun_direction", _current_hour)
	else:
		var day_t := clampf((_current_hour - 6.0) / 12.5, 0.0, 1.0)
		var sun_x := lerpf(165.0, -165.0, day_t)
		var sun_y := maxf(12.0, sin(day_t * PI) * 165.0 + 12.0)
		var sun_z := lerpf(-60.0, -140.0, 0.5 + 0.5 * cos(day_t * PI))
		sun_dir = Vector3(sun_x, sun_y, sun_z).normalized()
	_star_pos = sun_dir * STAR_DISTANCE
	position = _star_pos


func begin_exit(world_sector: Node = null) -> void:
	reset_idle(_current_hour, world_sector)
	_play_audio_cue(false)


func reset_idle(hour: float = -1.0, world_sector: Node = null) -> void:
	_elapsed = 0.0
	_blast_triggered = false
	if hour >= 0.0:
		update_time_of_day(hour, world_sector)
	else:
		update_time_of_day(_current_hour, world_sector)
	if _star_core != null:
		_star_core.visible = true
		_star_core.scale = Vector3.ONE
		var cmat := _star_core.material_override as ShaderMaterial
		if cmat != null:
			cmat.set_shader_parameter("core_color", Color(1.0, 0.72, 0.42, 1.0))
			cmat.set_shader_parameter("outer_color", Color(0.95, 0.16, 0.04, 1.0))
			cmat.set_shader_parameter("intensity", 3.2)
	if _star_halo != null:
		_star_halo.visible = true
		_star_halo.scale = Vector3.ONE
		var hmat := _star_halo.material_override as ShaderMaterial
		if hmat != null:
			hmat.set_shader_parameter("core_color", Color(1.0, 0.26, 0.06, 1.0))
			hmat.set_shader_parameter("outer_color", Color(0.75, 0.02, 0.01, 1.0))
			hmat.set_shader_parameter("intensity", 1.75)
	if _blast_sphere != null:
		_blast_sphere.visible = false
	if _shock_ring != null:
		_shock_ring.visible = false
	if _inner_ring != null:
		_inner_ring.visible = false
	if _flare_root != null:
		_flare_root.visible = false
	if _debris_mm != null:
		_debris_mm.visible = false


func step_idle(t: float) -> void:
	var day_apex := 0.0
	var night_dim := 0.0
	if _current_hour >= 5.5 and _current_hour <= 18.5:
		var day_arc := clampf((_current_hour - 6.0) / 12.5, 0.0, 1.0)
		day_apex = sin(day_arc * PI)
	elif _current_hour < 5.5:
		night_dim = clampf((5.5 - _current_hour) / 3.5, 0.0, 1.0)
	else:
		night_dim = clampf((_current_hour - 18.5) / 3.5, 0.0, 1.0)
	if _star_core != null:
		var base_int := lerpf(3.2, 3.85, day_apex)
		base_int = lerpf(base_int, 2.35, night_dim)
		var shimmer := base_int + 0.18 * sin(t * 2.2)
		var cmat := _star_core.material_override as ShaderMaterial
		if cmat != null:
			cmat.set_shader_parameter("core_color", Color(1.0, 0.72, 0.42).lerp(Color(1.0, 0.86, 0.62), day_apex * 0.65).lerp(Color(0.95, 0.46, 0.24), night_dim * 0.5))
			cmat.set_shader_parameter("intensity", shimmer)
	if _star_halo != null:
		var hscale := lerpf(1.0, 1.12, day_apex) * lerpf(1.0, 0.78, night_dim) * (1.0 + 0.03 * sin(t * 1.7))
		_star_halo.scale = Vector3.ONE * hscale
		var hmat := _star_halo.material_override as ShaderMaterial
		if hmat != null:
			hmat.set_shader_parameter("intensity", lerpf(1.75, 1.05, night_dim))


func _build_meshes() -> void:
	var glow_shader := RED_DWARF_GLOW_SHADER

	_star_core = MeshInstance3D.new()
	_star_core.name = "SkyStarCore"
	var core_sphere := SphereMesh.new()
	core_sphere.radius = 46.0
	core_sphere.height = 92.0
	core_sphere.radial_segments = 32
	core_sphere.rings = 16
	_star_core.mesh = core_sphere
	if glow_shader != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = glow_shader
		cmat.set_shader_parameter("core_color", Color(1.0, 0.72, 0.42, 1.0))
		cmat.set_shader_parameter("outer_color", Color(0.95, 0.16, 0.04, 1.0))
		cmat.set_shader_parameter("falloff_power", 1.8)
		cmat.set_shader_parameter("intensity", 3.2)
		_star_core.material_override = cmat
	add_child(_star_core)

	_star_halo = MeshInstance3D.new()
	_star_halo.name = "SkyStarHalo"
	var halo_sphere := SphereMesh.new()
	halo_sphere.radius = 195.0
	halo_sphere.height = 390.0
	halo_sphere.radial_segments = 32
	halo_sphere.rings = 16
	_star_halo.mesh = halo_sphere
	if glow_shader != null:
		var hmat := ShaderMaterial.new()
		hmat.shader = glow_shader
		hmat.set_shader_parameter("core_color", Color(1.0, 0.26, 0.06, 1.0))
		hmat.set_shader_parameter("outer_color", Color(0.75, 0.02, 0.01, 1.0))
		hmat.set_shader_parameter("falloff_power", 3.4)
		hmat.set_shader_parameter("intensity", 1.8)
		_star_halo.material_override = hmat
	add_child(_star_halo)

	_blast_sphere = MeshInstance3D.new()
	_blast_sphere.name = "SkySupernovaBlast"
	_blast_sphere.visible = false
	var blast_mesh := SphereMesh.new()
	blast_mesh.radius = 140.0
	blast_mesh.height = 280.0
	blast_mesh.radial_segments = 36
	blast_mesh.rings = 18
	_blast_sphere.mesh = blast_mesh
	if glow_shader != null:
		var bmat := ShaderMaterial.new()
		bmat.shader = glow_shader
		bmat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
		bmat.set_shader_parameter("outer_color", Color(0.72, 0.92, 1.0, 1.0))
		bmat.set_shader_parameter("falloff_power", 2.2)
		bmat.set_shader_parameter("intensity", 8.5)
		_blast_sphere.material_override = bmat
	add_child(_blast_sphere)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 130.0
	ring_mesh.outer_radius = 156.0
	ring_mesh.rings = 56
	ring_mesh.ring_segments = 18

	_shock_ring = MeshInstance3D.new()
	_shock_ring.name = "SkyShockRing"
	_shock_ring.mesh = ring_mesh
	_shock_ring.visible = false
	if glow_shader != null:
		var rmat := ShaderMaterial.new()
		rmat.shader = glow_shader
		rmat.set_shader_parameter("core_color", Color(0.88, 0.96, 1.0, 1.0))
		rmat.set_shader_parameter("outer_color", Color(1.0, 0.50, 0.16, 1.0))
		rmat.set_shader_parameter("falloff_power", 1.6)
		rmat.set_shader_parameter("intensity", 5.8)
		_shock_ring.material_override = rmat
	add_child(_shock_ring)

	_inner_ring = MeshInstance3D.new()
	_inner_ring.name = "SkyInnerShockRing"
	_inner_ring.mesh = ring_mesh
	_inner_ring.visible = false
	if glow_shader != null:
		_inner_ring_mat = ShaderMaterial.new()
		_inner_ring_mat.shader = glow_shader
		_inner_ring_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.72, 1.0))
		_inner_ring_mat.set_shader_parameter("outer_color", Color(1.0, 0.34, 0.08, 1.0))
		_inner_ring_mat.set_shader_parameter("falloff_power", 2.0)
		_inner_ring_mat.set_shader_parameter("intensity", 4.2)
		_inner_ring.material_override = _inner_ring_mat
	add_child(_inner_ring)

	_flare_root = Node3D.new()
	_flare_root.name = "SkyFlareRays"
	_flare_root.visible = false
	add_child(_flare_root)
	var ray_mesh := SphereMesh.new()
	ray_mesh.radius = 1.0
	ray_mesh.height = 2.0
	ray_mesh.radial_segments = 16
	ray_mesh.rings = 8
	var ray_angles: Array[float] = [0.0, PI * 0.5, PI * 0.25, -PI * 0.25]
	for idx in ray_angles.size():
		var beam := MeshInstance3D.new()
		beam.mesh = ray_mesh
		beam.rotation.z = ray_angles[idx]
		if glow_shader != null:
			var fmat := ShaderMaterial.new()
			fmat.shader = glow_shader
			if idx <= 1:
				fmat.set_shader_parameter("core_color", Color(0.96, 0.99, 1.0, 1.0))
				fmat.set_shader_parameter("outer_color", Color(0.45, 0.84, 1.0, 1.0))
				fmat.set_shader_parameter("falloff_power", 2.8)
				fmat.set_shader_parameter("intensity", 5.2)
			else:
				fmat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.68, 1.0))
				fmat.set_shader_parameter("outer_color", Color(1.0, 0.44, 0.14, 1.0))
				fmat.set_shader_parameter("falloff_power", 3.2)
				fmat.set_shader_parameter("intensity", 3.6)
			beam.material_override = fmat
			_flare_mats.append(fmat)
		_flare_root.add_child(beam)
		_flare_beams.append(beam)

	var count := 160
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(5.4, 5.4, 38.0)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dmat.vertex_color_use_as_albedo = true
	dmat.disable_fog = true
	dmat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	streak_mesh.material = dmat
	mm.mesh = streak_mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 84219
	for i in count:
		var theta := rng.randf_range(0.0, TAU)
		var phi := acos(rng.randf_range(-0.92, 0.92))
		var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)).normalized()
		_debris_dirs.append(dir)
		_debris_speeds.append(rng.randf_range(520.0, 2350.0))
		_debris_scales.append(rng.randf_range(0.75, 2.0))
		var pick := rng.randf()
		var col: Color
		if pick < 0.40:
			col = Color(0.88, 0.96, 1.0, 1.0) * rng.randf_range(1.6, 2.4)
		elif pick < 0.75:
			col = Color(1.0, 0.72, 0.30, 1.0) * rng.randf_range(1.5, 2.2)
		else:
			col = Color(1.0, 0.34, 0.12, 1.0) * rng.randf_range(1.4, 2.0)
		mm.set_instance_color(i, col)
		mm.set_instance_transform(i, Transform3D.IDENTITY)

	_debris_mm = MultiMeshInstance3D.new()
	_debris_mm.name = "SkySupernovaDebris"
	_debris_mm.multimesh = mm
	_debris_mm.visible = false
	add_child(_debris_mm)


func step_fx(elapsed: float, lobby_cam: Camera3D, world_sector: Node, whiteout_rect: ColorRect) -> bool:
	_elapsed = elapsed
	var cam_pos := _cam_base_xf.origin
	var core_mat := _star_core.material_override as ShaderMaterial if _star_core != null else null
	var halo_mat := _star_halo.material_override as ShaderMaterial if _star_halo != null else null
	var blast_mat := _blast_sphere.material_override as ShaderMaterial if _blast_sphere != null else null
	var ring_mat := _shock_ring.material_override as ShaderMaterial if _shock_ring != null else null

	# Keep LobbyCamera completely stationary in place
	if lobby_cam != null:
		lobby_cam.global_transform = _cam_base_xf

	var collapse_u := clampf(_elapsed / PHASE_COLLAPSE_END, 0.0, 1.0)
	if _elapsed < PHASE_COLLAPSE_END:
		if world_sector != null:
			world_sector.set("exit_supernova_collapse", collapse_u)
			world_sector.set("exit_supernova_blast", 0.0)
			world_sector.set("exit_supernova_origin", _star_pos)
		var ce := pow(collapse_u, 1.7)
		var tremor := sin(collapse_u * collapse_u * 40.0) * 0.06 * (1.0 - collapse_u * 0.4)
		if _star_core != null:
			_star_core.scale = Vector3.ONE * maxf(lerpf(1.0, 0.28, ce) + tremor, 0.20)
			if core_mat != null:
				core_mat.set_shader_parameter("core_color", Color(1.0, 0.72, 0.42).lerp(Color(0.96, 0.99, 1.0), ce))
				core_mat.set_shader_parameter("outer_color", Color(0.95, 0.16, 0.04).lerp(Color(0.50, 0.84, 1.0), ce))
				core_mat.set_shader_parameter("intensity", lerpf(3.4, 10.5, ce))
		if _star_halo != null:
			_star_halo.scale = Vector3.ONE * maxf(lerpf(1.0, 0.34, ce), 0.26)
			if halo_mat != null:
				halo_mat.set_shader_parameter("core_color", Color(1.0, 0.26, 0.06).lerp(Color(0.75, 0.92, 1.0), ce))
				halo_mat.set_shader_parameter("intensity", lerpf(1.8, 3.6, ce))
		if _flare_root != null:
			if collapse_u > 0.58:
				var gl := clampf((collapse_u - 0.58) / 0.42, 0.0, 1.0)
				_flare_root.visible = true
				_flare_root.look_at(cam_pos, Vector3.UP)
				for idx in _flare_beams.size():
					var b := _flare_beams[idx]
					if idx == 0:
						b.scale = Vector3(gl * 580.0, 7.2, 7.2)
					elif idx == 1:
						b.scale = Vector3(gl * 360.0, 5.8, 5.8)
					else:
						b.scale = Vector3(0.1, 0.1, 0.1)
			else:
				_flare_root.visible = false
		if whiteout_rect != null:
			whiteout_rect.color = Color(0.98, 0.99, 1.0, 0.0)
		return false

	if not _blast_triggered:
		_blast_triggered = true
		_play_audio_cue(true)

	var dt_boom := _elapsed - PHASE_COLLAPSE_END
	var eu := clampf(dt_boom / (PHASE_WHITEOUT_FULL - PHASE_COLLAPSE_END), 0.0, 1.0)
	var surge := 1.0 - pow(1.0 - eu, 2.3)

	if world_sector != null:
		world_sector.set("exit_supernova_collapse", 0.0)
		world_sector.set("exit_supernova_blast", clampf(pow(eu * 1.15, 0.72), 0.0, 1.0))
		world_sector.set("exit_supernova_origin", _star_pos)

	if _star_core != null:
		_star_core.scale = Vector3.ONE * (0.28 + pow(eu, 1.85) * 14.0)
		if core_mat != null:
			core_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0))
			core_mat.set_shader_parameter("outer_color", Color(0.70, 0.90, 1.0).lerp(Color(1.0, 0.95, 0.85), eu))
			core_mat.set_shader_parameter("intensity", lerpf(14.0, 9.0, eu))

	if _star_halo != null:
		_star_halo.scale = Vector3.ONE * (0.4 + pow(eu, 1.45) * 9.5)
		if halo_mat != null:
			halo_mat.set_shader_parameter("core_color", Color(0.84, 0.94, 1.0).lerp(Color(1.0, 0.72, 0.42), eu))
			halo_mat.set_shader_parameter("intensity", lerpf(5.2, 2.8, eu))

	if _flare_root != null:
		_flare_root.visible = true
		_flare_root.look_at(cam_pos, Vector3.UP)
		var flare_len := clampf(pow(eu / 0.36, 0.45), 0.0, 1.35)
		var flare_w := lerpf(1.0, 3.8, smoothstep(0.2, 1.0, eu))
		for idx in _flare_beams.size():
			var b := _flare_beams[idx]
			if idx == 0:
				b.scale = Vector3(maxf(2650.0 * flare_len, 30.0), 17.0 * flare_w, 17.0 * flare_w)
			elif idx == 1:
				b.scale = Vector3(maxf(1700.0 * flare_len, 24.0), 14.0 * flare_w, 14.0 * flare_w)
			else:
				b.scale = Vector3(maxf(1180.0 * flare_len, 18.0), 10.5 * flare_w, 10.5 * flare_w)
			if idx < _flare_mats.size():
				_flare_mats[idx].set_shader_parameter("intensity", lerpf(6.0, 1.8, eu))

	if _blast_sphere != null:
		_blast_sphere.visible = true
		_blast_sphere.scale = Vector3.ONE * (0.25 + pow(eu, 2.0) * 19.0)
		if blast_mat != null:
			blast_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0))
			blast_mat.set_shader_parameter("outer_color", Color(0.75, 0.92, 1.0).lerp(Color(1.0, 0.60, 0.22), minf(eu * 1.4, 1.0)))
			blast_mat.set_shader_parameter("intensity", lerpf(9.5, 5.5, eu))

	if _shock_ring != null:
		_shock_ring.visible = true
		_shock_ring.scale = Vector3.ONE * (0.3 + surge * 18.0)
		_shock_ring.look_at(cam_pos, Vector3.UP)
		_shock_ring.rotate_object_local(Vector3.RIGHT, deg_to_rad(34.0))
		_shock_ring.rotate_object_local(Vector3.UP, deg_to_rad(-18.0))
		_shock_ring.rotate_object_local(Vector3.FORWARD, dt_boom * 0.5)
		if ring_mat != null:
			ring_mat.set_shader_parameter("intensity", lerpf(6.2, 1.8, eu))

	if _inner_ring != null:
		_inner_ring.visible = true
		_inner_ring.scale = Vector3.ONE * (0.22 + pow(eu, 0.85) * 12.5)
		_inner_ring.look_at(cam_pos, Vector3.UP)
		_inner_ring.rotate_object_local(Vector3.RIGHT, deg_to_rad(-28.0))
		_inner_ring.rotate_object_local(Vector3.UP, deg_to_rad(34.0))
		_inner_ring.rotate_object_local(Vector3.FORWARD, -dt_boom * 0.65)
		if _inner_ring_mat != null:
			_inner_ring_mat.set_shader_parameter("intensity", lerpf(4.8, 1.4, eu))

	if _debris_mm != null and _debris_mm.multimesh != null:
		_debris_mm.visible = true
		var mm := _debris_mm.multimesh
		var stretch := lerpf(1.0, 5.5, minf(eu * 1.8, 1.0))
		for i in _debris_dirs.size():
			var dir := _debris_dirs[i]
			var dist := _debris_speeds[i] * dt_boom * (0.65 + 0.55 * surge)
			var up_v := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			var basis := Basis.looking_at(dir, up_v)
			var sc := _debris_scales[i]
			basis = basis.scaled(Vector3(sc * 0.85, sc * 0.85, sc * stretch))
			mm.set_instance_transform(i, Transform3D(basis, dir * dist))

	var micro_flash := 0.32 * exp(-dt_boom * 7.5) if dt_boom < 0.4 else 0.0
	var white_wash := smoothstep(PHASE_WHITEOUT_START, PHASE_WHITEOUT_FULL, _elapsed)
	if whiteout_rect != null:
		whiteout_rect.color = Color(0.98, 0.99, 1.0, clampf(maxf(micro_flash, white_wash), 0.0, 1.0))

	return _elapsed >= EXIT_TOTAL_DURATION


func _play_audio_cue(is_blast: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "LobbySupernovaAudio"
		add_child(_sfx_player)
	var rate := 22050
	var dur := 2.2 if is_blast else 0.95
	var count := int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 617 if is_blast else 251
	var lp := 0.0
	for i in range(count):
		var u := float(i) / float(rate)
		var env := pow(1.0 - float(i) / float(count), 1.25) * minf(1.0, float(i) / 160.0)
		var sample := 0.0
		if is_blast:
			var sub := sin(TAU * lerpf(88.0, 24.0, minf(1.0, u / 1.1)) * u) * 0.68
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.16)
			sample = clampf((sub + lp * 0.80) * env, -1.0, 1.0)
			_sfx_player.volume_db = -3.0
		else:
			sample = sin(TAU * lerpf(320.0, 860.0, u / dur) * u) * 0.36 * env
			_sfx_player.volume_db = -8.0
		pcm.encode_s16(i * 2, clampi(int(sample * 28000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_sfx_player.stream = wav
	_sfx_player.play()
