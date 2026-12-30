extends Node3D

## Rare single-client psychological hallucination: an unharmful motionless
## astronaut silhouette standing briefly (~1.15s) in profile to the front-left
## or front-right while walking outdoors during Rain, Thunderstorm, Foggy, or Night.

const ASTRONAUT_SCENE: PackedScene = preload("res://assets/models/char_astronaut.glb")
const APPEAR_DURATION_SEC: float = 1.15
const SESSION_SPAWN_CHANCE: float = 0.45
const MIN_TRIGGER_DELAY_SEC: float = 45.0
const MAX_TRIGGER_DELAY_SEC: float = 220.0

var _enabled: bool = false
var _triggered: bool = false
var _accum_qualifying_sec: float = 0.0
var _trigger_delay_sec: float = 90.0
var _side: int = 1 # +1 = front-right (faces left), -1 = front-left (faces right)
var _active_timer: float = 0.0
var _retry_cooldown: float = 0.0
var _rng := RandomNumberGenerator.new()
var _figure: Node3D = null


func configure_round(p_enabled: bool, p_delay_sec: float, p_side: int) -> void:
	_despawn_figure()
	_enabled = p_enabled
	_triggered = false
	_accum_qualifying_sec = 0.0
	_trigger_delay_sec = maxf(0.0, p_delay_sec)
	_side = 1 if p_side >= 0 else -1
	_active_timer = 0.0
	_retry_cooldown = 0.0
	_rng.randomize()


func reset_round() -> void:
	configure_round(false, 90.0, 1)


func is_active_phantom_visible() -> bool:
	return _figure != null and is_instance_valid(_figure) and _figure.visible


func has_triggered_this_round() -> bool:
	return _triggered


static func is_qualifying_environment(ws: Node) -> bool:
	if ws == null:
		return false
	if ws.has_method("get_weather_weight"):
		var rain_w := float(ws.call("get_weather_weight", 2))
		var storm_w := float(ws.call("get_weather_weight", 3))
		var fog_w := float(ws.call("get_weather_weight", 5))
		if rain_w >= 0.35 or storm_w >= 0.35 or fog_w >= 0.35:
			return true
	if ws.has_method("get_time_hours"):
		var h := fposmod(float(ws.call("get_time_hours")), 24.0)
		if h >= 19.0 or h < 5.0:
			return true
	return false


func step(delta: float, ws: Node, local_player: Node3D) -> void:
	if _triggered:
		if _figure != null and is_instance_valid(_figure):
			_active_timer -= maxf(0.0, delta)
			if _active_timer <= 0.0:
				_despawn_figure()
		return

	if not _enabled or ws == null or local_player == null or not is_instance_valid(local_player):
		return
	if ws.get("is_dropship_descending") == true or ws.get("is_dropship_ascending") == true:
		return
	if local_player.get("is_dead") == true:
		return
	if local_player.has_method("is_in_cabin") and bool(local_player.call("is_in_cabin")):
		return
	if local_player.get("is_driving_rover") == true or local_player.get("is_passenger_rover") == true:
		return
	if not is_qualifying_environment(ws):
		return

	var horiz_speed := 0.0
	if local_player is CharacterBody3D:
		var vel := (local_player as CharacterBody3D).velocity
		horiz_speed = Vector2(vel.x, vel.z).length()
	if horiz_speed < 1.2:
		return

	_accum_qualifying_sec += maxf(0.0, delta)
	if _accum_qualifying_sec < _trigger_delay_sec:
		return

	if _retry_cooldown > 0.0:
		_retry_cooldown = maxf(0.0, _retry_cooldown - delta)
		return

	if not _try_spawn_phantom(ws, local_player, _side):
		_retry_cooldown = 0.35


func trigger_debug_spawn(ws: Node, local_player: Node3D) -> bool:
	if ws == null or local_player == null or not is_instance_valid(local_player):
		return false
	_despawn_figure()
	_triggered = false
	_side = -_side
	if _try_spawn_phantom(ws, local_player, _side, false):
		return true
	return _try_spawn_phantom(ws, local_player, _side, true)


func try_force_spawn_for_test(ws: Node, local_player: Node3D, side_override: int = 0) -> bool:
	var use_side := _side if side_override == 0 else (1 if side_override > 0 else -1)
	if _triggered:
		return false
	if not is_qualifying_environment(ws):
		return false
	return _try_spawn_phantom(ws, local_player, use_side, true)


func _try_spawn_phantom(ws: Node, local_player: Node3D, side_sign: int, ignore_los: bool = false) -> bool:
	if not is_inside_tree() or local_player == null:
		return false

	var ref_basis := local_player.global_basis
	var fwd := -ref_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0.0, 0.0, -1.0)
	else:
		fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()

	var p_pos := local_player.global_position
	var fwd_dist := _rng.randf_range(9.5, 14.5)
	var lat_dist := _rng.randf_range(2.6, 4.2)
	var target_xz := p_pos + fwd * fwd_dist + right * (float(side_sign) * lat_dist)

	if ws.has_method("is_point_in_pond") and bool(ws.call("is_point_in_pond", target_xz.x, target_xz.z, 1.5)):
		return false

	var ground_y := p_pos.y
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	var excludes: Array[RID] = []
	if local_player is CollisionObject3D:
		excludes.append((local_player as CollisionObject3D).get_rid())

	if space != null and not ignore_los:
		var q_floor := PhysicsRayQueryParameters3D.create(Vector3(target_xz.x, p_pos.y + 4.0, target_xz.z), Vector3(target_xz.x, p_pos.y - 4.0, target_xz.z), 1)
		q_floor.exclude = excludes
		var fhit := space.intersect_ray(q_floor)
		if fhit.is_empty():
			return false
		ground_y = (fhit["position"] as Vector3).y
	elif ws.has_method("sample_height"):
		ground_y = float(ws.call("sample_height", target_xz.x, target_xz.z))

	if absf(ground_y - p_pos.y) > 3.6:
		return false

	var spawn_pos := Vector3(target_xz.x, ground_y, target_xz.z)
	if space != null and not ignore_los:
		var eye_pt := p_pos + Vector3.UP * 1.45
		var target_eye := spawn_pos + Vector3.UP * 1.45
		var q_los := PhysicsRayQueryParameters3D.create(eye_pt, target_eye, 1)
		q_los.exclude = excludes
		if not space.intersect_ray(q_los).is_empty():
			return false

	var fig := ASTRONAUT_SCENE.instantiate() as Node3D
	if fig == null:
		return false
	fig.name = "PhantomAstronaut"
	_strip_non_visuals(fig)
	add_child(fig)
	fig.global_position = spawn_pos

	# Positioned on right (+1) -> face left (-right); positioned on left (-1) -> face right (+right).
	var face_dir := -right if side_sign > 0 else right
	var yaw := atan2(-face_dir.x, -face_dir.z)
	fig.global_basis = Basis.from_euler(Vector3(0.0, yaw, 0.0))

	_figure = fig
	_active_timer = APPEAR_DURATION_SEC
	_triggered = true
	return true


func _strip_non_visuals(root_node: Node) -> void:
	for grp in root_node.get_groups():
		root_node.remove_from_group(grp)
	for ch in root_node.get_children():
		if ch is CollisionObject3D or ch is CollisionShape3D:
			ch.queue_free()
		else:
			_strip_non_visuals(ch)


func _despawn_figure() -> void:
	if _figure != null and is_instance_valid(_figure):
		remove_child(_figure)
		_figure.queue_free()
	_figure = null
