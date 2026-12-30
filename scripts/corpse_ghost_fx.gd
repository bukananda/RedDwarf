class_name CorpseGhostFX
extends Node3D

## Ethereal luminous white armless spirit hovering gently beside corpses during Foggy weather or Nighttime.

const GHOST_SHADER: Shader = preload("res://assets/shaders/corpse_ghost.gdshader")

static var _shared_silhouette_mesh: ArrayMesh = null

var enabled: bool = true
var side_distance: float = 0.98

var _visual_root: Node3D = null
var _body_mi: MeshInstance3D = null
var _body_mat: ShaderMaterial = null
var _glow_light: OmniLight3D = null
var _phase: float = 0.0
var _cur_alpha: float = 0.0
var _cached_parent_pos: Vector3 = Vector3(INF, INF, INF)
var _placement_dirty: bool = true
var _time_accum: float = 0.0


func _ready() -> void:
	_phase = fmod(float(abs(hash(str(get_path())))) * 0.00137, TAU)
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_build_visuals()
	set_ghost_alpha(0.0)


func set_enabled(p_enabled: bool) -> void:
	enabled = p_enabled
	if not enabled:
		_cur_alpha = 0.0
		set_ghost_alpha(0.0)
	else:
		_placement_dirty = true


func force_refresh_placement() -> void:
	_placement_dirty = true
	_cached_parent_pos = Vector3(INF, INF, INF)


func get_ghost_alpha() -> float:
	return _cur_alpha


func set_ghost_alpha(alpha: float) -> void:
	_cur_alpha = clampf(alpha, 0.0, 1.0)
	var show_ghost := enabled and _cur_alpha > 0.008
	if _visual_root != null:
		_visual_root.visible = show_ghost
	if _body_mat != null:
		_body_mat.set_shader_parameter("ghost_alpha", _cur_alpha)
	if _glow_light != null:
		_glow_light.visible = show_ghost
		_glow_light.light_energy = 1.25 * _cur_alpha


static func compute_environmental_alpha(ws: Node) -> float:
	if ws == null:
		return 0.0
	var fog_w := 0.0
	if ws.has_method("get_weather_weight"):
		fog_w = float(ws.call("get_weather_weight", 5)) # WeatherType.FOGGY
	var fog_alpha := smoothstep(0.18, 0.72, fog_w)

	var night_alpha := 0.0
	if ws.has_method("get_time_hours"):
		var h := fposmod(float(ws.call("get_time_hours")), 24.0)
		if h >= 18.25:
			night_alpha = smoothstep(18.25, 19.0, h)
		elif h < 5.3:
			night_alpha = 1.0 - smoothstep(4.5, 5.3, h)
	return clampf(maxf(fog_alpha, night_alpha), 0.0, 1.0)


func _process(delta: float) -> void:
	_time_accum += delta
	if not enabled:
		if _cur_alpha > 0.001:
			set_ghost_alpha(0.0)
		return
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var target_a := compute_environmental_alpha(ws)
	if absf(target_a - _cur_alpha) > 0.002 or (_cur_alpha <= 0.008 and target_a > 0.008):
		var next_a := move_toward(_cur_alpha, target_a, maxf(0.001, delta) * 2.2)
		set_ghost_alpha(next_a)

	if _cur_alpha <= 0.008:
		return

	var parent_n := get_parent() as Node3D
	if parent_n != null:
		if _placement_dirty or parent_n.global_position.distance_squared_to(_cached_parent_pos) > 0.04:
			_resolve_upright_placement(parent_n, ws)

	if _visual_root != null:
		var t := _time_accum + _phase
		# Serene hovering / floating (melayang-layang) motion above the ground
		_visual_root.position.y = 0.26 + sin(t * 1.55) * 0.12 + cos(t * 0.72) * 0.04
		_visual_root.position.x = sin(t * 0.90) * 0.08
		_visual_root.position.z = cos(t * 0.74) * 0.06
		_visual_root.rotation.z = sin(t * 0.85) * 0.045
		_visual_root.rotation.x = sin(t * 1.15) * 0.035
		_visual_root.rotation.y = sin(t * 0.55) * 0.06


func _resolve_upright_placement(parent_n: Node3D, ws: Node) -> void:
	_placement_dirty = false
	_cached_parent_pos = parent_n.global_position
	var p_pos := parent_n.global_position

	# Build horizontal basis from parent facing so candidates sit neatly beside the body.
	var fwd := -parent_n.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0.0, 0.0, -1.0)
	else:
		fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()

	var candidates: Array[Vector3] = [
		right * side_distance + fwd * 0.25,
		-right * side_distance + fwd * 0.25,
		fwd * side_distance + right * 0.22,
		-fwd * side_distance + right * 0.22,
	]

	var space := get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() != null else null
	var excludes: Array[RID] = []
	if parent_n is CollisionObject3D:
		excludes.append((parent_n as CollisionObject3D).get_rid())

	var chosen_pos := p_pos + candidates[0]
	for cand in candidates:
		var target_xz := p_pos + cand
		var wall_hit := false
		if space != null:
			var q_wall := PhysicsRayQueryParameters3D.create(p_pos + Vector3.UP * 0.85, target_xz + Vector3.UP * 0.85, 1)
			q_wall.exclude = excludes
			wall_hit = not space.intersect_ray(q_wall).is_empty()
		if wall_hit:
			continue

		var ground_y := p_pos.y
		var valid_floor := true
		if space != null:
			var q_floor := PhysicsRayQueryParameters3D.create(target_xz + Vector3.UP * 1.6, target_xz + Vector3.DOWN * 1.6, 1)
			q_floor.exclude = excludes
			var fhit := space.intersect_ray(q_floor)
			if not fhit.is_empty():
				ground_y = (fhit["position"] as Vector3).y
			elif ws != null and ws.has_method("sample_height"):
				ground_y = float(ws.call("sample_height", target_xz.x, target_xz.z))
			if absf(ground_y - p_pos.y) > 1.25:
				valid_floor = false
		elif ws != null and ws.has_method("sample_height"):
			ground_y = float(ws.call("sample_height", target_xz.x, target_xz.z))

		if valid_floor:
			chosen_pos = Vector3(target_xz.x, ground_y, target_xz.z)
			break

	global_position = chosen_pos
	var look_dir := Vector3(p_pos.x - chosen_pos.x, 0.0, p_pos.z - chosen_pos.z)
	if look_dir.length_squared() > 0.001:
		var yaw := atan2(-look_dir.x, -look_dir.z)
		global_basis = Basis.from_euler(Vector3(0.0, yaw, 0.0))
	else:
		global_basis = Basis.IDENTITY


func _build_visuals() -> void:
	_ensure_shared_meshes()
	_visual_root = Node3D.new()
	_visual_root.name = "GhostVisual"
	add_child(_visual_root)

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = GHOST_SHADER
	_body_mat.set_shader_parameter("ghost_alpha", 0.0)
	_body_mat.set_shader_parameter("pulse_phase", _phase)

	_body_mi = MeshInstance3D.new()
	_body_mi.name = "GhostBody"
	_body_mi.mesh = _shared_silhouette_mesh
	_body_mi.material_override = _body_mat
	_body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_body_mi)

	_glow_light = OmniLight3D.new()
	_glow_light.name = "GhostLight"
	_glow_light.position = Vector3(0.0, 1.18, 0.0)
	_glow_light.light_color = Color(0.92, 0.96, 1.0)
	_glow_light.light_energy = 0.0
	_glow_light.omni_range = 4.6
	_glow_light.omni_attenuation = 1.15
	_glow_light.shadow_enabled = false
	_visual_root.add_child(_glow_light)


static func _ensure_shared_meshes() -> void:
	if _shared_silhouette_mesh != null:
		return

	# Unified armless silhouette from flowing mist base -> shoulders -> neck -> smooth rounded head.
	# Single mesh ensures identical world-height gradient with zero neck seam or dark head!
	var profile := [
		[0.02, 0.115, 0.095, 0.010],
		[0.24, 0.145, 0.115, 0.005],
		[0.52, 0.165, 0.125, 0.000],
		[0.82, 0.148, 0.115, 0.000],
		[1.04, 0.168, 0.122, -0.008],
		[1.24, 0.195, 0.128, -0.010],
		[1.38, 0.175, 0.112, -0.006],
		[1.46, 0.088, 0.082, -0.006],
		[1.52, 0.072, 0.072, -0.010],
		[1.58, 0.104, 0.112, -0.018],
		[1.66, 0.124, 0.132, -0.022],
		[1.74, 0.116, 0.124, -0.018],
		[1.80, 0.086, 0.092, -0.012],
		[1.84, 0.042, 0.045, -0.006],
		[1.855, 0.004, 0.004, -0.004],
	]
	var segs := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_idx in range(profile.size() - 1):
		var a: Array = profile[r_idx]
		var b: Array = profile[r_idx + 1]
		var ya := float(a[0])
		var rxa := float(a[1])
		var rza := float(a[2])
		var zoa := float(a[3])
		var yb := float(b[0])
		var rxb := float(b[1])
		var rzb := float(b[2])
		var zob := float(b[3])
		for i in range(segs):
			var t0 := float(i) / float(segs) * TAU
			var t1 := float(i + 1) / float(segs) * TAU
			var p00 := Vector3(cos(t0) * rxa, ya, sin(t0) * rza + zoa)
			var p10 := Vector3(cos(t1) * rxa, ya, sin(t1) * rza + zoa)
			var p01 := Vector3(cos(t0) * rxb, yb, sin(t0) * rzb + zob)
			var p11 := Vector3(cos(t1) * rxb, yb, sin(t1) * rzb + zob)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
	st.generate_normals()
	_shared_silhouette_mesh = st.commit()
