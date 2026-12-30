extends Node3D

## Autonomous Drift Stalker predator AI with patrol, chase, door-aware Dropship entry,
## anti-camping disengage, and telegraphed Corrosive Vomit attacks that damage both Players and Rovers.

enum AIState { PATROL, CHASE, WINDUP, COOLDOWN }

const PATROL_SPEED: float = 4.6
const CHASE_SPEED: float = 6.0
const COOLDOWN_STALK_SPEED: float = 4.2
const SIGHT_RANGE_DAY: float = 34.0
const SIGHT_RANGE_NIGHT: float = 44.0
const LIGHT_DETECTION_BONUS: float = 10.0
const LOS_LOST_GIVEUP_SEC: float = 2.5
const TRAIL_LOST_COOLDOWN_SEC: float = 4.0
const SPIT_MIN_RANGE: float = 2.4
const SPIT_MAX_RANGE: float = 19.5
const WINDUP_DURATION: float = 0.72
const COOLDOWN_DURATION: float = 2.85
const VOMIT_PROJECTILE_SPEED: float = 23.0
const VOMIT_GRAVITY: float = 9.2
const PLAYER_DIRECT_DAMAGE: float = 16.0
const PLAYER_NAUSEA_SECONDS: float = 7.0
const ROVER_DIRECT_DAMAGE: float = 18.0
const ROVER_CORROSIVE_DPS: float = 3.0
const ROVER_CORROSIVE_DURATION: float = 4.0
const POOL_DURATION: float = 5.5
const POOL_RADIUS: float = 2.35
const POOL_PLAYER_DPS: float = 7.0
const POOL_ROVER_DPS: float = 8.0
const DOOR_BLOCKED_GIVEUP_SEC: float = 3.0
const SHIP_DISENGAGE_COOLDOWN_SEC: float = 22.0
const PATROL_MIN_SHIP_CLEAR: float = 75.0
const DISENGAGE_MIN_SHIP_CLEAR: float = 120.0

@export var ai_state: int = AIState.PATROL

var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _patrol_target := Vector2.ZERO
var _state_timer: float = 0.0
var _target_player: Node3D = null
var _last_known_target_pos := Vector3.ZERO
var _aim_point := Vector3.ZERO
var _projectiles: Array[Dictionary] = []
var _pools: Array[Dictionary] = []
var _door_blocked_timer: float = 0.0
var _ship_disengage_timer: float = 0.0
var _lost_sight_timer: float = 0.0
var _chase_cooldown_timer: float = 0.0
var _inside_cabin: bool = false

static var _acid_pool_tex: ImageTexture = null
static var _acid_glob_tex: ImageTexture = null

@onready var body: Node3D = $StalkerVisual/StalkerRoot/StalkerBody
@onready var maw_light: OmniLight3D = get_node_or_null("MawGlowLight") as OmniLight3D
@onready var tendrils: Array[Node3D] = [
	$StalkerVisual/StalkerRoot/StalkerBody/TendrilFrontL,
	$StalkerVisual/StalkerRoot/StalkerBody/TendrilFrontR,
	$StalkerVisual/StalkerRoot/StalkerBody/TendrilMidL,
	$StalkerVisual/StalkerRoot/StalkerBody/TendrilMidR,
	$StalkerVisual/StalkerRoot/StalkerBody/TendrilRearL,
	$StalkerVisual/StalkerRoot/StalkerBody/TendrilRearR,
]
var _spit_audio: AudioStreamPlayer3D = null
var _windup_stream: AudioStreamWAV = null
var _spit_stream: AudioStreamWAV = null
var _splash_stream: AudioStreamWAV = null


func _ready() -> void:
	add_to_group("radar_monsters")
	add_to_group("drift_stalkers")
	if maw_light != null and body != null and maw_light.get_parent() != body:
		maw_light.reparent(body, false)
	_rng.seed = abs(hash("%s:%d" % [name, Time.get_ticks_usec()]))
	_init_audio()
	_pick_new_patrol_target()


func _init_audio() -> void:
	_windup_stream = _make_synth_wav(165.0, 290.0, 0.45, true)
	_spit_stream = _make_synth_wav(440.0, 145.0, 0.34, false)
	_splash_stream = _make_synth_wav(280.0, 110.0, 0.38, false)
	_spit_audio = AudioStreamPlayer3D.new()
	_spit_audio.name = "StalkerAudio"
	_spit_audio.max_distance = 52.0
	_spit_audio.volume_db = 1.0
	add_child(_spit_audio)


func _make_synth_wav(f0: float, f1: float, dur: float, rising: bool) -> AudioStreamWAV:
	var rate := 22050
	var count := maxi(128, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 3133
	for i in range(count):
		var u := float(i) / float(count)
		var env := minf(1.0, u / 0.06) * (u if rising else exp(-u * 3.8))
		var freq := lerpf(f0, f1, u)
		var growl := sin(TAU * freq * (float(i) / float(rate))) * 0.55
		var fizz := r.randf_range(-1.0, 1.0) * 0.42
		pcm.encode_s16(i * 2, clampi(int(clampf((growl + fizz) * env, -1.0, 1.0) * 29000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _is_authoritative() -> bool:
	return multiplayer == null or not multiplayer.has_multiplayer_peer() or multiplayer.is_server()


func _process(delta: float) -> void:
	_animate_visuals(delta)
	_step_client_vomit_fx(delta)


func _physics_process(delta: float) -> void:
	if not _is_authoritative() or not is_inside_tree():
		return
	var ws := get_tree().get_first_node_in_group("world_sector")
	_step_ai(delta, ws)
	_step_server_projectiles(delta)
	_step_server_pools(delta)


func _animate_visuals(delta: float) -> void:
	var rate_mult := 2.25 if (ai_state == AIState.CHASE or ai_state == AIState.WINDUP) else 1.25
	_t += delta * rate_mult
	if body != null:
		var windup_lean := -0.22 if ai_state == AIState.WINDUP else 0.0
		var cabin_crouch := -0.24 if _inside_cabin else 0.0
		body.position.y = sin(_t * 1.45) * 0.14 + cabin_crouch + (0.18 if ai_state == AIState.WINDUP else 0.0)
		body.rotation.z = sin(_t * 0.85) * 0.06
		body.rotation.x = lerpf(body.rotation.x, cos(_t * 1.1) * 0.05 + windup_lean, minf(1.0, delta * 10.0))

	for i in range(tendrils.size()):
		var tendril := tendrils[i]
		if tendril == null:
			continue
		var phase := _t * 1.9 + float(i) * 1.15
		tendril.rotation.x = sin(phase) * (0.24 if ai_state == AIState.CHASE else 0.16)
		tendril.rotation.z = cos(phase * 0.82) * 0.15

	if maw_light != null:
		if ai_state == AIState.WINDUP:
			maw_light.light_color = Color(0.38, 1.0, 0.22)
			maw_light.light_energy = 2.6 + 1.1 * sin(_t * 18.0)
			maw_light.omni_range = 7.5
		elif ai_state == AIState.CHASE:
			maw_light.light_color = Color(1.0, 0.34, 0.14)
			maw_light.light_energy = 1.45
			maw_light.omni_range = 5.5
		else:
			maw_light.light_color = Color(0.95, 0.16, 0.08)
			maw_light.light_energy = 0.72
			maw_light.omni_range = 4.2


func _get_world_height(x: float, z: float, ws: Node) -> float:
	if ws != null and ws.has_method("sample_height"):
		return float(ws.call("sample_height", x, z))
	return global_position.y


func _get_dropship_pos2(ws: Node) -> Vector2:
	if ws != null:
		var dp: Variant = ws.get("DROPSHIP_POS")
		if dp is Vector2:
			return dp as Vector2
	return Vector2(0.0, 17.0)


func _get_dropship_node(ws: Node) -> Node3D:
	if ws != null:
		var ds := ws.get_node_or_null("DropshipSAR") as Node3D
		if ds != null:
			return ds
	if is_inside_tree():
		return get_tree().get_first_node_in_group("radar_home") as Node3D
	return null


func _is_dropship_door_open(ws: Node) -> bool:
	var ship := _get_dropship_node(ws)
	if ship == null:
		return true
	var dsys := ship.get_node_or_null("DropshipDoorSystem")
	if dsys == null:
		return true
	return bool(dsys.get("is_door_open"))


func _to_dropship_local(world_p: Vector3, ws: Node) -> Vector3:
	var ship := _get_dropship_node(ws)
	if ship != null:
		return ship.global_transform.affine_inverse() * world_p
	var fallback_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), Vector3(0.0, 0.0, 17.0))
	return fallback_xf.affine_inverse() * world_p


func _from_dropship_local(local_p: Vector3, ws: Node) -> Vector3:
	var ship := _get_dropship_node(ws)
	if ship != null:
		return ship.global_transform * local_p
	var fallback_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), Vector3(0.0, 0.0, 17.0))
	return fallback_xf * local_p


func _is_point_in_dropship_cabin(world_p: Vector3, ws: Node) -> bool:
	var lp := _to_dropship_local(world_p, ws)
	return absf(lp.x) <= 2.15 and lp.z >= -3.6 and lp.z <= 7.05


func _get_walk_height(x: float, z: float, ws: Node) -> float:
	var ty := _get_world_height(x, z, ws)
	var ship := _get_dropship_node(ws)
	if ship == null:
		return ty
	if ws != null and bool(ws.get("is_dropship_descending")):
		return ty
	var lp := _to_dropship_local(Vector3(x, ty, z), ws)
	var deck_y := ship.global_position.y + 0.52
	if absf(lp.x) <= 2.25 and lp.z >= -3.6 and lp.z <= 7.05:
		return maxf(ty, deck_y)
	if absf(lp.x) <= 1.85 and lp.z > 7.05 and lp.z <= 9.2:
		var ramp_t := clampf((9.2 - lp.z) / 2.15, 0.0, 1.0)
		return maxf(ty, lerpf(ty, deck_y, ramp_t))
	return ty


func _disengage_from_dropship(ws: Node) -> void:
	_target_player = null
	_door_blocked_timer = 0.0
	_lost_sight_timer = 0.0
	_ship_disengage_timer = SHIP_DISENGAGE_COOLDOWN_SEC
	ai_state = AIState.PATROL
	_pick_new_patrol_target(ws, DISENGAGE_MIN_SHIP_CLEAR)


func _lose_target_trail(ws: Node) -> void:
	_target_player = null
	_door_blocked_timer = 0.0
	_lost_sight_timer = 0.0
	_chase_cooldown_timer = TRAIL_LOST_COOLDOWN_SEC
	ai_state = AIState.PATROL
	_pick_new_patrol_target(ws)


func _step_ai(delta: float, ws: Node) -> void:
	_ship_disengage_timer = maxf(0.0, _ship_disengage_timer - delta)
	_chase_cooldown_timer = maxf(0.0, _chase_cooldown_timer - delta)
	_inside_cabin = _is_point_in_dropship_cabin(global_position, ws)
	var prev_target := _target_player
	_target_player = _find_best_target(ws)
	if is_instance_valid(_target_player) and _target_player != prev_target:
		_last_known_target_pos = _compute_lead_aim_point(_target_player)
		_lost_sight_timer = 0.0
	elif is_instance_valid(prev_target) and _target_player == null:
		_lost_sight_timer = 0.0
		_chase_cooldown_timer = maxf(_chase_cooldown_timer, TRAIL_LOST_COOLDOWN_SEC)
	var door_open := _is_dropship_door_open(ws)

	if ai_state == AIState.WINDUP:
		_state_timer -= delta
		if is_instance_valid(_target_player):
			_aim_point = _compute_lead_aim_point(_target_player)
			_face_point_xz(_aim_point, delta * 9.0)
		if _state_timer <= 0.0:
			_fire_corrosive_vomit(_aim_point)
			ai_state = AIState.COOLDOWN
			_state_timer = COOLDOWN_DURATION
		return

	if ai_state == AIState.COOLDOWN:
		_state_timer -= delta
		if _state_timer <= 0.0:
			ai_state = AIState.CHASE if is_instance_valid(_target_player) else AIState.PATROL

	if is_instance_valid(_target_player):
		if ai_state == AIState.PATROL:
			ai_state = AIState.CHASE
		var t_pos := _compute_lead_aim_point(_target_player)
		var d_xz := Vector2(t_pos.x - global_position.x, t_pos.z - global_position.z).length()
		var target_in_cab := _is_point_in_dropship_cabin(t_pos, ws) or (_target_player.has_method("is_in_cabin") and bool(_target_player.call("is_in_cabin")))
		var has_los := _has_line_of_sight(t_pos)
		var track_pos := t_pos

		# Prevent camping outside closed doors: lose interest after a brief snarl & wander away
		if target_in_cab and not _inside_cabin and not door_open:
			_door_blocked_timer += delta
			if _door_blocked_timer >= DOOR_BLOCKED_GIVEUP_SEC:
				_disengage_from_dropship(ws)
				return
		else:
			_door_blocked_timer = maxf(0.0, _door_blocked_timer - delta * 2.0)
			if has_los:
				_lost_sight_timer = 0.0
				_last_known_target_pos = t_pos
			else:
				_lost_sight_timer += delta
				track_pos = _last_known_target_pos
				var dist_last2 := Vector2(_last_known_target_pos.x - global_position.x, _last_known_target_pos.z - global_position.z).length()
				if _lost_sight_timer >= LOS_LOST_GIVEUP_SEC or dist_last2 <= 2.5:
					_lose_target_trail(ws)
					return

		var move_spd := COOLDOWN_STALK_SPEED if ai_state == AIState.COOLDOWN else CHASE_SPEED
		var goal2 := _resolve_navigation_goal2(track_pos, target_in_cab and has_los, door_open, ws)
		if d_xz > 4.2 or goal2.distance_to(Vector2(t_pos.x, t_pos.z)) > 0.5:
			_steer_toward_xz(goal2, move_spd, delta, ws)
		else:
			_face_point_xz(t_pos, delta * 7.5)

		if ai_state == AIState.CHASE and d_xz >= SPIT_MIN_RANGE and d_xz <= SPIT_MAX_RANGE and has_los and (not target_in_cab or door_open or _inside_cabin):
			ai_state = AIState.WINDUP
			_state_timer = WINDUP_DURATION
			_aim_point = t_pos
			if multiplayer != null and multiplayer.has_multiplayer_peer():
				_rpc_play_windup.rpc()
			else:
				_play_windup_local()
		return

	# PATROL
	_door_blocked_timer = 0.0
	ai_state = AIState.PATROL
	var cur2 := Vector2(global_position.x, global_position.z)
	if cur2.distance_to(_patrol_target) < 5.0:
		_pick_new_patrol_target(ws)
	if _inside_cabin:
		if not door_open:
			return
		var door_out := _from_dropship_local(Vector3(0.0, 0.0, 8.8), ws)
		_steer_toward_xz(Vector2(door_out.x, door_out.z), PATROL_SPEED, delta, ws)
		return
	var pgoal2 := _resolve_navigation_goal2(Vector3(_patrol_target.x, 0.0, _patrol_target.y), false, door_open, ws)
	_steer_toward_xz(pgoal2, PATROL_SPEED, delta, ws)


func _resolve_navigation_goal2(target_w: Vector3, target_in_cab: bool, door_open: bool, ws: Node) -> Vector2:
	var raw_goal := Vector2(target_w.x, target_w.z)
	var s_lp := _to_dropship_local(global_position, ws)
	var doorway_w := _from_dropship_local(Vector3(0.0, 0.0, 8.4), ws)
	var doorway2 := Vector2(doorway_w.x, doorway_w.z)

	if target_in_cab and not _inside_cabin:
		if s_lp.z < 7.2 and absf(s_lp.x) < 4.4:
			var side_x := 4.4 if s_lp.x >= 0.0 else -4.4
			var side_w := _from_dropship_local(Vector3(side_x, 0.0, 8.4), ws)
			return Vector2(side_w.x, side_w.z)
		if not door_open:
			var outside_door_w := _from_dropship_local(Vector3(clampf(s_lp.x, -1.1, 1.1), 0.0, 8.5), ws)
			return Vector2(outside_door_w.x, outside_door_w.z)
		if absf(s_lp.x) > 1.05 or s_lp.z > 8.9:
			return doorway2
		return raw_goal

	if _inside_cabin and not target_in_cab:
		if door_open:
			return doorway2
	return raw_goal


func _find_best_target(ws: Node) -> Node3D:
	if _chase_cooldown_timer > 0.0:
		return null
	var best: Node3D = null
	var best_d := INF
	var is_night := false
	if ws != null and ws.has_method("get_time_hours"):
		is_night = float(ws.call("get_time_hours")) >= 18.0
	var base_range := SIGHT_RANGE_NIGHT if is_night else SIGHT_RANGE_DAY
	var door_open := _is_dropship_door_open(ws)

	for node in get_tree().get_nodes_in_group("players"):
		if not (node is Node3D) or not is_instance_valid(node) or bool(node.get("is_dead")):
			continue
		var p3 := (node as Node3D).global_position
		var in_cab := (node.has_method("is_in_cabin") and bool(node.call("is_in_cabin"))) or _is_point_in_dropship_cabin(p3, ws)
		if in_cab:
			if _ship_disengage_timer > 0.0 and not _inside_cabin:
				continue
			# Sealed behind closed blast doors: keep tracking briefly only if already mid-chase so disengage plays out
			if not door_open and not _inside_cabin and _target_player != node:
				continue
		var d := Vector2(p3.x - global_position.x, p3.z - global_position.z).length()
		var max_r := base_range
		if bool(node.get("flashlight_on")):
			max_r += LIGHT_DETECTION_BONUS
		elif bool(node.get("is_driving_rover")):
			max_r += LIGHT_DETECTION_BONUS
		if in_cab and door_open and not _inside_cabin and not _has_line_of_sight(p3 + Vector3.UP * 1.05):
			continue
		if _target_player != node and not _has_line_of_sight(p3 + Vector3.UP * 1.05):
			continue
		if d <= max_r and d < best_d:
			best_d = d
			best = node as Node3D
	return best


func _compute_lead_aim_point(target: Node3D) -> Vector3:
	var pos := target.global_position + Vector3.UP * 1.05
	var target_vel := Vector3.ZERO
	if bool(target.get("is_driving_rover")) or bool(target.get("is_passenger_rover")):
		var rv: Variant = target.call("_resolve_active_rover") if target.has_method("_resolve_active_rover") else null
		if rv is CharacterBody3D:
			pos = (rv as Node3D).global_position + Vector3.UP * 0.85
			target_vel = (rv as CharacterBody3D).velocity
	elif target is CharacterBody3D:
		target_vel = (target as CharacterBody3D).velocity
	var dist := global_position.distance_to(pos)
	var flight_t := clampf(dist / VOMIT_PROJECTILE_SPEED, 0.0, 0.65)
	return pos + target_vel * (flight_t * 0.55)


func _has_line_of_sight(target_pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	var from_pt := global_position + Vector3.UP * 2.05
	var dir := target_pos - from_pt
	if dir.length_squared() < 0.25:
		return true
	var q := PhysicsRayQueryParameters3D.create(from_pt, target_pos - dir.normalized() * 0.9, 1)
	var excludes: Array[RID] = []
	for p in get_tree().get_nodes_in_group("players"):
		if p is CollisionObject3D:
			excludes.append((p as CollisionObject3D).get_rid())
	for rv in get_tree().get_nodes_in_group("rovers"):
		if rv is CollisionObject3D:
			excludes.append((rv as CollisionObject3D).get_rid())
	q.exclude = excludes
	return space.intersect_ray(q).is_empty()


func _pick_new_patrol_target(ws: Node = null, min_ship_clear: float = PATROL_MIN_SHIP_CLEAR) -> void:
	var cur2 := Vector2(global_position.x, global_position.z)
	var ship2 := _get_dropship_pos2(ws)
	for _i in range(16):
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(65.0, 175.0)
		var cand := (ship2 if min_ship_clear > PATROL_MIN_SHIP_CLEAR else cur2) + Vector2(cos(ang), sin(ang)) * dist
		if min_ship_clear > PATROL_MIN_SHIP_CLEAR:
			cand = ship2 + Vector2(cos(ang), sin(ang)) * _rng.randf_range(min_ship_clear, min_ship_clear + 140.0)
		if cand.distance_to(ship2) < min_ship_clear or cand.distance_to(ship2) > 900.0:
			continue
		if ws != null and ws.has_method("is_point_in_pond") and bool(ws.call("is_point_in_pond", cand.x, cand.y, 4.0)):
			continue
		_patrol_target = cand
		return
	var away := (cur2 - ship2).normalized() if cur2.distance_to(ship2) > 1.0 else Vector2.RIGHT
	_patrol_target = ship2 + away * clampf(cur2.distance_to(ship2), min_ship_clear, 620.0)


func _is_blocked_by_dropship_hull(next2: Vector2, ws: Node) -> bool:
	var ship := _get_dropship_node(ws)
	if ship == null or (ws != null and bool(ws.get("is_dropship_descending"))):
		return false
	var cur_lp := _to_dropship_local(global_position, ws)
	var next_lp := _to_dropship_local(Vector3(next2.x, ship.global_position.y, next2.y), ws)
	var door_open := _is_dropship_door_open(ws)
	# Solid side/rear walls & door bulkhead band
	var in_hull_box := absf(next_lp.x) <= 2.95 and next_lp.z >= -4.2 and next_lp.z <= 7.45
	if not in_hull_box:
		return false
	var in_interior := absf(next_lp.x) <= 1.85 and next_lp.z >= -3.35 and next_lp.z <= 6.85
	var in_open_doorway := door_open and absf(next_lp.x) <= 1.15 and next_lp.z >= 6.65 and next_lp.z <= 7.55
	if in_interior and (absf(cur_lp.x) <= 1.95 and cur_lp.z >= -3.45 and cur_lp.z <= 7.55):
		return false
	if in_open_doorway:
		return false
	# Entering interior directly through open doorway corridor
	if door_open and in_interior and absf(cur_lp.x) <= 1.25 and cur_lp.z >= 6.65:
		return false
	return true


func _steer_toward_xz(goal2: Vector2, speed: float, delta: float, ws: Node) -> void:
	var cur2 := Vector2(global_position.x, global_position.z)
	var to_goal := goal2 - cur2
	if to_goal.length_squared() < 0.04:
		return
	var step_dir := to_goal.normalized()
	var step_len := minf(to_goal.length(), speed * delta)
	var next2 := cur2 + step_dir * step_len
	if _is_blocked_by_dropship_hull(next2, ws):
		var tang_a := cur2 + Vector2(-step_dir.y, step_dir.x) * (step_len * 0.85)
		var tang_b := cur2 + Vector2(step_dir.y, -step_dir.x) * (step_len * 0.85)
		var d_a := tang_a.distance_squared_to(goal2)
		var d_b := tang_b.distance_squared_to(goal2)
		var first_t := tang_a if d_a <= d_b else tang_b
		var second_t := tang_b if d_a <= d_b else tang_a
		if not _is_blocked_by_dropship_hull(first_t, ws):
			next2 = first_t
		elif not _is_blocked_by_dropship_hull(second_t, ws):
			next2 = second_t
		else:
			_face_point_xz(Vector3(goal2.x, global_position.y, goal2.y), delta * 6.5)
			return
	var walk_y := _get_walk_height(next2.x, next2.y, ws)
	var target_pos := Vector3(next2.x, walk_y, next2.y)
	_face_point_xz(target_pos, delta * 6.5)
	global_position = target_pos


func _face_point_xz(pt: Vector3, weight: float) -> void:
	var dx := pt.x - global_position.x
	var dz := pt.z - global_position.z
	if dx * dx + dz * dz < 0.001:
		return
	var target_yaw := atan2(-dx, -dz)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


@rpc("authority", "call_local", "unreliable")
func _rpc_play_windup() -> void:
	_play_windup_local()


func _play_windup_local() -> void:
	if _spit_audio != null and _windup_stream != null and is_inside_tree():
		_spit_audio.stream = _windup_stream
		_spit_audio.pitch_scale = _rng.randf_range(0.92, 1.08)
		_spit_audio.play()


func _fire_corrosive_vomit(target_pos: Vector3) -> void:
	var origin := global_position + (-global_basis.z) * 0.85 + Vector3.UP * 2.02
	var to_t := target_pos - origin
	var horiz := Vector2(to_t.x, to_t.z).length()
	var t_flight := clampf(horiz / VOMIT_PROJECTILE_SPEED, 0.12, 1.15)
	var vel := Vector3(
		to_t.x / t_flight,
		(to_t.y + 0.5 * VOMIT_GRAVITY * t_flight * t_flight) / t_flight,
		to_t.z / t_flight,
	)
	_projectiles.append({"pos": origin, "vel": vel, "age": 0.0, "max_age": 1.6})
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_spawn_vomit_fx.rpc(origin, vel)
	else:
		_spawn_vomit_visual(origin, vel)


@rpc("authority", "call_local", "unreliable")
func _rpc_spawn_vomit_fx(origin: Vector3, vel: Vector3) -> void:
	_spawn_vomit_visual(origin, vel)


func _get_corrosive_glob_texture() -> ImageTexture:
	if _acid_glob_tex != null:
		return _acid_glob_tex
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var u := float(x) / float(sz)
			var v := float(y) / float(sz)
			var swirl := sin((u * 3.0 + v * 2.0) * TAU) * 0.5 + cos((u * 5.0 - v * 4.0) * TAU) * 0.35
			var n := clampf(0.5 + 0.45 * swirl, 0.0, 1.0)
			var col := Color(0.22, 0.62, 0.08).lerp(Color(0.76, 1.0, 0.24), n)
			img.set_pixel(x, y, col)
	_acid_glob_tex = ImageTexture.create_from_image(img)
	return _acid_glob_tex


func _get_corrosive_pool_texture() -> ImageTexture:
	if _acid_pool_tex != null:
		return _acid_pool_tex
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bubbles: Array[Vector3] = [
		Vector3(0.08, -0.14, 0.16),
		Vector3(-0.24, 0.18, 0.14),
		Vector3(0.32, 0.24, 0.12),
		Vector3(-0.18, -0.34, 0.11),
		Vector3(0.0, 0.04, 0.22),
		Vector3(0.42, -0.18, 0.10),
		Vector3(-0.44, -0.05, 0.11),
	]
	for y in range(sz):
		var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var ang := atan2(v, u)
			var edge_wobble := (
				0.13 * sin(ang * 5.0 + 0.6)
				+ 0.08 * cos(ang * 8.0 - 1.1)
				+ 0.05 * sin(ang * 13.0 + 2.3)
			)
			var nr := r / maxf(0.25, 0.88 + edge_wobble)
			var streak := 0.5 + 0.5 * sin(u * 9.5 + sin(v * 7.2) * 1.4) * cos(v * 8.5 - u * 4.2)
			var vein := 0.5 + 0.5 * sin(r * 16.0 - ang * 3.0 + streak * 2.5)
			var bubble_boost := 0.0
			for b in bubbles:
				var bd := Vector2(u - b.x, v - b.y).length() / b.z
				if bd < 1.0:
					var rim := smoothstep(0.45, 0.88, bd) * (1.0 - smoothstep(0.88, 1.0, bd))
					var core_b := (1.0 - smoothstep(0.0, 0.72, bd)) * 0.55
					bubble_boost = maxf(bubble_boost, rim * 0.95 + core_b)
			var alpha := (1.0 - smoothstep(0.68, 1.0, nr)) * clampf(0.76 + 0.24 * streak, 0.0, 1.0)
			alpha = clampf(alpha - smoothstep(0.55, 0.98, nr) * (1.0 - streak) * 0.35, 0.0, 1.0)
			var base_dark := Color(0.14, 0.34, 0.05, alpha)
			var acid_mid := Color(0.36, 0.82, 0.10, alpha)
			var bile_bright := Color(0.74, 1.0, 0.24, alpha)
			var mix_t := clampf((1.0 - nr * 0.85) * 0.55 + vein * 0.35 + streak * 0.20, 0.0, 1.0)
			var col := base_dark.lerp(acid_mid, smoothstep(0.15, 0.68, mix_t))
			col = col.lerp(bile_bright, clampf(bubble_boost + smoothstep(0.68, 1.0, mix_t) * 0.55, 0.0, 1.0))
			col.a = alpha
			img.set_pixel(x, y, col)
	_acid_pool_tex = ImageTexture.create_from_image(img)
	return _acid_pool_tex


func _build_contour_pool_mesh(pos: Vector3, ws: Node) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var phase := fmod(absf(pos.x * 0.73 + pos.z * 1.19), TAU)
	var base_walk_y := _get_walk_height(pos.x, pos.z, ws)
	var snap_to_surface := absf(pos.y - base_walk_y) <= 1.15
	var rings := 5
	var segs := 22

	var ring_pts: Array = []
	for r_i in range(rings):
		var frac := float(r_i + 1) / float(rings)
		var ring_list: Array[Vector3] = []
		for s_i in range(segs):
			var ang := float(s_i) / float(segs) * TAU
			var splatter := 1.0 + (0.14 * sin(ang * 4.0 + phase) + 0.08 * cos(ang * 7.0 - phase * 1.4)) * frac
			var rad := POOL_RADIUS * frac * splatter
			var ox := cos(ang) * rad
			var oz := sin(ang) * rad
			var wx := pos.x + ox
			var wz := pos.z + oz
			var wy := _get_walk_height(wx, wz, ws) + 0.036 if snap_to_surface else pos.y + 0.036
			ring_list.append(Vector3(ox, wy - pos.y, oz))
		ring_pts.append(ring_list)

	var center_y := (_get_walk_height(pos.x, pos.z, ws) + 0.040 - pos.y) if snap_to_surface else 0.040
	var center_v := Vector3(0.0, center_y, 0.0)

	var sample_normal := func(ox: float, oz: float) -> Vector3:
		if not snap_to_surface:
			return Vector3.UP
		var eps := 0.25
		var hl := _get_walk_height(pos.x + ox - eps, pos.z + oz, ws)
		var hr := _get_walk_height(pos.x + ox + eps, pos.z + oz, ws)
		var hu := _get_walk_height(pos.x + ox, pos.z + oz - eps, ws)
		var hd := _get_walk_height(pos.x + ox, pos.z + oz + eps, ws)
		return Vector3(hl - hr, 2.0 * eps, hu - hd).normalized()

	var uv_from_xz := func(v: Vector3) -> Vector2:
		var scale := 1.0 / (POOL_RADIUS * 2.35)
		return Vector2(0.5 + v.x * scale, 0.5 + v.z * scale)

	# Inner fan
	var r0: Array = ring_pts[0]
	var n_c: Vector3 = sample_normal.call(0.0, 0.0)
	for s_i in range(segs):
		var s_next := (s_i + 1) % segs
		var p1: Vector3 = r0[s_i]
		var p2: Vector3 = r0[s_next]
		st.set_normal(n_c)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(center_v)
		st.set_normal(sample_normal.call(p1.x, p1.z))
		st.set_uv(uv_from_xz.call(p1))
		st.add_vertex(p1)
		st.set_normal(sample_normal.call(p2.x, p2.z))
		st.set_uv(uv_from_xz.call(p2))
		st.add_vertex(p2)

	# Outer concentric rings hugging terrain contour
	for r_i in range(rings - 1):
		var cur_r: Array = ring_pts[r_i]
		var nxt_r: Array = ring_pts[r_i + 1]
		for s_i in range(segs):
			var s_next := (s_i + 1) % segs
			var a: Vector3 = cur_r[s_i]
			var b: Vector3 = cur_r[s_next]
			var c: Vector3 = nxt_r[s_next]
			var d: Vector3 = nxt_r[s_i]
			var na: Vector3 = sample_normal.call(a.x, a.z)
			var nb: Vector3 = sample_normal.call(b.x, b.z)
			var nc: Vector3 = sample_normal.call(c.x, c.z)
			var nd: Vector3 = sample_normal.call(d.x, d.z)

			st.set_normal(na)
			st.set_uv(uv_from_xz.call(a))
			st.add_vertex(a)
			st.set_normal(nd)
			st.set_uv(uv_from_xz.call(d))
			st.add_vertex(d)
			st.set_normal(nc)
			st.set_uv(uv_from_xz.call(c))
			st.add_vertex(c)

			st.set_normal(na)
			st.set_uv(uv_from_xz.call(a))
			st.add_vertex(a)
			st.set_normal(nc)
			st.set_uv(uv_from_xz.call(c))
			st.add_vertex(c)
			st.set_normal(nb)
			st.set_uv(uv_from_xz.call(b))
			st.add_vertex(b)

	return st.commit()


func _spawn_vomit_visual(origin: Vector3, vel: Vector3) -> void:
	if _spit_audio != null and _spit_stream != null and is_inside_tree():
		_spit_audio.stream = _spit_stream
		_spit_audio.pitch_scale = _rng.randf_range(0.90, 1.12)
		_spit_audio.play()
	var glob := Node3D.new()
	glob.name = "CorrosiveVomitGlobFX"
	glob.position = origin

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_corrosive_glob_texture()
	mat.albedo_color = Color(0.75, 1.0, 0.34)
	mat.roughness = 0.08
	mat.emission_enabled = true
	mat.emission_texture = _get_corrosive_glob_texture()
	mat.emission = Color(0.36, 0.94, 0.14)
	mat.emission_energy_multiplier = 2.1

	var core_mi := MeshInstance3D.new()
	var core_sph := SphereMesh.new()
	core_sph.radius = 0.19
	core_sph.height = 0.38
	core_sph.radial_segments = 10
	core_sph.rings = 6
	core_sph.material = mat
	core_mi.mesh = core_sph
	core_mi.scale = Vector3(0.85, 0.80, 1.48)
	glob.add_child(core_mi)

	for offset_v in [Vector3(0.11, -0.06, 0.24), Vector3(-0.10, 0.07, 0.29)]:
		var sub_mi := MeshInstance3D.new()
		var sub_sph := SphereMesh.new()
		sub_sph.radius = 0.085
		sub_sph.height = 0.17
		sub_sph.radial_segments = 7
		sub_sph.rings = 4
		sub_sph.material = mat
		sub_mi.mesh = sub_sph
		sub_mi.position = offset_v
		glob.add_child(sub_mi)

	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.20)
	light.light_energy = 1.65
	light.omni_range = 4.6
	glob.add_child(light)
	var fx_parent := get_parent() if get_parent() != null else self
	fx_parent.add_child(glob)
	if vel.length_squared() > 0.1 and glob.is_inside_tree():
		var dir_v := vel.normalized()
		var up_v := Vector3.FORWARD if absf(dir_v.dot(Vector3.UP)) > 0.98 else Vector3.UP
		glob.look_at(origin + dir_v, up_v)
	glob.set_meta("vel", vel)
	glob.set_meta("age", 0.0)
	glob.add_to_group("_active_vomit_fx")


func _step_client_vomit_fx(delta: float) -> void:
	for fx in get_tree().get_nodes_in_group("_active_vomit_fx"):
		if not is_instance_valid(fx) or not (fx is Node3D):
			continue
		var f3 := fx as Node3D
		var age := float(f3.get_meta("age", 0.0)) + delta
		var vel: Vector3 = f3.get_meta("vel", Vector3.ZERO)
		vel.y -= VOMIT_GRAVITY * delta
		f3.position += vel * delta
		if vel.length_squared() > 0.1:
			var dir_v := vel.normalized()
			var up_v := Vector3.FORWARD if absf(dir_v.dot(Vector3.UP)) > 0.98 else Vector3.UP
			f3.look_at(f3.position + dir_v, up_v)
		f3.set_meta("vel", vel)
		f3.set_meta("age", age)
		if age >= 1.25:
			f3.queue_free()


func _step_server_projectiles(delta: float) -> void:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		var age: float = float(p["age"]) + delta
		p["age"] = age
		if age > float(p["max_age"]):
			_projectiles.remove_at(i)
			continue
		var pos: Vector3 = p["pos"]
		var vel: Vector3 = p["vel"]
		vel.y -= VOMIT_GRAVITY * delta
		var next_pos: Vector3 = pos + vel * delta
		p["pos"] = next_pos
		p["vel"] = vel

		# Check Rover chassis hit first
		var hit_done := false
		for rv in get_tree().get_nodes_in_group("rovers"):
			if not (rv is Node3D) or not is_instance_valid(rv):
				continue
			var rpos := (rv as Node3D).global_position + Vector3.UP * 0.72
			if next_pos.distance_to(rpos) <= 1.38:
				if rv.has_method("apply_corrosive_hit"):
					rv.call("apply_corrosive_hit", ROVER_DIRECT_DAMAGE, ROVER_CORROSIVE_DPS, ROVER_CORROSIVE_DURATION)
				# Also splash exposed riders inside the open-frame Rover
				for rider in get_tree().get_nodes_in_group("players"):
					if rider is Node3D and not bool(rider.get("is_dead")) and (rider as Node3D).global_position.distance_to(next_pos) <= 1.75:
						_damage_player_corrosive(rider, PLAYER_DIRECT_DAMAGE * 0.5, PLAYER_NAUSEA_SECONDS * 0.65)
				_spawn_corrosive_pool(Vector3(rpos.x, _get_world_height(rpos.x, rpos.z, get_tree().get_first_node_in_group("world_sector")), rpos.z))
				hit_done = true
				break

		if not hit_done:
			for pl in get_tree().get_nodes_in_group("players"):
				if not (pl is Node3D) or not is_instance_valid(pl) or bool(pl.get("is_dead")):
					continue
				var pcenter := (pl as Node3D).global_position + Vector3.UP * 0.95
				if next_pos.distance_to(pcenter) <= 0.95:
					_damage_player_corrosive(pl, PLAYER_DIRECT_DAMAGE, PLAYER_NAUSEA_SECONDS)
					_spawn_corrosive_pool(Vector3(pcenter.x, _get_walk_height(pcenter.x, pcenter.z, get_tree().get_first_node_in_group("world_sector")), pcenter.z))
					hit_done = true
					break

		if not hit_done and space != null:
			var q := PhysicsRayQueryParameters3D.create(pos, next_pos, 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"] as Vector3
				# Splash nearby players/rovers within 1.8m of landing impact
				for rv in get_tree().get_nodes_in_group("rovers"):
					if rv is Node3D and (rv as Node3D).global_position.distance_to(hp) <= 2.15 and rv.has_method("apply_corrosive_hit"):
						rv.call("apply_corrosive_hit", ROVER_DIRECT_DAMAGE * 0.65, ROVER_CORROSIVE_DPS, ROVER_CORROSIVE_DURATION)
				for pl in get_tree().get_nodes_in_group("players"):
					if pl is Node3D and not bool(pl.get("is_dead")) and (pl as Node3D).global_position.distance_to(hp) <= 1.85:
						_damage_player_corrosive(pl, PLAYER_DIRECT_DAMAGE * 0.65, PLAYER_NAUSEA_SECONDS * 0.75)
				_spawn_corrosive_pool(hp)
				hit_done = true

		if hit_done:
			_projectiles.remove_at(i)


func _damage_player_corrosive(player: Node, dmg: float, nausea_sec: float) -> void:
	if player == null or bool(player.get("is_dead")):
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_apply_corrosive_hit"):
		player._rpc_apply_corrosive_hit.rpc_id(player.get_multiplayer_authority(), dmg, nausea_sec)
	elif player.has_method("apply_corrosive_hit"):
		player.call("apply_corrosive_hit", dmg, nausea_sec)
	elif player.has_method("take_damage"):
		player.take_damage(dmg)


func _spawn_corrosive_pool(pos: Vector3) -> void:
	_pools.append({"pos": pos, "rem": POOL_DURATION, "tick": 0.0})
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_spawn_acid_pool_fx.rpc(pos)
	else:
		_spawn_acid_pool_visual(pos)


@rpc("authority", "call_local", "unreliable")
func _rpc_spawn_acid_pool_fx(pos: Vector3) -> void:
	_spawn_acid_pool_visual(pos)


func _spawn_acid_pool_visual(pos: Vector3) -> void:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var pool := Node3D.new()
	pool.name = "CorrosiveAcidPoolFX"
	pool.position = pos
	var mi := MeshInstance3D.new()
	var pool_mesh := _build_contour_pool_mesh(pos, ws)
	var tex := _get_corrosive_pool_texture()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.88, 1.0, 0.72, 0.92)
	mat.roughness = 0.10
	mat.metallic = 0.06
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission = Color(0.32, 0.92, 0.14)
	mat.emission_energy_multiplier = 1.45
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.mesh = pool_mesh
	mi.material_override = mat
	pool.add_child(mi)

	# Small bubbling acid blisters scattered over the puddle contour
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.68, 1.0, 0.24, 0.88)
	b_mat.roughness = 0.08
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.46, 0.98, 0.18)
	b_mat.emission_energy_multiplier = 1.9
	b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var b_sph := SphereMesh.new()
	b_sph.radius = 0.11
	b_sph.height = 0.20
	b_sph.radial_segments = 8
	b_sph.rings = 4
	b_sph.material = b_mat
	for _b in range(4):
		var ang := _rng.randf_range(0.0, TAU)
		var rad := _rng.randf_range(0.25, POOL_RADIUS * 0.62)
		var bx := cos(ang) * rad
		var bz := sin(ang) * rad
		var by := _get_walk_height(pos.x + bx, pos.z + bz, ws) - pos.y + 0.04
		var bmi := MeshInstance3D.new()
		bmi.mesh = b_sph
		bmi.position = Vector3(bx, by, bz)
		var bsc := _rng.randf_range(0.65, 1.35)
		bmi.scale = Vector3(bsc, bsc * 0.65, bsc)
		pool.add_child(bmi)

	var fx_parent := get_parent() if get_parent() != null else self
	fx_parent.add_child(pool)

	if _splash_stream != null and is_inside_tree():
		var aud := AudioStreamPlayer3D.new()
		aud.stream = _splash_stream
		aud.max_distance = 32.0
		pool.add_child(aud)
		aud.play()
	var tw := pool.create_tween()
	tw.tween_interval(POOL_DURATION - 0.95)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.95)
	tw.parallel().tween_property(b_mat, "albedo_color:a", 0.0, 0.95)
	tw.chain().tween_callback(pool.queue_free)


func _step_server_pools(delta: float) -> void:
	for i in range(_pools.size() - 1, -1, -1):
		var pool: Dictionary = _pools[i]
		pool["rem"] = float(pool["rem"]) - delta
		if float(pool["rem"]) <= 0.0:
			_pools.remove_at(i)
			continue
		pool["tick"] = float(pool["tick"]) + delta
		if float(pool["tick"]) < 0.35:
			continue
		var dt_step: float = float(pool["tick"])
		pool["tick"] = 0.0
		var ppos: Vector3 = pool["pos"]
		for rv in get_tree().get_nodes_in_group("rovers"):
			if rv is Node3D and is_instance_valid(rv):
				var rpos := (rv as Node3D).global_position
				if Vector2(rpos.x - ppos.x, rpos.z - ppos.z).length() <= POOL_RADIUS + 0.65 and absf(rpos.y - ppos.y) <= 1.8:
					if rv.has_method("take_rover_damage"):
						rv.call("take_rover_damage", POOL_ROVER_DPS * dt_step)
		for pl in get_tree().get_nodes_in_group("players"):
			if pl is Node3D and is_instance_valid(pl) and not bool(pl.get("is_dead")):
				var pp := (pl as Node3D).global_position
				if Vector2(pp.x - ppos.x, pp.z - ppos.z).length() <= POOL_RADIUS and absf(pp.y - ppos.y) <= 1.6:
					_damage_player_corrosive(pl, POOL_PLAYER_DPS * dt_step, 2.5)
