extends Node3D

## Giant subterranean Sandworm predator inhabiting BiomeType.PLAINS.
## Cruises beneath the sand with visible surface tremor mounds, then breaches upward
## in a high parabolic arc and slams nose-first downward onto Players and Rovers.

enum WormState { BURROW_PATROL, BURROW_STALK, EMERGE_WARNING, AIRBORNE_LEAP, SLAM_RECOVERY }

const PATROL_SPEED: float = 7.6
const STALK_SPEED: float = 11.4
const SIGHT_RANGE_FOOT: float = 64.0
const SIGHT_RANGE_ROVER: float = 82.0
const LEAP_TRIGGER_MIN: float = 11.0
const LEAP_TRIGGER_MAX: float = 34.0
const WARNING_DURATION: float = 1.15
const LEAP_DURATION: float = 2.05
const LEAP_APEX_HEIGHT: float = 14.5
const RECOVERY_DURATION: float = 3.1
const BREACH_DAMAGE_PLAYER: float = 14.0
const BREACH_RADIUS: float = 3.2
const SLAM_DAMAGE_PLAYER: float = 34.0
const SLAM_DAMAGE_ROVER: float = 38.0
const SLAM_RADIUS_PLAYER: float = 5.2
const SLAM_RADIUS_ROVER: float = 6.2
const SEGMENT_COUNT: int = 11
const SEGMENT_SPACING: float = 0.88
const HEAD_RADIUS: float = 1.58
const BODY_SIDES: int = 12
const LEAP_SUBMERGE_END_U: float = 1.42
const SHIP_KEEP_CLEAR: float = 28.0
const OUTPOST_KEEP_CLEAR: float = 20.0
const WAKE_MOUND_COUNT: int = 7
const WAKE_MOUND_SPACING: float = 1.85

const SANDWORM_HEAD_SCENE: PackedScene = preload("res://assets/models/creature_sandworm_head.glb")
const SANDWORM_MOUND_SCENE: PackedScene = preload("res://assets/models/creature_sandworm_mound.glb")
const WORM_ARMOR_ALBEDO: Texture2D = preload("res://assets/textures/sandworm_armor_albedo.png")
const WORM_ARMOR_NORMAL: Texture2D = preload("res://assets/textures/sandworm_armor_normal.png")
const WORM_ARMOR_ROUGH: Texture2D = preload("res://assets/textures/sandworm_armor_rough.png")
const WORM_SOIL_ALBEDO: Texture2D = preload("res://assets/textures/sandworm_soil_albedo.png")
const WORM_SOIL_NORMAL: Texture2D = preload("res://assets/textures/sandworm_soil_normal.png")
const WORM_SOIL_ROUGH: Texture2D = preload("res://assets/textures/sandworm_soil_rough.png")
const WAKE_RIDGE_STEPS: int = 14
const WAKE_RIDGE_SPACING: float = 1.15

@export var worm_state: int = WormState.BURROW_PATROL

var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _patrol_target := Vector2.ZERO
var _state_timer: float = 0.0
var _target_player: Node3D = null

var _leap_start := Vector3.ZERO
var _leap_end := Vector3.ZERO
var _leap_apex_y: float = 14.5
var _leap_elapsed: float = 0.0
var _leap_hit_breach: bool = false
var _leap_hit_slam: bool = false

var _head_root: Node3D = null
var _body_mesh_inst: MeshInstance3D = null
var _body_mesh := ArrayMesh.new()
var _spine_points: Array[Vector3] = []
var _trail: Array[Vector3] = []
var _prow_mound: Node3D = null
var _wake_ridge_inst: MeshInstance3D = null
var _wake_ridge_mesh := ArrayMesh.new()
var _wake_points: Array[Vector3] = []
var _burrow_dust: CPUParticles3D = null
var _warning_ring: Node3D = null
var _worm_audio: AudioStreamPlayer3D = null
var _rumble_stream: AudioStreamWAV = null
var _breach_stream: AudioStreamWAV = null
var _slam_stream: AudioStreamWAV = null

static var _dust_puff_tex: ImageTexture = null


func _ready() -> void:
	add_to_group("radar_monsters")
	add_to_group("sandworms")
	_rng.seed = abs(int(get_instance_id())) ^ int(Time.get_ticks_usec())
	_build_worm_body()
	_init_audio()
	var ws := get_tree().get_first_node_in_group("world_sector")
	_pick_plains_patrol_target(ws)
	var sy := _get_world_height(global_position.x, global_position.z, ws)
	global_position = Vector3(global_position.x, sy - 4.2, global_position.z)
	_seed_trail(global_position)


func _build_worm_body() -> void:
	_head_root = Node3D.new()
	_head_root.name = "WormHead"
	var head_vis := SANDWORM_HEAD_SCENE.instantiate() as Node3D
	if head_vis != null:
		_head_root.add_child(head_vis)

	var maw_light := OmniLight3D.new()
	maw_light.light_color = Color(1.0, 0.38, 0.12)
	maw_light.light_energy = 2.2
	maw_light.omni_range = 8.5
	maw_light.position = Vector3(0.0, 0.0, -1.25)
	_head_root.add_child(maw_light)
	add_child(_head_root)

	# Continuous unbroken ribbed chitin body mesh connected seamlessly to the head collar
	_body_mesh_inst = MeshInstance3D.new()
	_body_mesh_inst.name = "SandwormContinuousBody"
	_body_mesh_inst.top_level = true
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_texture = WORM_ARMOR_ALBEDO
	body_mat.albedo_color = Color(0.96, 0.88, 0.80)
	body_mat.normal_enabled = true
	body_mat.normal_texture = WORM_ARMOR_NORMAL
	body_mat.roughness_texture = WORM_ARMOR_ROUGH
	body_mat.roughness = 0.78
	body_mat.uv1_scale = Vector3(1.0, 5.0, 1.0)
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body_mesh_inst.mesh = _body_mesh
	_body_mesh_inst.material_override = body_mat
	_body_mesh_inst.visible = false
	add_child(_body_mesh_inst)

	# Unbroken continuous pushed-up soil ridge tracking underground movement + leading prow bulge
	_wake_ridge_inst = MeshInstance3D.new()
	_wake_ridge_inst.name = "SandwormWakeRidge"
	_wake_ridge_inst.top_level = true
	var ridge_mat := StandardMaterial3D.new()
	ridge_mat.albedo_texture = WORM_SOIL_ALBEDO
	ridge_mat.albedo_color = Color(0.95, 0.90, 0.86)
	ridge_mat.normal_enabled = true
	ridge_mat.normal_texture = WORM_SOIL_NORMAL
	ridge_mat.roughness_texture = WORM_SOIL_ROUGH
	ridge_mat.roughness = 0.96
	ridge_mat.uv1_scale = Vector3(2.0, 4.0, 1.0)
	ridge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wake_ridge_inst.mesh = _wake_ridge_mesh
	_wake_ridge_inst.material_override = ridge_mat
	_wake_ridge_inst.visible = false
	add_child(_wake_ridge_inst)

	_prow_mound = Node3D.new()
	_prow_mound.name = "BurrowProwMound"
	_prow_mound.top_level = true
	var prow_vis := SANDWORM_MOUND_SCENE.instantiate() as Node3D
	if prow_vis != null:
		prow_vis.scale = Vector3(1.15, 0.95, 1.15)
		_prow_mound.add_child(prow_vis)
	add_child(_prow_mound)

	if DisplayServer.get_name() != "headless":
		_burrow_dust = _make_sand_dust_particles(false, 1.0)
		_burrow_dust.name = "BurrowDustFX"
		_prow_mound.add_child(_burrow_dust)

	# Glowing orange breach telegraph ring (world-space top_level so it always aligns flush/perpendicular to surface normal)
	_warning_ring = Node3D.new()
	_warning_ring.name = "BreachWarningRing"
	_warning_ring.top_level = true
	var wmi := MeshInstance3D.new()
	var wcyl := CylinderMesh.new()
	wcyl.top_radius = 3.2
	wcyl.bottom_radius = 3.5
	wcyl.height = 0.14
	wcyl.radial_segments = 18
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.45, 0.12, 0.65)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.36, 0.08)
	wmat.emission_energy_multiplier = 2.2
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wcyl.material = wmat
	wmi.mesh = wcyl
	_warning_ring.add_child(wmi)
	_warning_ring.visible = false
	add_child(_warning_ring)


func _init_audio() -> void:
	_rumble_stream = _make_synth_wav(72.0, 44.0, 0.68, true)
	_breach_stream = _make_synth_wav(145.0, 52.0, 0.62, false)
	_slam_stream = _make_synth_wav(95.0, 28.0, 0.72, false)
	_worm_audio = AudioStreamPlayer3D.new()
	_worm_audio.name = "SandwormAudio"
	_worm_audio.max_distance = 75.0
	_worm_audio.volume_db = 2.0
	add_child(_worm_audio)


func _make_synth_wav(f0: float, f1: float, dur: float, rising_shake: bool) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 97.0)
	var lp := 0.0
	for i in range(count):
		var u := float(i) / float(max(1, count))
		var freq := lerpf(f0, f1, u)
		var env := sin(PI * clampf(u, 0.0, 1.0)) if rising_shake else pow(maxf(0.0, 1.0 - u), 1.45)
		var sub := sin(TAU * freq * (float(i) / float(rate))) * 0.62
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0) * 0.52, 0.14)
		pcm.encode_s16(i * 2, clampi(int(clampf((sub + lp) * env, -1.0, 1.0) * 31000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _seed_trail(origin: Vector3) -> void:
	_trail.clear()
	var back_dir := global_transform.basis.z
	back_dir.y = 0.0
	back_dir = back_dir.normalized() if back_dir.length_squared() > 0.01 else Vector3.BACK
	for i in range(SEGMENT_COUNT * 3 + 6):
		_trail.append(origin + back_dir * (float(i) * 0.55))


func _is_authoritative() -> bool:
	return multiplayer == null or not multiplayer.has_multiplayer_peer() or multiplayer.is_server()


func _get_world_height(x: float, z: float, ws: Node) -> float:
	if ws != null and ws.has_method("sample_height"):
		return float(ws.call("sample_height", x, z))
	return 0.0


func _get_surface_normal(x: float, z: float, ws: Node) -> Vector3:
	var eps := 0.45
	var hl := _get_world_height(x - eps, z, ws)
	var hr := _get_world_height(x + eps, z, ws)
	var hu := _get_world_height(x, z - eps, ws)
	var hd := _get_world_height(x, z + eps, ws)
	return Vector3(hl - hr, 2.0 * eps, hu - hd).normalized()


func _align_warning_ring_to_surface(pos: Vector3, ws: Node, scale_xz: float = 1.0) -> void:
	if _warning_ring == null:
		return
	var gy := _get_world_height(pos.x, pos.z, ws)
	var up_n := _get_surface_normal(pos.x, pos.z, ws)
	var ref_z := Vector3.FORWARD if absf(up_n.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis := up_n.cross(ref_z).normalized()
	var z_axis := x_axis.cross(up_n).normalized()
	_warning_ring.global_transform = Transform3D(
		Basis(x_axis * scale_xz, up_n, z_axis * scale_xz),
		Vector3(pos.x, gy, pos.z) + up_n * 0.08
	)


func _get_dropship_pos2(ws: Node) -> Vector2:
	if ws != null:
		var dp: Variant = ws.get("DROPSHIP_POS")
		if dp is Vector2:
			return dp as Vector2
	return Vector2(0.0, 17.0)


func _process(delta: float) -> void:
	_t += delta
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	if not _is_authoritative() and worm_state == WormState.AIRBORNE_LEAP:
		_leap_elapsed += delta
	_update_visual_articulation(ws)


func _physics_process(delta: float) -> void:
	if not _is_authoritative() or not is_inside_tree():
		return
	var ws := get_tree().get_first_node_in_group("world_sector")
	_step_ai(delta, ws)


func _step_ai(delta: float, ws: Node) -> void:
	if worm_state == WormState.AIRBORNE_LEAP:
		_leap_elapsed += delta
		var u := _leap_elapsed / LEAP_DURATION
		var next_pos := _sample_leap_position(u)
		var ahead_pos := _sample_leap_position(u + 0.03)
		global_position = next_pos
		_orient_head_toward(ahead_pos)

		# Trigger breach splash damage near emergence moment
		if not _leap_hit_breach and u >= 0.08:
			_leap_hit_breach = true
			_apply_breach_impact(_leap_start)

		# Head hits the sand at u >= 1.0, then continues plunging until the entire tail submerges
		if not _leap_hit_slam and u >= 1.0:
			_leap_hit_slam = true
			_apply_slam_impact(_leap_end, ws)

		if u >= LEAP_SUBMERGE_END_U:
			worm_state = WormState.SLAM_RECOVERY
			_state_timer = RECOVERY_DURATION
			var end_sy := _get_world_height(_leap_end.x, _leap_end.z, ws)
			global_position = Vector3(_leap_end.x, end_sy - 4.2, _leap_end.z)
			_seed_trail(global_position)
		return

	if worm_state == WormState.EMERGE_WARNING:
		_state_timer -= delta
		if is_instance_valid(_target_player):
			_leap_end = _compute_slam_target_pos(_target_player, ws)
		if _state_timer <= 0.0:
			_begin_airborne_leap(ws)
		return

	if worm_state == WormState.SLAM_RECOVERY:
		_state_timer -= delta
		_pick_plains_patrol_target(ws)
		if _state_timer <= 0.0:
			worm_state = WormState.BURROW_PATROL
		return

	_target_player = _find_best_target(ws)
	if is_instance_valid(_target_player):
		worm_state = WormState.BURROW_STALK
		var target_pos := _compute_slam_target_pos(_target_player, ws)
		var target2 := Vector2(target_pos.x, target_pos.z)
		var cur2 := Vector2(global_position.x, global_position.z)
		var dist2 := cur2.distance_to(target2)
		if dist2 >= LEAP_TRIGGER_MIN and dist2 <= LEAP_TRIGGER_MAX and _can_breach_at(cur2, ws) and _can_breach_at(target2, ws):
			worm_state = WormState.EMERGE_WARNING
			_state_timer = WARNING_DURATION
			_leap_start = Vector3(cur2.x, _get_world_height(cur2.x, cur2.y, ws), cur2.y)
			_leap_end = target_pos
			if multiplayer != null and multiplayer.has_multiplayer_peer():
				_rpc_play_breach_warning.rpc(_leap_start)
			else:
				_play_breach_warning_local(_leap_start)
			return
		_steer_burrow_xz(target2, STALK_SPEED, delta, ws)
		return

	worm_state = WormState.BURROW_PATROL
	var cur_p2 := Vector2(global_position.x, global_position.z)
	if cur_p2.distance_to(_patrol_target) < 8.0:
		_pick_plains_patrol_target(ws)
	_steer_burrow_xz(_patrol_target, PATROL_SPEED, delta, ws)


func _find_best_target(ws: Node) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("players"):
		if not (node is Node3D) or not is_instance_valid(node) or bool(node.get("is_dead")):
			continue
		if node.has_method("is_in_cabin") and bool(node.call("is_in_cabin")):
			continue
		var p3 := (node as Node3D).global_position
		var p2 := Vector2(p3.x, p3.z)
		if not _can_breach_at(p2, ws):
			continue
		# Sandworms primarily hunt in or along Plains
		if ws != null and ws.has_method("get_biome_at"):
			var b: int = int(ws.call("get_biome_at", p3.x, p3.z))
			var in_plains_range := (b == 3) # unused fallback
			var is_plains := (b == 0)
			if not is_plains and Vector2(p3.x - global_position.x, p3.z - global_position.z).length() > 38.0:
				continue
			var _dummy := in_plains_range
		var driving_rover := bool(node.get("is_driving_rover")) or bool(node.get("is_passenger_rover"))
		var max_r := SIGHT_RANGE_ROVER if driving_rover else SIGHT_RANGE_FOOT
		var d := p2.distance_to(Vector2(global_position.x, global_position.z))
		if d <= max_r and d < best_d:
			best_d = d
			best = node as Node3D
	return best


func _compute_slam_target_pos(target: Node3D, ws: Node) -> Vector3:
	var pos := target.global_position
	var vel := Vector3.ZERO
	if bool(target.get("is_driving_rover")) or bool(target.get("is_passenger_rover")):
		var rv: Variant = target.call("_resolve_active_rover") if target.has_method("_resolve_active_rover") else null
		if rv is CharacterBody3D:
			pos = (rv as Node3D).global_position
			vel = (rv as CharacterBody3D).velocity
	elif target is CharacterBody3D:
		vel = (target as CharacterBody3D).velocity
	var lead := Vector3(vel.x, 0.0, vel.z) * 0.55
	var cand2 := Vector2(pos.x + lead.x, pos.z + lead.z)
	if not _can_breach_at(cand2, ws):
		cand2 = Vector2(pos.x, pos.z)
	var gy := _get_world_height(cand2.x, cand2.y, ws)
	return Vector3(cand2.x, gy, cand2.y)


func _can_breach_at(pt2: Vector2, ws: Node) -> bool:
	var ship2 := _get_dropship_pos2(ws)
	if pt2.distance_to(ship2) < SHIP_KEEP_CLEAR:
		return false
	if pt2.distance_to(ship2) > 960.0:
		return false
	if ws != null:
		if ws.has_method("_is_near_any_structure") and bool(ws.call("_is_near_any_structure", pt2, OUTPOST_KEEP_CLEAR)):
			return false
		if ws.has_method("is_point_in_pond") and bool(ws.call("is_point_in_pond", pt2.x, pt2.y, 4.0)):
			return false
	return true


func _pick_plains_patrol_target(ws: Node) -> void:
	var ship2 := _get_dropship_pos2(ws)
	if ws != null and ws.has_method("_pick_clear_biome_point"):
		var cand: Variant = ws.call("_pick_clear_biome_point", _rng, 0, 80.0, 820.0, OUTPOST_KEEP_CLEAR, 4.5, SHIP_KEEP_CLEAR)
		if cand is Vector2 and (cand as Vector2) != Vector2.INF:
			_patrol_target = cand as Vector2
			return
	var ang := _rng.randf_range(0.0, TAU)
	var rad := _rng.randf_range(120.0, 520.0)
	_patrol_target = ship2 + Vector2(cos(ang), sin(ang)) * rad


func _steer_burrow_xz(goal2: Vector2, speed: float, delta: float, ws: Node) -> void:
	var cur2 := Vector2(global_position.x, global_position.z)
	var to_goal := goal2 - cur2
	if to_goal.length_squared() < 0.09:
		return
	var dir2 := to_goal.normalized()
	var step2 := cur2 + dir2 * minf(to_goal.length(), speed * delta)
	var ship2 := _get_dropship_pos2(ws)
	if step2.distance_to(ship2) < SHIP_KEEP_CLEAR:
		var push_out := (step2 - ship2).normalized() if step2.distance_to(ship2) > 0.1 else Vector2.RIGHT
		step2 = ship2 + push_out * SHIP_KEEP_CLEAR
	var gy := _get_world_height(step2.x, step2.y, ws)
	var next_pos := Vector3(step2.x, gy - 4.2, step2.y)
	_orient_head_toward(next_pos)
	global_position = next_pos


func _begin_airborne_leap(ws: Node) -> void:
	worm_state = WormState.AIRBORNE_LEAP
	_leap_elapsed = 0.0
	_leap_hit_breach = false
	_leap_hit_slam = false
	var sy := _get_world_height(_leap_start.x, _leap_start.z, ws)
	_leap_start.y = sy
	var ey := _get_world_height(_leap_end.x, _leap_end.z, ws)
	_leap_end.y = ey
	_leap_apex_y = maxf(sy, ey) + LEAP_APEX_HEIGHT
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_begin_leap.rpc(_leap_start, _leap_end, _leap_apex_y)
	else:
		_begin_leap_local(_leap_start, _leap_end, _leap_apex_y)


@rpc("authority", "call_local", "unreliable")
func _rpc_play_breach_warning(pos: Vector3) -> void:
	_play_breach_warning_local(pos)


func _play_breach_warning_local(pos: Vector3) -> void:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	_align_warning_ring_to_surface(pos, ws, 1.0)
	if _warning_ring != null:
		_warning_ring.visible = true
	if _worm_audio != null and _rumble_stream != null and is_inside_tree():
		_worm_audio.stream = _rumble_stream
		_worm_audio.pitch_scale = _rng.randf_range(0.88, 1.08)
		_worm_audio.play()


@rpc("authority", "call_local", "unreliable")
func _rpc_begin_leap(start_p: Vector3, end_p: Vector3, apex_y: float) -> void:
	_begin_leap_local(start_p, end_p, apex_y)


func _begin_leap_local(start_p: Vector3, end_p: Vector3, apex_y: float) -> void:
	_leap_start = start_p
	_leap_end = end_p
	_leap_apex_y = apex_y
	_leap_elapsed = 0.0
	# Reset trail straight down beneath the breach hole so the worm emerges from the hole instead of bridging from its burrow
	_trail.clear()
	for i in range(SEGMENT_COUNT * 3 + 6):
		_trail.append(Vector3(start_p.x, start_p.y - 2.2 - float(i) * 0.65, start_p.z))
	if _warning_ring != null:
		_warning_ring.visible = false
	_spawn_sand_geyser_fx(start_p, 1.0)
	if _worm_audio != null and _breach_stream != null and is_inside_tree():
		_worm_audio.stream = _breach_stream
		_worm_audio.pitch_scale = _rng.randf_range(0.92, 1.08)
		_worm_audio.play()


func _sample_leap_position(u: float) -> Vector3:
	var t := maxf(0.0, u)
	var arch_height := _leap_apex_y - minf(_leap_start.y, _leap_end.y) + 2.4
	if t <= 1.0:
		var x := lerpf(_leap_start.x, _leap_end.x, t)
		var z := lerpf(_leap_start.z, _leap_end.z, t)
		var base_y := lerpf(_leap_start.y - 2.4, _leap_end.y - 0.6, t)
		var arch := sin(t * PI) * arch_height
		return Vector3(x, base_y + arch, z)
	# Continue straight along the downward impact tangent so the entire body & tail dive smoothly into the ground
	var p_hit := Vector3(_leap_end.x, _leap_end.y - 0.6, _leap_end.z)
	var dive_dir := Vector3(
		_leap_end.x - _leap_start.x,
		(_leap_end.y - 0.6) - (_leap_start.y - 2.4) - PI * arch_height,
		_leap_end.z - _leap_start.z
	)
	var over := t - 1.0
	return p_hit + dive_dir * over


func _orient_head_toward(ahead_pos: Vector3) -> void:
	var diff := ahead_pos - global_position
	if diff.length_squared() < 0.0004:
		return
	var yaw := atan2(-diff.x, -diff.z)
	var horiz := maxf(0.001, Vector2(diff.x, diff.z).length())
	var pitch := atan2(diff.y, horiz)
	rotation = Vector3(pitch, yaw, 0.0)


func _apply_breach_impact(pos: Vector3) -> void:
	for pl in get_tree().get_nodes_in_group("players"):
		if not (pl is Node3D) or bool(pl.get("is_dead")):
			continue
		if Vector2((pl as Node3D).global_position.x - pos.x, (pl as Node3D).global_position.z - pos.z).length() <= BREACH_RADIUS:
			_damage_player(pl, BREACH_DAMAGE_PLAYER, 1.8)


func _apply_slam_impact(pos: Vector3, _ws: Node) -> void:
	for rv in get_tree().get_nodes_in_group("rovers"):
		if not (rv is Node3D) or not is_instance_valid(rv):
			continue
		var rpos := (rv as Node3D).global_position
		if Vector2(rpos.x - pos.x, rpos.z - pos.z).length() <= SLAM_RADIUS_ROVER and absf(rpos.y - pos.y) <= 4.0:
			if rv.has_method("take_rover_damage"):
				rv.call("take_rover_damage", SLAM_DAMAGE_ROVER)
			if rv is CharacterBody3D:
				var push := Vector3(rpos.x - pos.x, 0.0, rpos.z - pos.z)
				push = push.normalized() if push.length_squared() > 0.01 else Vector3.RIGHT
				(rv as CharacterBody3D).velocity += push * 7.5 + Vector3.UP * 5.0

	for pl in get_tree().get_nodes_in_group("players"):
		if not (pl is Node3D) or not is_instance_valid(pl) or bool(pl.get("is_dead")):
			continue
		var pp := (pl as Node3D).global_position
		if Vector2(pp.x - pos.x, pp.z - pos.z).length() <= SLAM_RADIUS_PLAYER and absf(pp.y - pos.y) <= 4.0:
			_damage_player(pl, SLAM_DAMAGE_PLAYER, 3.2)
			if pl is CharacterBody3D:
				var kdir := Vector3(pp.x - pos.x, 0.0, pp.z - pos.z)
				kdir = kdir.normalized() if kdir.length_squared() > 0.01 else Vector3.RIGHT
				(pl as CharacterBody3D).velocity += kdir * 8.0 + Vector3.UP * 6.5

	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_play_slam_fx.rpc(pos)
	else:
		_play_slam_fx_local(pos)


func _damage_player(player: Node, dmg: float, nausea_sec: float) -> void:
	if player == null or bool(player.get("is_dead")):
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_apply_corrosive_hit"):
		player._rpc_apply_corrosive_hit.rpc_id(player.get_multiplayer_authority(), dmg, nausea_sec)
	elif player.has_method("apply_corrosive_hit"):
		player.call("apply_corrosive_hit", dmg, nausea_sec)
	elif player.has_method("take_damage"):
		player.take_damage(dmg)


@rpc("authority", "call_local", "unreliable")
func _rpc_play_slam_fx(pos: Vector3) -> void:
	_play_slam_fx_local(pos)


func _play_slam_fx_local(pos: Vector3) -> void:
	_spawn_sand_geyser_fx(pos, 1.45)
	if _worm_audio != null and _slam_stream != null and is_inside_tree():
		_worm_audio.stream = _slam_stream
		_worm_audio.pitch_scale = _rng.randf_range(0.85, 1.05)
		_worm_audio.play()


func _get_sand_dust_texture() -> ImageTexture:
	if _dust_puff_tex != null:
		return _dust_puff_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var n := 0.5 + 0.5 * sin(u * 8.0 + sin(v * 6.5) * 1.4) * cos(v * 7.5 - u * 4.5)
			var a := (1.0 - smoothstep(0.18, 0.96, r)) * clampf(0.45 + 0.55 * n, 0.0, 1.0)
			var col := Color(0.44, 0.27, 0.20, a).lerp(Color(0.56, 0.36, 0.26, a), n * 0.45)
			col.a = a
			img.set_pixel(x, y, col)
	_dust_puff_tex = ImageTexture.create_from_image(img)
	return _dust_puff_tex


func _make_sand_dust_particles(one_shot_burst: bool, scale_mult: float) -> CPUParticles3D:
	var parts := CPUParticles3D.new()
	parts.amount = int((38 if one_shot_burst else 28) * scale_mult)
	parts.lifetime = 1.25 if one_shot_burst else 0.95
	parts.one_shot = one_shot_burst
	parts.explosiveness = 0.88 if one_shot_burst else 0.14
	parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius = (2.1 if one_shot_burst else 1.55) * scale_mult
	parts.direction = Vector3(0.0, 1.0, 0.0)
	parts.spread = 68.0 if one_shot_burst else 54.0
	parts.initial_velocity_min = (4.2 if one_shot_burst else 1.4) * scale_mult
	parts.initial_velocity_max = (10.5 if one_shot_burst else 3.8) * scale_mult
	parts.gravity = Vector3(0.0, -3.6 if one_shot_burst else -1.8, 0.0)
	parts.damping_min = 1.4
	parts.damping_max = 2.6
	parts.scale_amount_min = (1.15 if one_shot_burst else 0.85) * scale_mult
	parts.scale_amount_max = (2.85 if one_shot_burst else 1.95) * scale_mult

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	grad.add_point(0.14, Color(1.0, 1.0, 1.0, 0.72 if one_shot_burst else 0.56))
	grad.add_point(0.65, Color(0.92, 0.85, 0.80, 0.34))
	grad.set_color(grad.get_point_count() - 1, Color(0.85, 0.78, 0.72, 0.0))
	parts.color_ramp = grad

	var dmesh := QuadMesh.new()
	dmesh.size = Vector2(1.45, 1.45)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_texture = _get_sand_dust_texture()
	dmat.albedo_color = Color(0.96, 0.88, 0.82, 0.88)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dmat.vertex_color_use_as_albedo = true
	dmat.roughness = 0.96
	dmesh.material = dmat
	parts.mesh = dmesh
	return parts


func _spawn_sand_geyser_fx(pos: Vector3, scale_mult: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fx := Node3D.new()
	fx.name = "SandwormBreachFX"
	fx.position = pos + Vector3.UP * 0.20

	# Soft swirling desert dust plume
	var cloud := _make_sand_dust_particles(true, scale_mult)
	fx.add_child(cloud)

	# Small dark-earth pebble flecks (not giant orange cubes)
	var grit := CPUParticles3D.new()
	grit.amount = int(26 * scale_mult)
	grit.lifetime = 0.95
	grit.one_shot = true
	grit.explosiveness = 0.92
	grit.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	grit.emission_sphere_radius = 1.6 * scale_mult
	grit.direction = Vector3(0.0, 1.0, 0.0)
	grit.spread = 46.0
	grit.initial_velocity_min = 6.5 * scale_mult
	grit.initial_velocity_max = 13.5 * scale_mult
	grit.gravity = Vector3(0.0, -16.5, 0.0)
	var gmesh := SphereMesh.new()
	gmesh.radius = 0.09 * scale_mult
	gmesh.height = 0.16 * scale_mult
	gmesh.radial_segments = 5
	gmesh.rings = 3
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.28, 0.16, 0.12, 0.94)
	gmat.roughness = 0.96
	gmesh.material = gmat
	grit.mesh = gmesh
	fx.add_child(grit)

	var fx_parent := get_parent() if get_parent() != null else self
	fx_parent.add_child(fx)
	cloud.emitting = true
	grit.emitting = true
	var tw := fx.create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(fx.queue_free)


func _update_visual_articulation(ws: Node) -> void:
	var surface_y := _get_world_height(global_position.x, global_position.z, ws)
	var underground := worm_state == WormState.BURROW_PATROL or worm_state == WormState.BURROW_STALK or worm_state == WormState.EMERGE_WARNING or worm_state == WormState.SLAM_RECOVERY

	# Record spline trail for articulated body segments and rolling ground wave
	if _trail.is_empty() or _trail[0].distance_to(global_position) >= 0.42:
		_trail.push_front(global_position)
		if _trail.size() > 80:
			_trail.pop_back()

	var show_mound := (worm_state == WormState.BURROW_PATROL or worm_state == WormState.BURROW_STALK or worm_state == WormState.EMERGE_WARNING)
	if _burrow_dust != null:
		_burrow_dust.emitting = show_mound
	if _prow_mound != null:
		_prow_mound.visible = show_mound
		if show_mound:
			var heave_p := 0.12 * sin(_t * 15.0)
			var swell_p := 1.30 if worm_state == WormState.EMERGE_WARNING else (1.0 + maxf(0.0, heave_p))
			_prow_mound.global_position = Vector3(global_position.x, surface_y + heave_p * 0.4 - 0.08, global_position.z)
			_prow_mound.rotation = Vector3(0.0, rotation.y + sin(_t * 9.0) * 0.18, 0.0)
			_prow_mound.scale = Vector3(swell_p, swell_p, swell_p)

	if _wake_ridge_inst != null:
		_wake_ridge_inst.visible = show_mound
		if show_mound:
			_wake_points.clear()
			_wake_points.append(global_position)
			var wake_t := 0
			var wake_dist := 0.0
			var wacc := 0.0
			for wi in range(1, WAKE_RIDGE_STEPS):
				wake_dist += WAKE_RIDGE_SPACING
				var wpos := global_position + global_transform.basis.z * wake_dist
				while wake_t + 1 < _trail.size():
					var wl := _trail[wake_t].distance_to(_trail[wake_t + 1])
					if wacc + wl >= wake_dist:
						wpos = _trail[wake_t].lerp(_trail[wake_t + 1], (wake_dist - wacc) / maxf(0.001, wl))
						break
					wacc += wl
					wake_t += 1
				_wake_points.append(wpos)
			_rebuild_wake_ridge_mesh(ws)

	if _warning_ring != null:
		if worm_state == WormState.EMERGE_WARNING:
			_warning_ring.visible = true
			var pulse := 0.85 + 0.25 * sin(_t * 22.0)
			_align_warning_ring_to_surface(global_position, ws, pulse)
		elif worm_state != WormState.EMERGE_WARNING:
			_warning_ring.visible = false

	if _head_root != null:
		_head_root.visible = (worm_state == WormState.AIRBORNE_LEAP) and global_position.y > surface_y - 1.8

	_spine_points.clear()
	var any_above_ground := false
	if worm_state == WormState.AIRBORNE_LEAP:
		var head_fwd := -global_transform.basis.z
		var collar_pos := global_position - head_fwd * 0.72
		_spine_points.append(collar_pos)
		if global_position.y > surface_y - 1.8:
			any_above_ground = true
		var target_dist := 0.0
		var trail_idx := 0
		var acc_d := 0.0
		for i in range(SEGMENT_COUNT):
			target_dist += SEGMENT_SPACING
			var pos := collar_pos - head_fwd * target_dist
			while trail_idx + 1 < _trail.size():
				var seg_len := _trail[trail_idx].distance_to(_trail[trail_idx + 1])
				if acc_d + seg_len >= target_dist:
					var frac := (target_dist - acc_d) / maxf(0.001, seg_len)
					pos = _trail[trail_idx].lerp(_trail[trail_idx + 1], frac)
					break
				acc_d += seg_len
				trail_idx += 1
			_spine_points.append(pos)
			if pos.y > _get_world_height(pos.x, pos.z, ws) - 1.8:
				any_above_ground = true

	if _body_mesh_inst != null:
		_body_mesh_inst.visible = any_above_ground
		if any_above_ground:
			_rebuild_continuous_body_mesh()


func _rebuild_continuous_body_mesh() -> void:
	var n_pts := _spine_points.size()
	if n_pts < 2:
		return
	var vert_count := n_pts * BODY_SIDES + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(vert_count)
	normals.resize(vert_count)
	uvs.resize(vert_count)

	var prev_ref := Vector3.UP
	for i in range(n_pts):
		var pt := _spine_points[i]
		var tang: Vector3
		if i == 0:
			tang = (_spine_points[1] - pt).normalized()
		elif i == n_pts - 1:
			tang = (pt - _spine_points[i - 1]).normalized()
		else:
			tang = (_spine_points[i + 1] - _spine_points[i - 1]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.BACK
		var right := tang.cross(prev_ref)
		if right.length_squared() < 0.001:
			right = tang.cross(Vector3.RIGHT if absf(tang.x) < 0.85 else Vector3.FORWARD)
		right = right.normalized()
		var up_frame := right.cross(tang).normalized()
		prev_ref = up_frame

		var u_t := float(i) / float(n_pts - 1)
		var rib := 1.0 + (0.075 * sin(float(i) * PI) if i > 0 and i < n_pts - 1 else 0.0)
		var rad := HEAD_RADIUS * lerpf(1.0, 0.20, pow(u_t, 1.05)) * rib
		for s in range(BODY_SIDES):
			var ang := float(s) / float(BODY_SIDES) * TAU
			var radial_dir := right * cos(ang) + up_frame * sin(ang)
			# Subtle dorsal armor ridge flare along top of tube
			var dorsal := maxf(0.0, sin(ang))
			var vrad := rad * (1.0 + 0.14 * dorsal * dorsal)
			var idx := i * BODY_SIDES + s
			verts[idx] = pt + radial_dir * vrad
			normals[idx] = radial_dir
			uvs[idx] = Vector2(float(s) / float(BODY_SIDES), u_t)

	# Tail tip vertex
	var tail_tip := _spine_points[n_pts - 1] + (_spine_points[n_pts - 1] - _spine_points[n_pts - 2]).normalized() * 0.85
	var tip_idx := n_pts * BODY_SIDES
	verts[tip_idx] = tail_tip
	normals[tip_idx] = (_spine_points[n_pts - 1] - _spine_points[n_pts - 2]).normalized()
	uvs[tip_idx] = Vector2(0.5, 1.0)

	var indices := PackedInt32Array()
	indices.resize((n_pts - 1) * BODY_SIDES * 6 + BODY_SIDES * 3)
	var k := 0
	for i in range(n_pts - 1):
		for s in range(BODY_SIDES):
			var ns := (s + 1) % BODY_SIDES
			var a := i * BODY_SIDES + s
			var b := i * BODY_SIDES + ns
			var c := (i + 1) * BODY_SIDES + ns
			var d := (i + 1) * BODY_SIDES + s
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = a; indices[k + 4] = c; indices[k + 5] = d
			k += 6

	var last_ring := (n_pts - 1) * BODY_SIDES
	for s in range(BODY_SIDES):
		var ns := (s + 1) % BODY_SIDES
		indices[k] = last_ring + s
		indices[k + 1] = last_ring + ns
		indices[k + 2] = tip_idx
		k += 3

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_body_mesh.clear_surfaces()
	_body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _rebuild_wake_ridge_mesh(ws: Node) -> void:
	var n_pts := _wake_points.size()
	if n_pts < 2:
		return
	var cols := 5
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n_pts * cols)
	normals.resize(n_pts * cols)
	uvs.resize(n_pts * cols)

	var offsets := PackedFloat32Array([-1.0, -0.46, 0.0, 0.46, 1.0])
	var prof_h := PackedFloat32Array([-0.22, 0.56, 1.0, 0.56, -0.22])
	for i in range(n_pts):
		var pt := _wake_points[i]
		var tang: Vector3
		if i == 0:
			tang = _wake_points[0] - _wake_points[1]
		elif i == n_pts - 1:
			tang = _wake_points[i - 1] - pt
		else:
			tang = _wake_points[i - 1] - _wake_points[i + 1]
		tang.y = 0.0
		tang = tang.normalized() if tang.length_squared() > 0.0001 else Vector3.FORWARD
		var side := Vector3(-tang.z, 0.0, tang.x)

		var u_t := float(i) / float(n_pts - 1)
		var half_w := lerpf(2.35, 0.48, pow(u_t, 0.85))
		var pulse := 1.0 + 0.16 * sin(_t * 14.0 - float(i) * 1.15)
		var crest_h := lerpf(0.95, 0.04, pow(u_t, 0.72)) * pulse
		if i < 2 and worm_state == WormState.EMERGE_WARNING:
			crest_h *= 1.35

		for c in range(cols):
			var wx := pt.x + side.x * (offsets[c] * half_w)
			var wz := pt.z + side.z * (offsets[c] * half_w)
			var gy := _get_world_height(wx, wz, ws)
			var hy := crest_h * prof_h[c] if prof_h[c] > 0.0 else prof_h[c]
			var idx := i * cols + c
			verts[idx] = Vector3(wx, gy + hy, wz)
			var nrm := (side * (offsets[c] * 0.65) + Vector3.UP).normalized()
			normals[idx] = nrm
			uvs[idx] = Vector2(float(c) / float(cols - 1), u_t)

	var indices := PackedInt32Array()
	indices.resize((n_pts - 1) * (cols - 1) * 6)
	var k := 0
	for i in range(n_pts - 1):
		for c in range(cols - 1):
			var a := i * cols + c
			var b := i * cols + (c + 1)
			var d := (i + 1) * cols + c
			var e := (i + 1) * cols + (c + 1)
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = e
			indices[k + 3] = a; indices[k + 4] = e; indices[k + 5] = d
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_wake_ridge_mesh.clear_surfaces()
	_wake_ridge_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
