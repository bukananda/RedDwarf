extends CharacterBody3D

## Drivable SAR Expedition Rover with 4-wheel suspension tilt, headlights,
## and 1 Rear Heavy Cargo Bay slot capable of hauling a Black Box.

const MAX_FWD_SPEED: float = 14.5
const MAX_REV_SPEED: float = 6.2
const ACCEL_RATE: float = 15.0
const BRAKE_DECEL: float = 24.0
const COAST_DECEL: float = 7.5
const STEER_MAX_ANGLE: float = 0.48
const TURN_SPEED: float = 1.95
const WHEEL_RADIUS: float = 0.35
const MAX_STEP_HEIGHT: float = 0.45
const CRASH_SAFE_SPEED: float = 6.8
const CRASH_DAMAGE_SCALE: float = 4.6
const HULL_IMPACT_MIN: float = 2.2
const HULL_DAMAGE_SCALE: float = 3.0
const BURN_DURATION: float = 8.0
const BURN_RADIUS: float = 3.2
const BURN_DPS: float = 8.0
const BURN_TICK: float = 0.25
const BLAST_RADIUS: float = 8.0
const MAX_BLAST_DAMAGE: float = 100.0
const WRECK_SMOKE_DURATION: float = 12.0
const DamageFX := preload("res://scripts/rover_damage_fx.gd")
const ROVER_BATTERY_DRAIN_RATE: float = 0.72
const ROVER_FUEL_DRIVE_DRAIN: float = 0.68
const ROVER_FUEL_IDLE_DRAIN: float = 0.06
const ROVER_CRITICAL_HEALTH_THRESHOLD: float = 20.0
const ROVER_CRITICAL_AKI_DRAIN_MULT: float = 2.5
const ROVER_CRITICAL_FUEL_LEAK_DRAIN: float = 0.90
const ROVER_WATER_DPS: float = 7.5
const ROVER_WATER_SPEED_MULT: float = 0.24
const ROVER_WATER_ACCEL_MULT: float = 0.35
const ROVER_WATER_DRAG_DECEL: float = 16.5
const ROVER_WATER_TURN_MULT: float = 0.55
const ROVER_QUICKSAND_DPS: float = 8.5
const ROVER_QUICKSAND_SPEED_MULT: float = 0.08
const ROVER_QUICKSAND_STUCK_THRESHOLD: float = 0.85
const ROVER_QUICKSAND_ACCEL_MULT: float = 0.14
const ROVER_QUICKSAND_DRAG_DECEL: float = 28.0
const ROVER_QUICKSAND_TURN_MULT: float = 0.32
const ROVER_QUICKSAND_SINK_RATE: float = 0.24
const ROVER_TOOLBOX_REPAIR_AMOUNT: float = 40.0
const PEDESTRIAN_HIT_MIN_SPEED: float = 2.6
const PEDESTRIAN_HIT_COOLDOWN: float = 0.75
const PEDESTRIAN_DAMAGE_MIN: float = 8.0
const PEDESTRIAN_DAMAGE_MAX: float = 68.0
const PEDESTRIAN_KNOCK_HORIZ_MIN: float = 6.5
const PEDESTRIAN_KNOCK_HORIZ_MAX: float = 21.0
const PEDESTRIAN_KNOCK_UP_MIN: float = 3.6
const PEDESTRIAN_KNOCK_UP_MAX: float = 8.8
const Supply := preload("res://scripts/rover_supply_config.gd")

@export var driver_peer_id: int = 0
@export var passenger_peer_id: int = 0
@export var cargo_item: String = ""
@export var headlights_on: bool = true
@export var rover_battery: float = 100.0
@export var aki_installed: bool = true
@export var rover_fuel: float = 100.0
@export var rover_health: float = 100.0
@export var burn_remaining: float = 0.0
@export var rover_exploded: bool = false
@export var wreck_smoke_remaining: float = 0.0
@export var forward_speed: float = 0.0
@export var steer_angle: float = 0.0
@export var quicksand_sink: float = 0.0
@export var corrosive_remaining: float = 0.0

var _corrosive_dps: float = 0.0

var _input_throttle: float = 0.0
var _input_steer: float = 0.0
var _input_brake: bool = false
var _nausea_phase: float = 0.0
var _fp_cam_base_fov: float = 75.0
var _chase_cam_base_fov: float = 75.0
var _wheel_spin: float = 0.0
var _crash_cooldown: float = 0.0
var _pedestrian_hit_cooldowns: Dictionary = {}
var _crash_stall_timer: float = 0.0
var _crash_jolt: float = 0.0
var _burn_started: bool = false
var _burn_accum: float = 0.0
var _last_visual_stage: int = -1
var _driver_player: Node = null
var _passenger_player: Node = null
var _crash_audio: AudioStreamPlayer3D = null
var _crash_stream: AudioStreamWAV = null
var _engine_audio: AudioStreamPlayer3D = null
var _engine_stream: AudioStreamWAV = null
var _water_zone_count: int = 0
var _quicksand_zone_count: int = 0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var body_pivot: Node3D = $BodyPivot
@onready var wheel_fl_pivot: Node3D = $BodyPivot/WheelFLPivot
@onready var wheel_fr_pivot: Node3D = $BodyPivot/WheelFRPivot
@onready var wheel_fl_mesh: Node3D = $BodyPivot/WheelFLPivot/WheelMesh
@onready var wheel_fr_mesh: Node3D = $BodyPivot/WheelFRPivot/WheelMesh
@onready var wheel_rl_mesh: Node3D = $BodyPivot/WheelRLPivot/WheelMesh
@onready var wheel_rr_mesh: Node3D = $BodyPivot/WheelRRPivot/WheelMesh
@onready var cargo_black_box: Node3D = $BodyPivot/CargoBlackBox
@onready var mounted_aki: Node3D = $BodyPivot/AkiMount/MountedAki
@onready var driver_seat: Marker3D = $BodyPivot/DriverSeat
@onready var passenger_seat: Marker3D = $BodyPivot/PassengerSeat
@onready var exit_point_l: Marker3D = $ExitPointL
@onready var exit_point_r: Marker3D = $ExitPointR
@onready var exit_point_rear: Marker3D = $ExitPointRear
@onready var fp_camera: Camera3D = $BodyPivot/FirstPersonCam
@onready var chase_arm: SpringArm3D = $ChaseArm
@onready var chase_camera: Camera3D = $ChaseArm/ChaseCamera
@onready var headlight_l: SpotLight3D = $BodyPivot/HeadlightL
@onready var headlight_r: SpotLight3D = $BodyPivot/HeadlightR
@onready var _chassis_states: Array[Node3D] = [$BodyPivot/ChassisMesh, $BodyPivot/ChassisDamageLight, $BodyPivot/ChassisDamageHeavy, $BodyPivot/ChassisWreck]
@onready var _wreck_wheels: Array[Node3D] = [$BodyPivot/WheelFLPivot/WreckWheel, $BodyPivot/WheelFRPivot/WreckWheel, $BodyPivot/WheelRLPivot/WreckWheel, $BodyPivot/WheelRRPivot/WreckWheel]
@onready var _damage_fx: Node3D = $BodyPivot/DamageFX


func _ready() -> void:
	add_to_group("rovers")
	floor_stop_on_slope = true
	floor_constant_speed = true
	floor_snap_length = 0.78
	if fp_camera != null:
		_fp_cam_base_fov = fp_camera.fov
	if chase_camera != null:
		_chase_cam_base_fov = chase_camera.fov
	_init_crash_audio()
	_init_engine_audio()
	_sync_visuals()
	call_deferred("_animate_wheels_and_suspension", 1.0)


func _init_crash_audio() -> void:
	var rate := 22050
	var dur := 0.44
	var count := maxi(256, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8821
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 7.2)
		var thud := sin(TAU * lerpf(155.0, 42.0, minf(1.0, t * 3.5)) * t)
		var clang := sin(TAU * 410.0 * t) * 0.35 + sin(TAU * 690.0 * t) * 0.22
		var crunch := rng.randf_range(-1.0, 1.0) * 0.55
		var mix := (thud * 0.55 + clang * exp(-t * 14.0) + crunch) * env
		pcm.encode_s16(i * 2, clampi(int(clampf(mix, -1.0, 1.0) * 30000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_crash_stream = wav
	_crash_audio = AudioStreamPlayer3D.new()
	_crash_audio.name = "CrashAudio"
	_crash_audio.stream = _crash_stream
	_crash_audio.max_distance = 52.0
	_crash_audio.volume_db = 3.0
	add_child(_crash_audio)


func _init_engine_audio() -> void:
	var rate := 22050
	var count := rate # Exact 1.0s loop so integer Hz frequencies wrap seamlessly
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var motor_low := sin(TAU * 48.0 * t) * 0.44 + sin(TAU * 96.0 * t) * 0.24 + sin(TAU * 144.0 * t) * 0.12
		var tread := sin(TAU * 16.0 * t + 0.4 * sin(TAU * 64.0 * t)) * 0.22
		var servo := sin(TAU * 240.0 * t) * 0.08 + sin(TAU * 384.0 * t) * 0.04
		var mix := clampf(motor_low + tread + servo, -1.0, 1.0)
		pcm.encode_s16(i * 2, clampi(int(mix * 24000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = pcm
	_engine_stream = wav
	_engine_audio = AudioStreamPlayer3D.new()
	_engine_audio.name = "EngineAudio"
	_engine_audio.stream = _engine_stream
	_engine_audio.max_distance = 45.0
	_engine_audio.volume_db = -50.0
	_engine_audio.pitch_scale = 0.72
	add_child(_engine_audio)


func _update_engine_audio(delta: float) -> void:
	if _engine_audio == null or not is_inside_tree():
		return
	var spd := absf(forward_speed)
	if rover_health <= 0.0 or rover_exploded:
		_engine_audio.volume_db = lerpf(_engine_audio.volume_db, -50.0, minf(1.0, delta * 12.0))
		if _engine_audio.playing and _engine_audio.volume_db < -40.0:
			_engine_audio.stop()
		return
	if spd > 0.15:
		var t_spd := clampf(spd / MAX_FWD_SPEED, 0.0, 1.0)
		var target_pitch := lerpf(0.76, 1.56, t_spd)
		var target_db := lerpf(-15.0, -3.5, pow(t_spd, 0.65))
		_engine_audio.pitch_scale = lerpf(_engine_audio.pitch_scale, target_pitch, minf(1.0, delta * 9.0))
		_engine_audio.volume_db = lerpf(_engine_audio.volume_db, target_db, minf(1.0, delta * 8.0))
		if not _engine_audio.playing:
			_engine_audio.play()
	elif driver_peer_id != 0 and rover_fuel > 0.0:
		_engine_audio.pitch_scale = lerpf(_engine_audio.pitch_scale, 0.72, minf(1.0, delta * 7.0))
		_engine_audio.volume_db = lerpf(_engine_audio.volume_db, -23.5, minf(1.0, delta * 6.0))
		if not _engine_audio.playing:
			_engine_audio.play()
	else:
		_engine_audio.volume_db = lerpf(_engine_audio.volume_db, -50.0, minf(1.0, delta * 8.0))
		if _engine_audio.playing and _engine_audio.volume_db < -40.0:
			_engine_audio.stop()


func _sync_visuals() -> void:
	if cargo_black_box != null:
		cargo_black_box.visible = (cargo_item == "black_box")
	mounted_aki.visible = aki_installed
	var lights_active := rover_health > 0.0 and not rover_exploded and aki_installed and headlights_on and rover_battery > 0.0
	if headlight_l != null:
		headlight_l.visible = lights_active
	if headlight_r != null:
		headlight_r.visible = lights_active
	_sync_damage_visuals()


func get_damage_stage() -> int:
	if rover_exploded:
		return 3
	if rover_health < 40.0:
		return 2
	if rover_health < 80.0:
		return 1
	return 0


func _sync_damage_visuals() -> void:
	var stage := get_damage_stage()
	if stage != _last_visual_stage:
		_last_visual_stage = stage
		for i in range(_chassis_states.size()):
			_chassis_states[i].visible = (i == stage)
		for wheel in [wheel_fl_mesh, wheel_fr_mesh, wheel_rl_mesh, wheel_rr_mesh]:
			wheel.visible = not rover_exploded
		for wheel in _wreck_wheels:
			wheel.visible = rover_exploded
		if rover_exploded:
			var char_mat := StandardMaterial3D.new()
			char_mat.albedo_color = Color(0.075, 0.055, 0.04)
			char_mat.metallic = 0.35
			char_mat.roughness = 0.94
			_char_meshes($BodyPivot/AkiMount, char_mat)
	_damage_fx.call("set_damage_state", rover_health, rover_health <= 0.0 and not rover_exploded, rover_exploded and wreck_smoke_remaining > 0.0)


func _char_meshes(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_char_meshes(child, mat)


func get_role_prompt(role: String, interactor: Node) -> String:
	if rover_health <= 0.0 or rover_exploded:
		if not rover_exploded:
			return "ROVER FIRE! KEEP CLEAR (%ds)" % ceili(burn_remaining)
		if role == "cargo" and cargo_item == "black_box":
			if interactor != null and interactor.has_method("get_pickup_block_reason"):
				var reason: String = interactor.get_pickup_block_reason("black_box")
				if not reason.is_empty():
					return reason
			return "[E] Recover Black Box from Wreck"
		return "Destroyed Rover | Hull 0%"
	if role == "aki":
		if absf(forward_speed) > 0.5:
			return "Stop Rover to Service Aki"
		if aki_installed:
			var status := "Aki %d%%" % ceili(rover_battery)
			if interactor != null and interactor.has_method("get_pickup_block_reason"):
				var reason: String = interactor.get_pickup_block_reason("rover_aki")
				if not reason.is_empty():
					return "%s | %s" % [status, reason]
			return "[E] Remove %s" % status
		if interactor != null and str(interactor.get("active_item")) == "rover_aki":
			return "[E / LMB] Install Rover Aki"
		return "Aki Slot Empty | Hold Rover Aki"
	if role == "cargo":
		if passenger_peer_id != 0:
			return "Rear Bay Occupied (1/1 Passenger)"
		if cargo_item == "black_box":
			if interactor != null and interactor.has_method("get_pickup_block_reason"):
				var reason: String = interactor.get_pickup_block_reason("black_box")
				if not reason.is_empty():
					return reason
			return "[E] Take Black Box from Rover (1/1)"
		if _interactor_has_black_box(interactor):
			return "[E] Load Black Box onto Rover (0/1)"
		return "[E] Ride in Rear Bay (0/1 Passenger)"

	# Driver seat role
	if driver_peer_id != 0:
		if passenger_peer_id == 0 and cargo_item.is_empty():
			return "Driver Occupied | Aim Rear Bay [E] Ride"
		return "Rover Occupied"
	if interactor != null and bool(interactor.get("has_black_box")):
		if cargo_item.is_empty() and passenger_peer_id == 0:
			return "[E] Load Black Box onto Rover & Drive"
		return "Drop Black Box first (Rear Bay Full)"
	var tag := " (Cargo: Black Box)" if cargo_item == "black_box" else (" (Passenger: 1/1)" if passenger_peer_id != 0 else "")
	var aki_tag := "%d%%" % ceili(rover_battery) if aki_installed else "NOT FITTED"
	var stats := " [Hull %d%% | Fuel %.1f/%.0f L | Aki %s]" % [ceili(rover_health), Supply.tank_liters(rover_fuel), Supply.TANK_LITERS, aki_tag]
	if interactor != null and str(interactor.get("active_item")) == "rover_aki" and not aki_installed:
		return "[LMB] Install Aki | [E] Drive Rover%s%s" % [tag, stats]
	if interactor != null and str(interactor.get("active_item")) == "fuel_can" and rover_fuel < 100.0:
		var remaining := Supply.can_liters(float(interactor.get_slot_tool_battery(int(interactor.get("active_slot")))))
		return ("[LMB] Refuel Tank (%.1f L) | [E] Drive Rover%s%s" % [remaining, tag, stats]) if remaining > 0.0001 else ("Fuel Can Empty | [E] Drive Rover%s%s" % [tag, stats])
	if interactor != null and str(interactor.get("active_item")) == "toolbox" and rover_health < 100.0:
		return "[LMB] Repair Rover (+40%% Hull) | [E] Drive Rover%s%s" % [tag, stats]
	return "[E] Drive Rover%s%s" % [tag, stats]


func _interactor_has_black_box(interactor: Node) -> bool:
	if interactor == null:
		return false
	return bool(interactor.get("has_black_box")) or str(interactor.get("stowed_heavy_item")) == "black_box"


func interact_role_with(role: String, interactor: Node) -> void:
	if interactor == null:
		return
	if rover_health <= 0.0 or rover_exploded:
		if rover_exploded and role == "cargo" and cargo_item == "black_box":
			_request_cargo_exchange(interactor)
		return
	if role == "aki":
		if interactor.has_method("request_rover_supply"):
			interactor.request_rover_supply(self, "remove_aki" if aki_installed else "install_aki")
		return
	if role == "cargo":
		if passenger_peer_id != 0:
			return
		if cargo_item == "black_box" or _interactor_has_black_box(interactor):
			_request_cargo_exchange(interactor)
		else:
			_request_enter_rover_passenger(interactor)
		return
	if bool(interactor.get("has_black_box")):
		if cargo_item.is_empty() and passenger_peer_id == 0:
			_request_cargo_exchange(interactor)
		else:
			return
	_request_enter_rover(interactor)


func _request_cargo_exchange(player: Node) -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_cargo_exchange.rpc_id(1, player.get_path())
	else:
		_complete_cargo_exchange(player)


@rpc("any_peer", "call_local", "reliable")
func _rpc_cargo_exchange(player_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_cargo_exchange(player)


func _complete_cargo_exchange(player: Node) -> void:
	# Mission cargo is still recoverable after the explosion, but never while burning.
	if (rover_health <= 0.0 or rover_exploded) and (not rover_exploded or cargo_item != "black_box"):
		return
	if cargo_item.is_empty():
		if passenger_peer_id != 0 or not _interactor_has_black_box(player):
			return
		var peer_id := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
		if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_consume_black_box"):
			player._rpc_consume_black_box.rpc_id(peer_id)
		elif player.has_method("consume_black_box"):
			player.consume_black_box()
		cargo_item = "black_box"
	elif cargo_item == "black_box":
		if player.has_method("get_pickup_block_reason"):
			if not str(player.get_pickup_block_reason("black_box")).is_empty():
				return
		var peer_id := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
		if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_receive_black_box"):
			player._rpc_receive_black_box.rpc_id(peer_id)
		elif player.has_method("receive_black_box"):
			player.receive_black_box()
		cargo_item = ""
	_sync_visuals()


func _request_enter_rover(player: Node) -> void:
	if driver_peer_id != 0:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_enter_rover.rpc_id(1, player.get_path())
	else:
		_complete_enter_rover(player)


@rpc("any_peer", "call_local", "reliable")
func _rpc_enter_rover(player_path: NodePath) -> void:
	if not multiplayer.is_server() or driver_peer_id != 0:
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_enter_rover(player)


func _complete_enter_rover(player: Node) -> void:
	if driver_peer_id != 0 or rover_health <= 0.0 or rover_exploded:
		return
	if player is PhysicsBody3D:
		add_collision_exception_with(player as PhysicsBody3D)
	var pid := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
	_driver_player = player
	driver_peer_id = pid
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_set_driving_rover"):
		player._rpc_set_driving_rover.rpc_id(pid, get_path())
	elif player.has_method("enter_rover"):
		player.enter_rover(self)


func request_exit_rover(player: Node) -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_exit_rover.rpc_id(1, player.get_path())
	else:
		_complete_exit_rover(player)


@rpc("any_peer", "call_local", "reliable")
func _rpc_exit_rover(player_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var pid := player.get_multiplayer_authority()
	if sender_id != 0 and pid != sender_id:
		return
	if driver_peer_id != pid:
		return
	_complete_exit_rover(player)


func _complete_exit_rover(player: Node) -> void:
	var pid := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
	_driver_player = null
	driver_peer_id = 0
	_input_throttle = 0.0
	_input_steer = 0.0
	_input_brake = true
	if player is PhysicsBody3D:
		remove_collision_exception_with(player as PhysicsBody3D)
	var exit_pos := _compute_safe_exit_position()
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_exit_rover_at"):
		player._rpc_exit_rover_at.rpc_id(pid, exit_pos)
	elif player.has_method("exit_rover"):
		player.exit_rover(exit_pos)


func _request_enter_rover_passenger(player: Node) -> void:
	if passenger_peer_id != 0 or not cargo_item.is_empty():
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_enter_rover_passenger.rpc_id(1, player.get_path())
	else:
		_complete_enter_rover_passenger(player)


@rpc("any_peer", "call_local", "reliable")
func _rpc_enter_rover_passenger(player_path: NodePath) -> void:
	if not multiplayer.is_server() or passenger_peer_id != 0 or not cargo_item.is_empty():
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and player.get_multiplayer_authority() != sender_id:
		return
	_complete_enter_rover_passenger(player)


func _complete_enter_rover_passenger(player: Node) -> void:
	if passenger_peer_id != 0 or not cargo_item.is_empty() or rover_health <= 0.0 or rover_exploded:
		return
	var pid := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
	if driver_peer_id == pid:
		return
	if player is PhysicsBody3D:
		add_collision_exception_with(player as PhysicsBody3D)
	_passenger_player = player
	passenger_peer_id = pid
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_set_passenger_rover"):
		player._rpc_set_passenger_rover.rpc_id(pid, get_path())
	elif player.has_method("enter_rover_passenger"):
		player.enter_rover_passenger(self)


func request_exit_rover_passenger(player: Node) -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_exit_rover_passenger.rpc_id(1, player.get_path())
	else:
		_complete_exit_rover_passenger(player)


@rpc("any_peer", "call_local", "reliable")
func _rpc_exit_rover_passenger(player_path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var player := get_node_or_null(player_path)
	if player == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var pid := player.get_multiplayer_authority()
	if sender_id != 0 and pid != sender_id:
		return
	if passenger_peer_id != pid:
		return
	_complete_exit_rover_passenger(player)


func _complete_exit_rover_passenger(player: Node) -> void:
	var pid := player.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
	_passenger_player = null
	passenger_peer_id = 0
	if player is PhysicsBody3D:
		remove_collision_exception_with(player as PhysicsBody3D)
	var exit_pos := _compute_safe_exit_position(true)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and player.has_method("_rpc_exit_rover_passenger_at"):
		player._rpc_exit_rover_passenger_at.rpc_id(pid, exit_pos)
	elif player.has_method("exit_rover_passenger"):
		player.exit_rover_passenger(exit_pos)


func _compute_safe_exit_position(prefer_rear: bool = false) -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var candidates: Array[Vector3] = []
	if prefer_rear and exit_point_rear != null:
		candidates.append(exit_point_rear.global_position)
	if exit_point_l != null:
		candidates.append(exit_point_l.global_position)
	if exit_point_r != null:
		candidates.append(exit_point_r.global_position)
	if not prefer_rear and exit_point_rear != null:
		candidates.append(exit_point_rear.global_position)
	candidates.append(global_position + global_basis.z * 2.2)
	for pos in candidates:
		if space != null:
			var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, pos + Vector3.UP * 0.9, 1)
			ray.exclude = [get_rid()]
			if space.intersect_ray(ray).is_empty():
				var ground_ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 2.0, pos + Vector3.DOWN * 4.0, 1)
				ground_ray.exclude = [get_rid()]
				var gh := space.intersect_ray(ground_ray)
				if not gh.is_empty():
					return (gh["position"] as Vector3) + Vector3.UP * 0.1
				return pos
	return global_position + Vector3.UP * 1.9


func set_drive_controls(throttle: float, steer: float, brake: bool) -> void:
	if rover_health <= 0.0 or rover_exploded:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_rpc_set_drive_controls.rpc_id(1, throttle, steer, brake)
	else:
		_input_throttle = clampf(throttle, -1.0, 1.0)
		_input_steer = clampf(steer, -1.0, 1.0)
		_input_brake = brake


@rpc("any_peer", "call_local", "unreliable_ordered")
func _rpc_set_drive_controls(throttle: float, steer: float, brake: bool) -> void:
	if not multiplayer.is_server() or rover_health <= 0.0 or rover_exploded:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != driver_peer_id:
		return
	_input_throttle = clampf(throttle, -1.0, 1.0)
	_input_steer = clampf(steer, -1.0, 1.0)
	_input_brake = brake


func toggle_headlights() -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_rpc_toggle_headlights.rpc_id(1)
	else:
		if rover_health <= 0.0 or rover_exploded or not aki_installed or (not headlights_on and rover_battery <= 0.0):
			headlights_on = false
		else:
			headlights_on = not headlights_on
		_sync_visuals()


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_headlights() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != driver_peer_id:
		return
	if rover_health <= 0.0 or rover_exploded or not aki_installed or (not headlights_on and rover_battery <= 0.0):
		headlights_on = false
	else:
		headlights_on = not headlights_on
	_sync_visuals()


## Complete the exchange on the server so two players cannot transfer the same Aki.
func request_supply_service(player: Node, action: String, slot: int) -> bool:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_rpc_supply_service.rpc_id(1, player.get_path(), action, slot, float(player.get_slot_tool_battery(slot)))
		return true
	return _complete_supply_service(player, action, slot, float(player.get_slot_tool_battery(slot)))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_supply_service(player_path: NodePath, action: String, slot: int, reported_level: float) -> void:
	if not multiplayer.is_server():
		return
	var player := get_node_or_null(player_path)
	if player == null or player.get_multiplayer_authority() != multiplayer.get_remote_sender_id():
		return
	_complete_supply_service(player, action, slot, reported_level)


func _complete_supply_service(player: Node, action: String, slot: int, reported_level: float) -> bool:
	var success := false
	var level := 0.0
	if player == null or not player.has_method("_apply_rover_supply_result"):
		return false
	var riding := bool(player.get("is_driving_rover")) or bool(player.get("is_passenger_rover"))
	var within_reach := (player as Node3D).global_position.distance_to(global_position) <= 4.5
	if rover_health > 0.0 and not rover_exploded and within_reach and not bool(player.get("is_dead")) and absf(forward_speed) <= 0.5:
		var slots: Array[String] = player.get_slots()
		var kind := slots[slot] if slot >= 0 and slot < slots.size() else ""
		# Player inventory is owner-authoritative; the reliable service request carries
		# the exact selected level even if its unreliable replication is still in flight.
		var available_pct := clampf(reported_level, 0.0, 100.0) if is_finite(reported_level) else 0.0
		if action == "remove_aki" and not riding and aki_installed and player.get_pickup_block_reason("rover_aki").is_empty():
			level = rover_battery
			aki_installed = false
			rover_battery = 0.0
			headlights_on = false
			success = true
		elif action == "install_aki" and not riding and not aki_installed and kind == "rover_aki":
			var aki_broken := player.has_method("get_slot_tool_broken") and bool(player.get_slot_tool_broken(slot))
			var aki_shock := float(player.get_slot_tool_shock(slot)) if player.has_method("get_slot_tool_shock") else 0.0
			if not aki_broken and aki_shock <= 0.0:
				rover_battery = available_pct
				aki_installed = true
				headlights_on = false
				success = true
		elif action == "refuel" and kind == "fuel_can":
			var available := Supply.can_liters(available_pct)
			var free := Supply.TANK_LITERS - Supply.tank_liters(rover_fuel)
			var transferred := minf(available, free)
			if transferred > 0.00001:
				rover_fuel = clampf(rover_fuel + transferred / Supply.TANK_LITERS * 100.0, 0.0, 100.0)
				level = clampf((available - transferred) / Supply.CAN_LITERS * 100.0, 0.0, 100.0)
				success = true
		elif action == "repair" and not riding and kind == "toolbox" and rover_health < 100.0:
			rover_health = minf(100.0, rover_health + ROVER_TOOLBOX_REPAIR_AMOUNT)
			level = rover_health
			success = true
	_sync_visuals()
	if multiplayer.has_multiplayer_peer() and player.get_multiplayer_authority() != multiplayer.get_unique_id():
		player._rpc_rover_supply_result.rpc_id(player.get_multiplayer_authority(), action, slot, success, level)
	else:
		player._apply_rover_supply_result(action, slot, success, level)
	return success


func set_camera_mode(third_person: bool, active: bool) -> void:
	if fp_camera != null:
		fp_camera.current = active and not third_person
	if chase_camera != null:
		chase_camera.current = active and third_person


func _process(delta: float) -> void:
	_sync_visuals()
	_animate_wheels_and_suspension(delta)
	_update_engine_audio(delta)
	_update_rider_nausea_cam(delta)


func _update_rider_nausea_cam(delta: float) -> void:
	var local_id := multiplayer.get_unique_id() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
	var rider: Node = null
	if driver_peer_id == local_id:
		rider = _resolve_rider_node(driver_peer_id, _driver_player)
	elif passenger_peer_id == local_id:
		rider = _resolve_rider_node(passenger_peer_id, _passenger_player)
	var p_lvl := float(rider.get("poison_level")) if (rider != null and not bool(rider.get("is_dead"))) else 0.0
	var in_fatal := bool(rider.get("_in_fatal_toxic_zone")) if (rider != null and not bool(rider.get("is_dead"))) else false
	if p_lvl > 0.005:
		_nausea_phase += delta * (4.1 if in_fatal else 2.6)
		var amp := p_lvl * (1.45 if in_fatal else 1.0)
		var roll := sin(_nausea_phase) * 0.065 * amp
		if in_fatal:
			roll += sin(_nausea_phase * 3.1) * 0.025
		var fov_off := sin(_nausea_phase * 1.15) * (9.5 if in_fatal else 6.5) * p_lvl
		if fp_camera != null and fp_camera.current:
			fp_camera.rotation.z = lerpf(fp_camera.rotation.z, roll, minf(1.0, delta * 8.0))
			fp_camera.fov = lerpf(fp_camera.fov, _fp_cam_base_fov + fov_off, minf(1.0, delta * 6.0))
		if chase_camera != null and chase_camera.current:
			chase_camera.rotation.z = lerpf(chase_camera.rotation.z, roll * 0.75, minf(1.0, delta * 8.0))
			chase_camera.fov = lerpf(chase_camera.fov, _chase_cam_base_fov + fov_off, minf(1.0, delta * 6.0))
	else:
		if fp_camera != null:
			fp_camera.rotation.z = lerpf(fp_camera.rotation.z, 0.0, minf(1.0, delta * 8.0))
			fp_camera.fov = lerpf(fp_camera.fov, _fp_cam_base_fov, minf(1.0, delta * 8.0))
		if chase_camera != null:
			chase_camera.rotation.z = lerpf(chase_camera.rotation.z, 0.0, minf(1.0, delta * 8.0))
			chase_camera.fov = lerpf(chase_camera.fov, _chase_cam_base_fov, minf(1.0, delta * 8.0))


func set_in_water(inside: bool) -> void:
	_water_zone_count = maxi(0, _water_zone_count + (1 if inside else -1))


func is_in_water() -> bool:
	return _water_zone_count > 0


func set_in_quicksand(inside: bool) -> void:
	_quicksand_zone_count = maxi(0, _quicksand_zone_count + (1 if inside else -1))


func is_in_quicksand() -> bool:
	return _quicksand_zone_count > 0


func is_stuck_in_quicksand() -> bool:
	return is_in_quicksand() and quicksand_sink >= ROVER_QUICKSAND_STUCK_THRESHOLD


func _physics_process(delta: float) -> void:
	var is_auth := (multiplayer == null) or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if not is_auth:
		return
	var in_water := is_in_water()
	var in_quicksand := is_in_quicksand()
	if in_water and rover_health > 0.0 and not rover_exploded:
		take_rover_damage(ROVER_WATER_DPS * delta)
	if in_quicksand:
		quicksand_sink = minf(1.0, quicksand_sink + ROVER_QUICKSAND_SINK_RATE * delta)
		if rover_health > 0.0 and not rover_exploded:
			take_rover_damage(ROVER_QUICKSAND_DPS * delta)
	else:
		quicksand_sink = maxf(0.0, quicksand_sink - 1.2 * delta)
	if corrosive_remaining > 0.0:
		var c_step := minf(delta, corrosive_remaining)
		corrosive_remaining = maxf(0.0, corrosive_remaining - delta)
		if rover_health > 0.0 and not rover_exploded and _corrosive_dps > 0.0:
			take_rover_damage(_corrosive_dps * c_step)
	_update_destruction(delta)
	_crash_cooldown = maxf(0.0, _crash_cooldown - delta)
	for pk in _pedestrian_hit_cooldowns.keys():
		var rem: float = float(_pedestrian_hit_cooldowns[pk]) - delta
		if rem <= 0.0:
			_pedestrian_hit_cooldowns.erase(pk)
		else:
			_pedestrian_hit_cooldowns[pk] = rem

	if driver_peer_id != 0:
		var drv_node := _resolve_rider_node(driver_peer_id, _driver_player)
		if _driver_player != null and not is_instance_valid(_driver_player):
			_driver_player = null
			driver_peer_id = 0
		elif drv_node != null and bool(drv_node.get("is_dead")):
			_complete_exit_rover(drv_node)
	if passenger_peer_id != 0:
		var pax_node := _resolve_rider_node(passenger_peer_id, _passenger_player)
		if _passenger_player != null and not is_instance_valid(_passenger_player):
			_passenger_player = null
			passenger_peer_id = 0
		elif pax_node != null and bool(pax_node.get("is_dead")):
			_complete_exit_rover_passenger(pax_node)

	if driver_peer_id == 0 or rover_health <= 0.0 or rover_exploded:
		_input_throttle = 0.0
		_input_steer = 0.0
		_input_brake = false

	var is_critical_leak := rover_health > 0.0 and rover_health < ROVER_CRITICAL_HEALTH_THRESHOLD and not rover_exploded

	# Dedicated Rover Headlight Battery drain (Aki drains faster when used below 20% hull, zero drain when off)
	if rover_health > 0.0 and not rover_exploded and aki_installed and headlights_on and rover_battery > 0.0:
		var aki_rate := ROVER_BATTERY_DRAIN_RATE * (ROVER_CRITICAL_AKI_DRAIN_MULT if is_critical_leak else 1.0)
		rover_battery = maxf(0.0, rover_battery - aki_rate * delta)
		if rover_battery <= 0.0:
			headlights_on = false
			_sync_visuals()

	# Dedicated Rover Engine Fuel drain (Bensin powers drive motor, and leaks automatically below 20% hull)
	if rover_health > 0.0 and not rover_exploded and rover_fuel > 0.0:
		var fuel_drain := ROVER_CRITICAL_FUEL_LEAK_DRAIN if is_critical_leak else 0.0
		if driver_peer_id != 0:
			if absf(_input_throttle) > 0.05 or absf(forward_speed) > 0.25:
				var load_ratio := clampf(maxf(absf(_input_throttle), absf(forward_speed) / MAX_FWD_SPEED), 0.15, 1.0)
				fuel_drain += ROVER_FUEL_DRIVE_DRAIN * load_ratio
			else:
				fuel_drain += ROVER_FUEL_IDLE_DRAIN
		if fuel_drain > 0.0:
			rover_fuel = maxf(0.0, rover_fuel - fuel_drain * delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	var target_steer := _input_steer * STEER_MAX_ANGLE
	steer_angle = lerpf(steer_angle, target_steer, minf(1.0, delta * 9.0))

	var spd_mult := ROVER_WATER_SPEED_MULT if in_water else 1.0
	var accel_rate := ACCEL_RATE * (ROVER_WATER_ACCEL_MULT if in_water else 1.0)
	var coast_decel := ROVER_WATER_DRAG_DECEL if in_water else COAST_DECEL
	var turn_rate := TURN_SPEED * (ROVER_WATER_TURN_MULT if in_water else 1.0)
	if in_quicksand:
		var qs_spd_mult := 0.0 if quicksand_sink >= ROVER_QUICKSAND_STUCK_THRESHOLD else lerpf(ROVER_QUICKSAND_SPEED_MULT, 0.02, clampf(quicksand_sink / ROVER_QUICKSAND_STUCK_THRESHOLD, 0.0, 1.0))
		spd_mult = minf(spd_mult, qs_spd_mult)
		accel_rate = minf(accel_rate, ACCEL_RATE * ROVER_QUICKSAND_ACCEL_MULT)
		coast_decel = maxf(coast_decel, ROVER_QUICKSAND_DRAG_DECEL)
		turn_rate = minf(turn_rate, TURN_SPEED * ROVER_QUICKSAND_TURN_MULT)

	if rover_health <= 0.0 or rover_exploded:
		forward_speed = move_toward(forward_speed, 0.0, BRAKE_DECEL * delta)
	elif _crash_stall_timer > 0.0:
		_crash_stall_timer = maxf(0.0, _crash_stall_timer - delta)
		forward_speed = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
	elif _input_brake:
		forward_speed = move_toward(forward_speed, 0.0, BRAKE_DECEL * delta)
	elif absf(_input_throttle) > 0.05 and rover_fuel > 0.0 and rover_health > 0.0:
		var base_spd := MAX_FWD_SPEED * _input_throttle if _input_throttle > 0.0 else MAX_REV_SPEED * _input_throttle
		var target_spd := base_spd * spd_mult
		var heavy_drag := in_water or in_quicksand
		var drag_decel := maxf(ROVER_WATER_DRAG_DECEL if in_water else 0.0, ROVER_QUICKSAND_DRAG_DECEL if in_quicksand else 0.0)
		var change_rate := drag_decel if (heavy_drag and absf(forward_speed) > absf(target_spd)) else accel_rate
		forward_speed = move_toward(forward_speed, target_spd, change_rate * delta)
	else:
		forward_speed = move_toward(forward_speed, 0.0, coast_decel * delta)

	if is_on_floor() and absf(forward_speed) < 0.05 and (absf(_input_throttle) <= 0.05 or rover_fuel <= 0.0 or _crash_stall_timer > 0.0):
		forward_speed = 0.0
		velocity = Vector3.ZERO
		apply_floor_snap()
		return

	if absf(forward_speed) > 0.12:
		var turn_factor := clampf(absf(forward_speed) / 4.5, 0.25, 1.0)
		var dir_sign := 1.0 if forward_speed >= 0.0 else -1.0
		rotate_y((steer_angle / STEER_MAX_ANGLE) * turn_rate * turn_factor * dir_sign * delta)

	var fwd := -global_basis.z
	velocity.x = fwd.x * forward_speed
	velocity.z = fwd.z * forward_speed

	var pre_pos := global_position
	var pre_vel := velocity
	var pre_horiz := Vector2(velocity.x, velocity.z)
	var was_floor := is_on_floor()
	move_and_slide()
	var stepped := false
	if rover_health > 0.0 and was_floor and Vector2(pre_vel.x, pre_vel.z).length() > 0.1:
		stepped = _try_stair_step(pre_pos, pre_vel, delta)
	if not stepped:
		_check_rover_crash_impact(pre_horiz)
	_enforce_perimeter_safety_pushback(delta)


func _enforce_perimeter_safety_pushback(delta: float) -> void:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var origin2 := Vector2(0.0, 17.0)
	var safety_r := 1240.0
	var max_edge_r := 1266.0
	if ws != null:
		var dp: Variant = ws.get("DROPSHIP_POS")
		if dp is Vector2:
			origin2 = dp as Vector2
		var sr: Variant = ws.get("MESH_SAFETY_RADIUS")
		if sr is float or sr is int:
			safety_r = float(sr)
		var hs: Variant = ws.get("TERRAIN_HALF_SPAN")
		if hs is float or hs is int:
			max_edge_r = float(hs) - 14.0
	var offset := Vector2(global_position.x - origin2.x, global_position.z - origin2.y)
	var dist := offset.length()
	if dist <= safety_r or dist < 0.001:
		return
	var outward := offset / dist
	var push_speed := clampf((dist - safety_r) * 2.4, 4.5, 26.0)
	global_position.x -= outward.x * push_speed * delta
	global_position.z -= outward.y * push_speed * delta
	var after_off := Vector2(global_position.x - origin2.x, global_position.z - origin2.y)
	if after_off.length() > max_edge_r:
		var clamped := origin2 + after_off.normalized() * max_edge_r
		global_position.x = clamped.x
		global_position.z = clamped.y
	var fwd2 := Vector2(-global_basis.z.x, -global_basis.z.z)
	if fwd2.dot(outward) * forward_speed > 0.0:
		forward_speed *= maxf(0.0, 1.0 - delta * 4.5)


func _resolve_rider_node(peer_id: int, cached: Node) -> Node:
	if peer_id == 0:
		return null
	if cached != null and is_instance_valid(cached):
		return cached
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("radar_astronauts"):
		if p is CharacterBody3D and p.has_method("apply_blast_hit"):
			var pid := p.get_multiplayer_authority() if (multiplayer != null and multiplayer.has_multiplayer_peer()) else 1
			if pid == peer_id:
				return p
	return null


func _apply_crash_damage_to_rider(rider: Node, crash_dmg: float) -> void:
	if rider == null or not rider.has_method("apply_blast_hit"):
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and rider.has_method("_rpc_apply_blast_hit"):
		rider._rpc_apply_blast_hit.rpc_id(rider.get_multiplayer_authority(), crash_dmg, Vector3.ZERO)
	else:
		rider.apply_blast_hit(crash_dmg, Vector3.ZERO)


func _resolve_spora_flora(collider: Object) -> Node:
	if collider == null or not (collider is Node):
		return null
	var cur := collider as Node
	if cur.has_meta("flora_spora_root"):
		var meta_root: Variant = cur.get_meta("flora_spora_root")
		if meta_root is Node and is_instance_valid(meta_root):
			return meta_root as Node
	while cur != null:
		if cur.is_in_group("flora_spora_getar"):
			return cur
		cur = cur.get_parent()
	return null


func _try_hit_pedestrian_from_rover(target: Node, pre_horiz: Vector2, hit_pos: Vector3) -> bool:
	if not (target is CharacterBody3D) or not target.has_method("apply_blast_hit"):
		return false
	if bool(target.get("is_dead")) or _is_this_rider(target):
		return false
	var speed := pre_horiz.length()
	if speed < PEDESTRIAN_HIT_MIN_SPEED:
		return false
	var tid := target.get_instance_id()
	if _pedestrian_hit_cooldowns.has(tid):
		return true
	_pedestrian_hit_cooldowns[tid] = PEDESTRIAN_HIT_COOLDOWN

	var u := clampf((speed - PEDESTRIAN_HIT_MIN_SPEED) / maxf(0.1, MAX_FWD_SPEED - PEDESTRIAN_HIT_MIN_SPEED), 0.0, 1.0)
	var ped_dmg := lerpf(PEDESTRIAN_DAMAGE_MIN, PEDESTRIAN_DAMAGE_MAX, pow(u, 1.15))
	var horiz_launch := lerpf(PEDESTRIAN_KNOCK_HORIZ_MIN, PEDESTRIAN_KNOCK_HORIZ_MAX, u)
	var up_launch := lerpf(PEDESTRIAN_KNOCK_UP_MIN, PEDESTRIAN_KNOCK_UP_MAX, u)

	var t3 := target as Node3D
	var travel_dir := pre_horiz / speed
	var away2 := Vector2(t3.global_position.x - global_position.x, t3.global_position.z - global_position.z)
	var launch_dir := (travel_dir * 0.72 + away2.normalized() * 0.28) if away2.length_squared() > 0.001 else travel_dir
	if launch_dir.length_squared() < 0.001:
		launch_dir = travel_dir
	else:
		launch_dir = launch_dir.normalized()
	var knock_vec := Vector3(launch_dir.x * horiz_launch, up_launch, launch_dir.y * horiz_launch)

	if multiplayer != null and multiplayer.has_multiplayer_peer() and target.has_method("_rpc_apply_blast_hit"):
		target._rpc_apply_blast_hit.rpc_id(target.get_multiplayer_authority(), ped_dmg, knock_vec)
	else:
		target.apply_blast_hit(ped_dmg, knock_vec)

	var jolt := clampf(speed / 18.0, 0.14, 0.58)
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_play_crash_fx.rpc(hit_pos, jolt)
	else:
		_play_crash_fx(hit_pos, jolt)
	forward_speed *= 0.84
	return true


func _check_rover_crash_impact(pre_horiz: Vector2) -> void:
	if rover_health <= 0.0 or rover_exploded or pre_horiz.length() < HULL_IMPACT_MIN:
		return
	var max_impact := 0.0
	var impact_pos := global_position + (-global_basis.z) * 1.15 + Vector3.UP * 0.65
	var burst_spora := false
	var hit_pedestrian := false
	for ci in range(get_slide_collision_count()):
		var col := get_slide_collision(ci)
		var col_obj := col.get_collider()
		if col_obj is Node and _try_hit_pedestrian_from_rover(col_obj as Node, pre_horiz, col.get_position()):
			hit_pedestrian = true
			continue
		var spora := _resolve_spora_flora(col_obj)
		if spora != null:
			if pre_horiz.length() >= 5.0 and spora.has_method("trigger_spore_burst"):
				spora.trigger_spore_burst(self)
				burst_spora = true
			continue
		var nrm := col.get_normal()
		# Terrain/floor contacts and glancing movement do not count as chassis crashes.
		if nrm.y >= 0.55:
			continue
		var into_wall := -pre_horiz.dot(Vector2(nrm.x, nrm.z))
		if into_wall > max_impact:
			max_impact = into_wall
			impact_pos = col.get_position()
	if not hit_pedestrian and pre_horiz.length() >= PEDESTRIAN_HIT_MIN_SPEED:
		var fwd_dir := (pre_horiz / pre_horiz.length())
		var bumper := global_position + Vector3(fwd_dir.x, 0.0, fwd_dir.y) * 0.85
		for p in _nearby_players():
			if _is_this_rider(p):
				continue
			var dp := Vector2(p.global_position.x - bumper.x, p.global_position.z - bumper.z).length()
			if dp <= 1.25 and absf(p.global_position.y - global_position.y) <= 1.55:
				_try_hit_pedestrian_from_rover(p, pre_horiz, p.global_position + Vector3.UP * 0.7)
	if burst_spora and max_impact < HULL_IMPACT_MIN:
		forward_speed *= 0.80
		return
	if max_impact >= HULL_IMPACT_MIN:
		_apply_collision_impact(max_impact, impact_pos)


func _apply_collision_impact(impact_speed: float, impact_pos: Vector3) -> void:
	if rover_health <= 0.0 or rover_exploded or impact_speed < HULL_IMPACT_MIN:
		return
	# Reset blocked motion even during cooldown, preventing a parked rover from
	# building fictitious speed against the same obstacle.
	forward_speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	if _crash_cooldown > 0.0:
		return
	_crash_cooldown = 0.65
	_crash_stall_timer = 0.65 if impact_speed >= CRASH_SAFE_SPEED else 0.25
	var hull_damage := clampf((impact_speed - HULL_IMPACT_MIN) * HULL_DAMAGE_SCALE + 2.0, 2.0, 42.0)
	take_rover_damage(hull_damage)
	var jolt := clampf(impact_speed / 14.0, 0.15, 1.15)
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_play_crash_fx.rpc(impact_pos, jolt)
	else:
		_play_crash_fx(impact_pos, jolt)
	# Retain the former rider injury threshold and damage for strong crashes.
	if impact_speed >= CRASH_SAFE_SPEED:
		var crash_dmg := clampf((impact_speed - CRASH_SAFE_SPEED) * CRASH_DAMAGE_SCALE + 8.0, 8.0, 42.0)
		_apply_crash_damage_to_rider(_resolve_rider_node(driver_peer_id, _driver_player), crash_dmg)
		_apply_crash_damage_to_rider(_resolve_rider_node(passenger_peer_id, _passenger_player), crash_dmg)


func apply_corrosive_hit(instant_dmg: float, dot_dps: float = 3.0, dot_dur: float = 4.0) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if rover_health <= 0.0 or rover_exploded:
		return
	take_rover_damage(instant_dmg)
	corrosive_remaining = maxf(corrosive_remaining, dot_dur)
	_corrosive_dps = maxf(_corrosive_dps, dot_dps)


func take_rover_damage(amount: float) -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	if rover_health <= 0.0 or rover_exploded or not is_finite(amount) or amount <= 0.0:
		return
	rover_health = maxf(0.0, rover_health - amount)
	if rover_health <= 0.0:
		_begin_burning()
	_sync_visuals()


func _begin_burning() -> void:
	if _burn_started or rover_exploded:
		return
	_burn_started = true
	rover_health = 0.0
	burn_remaining = BURN_DURATION
	_burn_accum = 0.0
	_input_throttle = 0.0
	_input_steer = 0.0
	headlights_on = false
	forward_speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0


func _update_destruction(delta: float) -> void:
	if rover_exploded:
		wreck_smoke_remaining = maxf(0.0, wreck_smoke_remaining - delta)
		return
	if rover_health > 0.0:
		return
	if not _burn_started:
		_begin_burning()
	var step := minf(delta, burn_remaining)
	burn_remaining = maxf(0.0, burn_remaining - step)
	_burn_accum += step
	if _burn_accum >= BURN_TICK or (burn_remaining <= 0.0 and _burn_accum > 0.0):
		_apply_fire_damage(_burn_accum)
		_burn_accum = 0.0
	if burn_remaining <= 0.0:
		_explode_rover()


func _nearby_players() -> Array[CharacterBody3D]:
	var players: Array[CharacterBody3D] = []
	for node in get_tree().get_nodes_in_group("radar_astronauts"):
		if node is CharacterBody3D and node.has_method("apply_blast_hit") and not bool(node.get("is_dead")):
			players.append(node as CharacterBody3D)
	return players


func _is_this_rider(player: Node) -> bool:
	var driver := _resolve_rider_node(driver_peer_id, _driver_player)
	var passenger := _resolve_rider_node(passenger_peer_id, _passenger_player)
	return player == driver or player == passenger


func _apply_fire_damage(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var origin := global_position + Vector3.UP * 0.55
	for player in _nearby_players():
		var distance := player.global_position.distance_to(origin)
		var factor := 1.0 if _is_this_rider(player) else clampf(1.0 - distance / BURN_RADIUS, 0.0, 1.0)
		if factor > 0.0:
			_apply_crash_damage_to_rider(player, BURN_DPS * seconds * factor)


func _explode_rover() -> void:
	if rover_exploded:
		return
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	rover_exploded = true
	rover_health = 0.0
	burn_remaining = 0.0
	wreck_smoke_remaining = WRECK_SMOKE_DURATION
	headlights_on = false
	rover_fuel = 0.0
	rover_battery = 0.0
	forward_speed = 0.0
	steer_angle = 0.0
	_wheel_spin = 0.0
	velocity = Vector3.ZERO
	var origin := global_position + Vector3.UP * 0.55

	# Snapshot exposure before ejecting riders, then apply hit after exit so the
	# player's normal exit routine cannot erase the knockback velocity.
	var hits: Array[Dictionary] = []
	for player in _nearby_players():
		var seated := _is_this_rider(player)
		var distance := player.global_position.distance_to(origin)
		var factor := 1.0 if seated else clampf(1.0 - distance / BLAST_RADIUS, 0.0, 1.0)
		if factor <= 0.0:
			continue
		var direction := player.global_position - origin
		direction.y = 0.0
		direction = direction.normalized() if direction.length_squared() > 0.001 else global_basis.x
		var damage := MAX_BLAST_DAMAGE * pow(factor, 1.1)
		var impulse := direction * (9.0 * factor) + Vector3.UP * (4.2 * factor)
		hits.append({"player": player, "damage": damage, "impulse": impulse})
	var driver := _resolve_rider_node(driver_peer_id, _driver_player)
	var passenger := _resolve_rider_node(passenger_peer_id, _passenger_player)
	if driver != null:
		_complete_exit_rover(driver)
	else:
		driver_peer_id = 0
		_driver_player = null
	if passenger != null:
		_complete_exit_rover_passenger(passenger)
	else:
		passenger_peer_id = 0
		_passenger_player = null
	for hit in hits:
		var player: Node = hit["player"]
		if not is_instance_valid(player) or bool(player.get("is_dead")):
			continue
		if multiplayer.has_multiplayer_peer() and player.has_method("_rpc_apply_blast_hit"):
			player._rpc_apply_blast_hit.rpc_id(player.get_multiplayer_authority(), float(hit["damage"]), hit["impulse"])
		else:
			player.apply_blast_hit(float(hit["damage"]), hit["impulse"])
	_sync_visuals()
	if multiplayer.has_multiplayer_peer():
		_rpc_play_rover_explosion.rpc(origin)
	else:
		_play_rover_explosion(origin)


@rpc("authority", "call_local", "reliable")
func _rpc_play_rover_explosion(origin: Vector3) -> void:
	_play_rover_explosion(origin)


func _play_rover_explosion(origin: Vector3) -> void:
	var parent := get_parent()
	if parent != null:
		DamageFX.spawn_explosion(parent, origin)


@rpc("authority", "call_local", "reliable")
func _rpc_play_crash_fx(impact_pos: Vector3, strength: float) -> void:
	_play_crash_fx(impact_pos, strength)


func _play_crash_fx(impact_pos: Vector3, strength: float) -> void:
	_crash_jolt = maxf(_crash_jolt, strength)
	if _crash_audio != null and is_inside_tree():
		_crash_audio.global_position = impact_pos
		_crash_audio.pitch_scale = randf_range(0.92, 1.08)
		_crash_audio.play()

	var fx_parent := get_parent() if get_parent() != null else (get_tree().current_scene if is_inside_tree() else null)
	if fx_parent == null:
		return
	var fx := Node3D.new()
	fx.name = "RoverCrashFX"
	fx.position = impact_pos
	fx_parent.add_child(fx)

	var spark_light := OmniLight3D.new()
	spark_light.light_color = Color(1.0, 0.62, 0.18)
	spark_light.light_energy = 5.5 * strength
	spark_light.omni_range = 7.5
	fx.add_child(spark_light)

	var puff := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	sphere.radial_segments = 10
	sphere.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.68, 0.24, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.52, 0.14)
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = mat
	puff.mesh = sphere
	fx.add_child(puff)

	# Expanding spark fragments
	var spark_nodes: Array[MeshInstance3D] = []
	var spark_dirs: Array[Vector3] = []
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.06, 0.06, 0.18)
	for s_i in range(6):
		var sp := MeshInstance3D.new()
		sp.mesh = spark_mesh
		sp.material_override = mat
		var ang := (float(s_i) / 6.0) * TAU + 0.35
		var sdir := Vector3(cos(ang) * 0.85, 0.45 + 0.25 * float(s_i % 2), sin(ang) * 0.85).normalized()
		sp.look_at_from_position(Vector3.ZERO, sdir, Vector3.UP)
		fx.add_child(sp)
		spark_nodes.append(sp)
		spark_dirs.append(sdir)

	var tw := fx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector3.ONE * (2.6 * strength), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.tween_property(spark_light, "light_energy", 0.0, 0.22)
	for idx in range(spark_nodes.size()):
		tw.tween_property(spark_nodes[idx], "position", spark_dirs[idx] * (1.8 * strength), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(fx.queue_free)


func _animate_wheels_and_suspension(delta: float) -> void:
	_wheel_spin += (forward_speed / WHEEL_RADIUS) * delta
	if wheel_fl_pivot != null:
		wheel_fl_pivot.rotation.y = steer_angle
	if wheel_fr_pivot != null:
		wheel_fr_pivot.rotation.y = steer_angle
	if wheel_fl_mesh != null:
		wheel_fl_mesh.rotation.x = -_wheel_spin
	if wheel_rl_mesh != null:
		wheel_rl_mesh.rotation.x = -_wheel_spin
	if wheel_fr_mesh != null:
		wheel_fr_mesh.rotation.x = _wheel_spin
	if wheel_rr_mesh != null:
		wheel_rr_mesh.rotation.x = _wheel_spin

	if body_pivot != null and is_inside_tree():
		var target_basis := Basis.IDENTITY
		var target_drop_y := -0.10 if rover_exploded else 0.0
		var space := get_world_3d().direct_space_state
		if space != null:
			var h_fwd := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z)
			if h_fwd.length_squared() < 0.001:
				h_fwd = Vector3.FORWARD
			else:
				h_fwd = h_fwd.normalized()
			var h_right := Vector3(-h_fwd.z, 0.0, h_fwd.x)
			var p_fl := global_position - h_right * 0.80 + h_fwd * 0.86
			var p_fr := global_position + h_right * 0.80 + h_fwd * 0.86
			var p_rl := global_position - h_right * 0.80 - h_fwd * 0.86
			var p_rr := global_position + h_right * 0.80 - h_fwd * 0.86
			var ws := get_tree().get_first_node_in_group("world_sector")
			var excludes := _build_ground_probe_excludes()
			var h_fl := _probe_ground_y(p_fl, space, excludes, ws)
			var h_fr := _probe_ground_y(p_fr, space, excludes, ws)
			var h_rl := _probe_ground_y(p_rl, space, excludes, ws)
			var h_rr := _probe_ground_y(p_rr, space, excludes, ws)
			if h_fl > -900.0 and h_fr > -900.0 and h_rl > -900.0 and h_rr > -900.0:
				var avg_front := (h_fl + h_fr) * 0.5
				var avg_back := (h_rl + h_rr) * 0.5
				var avg_left := (h_fl + h_rl) * 0.5
				var avg_right := (h_fr + h_rr) * 0.5
				var avg_y := (avg_front + avg_back) * 0.5
				var v_right := Vector3(1.60, clampf(avg_right - avg_left, -2.0, 2.0), 0.0)
				var v_back := Vector3(0.0, clampf(avg_back - avg_front, -2.15, 2.15), 1.72)
				var up_n := v_back.cross(v_right).normalized()
				if up_n.y < 0.0:
					up_n = -up_n
				var max_tilt := 0.90
				var tilt_ang := Vector3.UP.angle_to(up_n)
				if tilt_ang > max_tilt and tilt_ang > 0.001:
					var axis := Vector3.UP.cross(up_n).normalized()
					up_n = Vector3.UP.rotated(axis, max_tilt).normalized()
				var x_axis := up_n.cross(Vector3.BACK).normalized()
				var z_axis := x_axis.cross(up_n).normalized()
				target_basis = Basis(x_axis, up_n, z_axis).orthonormalized()
				# Seat tires flush on curved/sloped terrain so wheels stay planted, and sink into quicksand mire
				target_drop_y = clampf(avg_y - global_position.y, -0.60, 0.38) - (0.10 if rover_exploded else 0.0) - quicksand_sink * 0.36
		var jolt_pitch := -_crash_jolt * 0.16
		var jolt_back := _crash_jolt * 0.10
		var slerp_t := clampf(delta * 14.0, 0.0, 1.0)
		target_basis = (target_basis * Basis(Vector3.RIGHT, jolt_pitch)).orthonormalized()
		body_pivot.transform.basis = body_pivot.transform.basis.orthonormalized().slerp(target_basis, slerp_t)
		body_pivot.position.y = lerpf(body_pivot.position.y, target_drop_y, slerp_t)
		body_pivot.position.z = lerpf(body_pivot.position.z, jolt_back, slerp_t)
	if _crash_jolt > 0.001:
		_crash_jolt = maxf(0.0, _crash_jolt - delta * 2.8)
		var shake := Vector3(
			sin(_crash_jolt * 38.0) * 0.07 * _crash_jolt,
			cos(_crash_jolt * 47.0) * 0.05 * _crash_jolt,
			0.0
		)
		if chase_camera != null:
			chase_camera.h_offset = shake.x
			chase_camera.v_offset = shake.y
		if fp_camera != null:
			fp_camera.h_offset = shake.x
			fp_camera.v_offset = shake.y
		for rider in [_driver_player, _passenger_player]:
			if rider != null and is_instance_valid(rider):
				var pcam := rider.get_node_or_null("Head/Camera3D") as Camera3D
				if pcam != null:
					pcam.h_offset = shake.x
					pcam.v_offset = shake.y
	else:
		if chase_camera != null:
			chase_camera.h_offset = 0.0
			chase_camera.v_offset = 0.0
		if fp_camera != null:
			fp_camera.h_offset = 0.0
			fp_camera.v_offset = 0.0
		for rider2 in [_driver_player, _passenger_player]:
			if rider2 != null and is_instance_valid(rider2):
				var pcam2 := rider2.get_node_or_null("Head/Camera3D") as Camera3D
				if pcam2 != null:
					pcam2.h_offset = 0.0
					pcam2.v_offset = 0.0


func _build_ground_probe_excludes() -> Array[RID]:
	var excludes: Array[RID] = [get_rid()]
	if not is_inside_tree():
		return excludes
	for p in get_tree().get_nodes_in_group("players"):
		if p is CollisionObject3D:
			excludes.append((p as CollisionObject3D).get_rid())
	for rv in get_tree().get_nodes_in_group("rovers"):
		if rv is CollisionObject3D and rv != self:
			excludes.append((rv as CollisionObject3D).get_rid())
	return excludes


func _probe_ground_y(pt: Vector3, space: PhysicsDirectSpaceState3D, excludes: Array[RID] = [], ws: Node = null) -> float:
	var q := PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 2.6, pt + Vector3.DOWN * 3.2, 1)
	q.exclude = excludes if not excludes.is_empty() else [get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y >= 0.38:
		return (hit["position"] as Vector3).y
	if ws != null and ws.has_method("sample_height"):
		return float(ws.call("sample_height", pt.x, pt.z))
	return -999.0


func _try_stair_step(pre_pos: Vector3, pre_vel: Vector3, delta: float) -> bool:
	var horiz_vel := Vector3(pre_vel.x, 0.0, pre_vel.z)
	var moved_horiz := Vector2(global_position.x - pre_pos.x, global_position.z - pre_pos.z).length()
	var expected_horiz := horiz_vel.length() * delta
	if expected_horiz < 0.001 or moved_horiz >= expected_horiz * 0.85:
		return false
	var step_motion := horiz_vel * delta
	var up_xform := Transform3D(global_transform.basis, pre_pos)
	if test_move(up_xform, Vector3.UP * MAX_STEP_HEIGHT):
		return false
	up_xform.origin += Vector3.UP * MAX_STEP_HEIGHT
	if test_move(up_xform, step_motion):
		return false
	var down_xform := Transform3D(up_xform.basis, up_xform.origin + step_motion)
	var down_col := KinematicCollision3D.new()
	if test_move(down_xform, Vector3.DOWN * MAX_STEP_HEIGHT, down_col):
		if down_col.get_normal().y >= 0.7:
			global_position = down_xform.origin + down_col.get_travel()
			velocity.x = pre_vel.x
			velocity.z = pre_vel.z
			apply_floor_snap()
			return true
	return false
