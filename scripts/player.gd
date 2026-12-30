extends CharacterBody3D

## First-person astronaut controller with multiplayer authority, synced flashlight,
## interact raycast, and procedural remote-player limb/helmet animation.

signal loot_changed

const SURVIVOR_LOOT_HELPER := preload("res://scripts/survivor_lootable.gd")
const ElectricSparkFX := preload("res://scripts/electric_spark_fx.gd")

const WALK_SPEED: float = 4.5
const SPRINT_SPEED: float = 7.2
const CROUCH_SPEED: float = 2.4
const JUMP_VELOCITY: float = 4.6
const MOUSE_SENSITIVITY: float = 0.0022
const STAND_HEAD_Y: float = 1.55
const WALK_CAMERA_FOV: float = 75.0
const ROVER_CAMERA_FOV: float = 80.0
const CROUCH_HEAD_Y: float = 0.95
const MAX_STEP_HEIGHT: float = 0.36
const FLASHLIGHT_VIEW_REST := Vector3(0.21, -0.17, -0.34)
const RADAR_VIEW_REST := Vector3(0.20, -0.15, -0.34)
const OXYGEN_VIEW_REST := Vector3(0.24, -0.22, -0.38)
const BATTERY_VIEW_REST := Vector3(0.22, -0.20, -0.36)
const BLACK_BOX_VIEW_REST := Vector3(0.0, -0.34, -0.52)
const WATER_BOTTLE_VIEW_REST := Vector3(0.22, -0.20, -0.36)
const MEDKIT_VIEW_REST := Vector3(0.24, -0.24, -0.38)
const ANTIDOTE_VIEW_REST := Vector3(0.22, -0.22, -0.36)
const ROVER_CASE_VIEW_REST := Vector3(0.24, -0.22, -0.38)
const ROVER_AKI_VIEW_REST := Vector3(0.24, -0.24, -0.40)
const FUEL_CAN_VIEW_REST := Vector3(0.24, -0.24, -0.40)
const TOOLBOX_VIEW_REST := Vector3(0.24, -0.22, -0.40)
const FLARE_GUN_VIEW_REST := Vector3(0.22, -0.18, -0.36)
const WARMER_VIEW_REST := Vector3(0.22, -0.20, -0.36)
const TUTORIAL_BOOK_VIEW_REST := Vector3(0.21, -0.20, -0.35)
const REVIVAL_VIEW_REST := Vector3(0.23, -0.22, -0.38)
const REVIVAL_HP_RATIO: float = 0.20
const DEBUG_FLY_SPEED: float = 32.0
const DEBUG_FLY_FAST_SPEED: float = 85.0
const BLACK_BOX_SPEED_MULT: float = 0.56
const WATER_WADE_SPEED_MULT: float = 0.72
const QUICKSAND_SPEED_MULT: float = 0.14
const QUICKSAND_JUMP_MULT: float = 0.18
const QUICKSAND_SUFFOCATION_DPS: float = 5.5
const QUICKSAND_ESCAPE_HITS_REQUIRED: int = 3
const QUICKSAND_BAR_SPEED: float = 1.45
const QUICKSAND_GREEN_WIDTHS: Array[float] = [0.28, 0.18, 0.10]
const QUICKSAND_ESCAPE_GRACE: float = 2.6
const FLASHLIGHT_SCENE := preload("res://assets/models/prop_flashlight.glb")
const FLASHLIGHT_BROKEN_SCENE := preload("res://assets/models/prop_flashlight_broken.glb")
const DROPPED_FLASHLIGHT_SCENE := preload("res://scenes/dropped_flashlight.tscn")
const RADAR_PROP_SCENE := preload("res://assets/models/prop_radar.glb")
const RADAR_BROKEN_PROP_SCENE := preload("res://assets/models/prop_radar_broken.glb")
const DROPPED_RADAR_SCENE := preload("res://scenes/dropped_radar.tscn")
const OXYGEN_PROP_SCENE := preload("res://assets/models/prop_oxygen_canister.glb")
const OXYGEN_CANISTER_SCENE := preload("res://scenes/oxygen_canister.tscn")
const BACKPACK_PROP_SCENE := preload("res://assets/models/prop_backpack.glb")
const BACKPACK_LV2_PROP_SCENE := preload("res://assets/models/prop_backpack_lv2.glb")
const BACKPACK_LV3_PROP_SCENE := preload("res://assets/models/prop_backpack_lv3.glb")
const BACKPACK_ITEM_SCENE := preload("res://scenes/backpack_item.tscn")
const BATTERY_PROP_SCENE := preload("res://assets/models/prop_battery.glb")
const BATTERY_BROKEN_PROP_SCENE := preload("res://assets/models/prop_battery_broken.glb")
const BATTERY_ITEM_SCENE := preload("res://scenes/battery_item.tscn")
const BLACK_BOX_PROP_SCENE := preload("res://assets/models/prop_black_box.glb")
const BLACK_BOX_ITEM_SCENE := preload("res://scenes/black_box_item.tscn")
const WATER_BOTTLE_PROP_SCENE := preload("res://assets/models/prop_water_bottle.glb")
const WATER_BOTTLE_ITEM_SCENE := preload("res://scenes/water_bottle.tscn")
const MEDKIT_PROP_SCENE := preload("res://assets/models/prop_medkit.glb")
const MEDKIT_ITEM_SCENE := preload("res://scenes/medkit_item.tscn")
const ANTIDOTE_PROP_SCENE := preload("res://assets/models/prop_antidote.glb")
const CORPSE_GHOST_SCRIPT := preload("res://scripts/corpse_ghost_fx.gd")
const ANTIDOTE_ITEM_SCENE := preload("res://scenes/antidote_item.tscn")
const ROVER_CASE_PROP_SCENE := preload("res://assets/models/prop_rover_case.glb")
const ROVER_CASE_ITEM_SCENE := preload("res://scenes/rover_case_item.tscn")
const ROVER_AKI_PROP_SCENE := preload("res://assets/models/prop_rover_aki.glb")
const ROVER_AKI_BROKEN_PROP_SCENE := preload("res://assets/models/prop_rover_aki_broken.glb")
const ROVER_AKI_ITEM_SCENE := preload("res://scenes/rover_aki_item.tscn")
const FUEL_CAN_PROP_SCENE := preload("res://assets/models/prop_fuel_can.glb")
const FUEL_CAN_ITEM_SCENE := preload("res://scenes/fuel_can_item.tscn")
const TOOLBOX_PROP_SCENE := preload("res://assets/models/prop_toolbox.glb")
const TOOLBOX_ITEM_SCENE := preload("res://scenes/toolbox_item.tscn")
const FLARE_GUN_PROP_SCENE := preload("res://assets/models/prop_flare_gun.glb")
const FLARE_ITEM_SCENE := preload("res://scenes/flare_item.tscn")
const WARMER_PROP_SCENE := preload("res://scenes/warmer_visual.tscn")
const WARMER_ITEM_SCENE := preload("res://scenes/warmer_item.tscn")
const TUTORIAL_BOOK_PROP_SCENE := preload("res://assets/models/prop_tutorial_book.glb")
const DROPPED_TUTORIAL_BOOK_SCENE := preload("res://scenes/dropped_tutorial_book.tscn")
const REVIVAL_PROP_SCENE := preload("res://assets/models/prop_revival.glb")
const REVIVAL_ITEM_SCENE := preload("res://scenes/revival_item.tscn")

const MAX_SLOTS_NO_BAG: int = 1
const MAX_SLOTS_LV1: int = 4
const MAX_SLOTS_LV2: int = 6
const MAX_SLOTS_LV3: int = 7
const MAX_SLOTS_WITH_BAG: int = 7
const HEAVY_SLOT_INDEX: int = 7
const MAX_HEALTH: float = 100.0
const MAX_OXYGEN: float = 100.0
const MAX_HYDRATION: float = 100.0
const MAX_COLD: float = 100.0
const OXYGEN_DRAIN_WALK: float = 0.22
const OXYGEN_DRAIN_SPRINT: float = 0.55
const OXYGEN_REFILL_INDOORS_RATE: float = 12.0
const HYDRATION_DRAIN_WALK: float = 0.14
const HYDRATION_DRAIN_SPRINT: float = 0.72
const HOT_HYDRATION_MULT: float = 2.35
const FOREST_HYDRATION_MULT: float = 0.52
const ROVER_SEATED_HYDRATION_MULT: float = 0.45
const ROVER_SEATED_OXYGEN_MULT: float = 0.50
const COLD_WARM_INDOORS_RATE: float = 9.5
const COLD_DPS: float = 2.8
const DEHYDRATION_DPS: float = 2.0
const OXYGEN_CANISTER_RESTORE: float = 50.0
const BATTERY_CELL_RESTORE: float = 60.0
const MEDKIT_HEAL_AMOUNT: float = 50.0
const WATER_DRINK_AMOUNT: float = 50.0
const WATER_HYDRATION_RESTORE: float = 35.0
const POISON_DURATION: float = 60.0
const POISON_SHOCK_DAMAGE: float = 5.0
const POISON_DPS: float = 24.0 / POISON_DURATION # Preserve original total poison damage.
const POND_HEALTH_DPS: float = 4.2
const POND_NAUSEA_MIN_LEVEL: float = 0.65
const TOOL_SHORT_CIRCUIT_DURATION: float = 3.0
const ELECTRIC_SHOCK_DPS: float = 9.0
const SUFFOCATION_DPS: float = 6.0
const FALL_SAFE_HEIGHT: float = 3.8
const FALL_SAFE_SPEED: float = 8.6
const FALL_DAMAGE_PER_METER: float = 11.5
const FALL_FAST_GRAVITY_MULT: float = 2.6
const TERMINAL_FALL_SPEED: float = 58.0
const FLASHLIGHT_DRAIN_PER_SEC: float = 0.35
const RADAR_DRAIN_PER_SEC: float = 0.48
const WARMER_DRAIN_PER_SEC: float = 1.15
const WARMER_COLD_REDUCE_RATE: float = 8.5
const POWERED_TOOLS := ["flashlight", "radar", "warmer"]
const ELECTRICAL_ITEMS := ["flashlight", "radar", "warmer", "battery", "rover_aki"]
const ROVER_SUPPLIES := ["rover_aki", "fuel_can"]
var _rover_supply_pending: bool = false
var _dead_exit_requested: bool = false

@export var has_flashlight: bool = false
@export var has_radar: bool = false
@export var has_oxygen_canister: bool = false
@export var active_item: String = "tutorial_book"
@export var flashlight_on: bool = false
@export var radar_on: bool = true
@export var flashlight_battery: float = 100.0
@export var radar_battery: float = 100.0
@export var has_backpack: bool = false
@export var backpack_level: int = 0
@export var stowed_heavy_item: String = ""
@export var has_battery_pack: bool = false
@export var has_black_box: bool = false
@export var has_water_bottle: bool = false
@export var has_medkit: bool = false
@export var has_antidote: bool = false
@export var has_rover_case: bool = false
@export var has_rover_aki: bool = false
@export var has_fuel_can: bool = false
@export var has_toolbox: bool = false
@export var has_flare_gun: bool = false
@export var has_warmer: bool = false
@export var has_tutorial_book: bool = true
@export var has_revival: bool = false
@export var warmer_on: bool = false
@export var warmer_battery: float = 100.0
@export var flashlight_broken: bool = false
@export var radar_broken: bool = false
@export var warmer_broken: bool = false
@export var battery_broken: bool = false
@export var rover_aki_broken: bool = false
@export var flashlight_shocking: bool = false
@export var radar_shocking: bool = false
@export var warmer_shocking: bool = false
@export var battery_shocking: bool = false
@export var rover_aki_shocking: bool = false
@export var is_driving_rover: bool = false
@export var is_passenger_rover: bool = false
@export var active_rover_path: NodePath = NodePath("")
@export var inventory_data: String = "tutorial_book"
@export var slot_o2_data: String = "100,100,100,100,100,100,100"
@export var slot_water_data: String = "0,0,0,0,0,0,0"
@export var slot_toxic_data: String = "0,0,0,0,0,0,0"
# One independent battery, switch, broken flag, and active short-circuit timer per regular slot.
@export var slot_tool_batteries: PackedFloat32Array = PackedFloat32Array([100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0])
@export var slot_tool_power: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0, 0])
@export var slot_tool_broken: PackedByteArray = PackedByteArray([0, 0, 0, 0, 0, 0, 0])
@export var slot_tool_shock: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
@export var active_slot: int = 0
@export var head_pitch: float = 0.0
@export var is_crouching: bool = false
@export var health: float = MAX_HEALTH
@export var oxygen: float = MAX_OXYGEN
@export var hydration: float = MAX_HYDRATION
@export var cold: float = 0.0
@export var poison_level: float = 0.0
@export var is_dead: bool = false
@export var immortal: bool = false
@export var allow_debug_fly: bool = false
@export var debug_fly: bool = false
@export var dead_loot_json: String = "[]"
@export var dropship_aboard: bool = false
@export var dropship_local_pos: Vector3 = Vector3.ZERO
@export var action_anim_seq: int = 0
@export var action_anim_kind: int = 0 # 0=none, 1=pickup, 2=drop

var loot_items: Array[Dictionary] = []
var _dead_searched: bool = false

var _cabin_zone_count: int = 0
var _water_zone_count: int = 0
var _quicksand_zone_count: int = 0
var _quicksand_sink_depth: float = 0.0
var _quicksand_escape_hits: int = 0
var _quicksand_bar_pos: float = 0.15
var _quicksand_bar_dir: float = 1.0
var _quicksand_green_min: float = 0.36
var _quicksand_green_max: float = 0.64
var _was_trapped_quicksand: bool = false
var _quicksand_escape_grace: float = 0.0
var _quicksand_feedback_timer: float = 0.0
var _quicksand_feedback_ok: bool = false
var _quicksand_sfx_player: AudioStreamPlayer = null
var _was_airborne: bool = false
var _was_aboard_descending: bool = false
var _dropship_exit_vel: Vector3 = Vector3.ZERO
var _knockback_vel: Vector3 = Vector3.ZERO
var _dropship_exit_grace: float = 0.0
var _fall_peak_y: float = 0.0
var _max_fall_speed: float = 0.0
var _footstep_dist: float = 0.95
var _footstep_side: int = 0
var _footstep_audio: AudioStreamPlayer3D = null
var _step_ground_a_stream: AudioStreamWAV = null
var _step_ground_b_stream: AudioStreamWAV = null
var _step_wet_stream: AudioStreamWAV = null
var _step_metal_a_stream: AudioStreamWAV = null
var _step_metal_b_stream: AudioStreamWAV = null
var _step_wood_a_stream: AudioStreamWAV = null
var _step_wood_b_stream: AudioStreamWAV = null
var _is_sprinting: bool = false
var _poison_timer: float = 0.0
var _dizzy_phase: float = 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _prompt_label: Label = null
var _prev_pos: Vector3 = Vector3.ZERO
var _prev_ship_local_pos: Vector3 = Vector3.ZERO
var _was_ship_anim_local: bool = false
var _remote_anim_speed: float = 0.0
var _remote_move_hold: float = 0.0
var _walk_phase: float = 0.0
var _local_bob_phase: float = 0.0
var _idle_phase: float = 0.0
var _last_flashlight_state: bool = false
var _last_has_flashlight: bool = false
var _last_has_radar: bool = false
var _last_has_oxygen: bool = false
var _last_active_item: String = ""
var _last_radar_on: bool = true
var _last_radar_battery: float = -1.0
var _last_has_backpack: bool = false
var _last_backpack_level: int = 0
var _last_stowed_heavy_item: String = ""
var _last_has_battery: bool = false
var _last_has_black_box: bool = false
var _last_has_water_bottle: bool = false
var _last_has_medkit: bool = false
var _last_has_antidote: bool = false
var _last_has_rover_case: bool = false
var _last_has_rover_aki: bool = false
var _last_has_fuel_can: bool = false
var _last_has_toolbox: bool = false
var _last_has_flare_gun: bool = false
var _last_has_warmer: bool = false
var _last_has_tutorial_book: bool = true
var _last_has_revival: bool = false
var _last_warmer_on: bool = false
var _last_warmer_battery: float = -1.0
var _last_flashlight_broken: bool = false
var _last_radar_broken: bool = false
var _last_warmer_broken: bool = false
var _last_battery_broken: bool = false
var _last_rover_aki_broken: bool = false
var _last_flashlight_shocking: bool = false
var _last_radar_shocking: bool = false
var _last_warmer_shocking: bool = false
var _last_battery_shocking: bool = false
var _last_rover_aki_shocking: bool = false
const ACTION_PICKUP_DURATION: float = 0.36
const ACTION_DROP_DURATION: float = 0.32
var _stow_item: String = ""
var _stow_timer: float = 0.0
var _action_ready: bool = false
var _action_anim_timer: float = 0.0
var _action_anim_dur: float = ACTION_PICKUP_DURATION
var _action_anim_kind: int = 0
var _seen_action_anim_seq: int = 0
var _lens_mat: StandardMaterial3D = null
var _led_mat: StandardMaterial3D = null
var _remote_flashlight: Node3D = null
var _remote_flashlight_broken: Node3D = null
var _remote_radar: Node3D = null
var _remote_radar_broken: Node3D = null
var _remote_oxygen: Node3D = null
var _remote_battery: Node3D = null
var _remote_battery_broken: Node3D = null
var _remote_black_box: Node3D = null
var _remote_water_bottle: Node3D = null
var _remote_medkit: Node3D = null
var _remote_antidote: Node3D = null
var _remote_rover_case: Node3D = null
var _remote_rover_aki: Node3D = null
var _remote_rover_aki_broken: Node3D = null
var _remote_fuel_can: Node3D = null
var _remote_toolbox: Node3D = null
var _remote_flare_gun: Node3D = null
var _remote_warmer: Node3D = null
var _remote_tutorial_book: Node3D = null
var _remote_revival: Node3D = null
var _fx_flashlight: Node3D = null
var _fx_radar: Node3D = null
var _fx_warmer: Node3D = null
var _fx_battery: Node3D = null
var _fx_rover_aki: Node3D = null
var _fx_remote_flashlight: Node3D = null
var _fx_remote_radar: Node3D = null
var _fx_remote_warmer: Node3D = null
var _fx_remote_battery: Node3D = null
var _fx_remote_rover_aki: Node3D = null
var _electric_zap_cooldown: float = 0.0
var _wear_backpack: Node3D = null
var _wear_backpack_lv2: Node3D = null
var _wear_backpack_lv3: Node3D = null
var _wear_cradle_black_box: Node3D = null
var _third_person: bool = false
var is_using_telescope: bool = false
var _telescope_zoom_fov: float = 18.0
var _telescope_saved_third_person: bool = false
var _active_telescope: Node = null
var _active_rover: Node = null
var _rover_look_yaw: float = 0.0
var _antidote_feedback_text: String = ""
var _antidote_feedback_timer: float = 0.0
var _in_fatal_toxic_zone: bool = false
var _saved_collision_mask: int = 1
var _saved_collision_layer: int = 1
var _dead_fall_angle: float = 0.0
var _dead_fall_ang_vel: float = 0.0
var _dead_fall_roll: float = 0.0
var _dead_impact_bounced: bool = false
var _was_dead_visual: bool = false
var _dead_interact_area: Area3D = null
var _dead_ghost_fx: Node3D = null

@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var third_person_arm: SpringArm3D = $Head/ThirdPersonArm
@onready var third_person_camera: Camera3D = $Head/ThirdPersonArm/ThirdPersonCamera
@onready var flashlight_model: Node3D = $Head/FlashlightModel
@onready var flashlight_broken_model: Node3D = $Head/FlashlightBrokenModel
@onready var radar_model: Node3D = $Head/RadarModel
@onready var oxygen_model: Node3D = $Head/OxygenModel
@onready var battery_model: Node3D = $Head/BatteryModel
@onready var battery_broken_model: Node3D = $Head/BatteryBrokenModel
@onready var black_box_model: Node3D = $Head/BlackBoxModel
@onready var water_bottle_model: Node3D = $Head/WaterBottleModel
@onready var medkit_model: Node3D = $Head/MedkitModel
@onready var antidote_model: Node3D = $Head/AntidoteModel
@onready var rover_case_model: Node3D = $Head/RoverCaseModel
@onready var rover_aki_model: Node3D = $Head/RoverAkiModel
@onready var rover_aki_broken_model: Node3D = $Head/RoverAkiBrokenModel
@onready var fuel_can_model: Node3D = $Head/FuelCanModel
@onready var toolbox_model: Node3D = $Head/ToolboxModel
@onready var flare_gun_model: Node3D = $Head/FlareGunModel
@onready var warmer_model: Node3D = $Head/WarmerModel
@onready var tutorial_book_model: Node3D = $Head/TutorialBookModel
@onready var revival_model: Node3D = $Head/RevivalModel
@onready var flashlight: SpotLight3D = $Head/Flashlight
@onready var interact_ray: RayCast3D = $Head/InteractRay
@onready var astronaut_model: Node3D = $AstronautModel
@onready var astro_root: Node3D = $AstronautModel/AstronautRoot
@onready var astro_torso: Node3D = $AstronautModel/AstronautRoot/Torso
@onready var astro_helmet: Node3D = $AstronautModel/AstronautRoot/Helmet
@onready var astro_arm_l: Node3D = $AstronautModel/AstronautRoot/ArmLeft
@onready var astro_arm_r: Node3D = $AstronautModel/AstronautRoot/ArmRight
@onready var astro_leg_l: Node3D = $AstronautModel/AstronautRoot/LegLeft
@onready var astro_leg_r: Node3D = $AstronautModel/AstronautRoot/LegRight


func _enter_tree() -> void:
	# Node name is the peer_id assigned by the server before replication.
	var peer_id := name.to_int()
	if peer_id > 0:
		set_multiplayer_authority(peer_id)
		var sync := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
		if sync != null:
			sync.set_multiplayer_authority(peer_id)
			sync.public_visibility = true


func _ready() -> void:
	add_to_group("players")
	process_priority = 100
	process_physics_priority = 100
	if body_collision != null and body_collision.shape != null:
		body_collision.shape = body_collision.shape.duplicate()
	var is_local := is_multiplayer_authority()
	interact_ray.enabled = is_local
	_prev_pos = global_position
	_idle_phase = float(abs(name.to_int()) % 7) * 0.9
	third_person_arm.add_excluded_object(get_rid())
	_init_footstep_audio()

	_init_flashlight_materials()
	_attach_remote_hand_items()
	_init_held_spark_fx()
	_ensure_dead_interact_area()
	radar_model.rotation_degrees = Vector3(-18.0, -14.0, 0.0)
	oxygen_model.rotation_degrees = Vector3(8.0, -18.0, -6.0)
	battery_model.rotation_degrees = Vector3(6.0, -16.0, -4.0)
	if battery_broken_model != null:
		battery_broken_model.rotation_degrees = Vector3(6.0, -16.0, -4.0)
	water_bottle_model.rotation_degrees = Vector3(6.0, -18.0, -4.0)
	medkit_model.rotation_degrees = Vector3(24.0, -26.0, -12.0)
	if antidote_model != null:
		antidote_model.rotation_degrees = Vector3(8.0, -18.0, -6.0)
	if rover_case_model != null:
		rover_case_model.position = ROVER_CASE_VIEW_REST
		rover_case_model.rotation_degrees = Vector3(4.0, -24.0, -6.0)
	if rover_aki_model != null:
		rover_aki_model.position = ROVER_AKI_VIEW_REST
		rover_aki_model.rotation_degrees = Vector3(4.0, -20.0, -4.0)
	if rover_aki_broken_model != null:
		rover_aki_broken_model.position = ROVER_AKI_VIEW_REST
		rover_aki_broken_model.rotation_degrees = Vector3(4.0, -20.0, -4.0)
	if fuel_can_model != null:
		fuel_can_model.position = FUEL_CAN_VIEW_REST
		fuel_can_model.rotation_degrees = Vector3(4.0, -18.0, -4.0)
	if toolbox_model != null:
		toolbox_model.position = TOOLBOX_VIEW_REST
		toolbox_model.rotation_degrees = Vector3(4.0, -20.0, -4.0)
	if flare_gun_model != null:
		flare_gun_model.position = FLARE_GUN_VIEW_REST
		flare_gun_model.rotation_degrees = Vector3(12.0, -10.0, 0.0)
	if warmer_model != null:
		warmer_model.position = WARMER_VIEW_REST
		warmer_model.rotation_degrees = Vector3(8.0, -16.0, -4.0)
	if tutorial_book_model != null:
		tutorial_book_model.position = TUTORIAL_BOOK_VIEW_REST
		tutorial_book_model.rotation_degrees = Vector3(32.0, -24.0, -16.0)
	if revival_model != null:
		revival_model.position = REVIVAL_VIEW_REST
		revival_model.rotation_degrees = Vector3(6.0, -18.0, -4.0)
	if radar_model.has_method("set_tracked_owner"):
		radar_model.set_tracked_owner(self)
	_update_camera_mode()
	_apply_flashlight_visuals(true)
	_seen_action_anim_seq = action_anim_seq
	_action_ready = true

	if is_local:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_prompt_label = get_tree().get_first_node_in_group("interact_prompt") as Label


func _trigger_action_anim(kind: int) -> void:
	if not _action_ready or is_dead or kind <= 0:
		return
	action_anim_kind = kind
	action_anim_seq += 1
	_seen_action_anim_seq = action_anim_seq
	_action_anim_kind = kind
	_action_anim_dur = ACTION_PICKUP_DURATION if kind == 1 else ACTION_DROP_DURATION
	_action_anim_timer = _action_anim_dur


func _step_action_anim(delta: float) -> void:
	if action_anim_seq != _seen_action_anim_seq:
		_seen_action_anim_seq = action_anim_seq
		if action_anim_kind > 0 and not is_dead:
			_action_anim_kind = action_anim_kind
			_action_anim_dur = ACTION_PICKUP_DURATION if action_anim_kind == 1 else ACTION_DROP_DURATION
			_action_anim_timer = _action_anim_dur
	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)
		if _action_anim_timer <= 0.0:
			_action_anim_kind = 0


func _is_loot_menu_open() -> bool:
	var lm := get_tree().get_first_node_in_group("loot_menu") if is_inside_tree() else null
	return lm != null and bool(lm.get("visible"))


func _is_pause_menu_open() -> bool:
	var pm := get_tree().get_first_node_in_group("pause_menu") if is_inside_tree() else null
	return pm != null and bool(pm.get("visible"))


func _is_ui_menu_open() -> bool:
	var wiring := get_tree().get_first_node_in_group("bts_wiring_menu") if is_inside_tree() else null
	var book := get_tree().get_first_node_in_group("tutorial_book_menu") if is_inside_tree() else null
	var intro := get_tree().get_first_node_in_group("intro_cutscene") if is_inside_tree() else null
	var credits := get_tree().get_first_node_in_group("credits_cutscene") if is_inside_tree() else null
	return _is_loot_menu_open() or _is_pause_menu_open() or (wiring != null and bool(wiring.get("visible"))) or (book != null and bool(book.get("visible"))) or intro != null or credits != null


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or not is_multiplayer_authority() or _is_ui_menu_open() or _rover_supply_pending:
		return

	if is_driving_rover or is_passenger_rover:
		var rover := _resolve_active_rover()
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if not _third_person:
				_rover_look_yaw = clampf(_rover_look_yaw - event.relative.x * MOUSE_SENSITIVITY, -1.55, 1.55)
				head_pitch = clampf(head_pitch - event.relative.y * MOUSE_SENSITIVITY, -0.78, 0.85)
				head.rotation = Vector3(head_pitch, _rover_look_yaw, 0.0)
		elif event.is_action_pressed("interact"):
			if is_driving_rover and rover != null and rover.has_method("request_exit_rover"):
				rover.request_exit_rover(self)
			elif is_passenger_rover and rover != null and rover.has_method("request_exit_rover_passenger"):
				rover.request_exit_rover_passenger(self)
		elif event.is_action_pressed("toggle_flashlight"):
			if is_driving_rover and rover != null and rover.has_method("toggle_headlights"):
				rover.toggle_headlights()
			if active_item == "flashlight" and has_flashlight:
				_toggle_held_flashlight()
		elif event.is_action_pressed("toggle_camera"):
			_third_person = not _third_person
			_update_camera_mode()
		elif event.is_action_pressed("switch_item"):
			_cycle_active_slot()
		elif event.is_action_pressed("drop_item"):
			_request_drop_active_item()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]:
			_select_slot(int(event.keycode - KEY_1))
		elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_handle_inventory_mouse_button(event as InputEventMouseButton)
		return

	if is_using_telescope:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var zoom_scale := clampf(_telescope_zoom_fov / 75.0, 0.08, 0.6)
			rotate_y(-event.relative.x * MOUSE_SENSITIVITY * zoom_scale)
			head_pitch = clampf(head_pitch - event.relative.y * MOUSE_SENSITIVITY * zoom_scale, -0.95, 0.95)
			head.rotation.x = head_pitch
			_sync_active_telescope_aim()
		elif event.is_action_pressed("toggle_camera"):
			_third_person = not _third_person
			_update_camera_mode()
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			exit_telescope()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_telescope_zoom_fov = maxf(6.0, _telescope_zoom_fov - 3.0)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_telescope_zoom_fov = minf(34.0, _telescope_zoom_fov + 3.0)
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		head_pitch = clampf(head_pitch - event.relative.y * MOUSE_SENSITIVITY, -1.35, 1.35)
		head.rotation.x = head_pitch
	elif event.is_action_pressed("toggle_flashlight"):
		_toggle_held_flashlight()
	elif event.is_action_pressed("toggle_camera"):
		_third_person = not _third_person
		_update_camera_mode()
	elif event.is_action_pressed("switch_item"):
		_cycle_active_slot()
	elif event.is_action_pressed("drop_item"):
		_request_drop_active_item()
	elif event.is_action_pressed("interact"):
		var target := _get_interact_target()
		if target != null:
			if target.has_method("interact_with"):
				target.interact_with(self)
			else:
				target.interact()
		elif active_item == "water_bottle" and has_water_bottle and is_in_water():
			scoop_pond_water()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F3, KEY_B]:
		toggle_debug_fly()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X:
		remove_backpack()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]:
		_select_slot(int(event.keycode - KEY_1))
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_handle_inventory_mouse_button(event as InputEventMouseButton)


func _handle_inventory_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if active_item == "oxygen" and has_oxygen_canister:
			use_held_oxygen_canister()
		elif active_item == "water_bottle" and has_water_bottle:
			use_held_water_bottle()
		elif active_item == "medkit" and has_medkit:
			use_held_medkit()
		elif active_item == "antidote" and has_antidote:
			use_held_antidote()
		elif active_item == "battery" and has_battery_pack:
			use_held_battery_cell()
		elif active_item == "rover_aki" and has_rover_aki:
			use_held_rover_aki()
		elif active_item == "fuel_can" and has_fuel_can:
			use_held_fuel_can()
		elif active_item == "toolbox" and has_toolbox:
			use_held_toolbox()
		elif active_item == "flare_gun" and has_flare_gun:
			use_held_flare_gun()
		elif active_item == "warmer" and has_warmer:
			_toggle_held_warmer()
		elif active_item == "radar" and has_radar:
			_toggle_held_radar()
		elif active_item == "flashlight" and has_flashlight:
			_toggle_held_flashlight()
		elif active_item == "tutorial_book" and has_tutorial_book:
			use_held_tutorial_book()
		elif active_item == "revival" and has_revival:
			use_held_revival()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		if active_item == "flashlight" or active_item == "radar" or active_item == "warmer":
			recharge_active_tool_from_inventory()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		_cycle_active_slot(-1)
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_cycle_active_slot(1)


func _toggle_held_flashlight() -> void:
	_toggle_held_tool("flashlight")


func _toggle_held_radar() -> void:
	_toggle_held_tool("radar")


func _toggle_held_warmer() -> void:
	_toggle_held_tool("warmer")


func _toggle_held_tool(kind: String) -> void:
	var slots := get_slots()
	if active_slot < 0 or active_slot >= slots.size() or slots[active_slot] != kind:
		return
	if get_slot_tool_broken(active_slot) or get_slot_tool_shock(active_slot) > 0.0:
		return
	_set_slot_tool_state(active_slot, get_slot_tool_battery(active_slot), not get_slot_tool_power(active_slot), false, 0.0)
	_sync_tool_state_from_slots()
	_apply_flashlight_visuals(true)


func _process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	var target_col_layer := 2 if is_dead else (0 if (is_driving_rover or is_passenger_rover) else 1)
	if collision_layer != target_col_layer:
		collision_layer = target_col_layer
	if _was_dead_visual != is_dead:
		_was_dead_visual = is_dead
		_sync_dead_body_shape(is_dead)
	_idle_phase += delta * 2.25
	_step_action_anim(delta)
	_apply_flashlight_visuals()
	_update_spark_fx(delta)
	if (is_driving_rover or is_passenger_rover) and not is_dead:
		_sync_to_rover_seat(_resolve_active_rover(), is_passenger_rover)

	if not is_multiplayer_authority():
		if dropship_aboard and not is_driving_rover and not is_passenger_rover and is_inside_tree():
			var ws_ship := get_tree().get_first_node_in_group("world_sector")
			var ds_node := ws_ship.get_node_or_null("DropshipSAR") as Node3D if ws_ship != null else null
			if ds_node != null and (ws_ship.get("is_dropship_descending") == true or ws_ship.get("is_dropship_ascending") == true):
				global_position = ds_node.global_transform * dropship_local_pos
		head.rotation.x = head_pitch
		_animate_astronaut_body(delta)
	else:
		if _third_person or is_dead:
			if is_dead:
				_animate_astronaut_body(delta)
			else:
				camera.position.y = lerpf(camera.position.y, 0.0, minf(1.0, delta * 10.0))
				_animate_astronaut_body(delta)
		else:
			_prev_pos = global_position
		if not _third_person:
			_animate_local_flashlight(delta)
		if _prompt_label != null:
			if not _antidote_feedback_text.is_empty() and _antidote_feedback_timer > 0.0:
				_prompt_label.text = _antidote_feedback_text
				_prompt_label.visible = true
			elif _is_ui_menu_open() or is_using_telescope or is_driving_rover or is_passenger_rover:
				_prompt_label.visible = false
			else:
				var target := _get_interact_target()
				if target != null:
					var prompt_text: String = target.get_interact_prompt_for(self) if target.has_method("get_interact_prompt_for") else target.get_interact_prompt()
					_prompt_label.text = prompt_text
					_prompt_label.visible = not prompt_text.is_empty()
				elif active_item == "water_bottle" and has_water_bottle and is_in_water():
					_prompt_label.text = "Water Bottle Full" if get_active_bottle_water() >= 99.5 else "[E] Scoop Pond Water"
					_prompt_label.visible = true
				else:
					_prompt_label.visible = false


func _update_camera_mode() -> void:
	var is_local := is_multiplayer_authority()
	if is_local and is_dead and is_inside_tree():
		var main_node := get_tree().get_first_node_in_group("world_item_manager")
		if main_node != null and bool(main_node.get("_is_spectating")):
			camera.current = false
			third_person_camera.current = false
			astronaut_model.visible = true
			_apply_flashlight_visuals(true)
			return
	if is_driving_rover or is_passenger_rover:
		var rover := _resolve_active_rover()
		if _third_person:
			camera.current = false
			third_person_camera.current = false
			if is_local and rover != null and rover.has_method("set_camera_mode"):
				rover.set_camera_mode(true, true)
		else:
			if is_local and rover != null and rover.has_method("set_camera_mode"):
				rover.set_camera_mode(false, false)
			camera.current = is_local
			third_person_camera.current = false
			_sync_to_rover_seat(rover, is_passenger_rover)
			camera.fov = ROVER_CAMERA_FOV
			head.rotation = Vector3(head_pitch, _rover_look_yaw, 0.0)
		astronaut_model.visible = (not is_local) or _third_person
		_apply_flashlight_visuals(true)
		return
	if is_local:
		var prev_rover := _resolve_active_rover()
		if prev_rover != null and prev_rover.has_method("set_camera_mode"):
			prev_rover.set_camera_mode(false, false)
	head.rotation.y = 0.0
	camera.current = is_local and not _third_person
	third_person_camera.current = is_local and _third_person
	astronaut_model.visible = (not is_local) or _third_person
	_apply_flashlight_visuals(true)


func toggle_telescope(eye_world: Vector3, look_dir: Vector3, telescope_node: Node = null) -> void:
	if is_using_telescope:
		exit_telescope()
		return
	_telescope_saved_third_person = _third_person
	if _third_person:
		_third_person = false
		_update_camera_mode()
	is_using_telescope = true
	_active_telescope = telescope_node
	_telescope_zoom_fov = 18.0
	if look_dir.length_squared() > 0.001:
		var flat := Vector2(look_dir.x, look_dir.z).normalized()
		rotation.y = atan2(-flat.x, -flat.y)
		head_pitch = clampf(asin(clampf(look_dir.y, -0.92, 0.92)), -0.95, 0.95)
		head.rotation.x = head_pitch
	if eye_world.length_squared() > 0.01:
		var d_horiz := Vector2(global_position.x - eye_world.x, global_position.z - eye_world.z).length()
		if d_horiz > 2.6:
			global_position = Vector3(eye_world.x, global_position.y, eye_world.z)
	_sync_active_telescope_aim()
	_apply_flashlight_visuals(true)


func exit_telescope() -> void:
	if not is_using_telescope:
		return
	_sync_active_telescope_aim()
	is_using_telescope = false
	_active_telescope = null
	camera.position = Vector3.ZERO
	if _telescope_saved_third_person:
		_third_person = true
		_update_camera_mode()
	else:
		_apply_flashlight_visuals(true)


func _sync_active_telescope_aim() -> void:
	if not is_using_telescope or _active_telescope == null or not is_instance_valid(_active_telescope):
		return
	var aim_dir := (-head.global_transform.basis.z).normalized()
	if _active_telescope.has_method("set_aim_direction"):
		_active_telescope.set_aim_direction(aim_dir)
	if not _third_person and _active_telescope.has_method("get_lens_eye_world"):
		camera.global_position = _active_telescope.get_lens_eye_world(aim_dir)


func get_telescope_magnification() -> float:
	return 75.0 / maxf(4.0, _telescope_zoom_fov)


func toggle_debug_fly() -> void:
	if not allow_debug_fly and not debug_fly:
		return
	set_debug_fly(not debug_fly)


func set_debug_fly(enabled: bool) -> void:
	if enabled and not allow_debug_fly:
		return
	if debug_fly == enabled:
		return
	debug_fly = enabled
	velocity = Vector3.ZERO
	if debug_fly:
		_saved_collision_mask = collision_mask
		collision_mask = 0
		is_crouching = false
		_is_sprinting = false
		_quicksand_sink_depth = 0.0
	else:
		collision_mask = _saved_collision_mask
		var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
		if ws != null and ws.has_method("sample_height"):
			var gh: float = float(ws.sample_height(global_position.x, global_position.z))
			if global_position.y < gh + 0.25:
				global_position.y = gh + 0.25


func get_max_slots() -> int:
	if backpack_level >= 3:
		return MAX_SLOTS_LV3
	if backpack_level == 2:
		return MAX_SLOTS_LV2
	if backpack_level == 1 or has_backpack:
		return MAX_SLOTS_LV1
	return MAX_SLOTS_NO_BAG


func has_heavy_slot() -> bool:
	return backpack_level >= 3


func get_total_selectable_slots() -> int:
	return (MAX_SLOTS_LV3 + 1) if has_heavy_slot() else get_max_slots()


func get_slots() -> Array[String]:
	var max_s := get_max_slots()
	var parts := inventory_data.split(",", true)
	var out: Array[String] = []
	for i in range(max_s):
		var val := parts[i].strip_edges() if i < parts.size() else ""
		out.append(val)
	return out


func _set_slots(slots: Array[String]) -> void:
	var max_s := get_max_slots()
	var trimmed: Array[String] = []
	for i in range(max_s):
		trimmed.append(slots[i] if i < slots.size() else "")
	inventory_data = ",".join(trimmed)


func get_used_slots() -> int:
	var count := 0
	for s in get_slots():
		if not s.is_empty():
			count += 1
	return count


func get_pickup_block_reason(kind: String) -> String:
	if has_black_box:
		return "Drop Black Box first ([G] Drop)"
	if kind == "black_box":
		if stowed_heavy_item == "black_box":
			return "Heavy Cradle Full"
		return ""
	if kind == "backpack" or kind.begins_with("backpack:"):
		var req_lvl := int(kind.split(":")[1]) if kind.contains(":") else 1
		if backpack_level > 0 and req_lvl <= backpack_level:
			return "Wearing Lv.%d Backpack ([X] Remove first)" % backpack_level
		return ""
	if get_slots().find("") == -1:
		var tip := "" if backpack_level > 0 else " - Equip Backpack"
		return "Inventory Full (%d/%d)%s" % [get_used_slots(), get_max_slots(), tip]
	return ""


func _parse_slot_floats(raw: String, default_val: float, max_val: float = 100.0) -> Array[float]:
	var parts := raw.split(",", true)
	var out: Array[float] = []
	for i in range(MAX_SLOTS_WITH_BAG):
		var val := float(parts[i]) if i < parts.size() else default_val
		out.append(clampf(val, 0.0, max_val))
	return out


func _encode_slot_floats(values: Array[float]) -> String:
	var strs: Array[String] = []
	for v in values:
		strs.append(str(int(round(v))))
	return ",".join(strs)


func get_o2_levels() -> Array[float]:
	return _parse_slot_floats(slot_o2_data, 100.0, 100.0)


func get_slot_o2_level(idx: int) -> float:
	var levels := get_o2_levels()
	return levels[idx] if (idx >= 0 and idx < levels.size()) else 100.0


func _set_slot_o2_level(idx: int, level: float) -> void:
	var levels := get_o2_levels()
	if idx < 0 or idx >= levels.size():
		return
	levels[idx] = clampf(level, 0.0, 100.0)
	slot_o2_data = _encode_slot_floats(levels)


func get_water_levels() -> Array[float]:
	return _parse_slot_floats(slot_water_data, 0.0, 100.0)


func get_slot_water_level(idx: int) -> float:
	var levels := get_water_levels()
	return levels[idx] if (idx >= 0 and idx < levels.size()) else 0.0


func get_active_bottle_water() -> float:
	return get_slot_water_level(active_slot)


func get_active_bottle_toxic() -> bool:
	return get_slot_water_toxic(active_slot)


func _set_slot_water_level(idx: int, level: float) -> void:
	var levels := get_water_levels()
	if idx < 0 or idx >= levels.size():
		return
	levels[idx] = clampf(level, 0.0, 100.0)
	slot_water_data = _encode_slot_floats(levels)


func get_water_toxic_flags() -> Array[bool]:
	var vals := _parse_slot_floats(slot_toxic_data, 0.0, 1.0)
	var out: Array[bool] = []
	for v in vals:
		out.append(v >= 0.5)
	return out


func get_slot_water_toxic(idx: int) -> bool:
	var flags := get_water_toxic_flags()
	return flags[idx] if (idx >= 0 and idx < flags.size()) else false


func _set_slot_water_toxic(idx: int, toxic: bool) -> void:
	var vals := _parse_slot_floats(slot_toxic_data, 0.0, 1.0)
	if idx < 0 or idx >= vals.size():
		return
	vals[idx] = 1.0 if toxic else 0.0
	slot_toxic_data = _encode_slot_floats(vals)


func get_slot_tool_battery(idx: int) -> float:
	return slot_tool_batteries[idx] if idx >= 0 and idx < slot_tool_batteries.size() else 0.0


func get_slot_tool_broken(idx: int) -> bool:
	return idx >= 0 and idx < slot_tool_broken.size() and slot_tool_broken[idx] != 0


func get_slot_tool_shock(idx: int) -> float:
	return slot_tool_shock[idx] if idx >= 0 and idx < slot_tool_shock.size() else 0.0


func get_slot_tool_power(idx: int) -> bool:
	return idx >= 0 and idx < slot_tool_power.size() and slot_tool_power[idx] != 0 and get_slot_tool_battery(idx) > 0.0 and not get_slot_tool_broken(idx) and get_slot_tool_shock(idx) <= 0.0


func _set_slot_tool_state(idx: int, battery: float, powered: bool, broken: bool = false, shock: float = 0.0) -> void:
	if idx < 0 or idx >= MAX_SLOTS_WITH_BAG:
		return
	var batteries := slot_tool_batteries.duplicate()
	var switches := slot_tool_power.duplicate()
	var broken_flags := slot_tool_broken.duplicate()
	var shock_timers := slot_tool_shock.duplicate()
	batteries[idx] = clampf(battery, 0.0, 100.0)
	broken_flags[idx] = 1 if broken else 0
	shock_timers[idx] = 0.0 if broken else maxf(0.0, shock)
	switches[idx] = 1 if (not broken) and shock_timers[idx] <= 0.0 and powered and batteries[idx] > 0.0 else 0
	slot_tool_batteries = batteries
	slot_tool_power = switches
	slot_tool_broken = broken_flags
	slot_tool_shock = shock_timers


func _tool_slot(kind: String, slots: Array[String]) -> int:
	if active_slot >= 0 and active_slot < slots.size() and slots[active_slot] == kind:
		return active_slot
	return slots.find(kind)


func _sync_tool_state_from_slots() -> void:
	# Legacy fields drive held models and are also replicated for remote players.
	var slots := get_slots()
	var fl_idx := _tool_slot("flashlight", slots)
	var rad_idx := _tool_slot("radar", slots)
	var heat_idx := _tool_slot("warmer", slots)
	var bat_idx := _tool_slot("battery", slots)
	var aki_idx := _tool_slot("rover_aki", slots)
	flashlight_battery = get_slot_tool_battery(fl_idx)
	flashlight_on = get_slot_tool_power(fl_idx)
	flashlight_broken = get_slot_tool_broken(fl_idx)
	flashlight_shocking = get_slot_tool_shock(fl_idx) > 0.0
	radar_battery = get_slot_tool_battery(rad_idx)
	radar_on = get_slot_tool_power(rad_idx)
	radar_broken = get_slot_tool_broken(rad_idx)
	radar_shocking = get_slot_tool_shock(rad_idx) > 0.0
	warmer_battery = get_slot_tool_battery(heat_idx)
	warmer_on = get_slot_tool_power(heat_idx)
	warmer_broken = get_slot_tool_broken(heat_idx)
	warmer_shocking = get_slot_tool_shock(heat_idx) > 0.0
	battery_broken = get_slot_tool_broken(bat_idx)
	battery_shocking = get_slot_tool_shock(bat_idx) > 0.0
	rover_aki_broken = get_slot_tool_broken(aki_idx)
	rover_aki_shocking = get_slot_tool_shock(aki_idx) > 0.0


func _has_powered_tool(kind: String) -> bool:
	var slots := get_slots()
	for i in range(slots.size()):
		if slots[i] == kind and get_slot_tool_power(i):
			return true
	return false


func _loot_entry_for_slot(idx: int, kind: String) -> Dictionary:
	if POWERED_TOOLS.has(kind):
		return {"kind": kind, "battery": get_slot_tool_battery(idx), "is_on": get_slot_tool_power(idx), "is_broken": get_slot_tool_broken(idx), "shock_remaining": get_slot_tool_shock(idx)}
	if kind == "battery":
		return {"kind": kind, "is_broken": get_slot_tool_broken(idx), "shock_remaining": get_slot_tool_shock(idx)}
	if kind == "rover_aki":
		return {"kind": kind, "battery": get_slot_tool_battery(idx), "is_broken": get_slot_tool_broken(idx), "shock_remaining": get_slot_tool_shock(idx)}
	if ROVER_SUPPLIES.has(kind):
		return {"kind": kind, "battery": get_slot_tool_battery(idx)}
	if kind == "oxygen":
		return {"kind": kind, "level": get_slot_o2_level(idx)}
	if kind == "water_bottle":
		return {"kind": kind, "level": get_slot_water_level(idx), "is_toxic": get_slot_water_toxic(idx)}
	return {"kind": kind}


func _insert_into_inventory_slot(
	kind: String,
	o2_level: float = 100.0,
	water_level: float = 0.0,
	is_toxic: bool = false,
	tool_battery: float = 100.0,
	tool_on: bool = false,
	tool_broken: bool = false,
	tool_shock: float = 0.0
) -> void:
	var slots := get_slots()
	var target_idx := active_slot if (active_slot >= 0 and active_slot < slots.size() and slots[active_slot].is_empty()) else slots.find("")
	if target_idx == -1:
		return
	slots[target_idx] = kind
	_set_slots(slots)
	if kind == "oxygen":
		_set_slot_o2_level(target_idx, o2_level)
	elif kind == "water_bottle":
		_set_slot_water_level(target_idx, water_level)
		_set_slot_water_toxic(target_idx, is_toxic)
	_set_slot_tool_state(
		target_idx,
		tool_battery if POWERED_TOOLS.has(kind) or ROVER_SUPPLIES.has(kind) else 0.0,
		(tool_on and not tool_broken and tool_shock <= 0.0) if POWERED_TOOLS.has(kind) else false,
		tool_broken if ELECTRICAL_ITEMS.has(kind) else false,
		tool_shock if ELECTRICAL_ITEMS.has(kind) else 0.0
	)
	active_slot = target_idx
	active_item = kind
	_sync_owned_flags_from_slots()
	_trigger_action_anim(1)


func _remove_from_inventory_slot(kind: String) -> void:
	var slots := get_slots()
	var idx := _tool_slot(kind, slots)
	if idx != -1:
		_remove_slot_at(idx)


func _remove_slot_at(idx: int) -> void:
	var slots := get_slots()
	if idx >= 0 and idx < slots.size():
		slots[idx] = ""
		_set_slots(slots)
		_set_slot_tool_state(idx, 0.0, false, false, 0.0)
		_sync_owned_flags_from_slots()


func _select_slot(idx: int) -> void:
	if has_black_box:
		return
	var total_s := get_total_selectable_slots()
	if idx < 0 or idx >= total_s:
		return
	if has_heavy_slot() and idx == HEAVY_SLOT_INDEX:
		active_slot = HEAVY_SLOT_INDEX
		active_item = stowed_heavy_item
		_sync_tool_state_from_slots()
		_apply_flashlight_visuals(true)
		return
	var slots := get_slots()
	active_slot = idx
	active_item = slots[idx]
	_sync_tool_state_from_slots()
	_apply_flashlight_visuals(true)


func receive_black_box() -> void:
	if not get_pickup_block_reason("black_box").is_empty():
		return
	if backpack_level >= 3 and stowed_heavy_item.is_empty():
		stowed_heavy_item = "black_box"
		_apply_flashlight_visuals(true)
		_trigger_action_anim(1)
		return
	has_black_box = true
	active_item = "black_box"
	_apply_flashlight_visuals(true)
	_trigger_action_anim(1)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_black_box() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_black_box()


func receive_backpack(level: int = 1) -> void:
	var target_lvl := clampi(level, 1, 3)
	if has_black_box:
		return
	if backpack_level > 0 and target_lvl <= backpack_level:
		return
	var old_lvl := backpack_level
	var current_slots := get_slots()
	backpack_level = target_lvl
	has_backpack = true
	_set_slots(current_slots)
	if active_slot >= get_max_slots() and not (has_heavy_slot() and active_slot == HEAVY_SLOT_INDEX):
		active_slot = 0
		active_item = get_slots()[0]
	_apply_flashlight_visuals(true)
	_trigger_action_anim(1)
	if old_lvl > 0:
		var fwd := -camera.global_basis.z
		var origin := head.global_position + fwd * 0.55
		var drop_vel := velocity * 0.35 + fwd * 2.2 + Vector3.UP * 0.8
		_release_dropped_backpack(old_lvl, "[]", origin, drop_vel, Vector3(1.5, 2.0, -1.5))


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_backpack(level: int = 1) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_backpack(level)


func remove_backpack() -> void:
	if backpack_level <= 0 or has_black_box:
		return
	var slots := get_slots()
	var kept_slot := slots[0] if not slots.is_empty() else ""
	var detached: Array[Dictionary] = []
	for i in range(1, slots.size()):
		var kind := slots[i]
		if kind.is_empty():
			continue
		detached.append(_loot_entry_for_slot(i, kind))
		_set_slot_tool_state(i, 0.0, false)
	if not stowed_heavy_item.is_empty():
		detached.append({"kind": stowed_heavy_item})
		stowed_heavy_item = ""

	var dropped_lvl := backpack_level
	backpack_level = 0
	has_backpack = false
	_set_slots([kept_slot])
	active_slot = 0
	active_item = kept_slot
	_sync_owned_flags_from_slots()
	_apply_flashlight_visuals(true)
	_trigger_action_anim(2)

	var fwd := -camera.global_basis.z
	var origin := head.global_position + fwd * 0.58 + Vector3.DOWN * 0.15
	var drop_vel := velocity * 0.45 + fwd * 2.8 + Vector3.UP * 1.15
	_release_dropped_backpack(dropped_lvl, JSON.stringify(detached), origin, drop_vel, Vector3(-2.5, 2.2, 2.0))


func _sync_owned_flags_from_slots() -> void:
	var slots := get_slots()
	has_flashlight = slots.has("flashlight")
	has_radar = slots.has("radar")
	has_oxygen_canister = slots.has("oxygen")
	has_battery_pack = slots.has("battery")
	has_water_bottle = slots.has("water_bottle")
	has_medkit = slots.has("medkit")
	has_antidote = slots.has("antidote")
	has_rover_case = slots.has("rover_case")
	has_rover_aki = slots.has("rover_aki")
	has_fuel_can = slots.has("fuel_can")
	has_toolbox = slots.has("toolbox")
	has_flare_gun = slots.has("flare_gun")
	has_warmer = slots.has("warmer")
	has_tutorial_book = slots.has("tutorial_book")
	has_revival = slots.has("revival")
	_sync_tool_state_from_slots()


func _release_dropped_backpack(level: int, json_str: String, desired_pos: Vector3, lin_vel: Vector3, ang_vel: Vector3) -> void:
	var spawn_xform := _compute_drop_transform(desired_pos)
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_drop_backpack.rpc_id(1, level, json_str, spawn_xform, lin_vel, ang_vel)
	else:
		_spawn_dropped_backpack_node(level, json_str, spawn_xform, lin_vel, ang_vel)


@rpc("any_peer", "call_local", "reliable")
func _rpc_drop_backpack(level: int, json_str: String, spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and get_multiplayer_authority() != sender_id:
		return
	_spawn_dropped_backpack_node(level, json_str, spawn_xform, lin_vel, ang_vel)


func _spawn_dropped_backpack_node(level: int, json_str: String, spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3) -> void:
	var item_mgr := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
	if item_mgr != null and item_mgr.has_method("spawn_backpack_item"):
		item_mgr.spawn_backpack_item(spawn_xform, lin_vel, ang_vel, level, json_str)
		return
	var dropped := BACKPACK_ITEM_SCENE.instantiate() as RigidBody3D
	dropped.transform = spawn_xform
	dropped.set("backpack_level", clampi(level, 1, 3))
	dropped.set("loot_json", json_str)
	dropped.linear_velocity = lin_vel
	dropped.angular_velocity = ang_vel
	get_tree().current_scene.add_child(dropped)


func receive_flashlight(was_on: bool, battery_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	if not get_pickup_block_reason("flashlight").is_empty():
		return
	_insert_into_inventory_slot("flashlight", 100.0, 0.0, false, battery_pct, was_on and not is_broken and shock_remaining <= 0.0, is_broken, shock_remaining)
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_flashlight(was_on: bool, battery_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_flashlight(was_on, battery_pct, is_broken, shock_remaining)


func receive_radar(was_on: bool = true, battery_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	if not get_pickup_block_reason("radar").is_empty():
		return
	_insert_into_inventory_slot("radar", 100.0, 0.0, false, battery_pct, was_on and not is_broken and shock_remaining <= 0.0, is_broken, shock_remaining)
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_radar(was_on: bool = true, battery_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_radar(was_on, battery_pct, is_broken, shock_remaining)


func receive_battery(is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	if not get_pickup_block_reason("battery").is_empty():
		return
	_insert_into_inventory_slot("battery", 100.0, 0.0, false, 100.0, false, is_broken, shock_remaining)
	has_battery_pack = get_slots().has("battery")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_battery(is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_battery(is_broken, shock_remaining)


func receive_warmer(was_on: bool = false, battery_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	if not get_pickup_block_reason("warmer").is_empty():
		return
	_insert_into_inventory_slot("warmer", 100.0, 0.0, false, battery_pct, was_on and not is_broken and shock_remaining <= 0.0, is_broken, shock_remaining)
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_warmer(was_on: bool = false, battery_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_warmer(was_on, battery_pct, is_broken, shock_remaining)


func _find_usable_battery_slot(slots: Array[String]) -> int:
	for i in range(slots.size()):
		if slots[i] == "battery" and not get_slot_tool_broken(i) and get_slot_tool_shock(i) <= 0.0:
			return i
	return -1


func use_held_battery_cell() -> bool:
	if active_item != "battery" or not has_battery_pack:
		return false
	if get_slot_tool_broken(active_slot) or get_slot_tool_shock(active_slot) > 0.0:
		return false
	var slots := get_slots()
	var lowest_idx := -1
	var lowest_bat := 99.0
	for i in range(slots.size()):
		if POWERED_TOOLS.has(slots[i]) and not get_slot_tool_broken(i) and get_slot_tool_shock(i) <= 0.0 and get_slot_tool_battery(i) < lowest_bat:
			lowest_idx = i
			lowest_bat = get_slot_tool_battery(i)
	if lowest_idx == -1:
		return false
	_set_slot_tool_state(lowest_idx, lowest_bat + BATTERY_CELL_RESTORE, get_slot_tool_power(lowest_idx), false, 0.0)
	_remove_slot_at(active_slot)
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)
	return true


func recharge_active_tool_from_inventory() -> bool:
	var slots := get_slots()
	if active_slot < 0 or active_slot >= slots.size() or not POWERED_TOOLS.has(slots[active_slot]):
		return false
	if get_slot_tool_broken(active_slot) or get_slot_tool_shock(active_slot) > 0.0:
		return false
	var battery := get_slot_tool_battery(active_slot)
	var bat_slot := _find_usable_battery_slot(slots)
	if battery >= 99.5 or bat_slot == -1:
		return false
	_set_slot_tool_state(active_slot, battery + BATTERY_CELL_RESTORE, get_slot_tool_power(active_slot), false, 0.0)
	_remove_slot_at(bat_slot)
	_apply_flashlight_visuals(true)
	return true

func receive_oxygen_canister(o2_level: float = 100.0) -> void:
	if not get_pickup_block_reason("oxygen").is_empty():
		return
	_insert_into_inventory_slot("oxygen", o2_level)
	has_oxygen_canister = get_slots().has("oxygen")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_oxygen_canister(o2_level: float = 100.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_oxygen_canister(o2_level)


func use_held_oxygen_canister() -> bool:
	if active_item != "oxygen" or not has_oxygen_canister or oxygen >= 99.0:
		return false
	if get_slot_o2_level(active_slot) <= 0.0:
		return false
	restore_oxygen(OXYGEN_CANISTER_RESTORE)
	_set_slot_o2_level(active_slot, 0.0)
	_apply_flashlight_visuals(true)
	return true


func receive_water_bottle(water_level: float = 0.0, is_toxic: bool = false) -> void:
	if not get_pickup_block_reason("water_bottle").is_empty():
		return
	_insert_into_inventory_slot("water_bottle", 100.0, water_level, is_toxic)
	has_water_bottle = get_slots().has("water_bottle")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_water_bottle(water_level: float = 0.0, is_toxic: bool = false) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_water_bottle(water_level, is_toxic)


func scoop_pond_water() -> bool:
	if active_item != "water_bottle" or not has_water_bottle:
		return false
	if get_slot_water_level(active_slot) >= 99.5:
		return false
	_set_slot_water_level(active_slot, 100.0)
	_set_slot_water_toxic(active_slot, true)
	water_bottle_model.position = WATER_BOTTLE_VIEW_REST + Vector3(0.0, -0.14, -0.10)
	_apply_flashlight_visuals(true)
	return true


func fill_held_clean_water(new_level: float) -> bool:
	if active_item != "water_bottle" or not has_water_bottle:
		return false
	var cur := get_slot_water_level(active_slot)
	if (cur > 0.5 and get_slot_water_toxic(active_slot)) or cur >= 99.5:
		return false
	_set_slot_water_level(active_slot, clampf(new_level, 0.0, 100.0))
	_set_slot_water_toxic(active_slot, false)
	water_bottle_model.position = WATER_BOTTLE_VIEW_REST + Vector3(0.0, -0.14, -0.10)
	_apply_flashlight_visuals(true)
	return true


@rpc("any_peer", "call_local", "reliable")
func _rpc_fill_held_clean_water(new_level: float) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	fill_held_clean_water(new_level)


func use_held_water_bottle() -> bool:
	if active_item != "water_bottle" or not has_water_bottle:
		return false
	var cur_water := get_slot_water_level(active_slot)
	if cur_water <= 0.0:
		return false
	var was_toxic := get_slot_water_toxic(active_slot)
	var gulp := minf(WATER_DRINK_AMOUNT, cur_water)
	hydration = minf(MAX_HYDRATION, hydration + WATER_HYDRATION_RESTORE * (gulp / WATER_DRINK_AMOUNT))
	var rem := maxf(0.0, cur_water - gulp)
	_set_slot_water_level(active_slot, rem)
	if rem <= 0.0:
		_set_slot_water_toxic(active_slot, false)
	water_bottle_model.position = WATER_BOTTLE_VIEW_REST + Vector3(-0.08, 0.12, 0.08)
	if was_toxic:
		_trigger_poisoning()
	_apply_flashlight_visuals(true)
	return true


func _trigger_poisoning() -> void:
	_poison_timer = POISON_DURATION
	poison_level = 1.0
	take_damage(POISON_SHOCK_DAMAGE)


func apply_spore_nausea(nausea_level: float = 0.72, damage_amount: float = 0.0) -> void:
	if is_dead or immortal:
		return
	_poison_timer = maxf(_poison_timer, POISON_DURATION * clampf(nausea_level, 0.0, 1.0))
	poison_level = clampf(_poison_timer / POISON_DURATION, 0.0, 1.0)
	if damage_amount > 0.0:
		take_damage(damage_amount)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_spore_nausea(nausea_level: float = 0.72, damage_amount: float = 0.0) -> void:
	apply_spore_nausea(nausea_level, damage_amount)


func receive_rover_case() -> void:
	if not get_pickup_block_reason("rover_case").is_empty():
		return
	_insert_into_inventory_slot("rover_case")
	has_rover_case = get_slots().has("rover_case")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_rover_case() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_rover_case()


func receive_rover_aki(level_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	if not get_pickup_block_reason("rover_aki").is_empty():
		return
	_insert_into_inventory_slot("rover_aki", 100.0, 0.0, false, level_pct, false, is_broken, shock_remaining)
	has_rover_aki = get_slots().has("rover_aki")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_rover_aki(level_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_rover_aki(level_pct, is_broken, shock_remaining)


func receive_fuel_can(level_pct: float = 100.0) -> void:
	if not get_pickup_block_reason("fuel_can").is_empty():
		return
	_insert_into_inventory_slot("fuel_can", 100.0, 0.0, false, level_pct)
	has_fuel_can = get_slots().has("fuel_can")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_fuel_can(level_pct: float = 100.0) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_fuel_can(level_pct)


func receive_toolbox() -> void:
	if not get_pickup_block_reason("toolbox").is_empty():
		return
	_insert_into_inventory_slot("toolbox")
	has_toolbox = get_slots().has("toolbox")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_toolbox() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_toolbox()


func _get_target_rover_for_supply() -> Node:
	if is_driving_rover:
		return _resolve_active_rover()
	if interact_ray != null and interact_ray.is_colliding():
		var node := interact_ray.get_collider() as Node
		while node != null:
			if node.is_in_group("rovers"):
				return node
			node = node.get_parent()
	return null


func use_held_rover_aki() -> bool:
	if active_item != "rover_aki" or not has_rover_aki or is_driving_rover or is_passenger_rover:
		return false
	if get_slot_tool_broken(active_slot) or get_slot_tool_shock(active_slot) > 0.0:
		return false
	return request_rover_supply(_get_target_rover_for_supply(), "install_aki")


func use_held_fuel_can() -> bool:
	if active_item != "fuel_can" or not has_fuel_can:
		return false
	return request_rover_supply(_get_target_rover_for_supply(), "refuel")


func use_held_toolbox() -> bool:
	if active_item != "toolbox" or not has_toolbox or is_driving_rover or is_passenger_rover:
		return false
	return request_rover_supply(_get_target_rover_for_supply(), "repair")


func request_rover_supply(rover: Node, action: String) -> bool:
	if rover == null or not rover.has_method("request_supply_service") or _rover_supply_pending or is_dead:
		return false
	_rover_supply_pending = true
	return bool(rover.request_supply_service(self, action, active_slot))


@rpc("any_peer", "call_local", "reliable")
func _rpc_rover_supply_result(action: String, slot: int, success: bool, level: float) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	_apply_rover_supply_result(action, slot, success, level)


func _apply_rover_supply_result(action: String, slot: int, success: bool, level: float) -> void:
	_rover_supply_pending = false
	if not success:
		return
	if action == "remove_aki":
		receive_rover_aki(level)
		return
	var slots := get_slots()
	if slot < 0 or slot >= slots.size():
		return
	if (action == "install_aki" and slots[slot] == "rover_aki") or (action == "repair" and slots[slot] == "toolbox"):
		slots[slot] = ""
		_set_slots(slots)
		_set_slot_tool_state(slot, 0.0, false)
		_sync_owned_flags_from_slots()
		_pick_fallback_active_item()
	elif action == "refuel" and slots[slot] == "fuel_can":
		_set_slot_tool_state(slot, level, false)
	_apply_flashlight_visuals(true)


func receive_flare_gun() -> void:
	if not get_pickup_block_reason("flare_gun").is_empty():
		return
	_insert_into_inventory_slot("flare_gun")
	has_flare_gun = get_slots().has("flare_gun")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_flare_gun() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_flare_gun()


func use_held_flare_gun() -> bool:
	if active_item != "flare_gun" or not has_flare_gun:
		return false
	if is_in_cabin():
		return false
	var item_mgr := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
	if item_mgr == null or not item_mgr.has_method("launch_flare_signal"):
		return false
	var muzzle := flare_gun_model.global_position if (flare_gun_model != null and flare_gun_model.visible) else (camera.global_position - camera.global_basis.z * 0.5)
	var aim := -camera.global_basis.z
	var flare_seed := randi_range(1000, 999999)
	_remove_from_inventory_slot("flare_gun")
	has_flare_gun = get_slots().has("flare_gun")
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)
	item_mgr.launch_flare_signal(muzzle, aim, flare_seed)
	return true


func consume_black_box() -> void:
	if has_black_box:
		has_black_box = false
	elif stowed_heavy_item == "black_box":
		stowed_heavy_item = ""
	else:
		return
	if active_slot == HEAVY_SLOT_INDEX and stowed_heavy_item.is_empty():
		active_item = ""
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_consume_black_box() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	consume_black_box()


func apply_blast_hit(dmg: float, knock_vec: Vector3) -> void:
	take_damage(dmg)
	if knock_vec.length_squared() > 0.001:
		var horiz := Vector3(knock_vec.x, 0.0, knock_vec.z)
		_knockback_vel = horiz
		velocity.y = maxf(velocity.y, knock_vec.y)
		if is_dead:
			velocity.x = horiz.x
			velocity.z = horiz.z


@rpc("any_peer", "call_local", "reliable")
func _rpc_apply_blast_hit(dmg: float, knock_vec: Vector3) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	apply_blast_hit(dmg, knock_vec)


func apply_corrosive_hit(dmg: float, nausea_sec: float = 6.0) -> void:
	if immortal or is_dead:
		return
	take_damage(dmg)
	if not is_dead and nausea_sec > 0.0:
		_poison_timer = minf(POISON_DURATION, maxf(_poison_timer, 0.0) + nausea_sec)
		poison_level = clampf(_poison_timer / POISON_DURATION, 0.0, 1.0)


@rpc("any_peer", "call_local", "reliable")
func _rpc_apply_corrosive_hit(dmg: float, nausea_sec: float) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	apply_corrosive_hit(dmg, nausea_sec)


func _resolve_active_rover() -> Node:
	if _active_rover != null and is_instance_valid(_active_rover):
		return _active_rover
	if not active_rover_path.is_empty() and is_inside_tree():
		var resolved := get_node_or_null(active_rover_path)
		if resolved != null:
			_active_rover = resolved
			return resolved
	return null


func _sync_to_rover_seat(rover: Node, is_passenger: bool = false) -> void:
	if rover == null:
		return
	var seat_path := "BodyPivot/PassengerSeat" if is_passenger else "BodyPivot/DriverSeat"
	var seat := rover.get_node_or_null(seat_path) as Node3D
	if seat == null:
		return
	var seat_basis := seat.global_transform.basis.orthonormalized()
	global_transform = Transform3D(seat_basis, seat.global_position - seat_basis.y * 0.34)
	# Keep the actual player's Head/Camera (and held tools) at the seat eye marker.
	# A seat-space offset follows the suspension and passenger's reversed orientation.
	var eye := seat.get_node_or_null("Eye") as Marker3D
	if eye != null:
		head.position = to_local(eye.global_position)
	else:
		head.position = Vector3(0.0, 1.28, 0.0)


func _enter_rover_seat(rover: Node, as_passenger: bool) -> void:
	if rover == null or is_dead:
		return
	if is_using_telescope:
		exit_telescope()
	_active_rover = rover
	active_rover_path = rover.get_path()
	is_driving_rover = not as_passenger
	is_passenger_rover = as_passenger
	if not debug_fly:
		_saved_collision_mask = collision_mask
	_saved_collision_layer = collision_layer
	collision_layer = 0
	collision_mask = 0
	if rover is PhysicsBody3D:
		(rover as PhysicsBody3D).add_collision_exception_with(self)
	is_crouching = false
	_is_sprinting = false
	_rover_look_yaw = 0.0
	head_pitch = 0.0
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	# Enter the rover using the player's selected POV.
	velocity = Vector3.ZERO
	_sync_to_rover_seat(rover, as_passenger)
	_update_camera_mode()


func _exit_rover_seat(exit_pos: Vector3, from_passenger: bool) -> void:
	if from_passenger and not is_passenger_rover:
		return
	if not from_passenger and not is_driving_rover:
		return
	var prev_rover := _resolve_active_rover()
	if from_passenger:
		is_passenger_rover = false
	else:
		is_driving_rover = false
	_active_rover = null
	active_rover_path = NodePath("")
	if prev_rover != null:
		if prev_rover is PhysicsBody3D:
			(prev_rover as PhysicsBody3D).remove_collision_exception_with(self)
		if prev_rover.has_method("set_camera_mode"):
			prev_rover.set_camera_mode(false, false)
	collision_layer = _saved_collision_layer
	collision_mask = _saved_collision_mask
	global_position = exit_pos
	global_rotation = Vector3(0.0, global_rotation.y, 0.0)
	_rover_look_yaw = 0.0
	head.rotation = Vector3(head_pitch, 0.0, 0.0)
	head.position = Vector3(0.0, STAND_HEAD_Y, 0.0)
	camera.position = Vector3.ZERO
	camera.fov = WALK_CAMERA_FOV
	velocity = Vector3.ZERO
	# Keep the most recently selected POV when getting out, too.
	_update_camera_mode()


func enter_rover(rover: Node) -> void:
	_enter_rover_seat(rover, false)


@rpc("any_peer", "call_local", "reliable")
func _rpc_set_driving_rover(rover_path: NodePath) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	var rover := get_node_or_null(rover_path)
	if rover != null:
		enter_rover(rover)


func exit_rover(exit_pos: Vector3) -> void:
	_exit_rover_seat(exit_pos, false)


@rpc("any_peer", "call_local", "reliable")
func _rpc_exit_rover_at(exit_pos: Vector3) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	exit_rover(exit_pos)


func enter_rover_passenger(rover: Node) -> void:
	_enter_rover_seat(rover, true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_set_passenger_rover(rover_path: NodePath) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	var rover := get_node_or_null(rover_path)
	if rover != null:
		enter_rover_passenger(rover)


func exit_rover_passenger(exit_pos: Vector3) -> void:
	_exit_rover_seat(exit_pos, true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_exit_rover_passenger_at(exit_pos: Vector3) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	exit_rover_passenger(exit_pos)


func receive_medkit() -> void:
	if not get_pickup_block_reason("medkit").is_empty():
		return
	_insert_into_inventory_slot("medkit")
	has_medkit = get_slots().has("medkit")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_medkit() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_medkit()


func use_held_medkit() -> bool:
	if active_item != "medkit" or not has_medkit or health >= 99.5:
		return false
	heal(MEDKIT_HEAL_AMOUNT)
	_remove_from_inventory_slot("medkit")
	has_medkit = get_slots().has("medkit")
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)
	return true


func receive_antidote() -> void:
	if not get_pickup_block_reason("antidote").is_empty():
		return
	_insert_into_inventory_slot("antidote")
	has_antidote = get_slots().has("antidote")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_antidote() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_antidote()


func receive_tutorial_book() -> void:
	if not get_pickup_block_reason("tutorial_book").is_empty():
		return
	_insert_into_inventory_slot("tutorial_book")
	has_tutorial_book = get_slots().has("tutorial_book")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_tutorial_book() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_tutorial_book()


func use_held_tutorial_book() -> bool:
	if active_item != "tutorial_book" or not has_tutorial_book or not is_multiplayer_authority():
		return false
	var menu := get_tree().get_first_node_in_group("tutorial_book_menu") if is_inside_tree() else null
	if menu != null and menu.has_method("open_book"):
		menu.open_book()
		return true
	return false


func receive_revival() -> void:
	if not get_pickup_block_reason("revival").is_empty():
		return
	_insert_into_inventory_slot("revival")
	has_revival = get_slots().has("revival")
	_apply_flashlight_visuals(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_receive_revival() -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	receive_revival()


func _get_revival_target() -> Node:
	if is_dead or not is_inside_tree():
		return null
	var direct := _get_interact_target()
	if direct != null and direct != self and direct is CharacterBody3D and direct.has_method("revive_from_death") and bool(direct.get("is_dead")):
		return direct
	return null


func use_held_revival() -> bool:
	if is_dead or active_item != "revival" or not has_revival or is_driving_rover or is_passenger_rover:
		return false
	var target := _get_revival_target()
	if target == null:
		_antidote_feedback_text = "Aim at or stand beside a fallen crewmate to revive!"
		_antidote_feedback_timer = 2.2
		return false
	return revive_teammate(target)


func revive_teammate(target: Node) -> bool:
	if is_dead or target == null or target == self or not bool(target.get("is_dead")):
		return false
	if not get_slots().has("revival"):
		return false
	if not is_multiplayer_authority():
		return false
	_remove_from_inventory_slot("revival")
	has_revival = get_slots().has("revival")
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)
	if multiplayer != null and multiplayer.has_multiplayer_peer() and target.has_method("_rpc_revive_player"):
		target._rpc_revive_player.rpc_id(target.get_multiplayer_authority(), REVIVAL_HP_RATIO)
	elif target.has_method("revive_from_death"):
		target.call("revive_from_death", REVIVAL_HP_RATIO)
	return true


@rpc("any_peer", "call_local", "reliable")
func _rpc_revive_player(hp_ratio: float = REVIVAL_HP_RATIO) -> void:
	if not is_multiplayer_authority():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	# Strictly enforce that another peer performs the revival in networked multiplayer
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and sender_id != 0 and sender_id == get_multiplayer_authority():
		return
	revive_from_death(hp_ratio)


func revive_from_death(hp_ratio: float = REVIVAL_HP_RATIO) -> void:
	if not is_dead:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not is_multiplayer_authority():
		return
	is_dead = false
	_dead_exit_requested = false
	_dead_fall_angle = 0.0
	_dead_fall_ang_vel = 0.0
	_dead_fall_roll = 0.0
	_dead_impact_bounced = false
	_was_dead_visual = false
	health = clampf(MAX_HEALTH * hp_ratio, 1.0, MAX_HEALTH)
	oxygen = maxf(oxygen, 55.0)
	hydration = maxf(hydration, 45.0)
	cold = minf(cold, 30.0)
	_poison_timer = 0.0
	poison_level = 0.0
	_dizzy_phase = 0.0
	_dead_searched = false
	loot_items.clear()
	dead_loot_json = "[]"
	_knockback_vel = Vector3.ZERO
	velocity = Vector3.ZERO
	_sync_dead_body_shape(false)
	collision_layer = 1
	collision_mask = _saved_collision_mask if _saved_collision_mask != 0 else 1
	head.position = Vector3(0.0, STAND_HEAD_Y, 0.0)
	head.rotation = Vector3(head_pitch, 0.0, 0.0)
	camera.rotation = Vector3.ZERO
	camera.fov = WALK_CAMERA_FOV
	_update_camera_mode()
	_apply_flashlight_visuals(true)
	if is_multiplayer_authority():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ensure_dead_interact_area() -> void:
	if _dead_interact_area != null and is_instance_valid(_dead_interact_area):
		return
	var area := Area3D.new()
	area.name = "DeadInteractArea"
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.76, 0.62, 1.80)
	cs.shape = box
	# Fit snugly over the prone astronaut silhouette from boots to helmet (-Z).
	cs.position = Vector3(0.0, 0.34, -0.65)
	area.add_child(cs)
	add_child(area)
	_dead_interact_area = area


func _sync_dead_body_shape(dead_state: bool) -> void:
	_ensure_dead_interact_area()
	if _dead_interact_area != null and is_instance_valid(_dead_interact_area):
		_dead_interact_area.collision_layer = 2 if dead_state else 0
		_dead_interact_area.monitorable = dead_state
	if dead_state and (_dead_ghost_fx == null or not is_instance_valid(_dead_ghost_fx)):
		var g := CORPSE_GHOST_SCRIPT.new() as Node3D
		if g != null:
			g.name = "CorpseGhost"
			add_child(g)
			_dead_ghost_fx = g
	if _dead_ghost_fx != null and is_instance_valid(_dead_ghost_fx):
		_dead_ghost_fx.call("set_enabled", dead_state)
	if body_collision == null:
		return
	var cap := body_collision.shape as CapsuleShape3D
	if dead_state:
		if cap != null:
			cap.height = 0.72
			cap.radius = 0.34
		body_collision.position = Vector3(0.0, 0.36, 0.0)
	else:
		if cap != null:
			cap.height = 1.8
			cap.radius = 0.35
		body_collision.position = Vector3(0.0, 0.9, 0.0)


func _get_world_toxic_info() -> Dictionary:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	if ws != null and ws.has_method("get_toxic_zone_info"):
		return ws.call("get_toxic_zone_info", global_position)
	return {"dist": 0.0, "zone": "safe", "intensity": 0.0, "fatal_depth": 0.0, "dps": 0.0, "nausea_level": 0.0}


func get_antidote_feedback() -> String:
	return _antidote_feedback_text if _antidote_feedback_timer > 0.0 else ""


func cure_poison() -> void:
	_poison_timer = 0.0
	poison_level = 0.0
	_dizzy_phase = 0.0


func use_held_antidote() -> bool:
	if active_item != "antidote" or not has_antidote:
		return false
	var tinfo := _get_world_toxic_info()
	var t_zone := str(tinfo.get("zone", "safe"))
	if t_zone == "fatal":
		_antidote_feedback_text = "ANTIDOTE INEFFECTIVE IN EXTREME TOXIC ZONE!"
		_antidote_feedback_timer = 2.8
		return false
	if t_zone == "warning":
		# Consume/attempt antidote, but outer toxic atmosphere immediately overrides the cure.
		_remove_from_inventory_slot("antidote")
		has_antidote = get_slots().has("antidote")
		_pick_fallback_active_item()
		_apply_flashlight_visuals(true)
		var min_nausea := maxf(0.45, float(tinfo.get("nausea_level", 0.55)))
		_poison_timer = maxf(_poison_timer, POISON_DURATION * min_nausea)
		poison_level = clampf(_poison_timer / POISON_DURATION, 0.0, 1.0)
		_antidote_feedback_text = "ANTIDOTE FAILED: OVERRIDDEN BY TOXIC PERIMETER!"
		_antidote_feedback_timer = 2.8
		return true
	if poison_level <= 0.005 and _poison_timer <= 0.0:
		return false
	cure_poison()
	_remove_from_inventory_slot("antidote")
	has_antidote = get_slots().has("antidote")
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)
	return true


func _pick_fallback_active_item() -> void:
	if has_black_box:
		active_item = "black_box"
	elif has_heavy_slot() and active_slot == HEAVY_SLOT_INDEX and not stowed_heavy_item.is_empty():
		active_item = stowed_heavy_item
	else:
		var slots := get_slots()
		active_slot = clampi(active_slot, 0, maxi(0, slots.size() - 1))
		active_item = slots[active_slot] if not slots.is_empty() else ""
		if active_item.is_empty():
			for i in range(slots.size()):
				if not slots[i].is_empty():
					active_slot = i
					active_item = slots[i]
					break
	_sync_tool_state_from_slots()


func _cycle_active_slot(step: int = 1) -> void:
	if has_black_box:
		return
	var total_s := get_total_selectable_slots()
	if total_s <= 0:
		active_slot = 0
		active_item = ""
		return
	var next_idx := posmod(active_slot + step, total_s)
	_select_slot(next_idx)


func _request_drop_active_item() -> void:
	if active_slot == HEAVY_SLOT_INDEX and stowed_heavy_item == "black_box":
		_release_world_item("black_box", head.global_position - camera.global_basis.z * 0.48 + Vector3.DOWN * 0.30, Vector3(-1.2, -1.0, -1.2), true, false, 100.0)
		return
	if active_item == "black_box" and has_black_box:
		_release_world_item("black_box", black_box_model.global_position, Vector3(-1.2, -1.0, -1.2), true, false, 100.0)
	elif active_item == "water_bottle" and has_water_bottle:
		_release_world_item("water_bottle", water_bottle_model.global_position, Vector3(-4.5, -3.5, -5.0), true, get_slot_water_toxic(active_slot), get_slot_water_level(active_slot))
	elif active_item == "medkit" and has_medkit:
		_release_world_item("medkit", medkit_model.global_position, Vector3(-3.2, -2.5, -3.8), true, false, 100.0)
	elif active_item == "antidote" and has_antidote:
		_release_world_item("antidote", antidote_model.global_position, Vector3(-3.8, -2.5, -4.2), true, false, 100.0)
	elif active_item == "rover_case" and has_rover_case:
		_release_world_item("rover_case", rover_case_model.global_position, Vector3(-2.6, 2.2, -3.4), true, true, 100.0)
	elif active_item == "rover_aki" and has_rover_aki:
		_release_world_item("rover_aki", rover_aki_model.global_position, Vector3(-2.8, 1.8, -3.0), true, false, get_slot_tool_battery(active_slot), rover_aki_broken, get_slot_tool_shock(active_slot))
	elif active_item == "fuel_can" and has_fuel_can:
		_release_world_item("fuel_can", fuel_can_model.global_position, Vector3(-2.8, 1.8, -3.0), true, false, get_slot_tool_battery(active_slot))
	elif active_item == "toolbox" and has_toolbox:
		_release_world_item("toolbox", toolbox_model.global_position, Vector3(-2.8, 1.8, -3.0), true, false, 100.0)
	elif active_item == "flare_gun" and has_flare_gun:
		_release_world_item("flare_gun", flare_gun_model.global_position, Vector3(-4.0, 2.2, -4.5), true, false, 100.0)
	elif active_item == "warmer" and has_warmer:
		_release_world_item("warmer", warmer_model.global_position, Vector3(-4.0, -3.0, -5.0), true, warmer_on, warmer_battery, warmer_broken, get_slot_tool_shock(active_slot))
	elif active_item == "oxygen" and has_oxygen_canister:
		_release_world_item("oxygen", oxygen_model.global_position, Vector3(-4.5, -3.5, -5.0), true, false, get_slot_o2_level(active_slot))
	elif active_item == "battery" and has_battery_pack:
		_release_world_item("battery", battery_model.global_position, Vector3(-4.5, -3.5, -5.0), true, false, 100.0, battery_broken, get_slot_tool_shock(active_slot))
	elif active_item == "radar" and has_radar:
		_release_world_item("radar", radar_model.global_position, Vector3(-5.0, -4.0, -6.5), true, radar_on, radar_battery, radar_broken, get_slot_tool_shock(active_slot))
	elif active_item == "flashlight" and has_flashlight:
		_release_world_item("flashlight", flashlight_model.global_position, Vector3(-5.5, -4.0, -7.5), true, flashlight_on, flashlight_battery, flashlight_broken, get_slot_tool_shock(active_slot))
	elif active_item == "tutorial_book" and has_tutorial_book and tutorial_book_model != null:
		_release_world_item("tutorial_book", tutorial_book_model.global_position, Vector3(-3.0, -2.5, -3.5), true, false, 100.0)
	elif active_item == "revival" and has_revival and revival_model != null:
		_release_world_item("revival", revival_model.global_position, Vector3(-3.2, -2.4, -3.6), true, false, 100.0)


func dock_item_at(kind: String, slot_xform: Transform3D) -> void:
	var slots := get_slots()
	var slot_idx := _tool_slot(kind, slots)
	var slot_shock := get_slot_tool_shock(slot_idx)
	if kind == "flashlight" and has_flashlight:
		_release_item_xform("flashlight", slot_xform, Vector3.ZERO, Vector3.ZERO, false, flashlight_battery, flashlight_broken, slot_shock)
	elif kind == "radar" and has_radar:
		_release_item_xform("radar", slot_xform, Vector3.ZERO, Vector3.ZERO, false, radar_battery, radar_broken, slot_shock)
	elif kind == "warmer" and has_warmer:
		_release_item_xform("warmer", slot_xform, Vector3.ZERO, Vector3.ZERO, false, warmer_battery, warmer_broken, slot_shock)
	elif kind == "oxygen" and has_oxygen_canister:
		_release_item_xform("oxygen", slot_xform, Vector3.ZERO, Vector3.ZERO, false, get_slot_o2_level(active_slot))
	elif kind == "water_bottle" and has_water_bottle:
		_release_item_xform("water_bottle", slot_xform, Vector3.ZERO, Vector3.ZERO, get_slot_water_toxic(active_slot), get_slot_water_level(active_slot))
	elif kind == "rover_aki" and has_rover_aki and active_item == "rover_aki":
		_release_item_xform("rover_aki", slot_xform, Vector3.ZERO, Vector3.ZERO, false, get_slot_tool_battery(active_slot), rover_aki_broken, slot_shock)
	elif kind == "medkit" and has_medkit:
		_release_item_xform("medkit", slot_xform, Vector3.ZERO, Vector3.ZERO, false, 100.0)
	elif kind == "antidote" and has_antidote:
		_release_item_xform("antidote", slot_xform, Vector3.ZERO, Vector3.ZERO, false, 100.0)
	elif kind == "revival" and has_revival:
		_release_item_xform("revival", slot_xform, Vector3.ZERO, Vector3.ZERO, false, 100.0)


func _release_world_item(kind: String, origin_pos: Vector3, spin_range: Vector3, tossed: bool, item_on: bool, item_battery: float = 100.0, item_broken: bool = false, item_shock: float = 0.0) -> void:
	var spawn_xform := _compute_drop_transform(origin_pos)
	var lin_vel := Vector3.ZERO
	var ang_vel := Vector3.ZERO
	if tossed:
		var forward := -camera.global_basis.z
		var toss_scale := 1.65 if kind == "rover_case" else (0.48 if kind == "black_box" else 1.0)
		var rover := _resolve_active_rover() if (is_driving_rover or is_passenger_rover) else null
		if rover != null and rover is Node3D:
			var r3 := rover as Node3D
			var rover_vel: Vector3 = r3.get("velocity") if r3.get("velocity") is Vector3 else Vector3.ZERO
			var out_dir := spawn_xform.origin - r3.global_position
			out_dir.y = 0.0
			out_dir = out_dir.normalized() if out_dir.length_squared() > 0.01 else r3.global_basis.x
			lin_vel = rover_vel * 0.75 + (out_dir * 2.8 + forward * 2.0 + Vector3.UP * 1.85) * toss_scale
		else:
			lin_vel = velocity * 0.5 + (forward * 3.6 + Vector3.UP * 1.25) * toss_scale
		ang_vel = Vector3(
			randf_range(-absf(spin_range.x), absf(spin_range.x)),
			randf_range(-absf(spin_range.y), absf(spin_range.y)),
			randf_range(-absf(spin_range.z), absf(spin_range.z)),
		)
	if _release_item_xform(kind, spawn_xform, lin_vel, ang_vel, item_on, item_battery, item_broken, item_shock) and tossed:
		_trigger_action_anim(2)


func _release_item_xform(kind: String, spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3, item_on: bool, item_battery: float = 100.0, item_broken: bool = false, item_shock: float = 0.0) -> bool:
	if kind == "black_box":
		if has_black_box:
			has_black_box = false
		elif stowed_heavy_item == "black_box":
			stowed_heavy_item = ""
		else:
			return false
	elif get_slots().has(kind) and not kind.is_empty():
		_remove_from_inventory_slot(kind)
	else:
		return false

	if active_slot == HEAVY_SLOT_INDEX and stowed_heavy_item.is_empty():
		active_item = ""
	_pick_fallback_active_item()
	_apply_flashlight_visuals(true)

	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_drop_item.rpc_id(1, kind, spawn_xform, lin_vel, ang_vel, item_on, item_battery, item_broken, item_shock)
	else:
		_spawn_world_item(kind, spawn_xform, lin_vel, ang_vel, item_on, item_battery, item_broken, item_shock)
	return true


@rpc("any_peer", "call_local", "reliable")
func _rpc_drop_item(kind: String, spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3, item_on: bool, item_battery: float = 100.0, item_broken: bool = false, item_shock: float = 0.0) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and get_multiplayer_authority() != sender_id:
		return
	_spawn_world_item(kind, spawn_xform, lin_vel, ang_vel, item_on, item_battery, item_broken, item_shock)


func _spawn_world_item(kind: String, spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3, item_on: bool, item_battery: float = 100.0, item_broken: bool = false, item_shock: float = 0.0) -> void:
	var item_mgr := get_tree().get_first_node_in_group("world_item_manager")
	if item_mgr != null:
		if kind == "flashlight" and item_mgr.has_method("spawn_dropped_flashlight"):
			item_mgr.spawn_dropped_flashlight(spawn_xform, lin_vel, ang_vel, item_on and not item_broken and item_shock <= 0.0, item_battery, item_broken, item_shock)
			return
		if kind == "radar" and item_mgr.has_method("spawn_dropped_radar"):
			item_mgr.spawn_dropped_radar(spawn_xform, lin_vel, ang_vel, item_on and not item_broken and item_shock <= 0.0, item_battery, item_broken, item_shock)
			return
		if kind == "oxygen" and item_mgr.has_method("spawn_oxygen_canister"):
			item_mgr.spawn_oxygen_canister(spawn_xform, lin_vel, ang_vel, item_battery)
			return
		if kind == "water_bottle" and item_mgr.has_method("spawn_water_bottle"):
			item_mgr.spawn_water_bottle(spawn_xform, lin_vel, ang_vel, item_battery, item_on)
			return
		if kind == "medkit" and item_mgr.has_method("spawn_medkit"):
			item_mgr.spawn_medkit(spawn_xform, lin_vel, ang_vel)
			return
		if kind == "antidote" and item_mgr.has_method("spawn_antidote"):
			item_mgr.spawn_antidote(spawn_xform, lin_vel, ang_vel)
			return
		if kind == "rover_case" and item_mgr.has_method("spawn_rover_case_item"):
			item_mgr.spawn_rover_case_item(spawn_xform, lin_vel, ang_vel, item_on)
			return
		if kind == "rover_aki" and item_mgr.has_method("spawn_rover_aki_item"):
			item_mgr.spawn_rover_aki_item(spawn_xform, lin_vel, ang_vel, item_battery, item_broken, item_shock)
			return
		if kind == "fuel_can" and item_mgr.has_method("spawn_fuel_can_item"):
			item_mgr.spawn_fuel_can_item(spawn_xform, lin_vel, ang_vel, item_battery)
			return
		if kind == "toolbox" and item_mgr.has_method("spawn_toolbox_item"):
			item_mgr.spawn_toolbox_item(spawn_xform, lin_vel, ang_vel)
			return
		if kind == "flare_gun" and item_mgr.has_method("spawn_flare_item"):
			item_mgr.spawn_flare_item(spawn_xform, lin_vel, ang_vel)
			return
		if kind == "warmer" and item_mgr.has_method("spawn_warmer_item"):
			item_mgr.spawn_warmer_item(spawn_xform, lin_vel, ang_vel, item_on and not item_broken and item_shock <= 0.0, item_battery, item_broken, item_shock)
			return
		if kind == "battery" and item_mgr.has_method("spawn_battery_item"):
			item_mgr.spawn_battery_item(spawn_xform, lin_vel, ang_vel, item_broken, item_shock)
			return
		if kind == "black_box" and item_mgr.has_method("spawn_black_box_item"):
			item_mgr.spawn_black_box_item(spawn_xform, lin_vel, ang_vel)
			return
		if kind == "tutorial_book" and item_mgr.has_method("spawn_tutorial_book"):
			item_mgr.spawn_tutorial_book(spawn_xform, lin_vel, ang_vel)
			return
		if kind == "revival" and item_mgr.has_method("spawn_revival_item"):
			item_mgr.spawn_revival_item(spawn_xform, lin_vel, ang_vel)
			return

	var scene_map := {
		"flashlight": DROPPED_FLASHLIGHT_SCENE,
		"radar": DROPPED_RADAR_SCENE,
		"oxygen": OXYGEN_CANISTER_SCENE,
		"battery": BATTERY_ITEM_SCENE,
		"black_box": BLACK_BOX_ITEM_SCENE,
		"water_bottle": WATER_BOTTLE_ITEM_SCENE,
		"medkit": MEDKIT_ITEM_SCENE,
		"antidote": ANTIDOTE_ITEM_SCENE,
		"rover_case": ROVER_CASE_ITEM_SCENE,
		"rover_aki": ROVER_AKI_ITEM_SCENE,
		"fuel_can": FUEL_CAN_ITEM_SCENE,
		"toolbox": TOOLBOX_ITEM_SCENE,
		"flare_gun": FLARE_ITEM_SCENE,
		"warmer": WARMER_ITEM_SCENE,
		"tutorial_book": DROPPED_TUTORIAL_BOOK_SCENE,
		"revival": REVIVAL_ITEM_SCENE,
	}
	var scene: PackedScene = scene_map.get(kind, DROPPED_FLASHLIGHT_SCENE)
	var dropped := scene.instantiate() as RigidBody3D
	dropped.transform = spawn_xform
	if kind == "flashlight" or kind == "radar" or kind == "warmer":
		dropped.set("is_broken", item_broken)
		dropped.set("shock_remaining", maxf(0.0, item_shock))
		dropped.set("is_on", (not item_broken) and item_shock <= 0.0 and item_on and item_battery > 0.0)
		dropped.set("battery", item_battery)
	elif kind == "battery":
		dropped.set("is_broken", item_broken)
		dropped.set("shock_remaining", maxf(0.0, item_shock))
	elif kind == "oxygen":
		dropped.set("oxygen_level", item_battery)
	elif kind == "water_bottle":
		dropped.set("water_level", item_battery)
		dropped.set("is_toxic", item_on)
	elif kind == "rover_aki":
		dropped.set("level_pct", item_battery)
		dropped.set("is_broken", item_broken)
		dropped.set("shock_remaining", maxf(0.0, item_shock))
	elif ROVER_SUPPLIES.has(kind):
		dropped.set("level_pct", item_battery)
	elif kind == "rover_case":
		dropped.set("is_armed", item_on)
		dropped.set("fuse_remaining", 2.8)
	dropped.linear_velocity = lin_vel
	dropped.angular_velocity = ang_vel
	get_tree().current_scene.add_child(dropped)


func _compute_drop_transform(desired_pos: Vector3) -> Transform3D:
	var origin := camera.global_position
	var desired := desired_pos
	var excludes: Array[RID] = [get_rid()]
	if is_driving_rover or is_passenger_rover:
		var rover := _resolve_active_rover()
		if rover != null and rover is CollisionObject3D:
			var r_col := rover as CollisionObject3D
			excludes.append(r_col.get_rid())
			origin = r_col.global_position + Vector3.UP * 1.35
			var aim_fwd := -camera.global_basis.z
			var right_dot := aim_fwd.dot(r_col.global_basis.x)
			if is_passenger_rover and absf(right_dot) < 0.25:
				desired = origin + r_col.global_basis.z * 2.15
			else:
				var side_sign := 1.0 if right_dot >= 0.0 else -1.0
				desired = origin + r_col.global_basis.x * (1.65 * side_sign) + Vector3.UP * 0.15
	var space_state := get_world_3d().direct_space_state
	if space_state != null:
		var query := PhysicsRayQueryParameters3D.create(origin, desired, 1)
		query.exclude = excludes
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			var dir := (desired - origin).normalized()
			desired = hit_pos - dir * 0.12
	return Transform3D(camera.global_basis, desired)


func _init_flashlight_materials() -> void:
	var mats := FlashlightVisuals.create_material_pair(flashlight_model)
	_lens_mat = mats["lens"]
	_led_mat = mats["led"]


func _attach_remote_hand_items() -> void:
	var hand_torch := FLASHLIGHT_SCENE.instantiate() as Node3D
	hand_torch.name = "RemoteFlashlight"
	hand_torch.position = Vector3(0.02, -0.56, -0.09)
	hand_torch.rotation = Vector3(-1.15, 0.0, 0.0)
	astro_arm_r.add_child(hand_torch)
	_remote_flashlight = hand_torch
	FlashlightVisuals.bind_overrides(FlashlightVisuals.find_mesh(hand_torch), _lens_mat, _led_mat)

	var hand_torch_brk := FLASHLIGHT_BROKEN_SCENE.instantiate() as Node3D
	hand_torch_brk.name = "RemoteFlashlightBroken"
	hand_torch_brk.position = Vector3(0.02, -0.56, -0.09)
	hand_torch_brk.rotation = Vector3(-1.15, 0.0, 0.0)
	hand_torch_brk.visible = false
	astro_arm_r.add_child(hand_torch_brk)
	_remote_flashlight_broken = hand_torch_brk

	var hand_radar := RADAR_PROP_SCENE.instantiate() as Node3D
	hand_radar.name = "RemoteRadar"
	hand_radar.position = Vector3(0.02, -0.58, -0.07)
	hand_radar.rotation = Vector3(-1.15, 0.0, 0.0)
	astro_arm_r.add_child(hand_radar)
	_remote_radar = hand_radar

	var hand_radar_brk := RADAR_BROKEN_PROP_SCENE.instantiate() as Node3D
	hand_radar_brk.name = "RemoteRadarBroken"
	hand_radar_brk.position = Vector3(0.02, -0.58, -0.07)
	hand_radar_brk.rotation = Vector3(-1.15, 0.0, 0.0)
	hand_radar_brk.visible = false
	astro_arm_r.add_child(hand_radar_brk)
	_remote_radar_broken = hand_radar_brk

	var hand_o2 := OXYGEN_PROP_SCENE.instantiate() as Node3D
	hand_o2.name = "RemoteOxygen"
	hand_o2.position = Vector3(0.02, -0.58, -0.08)
	hand_o2.rotation = Vector3(-0.35, 0.0, 0.0)
	astro_arm_r.add_child(hand_o2)
	_remote_oxygen = hand_o2

	var hand_bat := BATTERY_PROP_SCENE.instantiate() as Node3D
	hand_bat.name = "RemoteBattery"
	hand_bat.position = Vector3(0.02, -0.57, -0.08)
	hand_bat.rotation = Vector3(-0.45, 0.0, 0.0)
	astro_arm_r.add_child(hand_bat)
	_remote_battery = hand_bat

	var hand_bat_brk := BATTERY_BROKEN_PROP_SCENE.instantiate() as Node3D
	hand_bat_brk.name = "RemoteBatteryBroken"
	hand_bat_brk.position = Vector3(0.02, -0.57, -0.08)
	hand_bat_brk.rotation = Vector3(-0.45, 0.0, 0.0)
	hand_bat_brk.visible = false
	astro_arm_r.add_child(hand_bat_brk)
	_remote_battery_broken = hand_bat_brk

	var hand_wb := WATER_BOTTLE_PROP_SCENE.instantiate() as Node3D
	hand_wb.name = "RemoteWaterBottle"
	hand_wb.position = Vector3(0.02, -0.57, -0.08)
	hand_wb.rotation = Vector3(-0.40, 0.0, 0.0)
	astro_arm_r.add_child(hand_wb)
	_remote_water_bottle = hand_wb

	var hand_mk := MEDKIT_PROP_SCENE.instantiate() as Node3D
	hand_mk.name = "RemoteMedkit"
	hand_mk.position = Vector3(0.02, -0.56, -0.09)
	hand_mk.rotation = Vector3(-0.65, 0.0, 0.0)
	hand_mk.scale = Vector3(0.75, 0.75, 0.75)
	astro_arm_r.add_child(hand_mk)
	_remote_medkit = hand_mk

	var hand_ad := ANTIDOTE_PROP_SCENE.instantiate() as Node3D
	hand_ad.name = "RemoteAntidote"
	hand_ad.position = Vector3(0.02, -0.57, -0.08)
	hand_ad.rotation = Vector3(-0.45, 0.0, 0.0)
	hand_ad.scale = Vector3(0.90, 0.90, 0.90)
	astro_arm_r.add_child(hand_ad)
	_remote_antidote = hand_ad

	var hand_rc := ROVER_CASE_PROP_SCENE.instantiate() as Node3D
	hand_rc.name = "RemoteRoverCase"
	hand_rc.position = Vector3(0.02, -0.56, -0.10)
	hand_rc.rotation = Vector3(-0.55, 0.0, 0.0)
	hand_rc.scale = Vector3(0.72, 0.72, 0.72)
	astro_arm_r.add_child(hand_rc)
	_remote_rover_case = hand_rc

	var hand_ra := ROVER_AKI_PROP_SCENE.instantiate() as Node3D
	hand_ra.name = "RemoteRoverAki"
	hand_ra.position = Vector3(0.02, -0.57, -0.09)
	hand_ra.rotation = Vector3(-0.45, 0.0, 0.0)
	hand_ra.scale = Vector3(0.75, 0.75, 0.75)
	astro_arm_r.add_child(hand_ra)
	_remote_rover_aki = hand_ra

	var hand_ra_brk := ROVER_AKI_BROKEN_PROP_SCENE.instantiate() as Node3D
	hand_ra_brk.name = "RemoteRoverAkiBroken"
	hand_ra_brk.position = Vector3(0.02, -0.57, -0.09)
	hand_ra_brk.rotation = Vector3(-0.45, 0.0, 0.0)
	hand_ra_brk.scale = Vector3(0.75, 0.75, 0.75)
	hand_ra_brk.visible = false
	astro_arm_r.add_child(hand_ra_brk)
	_remote_rover_aki_broken = hand_ra_brk

	var hand_fc := FUEL_CAN_PROP_SCENE.instantiate() as Node3D
	hand_fc.name = "RemoteFuelCan"
	hand_fc.position = Vector3(0.02, -0.57, -0.09)
	hand_fc.rotation = Vector3(-0.45, 0.0, 0.0)
	hand_fc.scale = Vector3(0.78, 0.78, 0.78)
	astro_arm_r.add_child(hand_fc)
	_remote_fuel_can = hand_fc

	var hand_tb := TOOLBOX_PROP_SCENE.instantiate() as Node3D
	hand_tb.name = "RemoteToolbox"
	hand_tb.position = Vector3(0.02, -0.57, -0.09)
	hand_tb.rotation = Vector3(-0.45, 0.0, 0.0)
	hand_tb.scale = Vector3(0.78, 0.78, 0.78)
	astro_arm_r.add_child(hand_tb)
	_remote_toolbox = hand_tb

	var hand_flr := FLARE_GUN_PROP_SCENE.instantiate() as Node3D
	hand_flr.name = "RemoteFlareGun"
	hand_flr.position = Vector3(0.02, -0.56, -0.10)
	hand_flr.rotation = Vector3(-1.05, 0.0, 0.0)
	astro_arm_r.add_child(hand_flr)
	_remote_flare_gun = hand_flr

	var hand_wm := WARMER_PROP_SCENE.instantiate() as Node3D
	hand_wm.name = "RemoteWarmer"
	hand_wm.position = Vector3(0.02, -0.57, -0.09)
	hand_wm.rotation = Vector3(-0.55, 0.0, 0.0)
	hand_wm.scale = Vector3(0.82, 0.82, 0.82)
	astro_arm_r.add_child(hand_wm)
	_remote_warmer = hand_wm

	var hand_book := TUTORIAL_BOOK_PROP_SCENE.instantiate() as Node3D
	hand_book.name = "RemoteTutorialBook"
	hand_book.position = Vector3(0.02, -0.56, -0.09)
	hand_book.rotation = Vector3(-0.50, 0.0, 0.0)
	hand_book.scale = Vector3(0.85, 0.85, 0.85)
	astro_arm_r.add_child(hand_book)
	_remote_tutorial_book = hand_book

	var hand_rev := REVIVAL_PROP_SCENE.instantiate() as Node3D
	hand_rev.name = "RemoteRevival"
	hand_rev.position = Vector3(0.02, -0.57, -0.09)
	hand_rev.rotation = Vector3(-0.52, 0.0, 0.0)
	hand_rev.scale = Vector3(0.78, 0.78, 0.78)
	astro_arm_r.add_child(hand_rev)
	_remote_revival = hand_rev

	var hand_bb := BLACK_BOX_PROP_SCENE.instantiate() as Node3D
	hand_bb.name = "RemoteBlackBox"
	hand_bb.position = Vector3(0.0, 0.96, -0.44)
	hand_bb.scale = Vector3(0.85, 0.85, 0.85)
	astro_torso.add_child(hand_bb)
	_remote_black_box = hand_bb

	var wear_bag := BACKPACK_PROP_SCENE.instantiate() as Node3D
	wear_bag.name = "WearBackpackLv1"
	wear_bag.position = Vector3(0.0, 1.16, 0.25)
	wear_bag.scale = Vector3(0.9, 0.9, 0.9)
	astro_torso.add_child(wear_bag)
	_wear_backpack = wear_bag

	var wear_bag2 := BACKPACK_LV2_PROP_SCENE.instantiate() as Node3D
	wear_bag2.name = "WearBackpackLv2"
	wear_bag2.position = Vector3(0.0, 1.17, 0.26)
	wear_bag2.scale = Vector3(0.92, 0.92, 0.92)
	astro_torso.add_child(wear_bag2)
	_wear_backpack_lv2 = wear_bag2

	var wear_bag3 := BACKPACK_LV3_PROP_SCENE.instantiate() as Node3D
	wear_bag3.name = "WearBackpackLv3"
	wear_bag3.position = Vector3(0.0, 1.18, 0.27)
	wear_bag3.scale = Vector3(0.95, 0.95, 0.95)
	astro_torso.add_child(wear_bag3)
	_wear_backpack_lv3 = wear_bag3

	var cradle_bb := BLACK_BOX_PROP_SCENE.instantiate() as Node3D
	cradle_bb.name = "WearCradleBlackBox"
	cradle_bb.position = Vector3(0.0, 0.95, 0.43)
	cradle_bb.scale = Vector3(0.72, 0.72, 0.72)
	astro_torso.add_child(cradle_bb)
	_wear_cradle_black_box = cradle_bb


func _init_held_spark_fx() -> void:
	_fx_flashlight = ElectricSparkFX.ensure_fx(flashlight_model, Vector3(0.0, 0.0, -0.06), 0.75)
	_fx_radar = ElectricSparkFX.ensure_fx(radar_model, Vector3(0.0, 0.0, 0.0), 0.80)
	_fx_warmer = ElectricSparkFX.ensure_fx(warmer_model, Vector3(0.0, 0.0, 0.0), 0.85)
	_fx_battery = ElectricSparkFX.ensure_fx(battery_model, Vector3(0.0, 0.02, 0.0), 0.80)
	_fx_rover_aki = ElectricSparkFX.ensure_fx(rover_aki_model, Vector3(0.0, 0.05, 0.0), 1.05)
	_fx_remote_flashlight = ElectricSparkFX.ensure_fx(_remote_flashlight, Vector3(0.0, 0.0, -0.05), 0.70)
	_fx_remote_radar = ElectricSparkFX.ensure_fx(_remote_radar, Vector3.ZERO, 0.75)
	_fx_remote_warmer = ElectricSparkFX.ensure_fx(_remote_warmer, Vector3.ZERO, 0.80)
	_fx_remote_battery = ElectricSparkFX.ensure_fx(_remote_battery, Vector3.ZERO, 0.75)
	_fx_remote_rover_aki = ElectricSparkFX.ensure_fx(_remote_rover_aki, Vector3.ZERO, 0.95)


func _update_spark_fx(delta: float) -> void:
	var is_local := is_multiplayer_authority()
	var show_fp := is_local and (not _third_person) and (not is_using_telescope)
	var show_rem := ((not is_local) or _third_person) and not (is_driving_rover or is_passenger_rover)
	ElectricSparkFX.update_fx(_fx_flashlight, show_fp and flashlight_model.visible and flashlight_shocking, delta)
	ElectricSparkFX.update_fx(_fx_radar, show_fp and radar_model.visible and radar_shocking, delta)
	ElectricSparkFX.update_fx(_fx_warmer, show_fp and warmer_model != null and warmer_model.visible and warmer_shocking, delta)
	ElectricSparkFX.update_fx(_fx_battery, show_fp and battery_model.visible and battery_shocking, delta)
	ElectricSparkFX.update_fx(_fx_rover_aki, show_fp and rover_aki_model != null and rover_aki_model.visible and rover_aki_shocking, delta)
	ElectricSparkFX.update_fx(_fx_remote_flashlight, show_rem and _remote_flashlight != null and _remote_flashlight.visible and flashlight_shocking, delta)
	ElectricSparkFX.update_fx(_fx_remote_radar, show_rem and _remote_radar != null and _remote_radar.visible and radar_shocking, delta)
	ElectricSparkFX.update_fx(_fx_remote_warmer, show_rem and _remote_warmer != null and _remote_warmer.visible and warmer_shocking, delta)
	ElectricSparkFX.update_fx(_fx_remote_battery, show_rem and _remote_battery != null and _remote_battery.visible and battery_shocking, delta)
	ElectricSparkFX.update_fx(_fx_remote_rover_aki, show_rem and _remote_rover_aki != null and _remote_rover_aki.visible and rover_aki_shocking, delta)


func _apply_flashlight_visuals(force: bool = false) -> void:
	var showing_bb := has_black_box and active_item == "black_box"
	var showing_o2 := (not showing_bb) and has_oxygen_canister and active_item == "oxygen"
	var showing_wb := (not showing_bb) and (not showing_o2) and has_water_bottle and active_item == "water_bottle"
	var showing_mk := (not showing_bb) and (not showing_o2) and (not showing_wb) and has_medkit and active_item == "medkit"
	var showing_ad := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and has_antidote and active_item == "antidote"
	var showing_rc := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and has_rover_case and active_item == "rover_case"
	var showing_ra := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and has_rover_aki and active_item == "rover_aki"
	var showing_fc := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and has_fuel_can and active_item == "fuel_can"
	var showing_tb := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and has_toolbox and active_item == "toolbox"
	var showing_flr := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and has_flare_gun and active_item == "flare_gun"
	var showing_wm := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and (not showing_flr) and has_warmer and active_item == "warmer"
	var showing_bat := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and (not showing_flr) and (not showing_wm) and has_battery_pack and active_item == "battery"
	var showing_radar := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and (not showing_flr) and (not showing_wm) and (not showing_bat) and has_radar and active_item == "radar"
	var showing_torch := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and (not showing_flr) and (not showing_wm) and (not showing_bat) and has_flashlight and active_item == "flashlight"
	var showing_rev := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and (not showing_flr) and (not showing_wm) and (not showing_bat) and (not showing_radar) and (not showing_torch) and has_revival and active_item == "revival"
	var showing_book := (not showing_bb) and (not showing_o2) and (not showing_wb) and (not showing_mk) and (not showing_ad) and (not showing_rc) and (not showing_ra) and (not showing_fc) and (not showing_tb) and (not showing_flr) and (not showing_wm) and (not showing_bat) and (not showing_radar) and (not showing_torch) and (not showing_rev) and has_tutorial_book and active_item == "tutorial_book"
	if is_dead:
		showing_bb = false
		showing_o2 = false
		showing_wb = false
		showing_mk = false
		showing_ad = false
		showing_rc = false
		showing_ra = false
		showing_fc = false
		showing_tb = false
		showing_flr = false
		showing_wm = false
		showing_bat = false
		showing_radar = false
		showing_torch = false
		showing_rev = false
		showing_book = false
	var active_beam := showing_torch and (not flashlight_broken) and (not flashlight_shocking) and flashlight_on and flashlight_battery > 0.0
	var active_radar_power := has_radar and (not radar_broken) and (not radar_shocking) and radar_on and radar_battery > 0.0
	var active_warmer_power := has_warmer and (not warmer_broken) and (not warmer_shocking) and warmer_on and warmer_battery > 0.0
	var battery_step_changed := absf(_last_radar_battery - radar_battery) >= 0.5 or (radar_battery <= 0.0 and _last_radar_battery > 0.0) or absf(_last_warmer_battery - warmer_battery) >= 0.5
	if (
		not force
		and _last_flashlight_state == active_beam
		and _last_has_flashlight == has_flashlight
		and _last_has_radar == has_radar
		and _last_has_oxygen == has_oxygen_canister
		and _last_has_water_bottle == has_water_bottle
		and _last_has_medkit == has_medkit
		and _last_has_antidote == has_antidote
		and _last_has_rover_case == has_rover_case
		and _last_has_rover_aki == has_rover_aki
		and _last_has_fuel_can == has_fuel_can
		and _last_has_toolbox == has_toolbox
		and _last_has_flare_gun == has_flare_gun
		and _last_has_warmer == has_warmer
		and _last_has_tutorial_book == has_tutorial_book
		and _last_has_revival == has_revival
		and _last_warmer_on == active_warmer_power
		and _last_has_battery == has_battery_pack
		and _last_has_black_box == has_black_box
		and _last_active_item == active_item
		and _last_radar_on == active_radar_power
		and _last_has_backpack == has_backpack
		and _last_backpack_level == backpack_level
		and _last_stowed_heavy_item == stowed_heavy_item
		and _last_flashlight_broken == flashlight_broken
		and _last_radar_broken == radar_broken
		and _last_warmer_broken == warmer_broken
		and _last_battery_broken == battery_broken
		and _last_rover_aki_broken == rover_aki_broken
		and _last_flashlight_shocking == flashlight_shocking
		and _last_radar_shocking == radar_shocking
		and _last_warmer_shocking == warmer_shocking
		and _last_battery_shocking == battery_shocking
		and _last_rover_aki_shocking == rover_aki_shocking
		and not battery_step_changed
	):
		return
	if backpack_level <= 0 and has_backpack:
		backpack_level = 1
	var eff_bag_lvl := backpack_level if backpack_level > 0 else (1 if has_backpack else 0)
	var prev_item := _last_active_item
	var item_swapped := (prev_item != active_item)
	_last_flashlight_state = active_beam
	_last_has_flashlight = has_flashlight
	_last_has_radar = has_radar
	_last_has_oxygen = has_oxygen_canister
	_last_has_water_bottle = has_water_bottle
	_last_has_medkit = has_medkit
	_last_has_antidote = has_antidote
	_last_has_rover_case = has_rover_case
	_last_has_rover_aki = has_rover_aki
	_last_has_fuel_can = has_fuel_can
	_last_has_toolbox = has_toolbox
	_last_has_flare_gun = has_flare_gun
	_last_has_warmer = has_warmer
	_last_has_tutorial_book = has_tutorial_book
	_last_has_revival = has_revival
	_last_warmer_on = active_warmer_power
	_last_warmer_battery = warmer_battery
	_last_flashlight_broken = flashlight_broken
	_last_radar_broken = radar_broken
	_last_warmer_broken = warmer_broken
	_last_battery_broken = battery_broken
	_last_rover_aki_broken = rover_aki_broken
	_last_flashlight_shocking = flashlight_shocking
	_last_radar_shocking = radar_shocking
	_last_warmer_shocking = warmer_shocking
	_last_battery_shocking = battery_shocking
	_last_rover_aki_shocking = rover_aki_shocking
	_last_has_battery = has_battery_pack
	_last_has_black_box = has_black_box
	_last_active_item = active_item
	_last_radar_on = active_radar_power
	_last_radar_battery = radar_battery
	_last_has_backpack = has_backpack
	_last_backpack_level = backpack_level
	_last_stowed_heavy_item = stowed_heavy_item

	var is_local := is_multiplayer_authority()
	if is_local and item_swapped:
		if not active_item.is_empty():
			_stow_timer = 0.0
			_stow_item = ""
			var draw_dip := Vector3(0.018, -0.14, 0.05)
			if showing_torch:
				flashlight_model.position = FLASHLIGHT_VIEW_REST + draw_dip
			elif showing_radar:
				radar_model.position = RADAR_VIEW_REST + draw_dip
			elif showing_o2:
				oxygen_model.position = OXYGEN_VIEW_REST + draw_dip
			elif showing_wb:
				water_bottle_model.position = WATER_BOTTLE_VIEW_REST + draw_dip
			elif showing_mk:
				medkit_model.position = MEDKIT_VIEW_REST + draw_dip
			elif showing_ad and antidote_model != null:
				antidote_model.position = ANTIDOTE_VIEW_REST + draw_dip
			elif showing_rc and rover_case_model != null:
				rover_case_model.position = ROVER_CASE_VIEW_REST + draw_dip
			elif showing_ra and rover_aki_model != null:
				rover_aki_model.position = ROVER_AKI_VIEW_REST + draw_dip
			elif showing_fc and fuel_can_model != null:
				fuel_can_model.position = FUEL_CAN_VIEW_REST + draw_dip
			elif showing_tb and toolbox_model != null:
				toolbox_model.position = TOOLBOX_VIEW_REST + draw_dip
			elif showing_flr and flare_gun_model != null:
				flare_gun_model.position = FLARE_GUN_VIEW_REST + draw_dip
			elif showing_wm and warmer_model != null:
				warmer_model.position = WARMER_VIEW_REST + draw_dip
			elif showing_book and tutorial_book_model != null:
				tutorial_book_model.position = TUTORIAL_BOOK_VIEW_REST + draw_dip
			elif showing_rev and revival_model != null:
				revival_model.position = REVIVAL_VIEW_REST + draw_dip
			elif showing_bat:
				battery_model.position = BATTERY_VIEW_REST + draw_dip
			elif showing_bb:
				black_box_model.position = BLACK_BOX_VIEW_REST + draw_dip
		elif not prev_item.is_empty():
			var still_owned := (
				(prev_item == "flashlight" and has_flashlight)
				or (prev_item == "radar" and has_radar)
				or (prev_item == "oxygen" and has_oxygen_canister)
				or (prev_item == "water_bottle" and has_water_bottle)
				or (prev_item == "medkit" and has_medkit)
				or (prev_item == "antidote" and has_antidote)
				or (prev_item == "rover_case" and has_rover_case)
				or (prev_item == "rover_aki" and has_rover_aki)
				or (prev_item == "fuel_can" and has_fuel_can)
				or (prev_item == "toolbox" and has_toolbox)
				or (prev_item == "flare_gun" and has_flare_gun)
				or (prev_item == "warmer" and has_warmer)
				or (prev_item == "tutorial_book" and has_tutorial_book)
				or (prev_item == "revival" and has_revival)
				or (prev_item == "battery" and has_battery_pack)
			)
			if still_owned:
				_stow_item = prev_item
				_stow_timer = 0.14
			else:
				_stow_item = ""
				_stow_timer = 0.0

	var stowing := is_local and (not _third_person) and (not is_using_telescope) and _stow_timer > 0.0
	var show_fp := is_local and (not _third_person) and (not is_using_telescope)
	var show_torch_fp := show_fp and (showing_torch or (stowing and _stow_item == "flashlight"))
	flashlight_model.visible = show_torch_fp and not flashlight_broken
	if flashlight_broken_model != null:
		flashlight_broken_model.visible = show_torch_fp and flashlight_broken
	radar_model.visible = show_fp and (showing_radar or (stowing and _stow_item == "radar"))
	oxygen_model.visible = show_fp and (showing_o2 or (stowing and _stow_item == "oxygen"))
	water_bottle_model.visible = show_fp and (showing_wb or (stowing and _stow_item == "water_bottle"))
	medkit_model.visible = show_fp and (showing_mk or (stowing and _stow_item == "medkit"))
	if antidote_model != null:
		antidote_model.visible = show_fp and (showing_ad or (stowing and _stow_item == "antidote"))
	if rover_case_model != null:
		rover_case_model.visible = show_fp and (showing_rc or (stowing and _stow_item == "rover_case"))
	var show_ra_fp := show_fp and (showing_ra or (stowing and _stow_item == "rover_aki"))
	if rover_aki_model != null:
		rover_aki_model.visible = show_ra_fp and not rover_aki_broken
	if rover_aki_broken_model != null:
		rover_aki_broken_model.visible = show_ra_fp and rover_aki_broken
	if fuel_can_model != null:
		fuel_can_model.visible = show_fp and (showing_fc or (stowing and _stow_item == "fuel_can"))
	if toolbox_model != null:
		toolbox_model.visible = show_fp and (showing_tb or (stowing and _stow_item == "toolbox"))
	if flare_gun_model != null:
		flare_gun_model.visible = show_fp and (showing_flr or (stowing and _stow_item == "flare_gun"))
	if warmer_model != null:
		warmer_model.visible = show_fp and (showing_wm or (stowing and _stow_item == "warmer"))
		warmer_model.call("set_power_state", active_warmer_power, warmer_broken)
	if tutorial_book_model != null:
		tutorial_book_model.visible = show_fp and (showing_book or (stowing and _stow_item == "tutorial_book"))
	if revival_model != null:
		revival_model.visible = show_fp and (showing_rev or (stowing and _stow_item == "revival"))
	var show_bat_fp := show_fp and (showing_bat or (stowing and _stow_item == "battery"))
	battery_model.visible = show_bat_fp and not battery_broken
	if battery_broken_model != null:
		battery_broken_model.visible = show_bat_fp and battery_broken
	black_box_model.visible = show_fp and showing_bb
	if radar_model.has_method("set_active"):
		radar_model.set_active(radar_model.visible and not radar_broken and not radar_shocking)
	if radar_model.has_method("set_power_state"):
		radar_model.set_power_state(active_radar_power, radar_battery, radar_broken)

	var in_rover := is_driving_rover or is_passenger_rover
	if _remote_flashlight != null:
		_remote_flashlight.visible = ((not is_local) or _third_person) and (not in_rover) and showing_torch and not flashlight_broken
	if _remote_flashlight_broken != null:
		_remote_flashlight_broken.visible = ((not is_local) or _third_person) and (not in_rover) and showing_torch and flashlight_broken
	if _remote_radar != null:
		_remote_radar.visible = ((not is_local) or _third_person) and (not in_rover) and showing_radar and not radar_broken
	if _remote_radar_broken != null:
		_remote_radar_broken.visible = ((not is_local) or _third_person) and (not in_rover) and showing_radar and radar_broken
	if _remote_oxygen != null:
		_remote_oxygen.visible = ((not is_local) or _third_person) and (not in_rover) and showing_o2
	if _remote_water_bottle != null:
		_remote_water_bottle.visible = ((not is_local) or _third_person) and (not in_rover) and showing_wb
	if _remote_medkit != null:
		_remote_medkit.visible = ((not is_local) or _third_person) and (not in_rover) and showing_mk
	if _remote_antidote != null:
		_remote_antidote.visible = ((not is_local) or _third_person) and (not in_rover) and showing_ad
	if _remote_rover_case != null:
		_remote_rover_case.visible = ((not is_local) or _third_person) and (not in_rover) and showing_rc
	if _remote_rover_aki != null:
		_remote_rover_aki.visible = ((not is_local) or _third_person) and (not in_rover) and showing_ra and not rover_aki_broken
	if _remote_rover_aki_broken != null:
		_remote_rover_aki_broken.visible = ((not is_local) or _third_person) and (not in_rover) and showing_ra and rover_aki_broken
	if _remote_fuel_can != null:
		_remote_fuel_can.visible = ((not is_local) or _third_person) and (not in_rover) and showing_fc
	if _remote_toolbox != null:
		_remote_toolbox.visible = ((not is_local) or _third_person) and (not in_rover) and showing_tb
	if _remote_flare_gun != null:
		_remote_flare_gun.visible = ((not is_local) or _third_person) and (not in_rover) and showing_flr
	if _remote_warmer != null:
		_remote_warmer.visible = ((not is_local) or _third_person) and (not in_rover) and showing_wm
		_remote_warmer.call("set_power_state", active_warmer_power, warmer_broken)
	if _remote_tutorial_book != null:
		_remote_tutorial_book.visible = ((not is_local) or _third_person) and (not in_rover) and showing_book
	if _remote_revival != null:
		_remote_revival.visible = ((not is_local) or _third_person) and (not in_rover) and showing_rev
	if _remote_battery != null:
		_remote_battery.visible = ((not is_local) or _third_person) and (not in_rover) and showing_bat and not battery_broken
	if _remote_battery_broken != null:
		_remote_battery_broken.visible = ((not is_local) or _third_person) and (not in_rover) and showing_bat and battery_broken
	if _remote_black_box != null:
		_remote_black_box.visible = ((not is_local) or _third_person) and (not in_rover) and showing_bb
	var show_remote := (not is_local) or _third_person or (is_dead and astronaut_model != null and astronaut_model.visible)
	if _wear_backpack != null:
		_wear_backpack.visible = show_remote and (eff_bag_lvl == 1)
	if _wear_backpack_lv2 != null:
		_wear_backpack_lv2.visible = show_remote and (eff_bag_lvl == 2)
	if _wear_backpack_lv3 != null:
		_wear_backpack_lv3.visible = show_remote and (eff_bag_lvl >= 3)
	if _wear_cradle_black_box != null:
		_wear_cradle_black_box.visible = show_remote and (eff_bag_lvl >= 3) and (stowed_heavy_item == "black_box")
	FlashlightVisuals.apply_state(flashlight, _lens_mat, _led_mat, active_beam)
	_update_spark_fx(0.0)


func _animate_local_flashlight(delta: float) -> void:
	var base_camera_fov := ROVER_CAMERA_FOV if (is_driving_rover or is_passenger_rover) else WALK_CAMERA_FOV
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var bob_offset := Vector3.ZERO
	var target_cam_y := 0.0
	if is_on_floor() and horiz_speed > 0.35:
		_local_bob_phase += delta * clampf(horiz_speed, 1.0, 8.0) * 1.9
		var amp := minf(1.0, horiz_speed / WALK_SPEED) * 0.011
		bob_offset.x = cos(_local_bob_phase * 0.5) * amp
		bob_offset.y = absf(sin(_local_bob_phase)) * amp * 1.25
	else:
		var breath := sin(_idle_phase)
		bob_offset.x = cos(_idle_phase * 0.5) * 0.0025
		bob_offset.y = breath * 0.0045
		target_cam_y = breath * 0.006
	var action_vm_offset := Vector3.ZERO
	var action_cam_y := 0.0
	var action_cam_z := 0.0
	var action_cam_pitch := 0.0
	if _action_anim_timer > 0.0:
		var au := clampf(1.0 - (_action_anim_timer / maxf(0.01, _action_anim_dur)), 0.0, 1.0)
		var ak := sin(au * PI)
		if _action_anim_kind == 1:
			action_vm_offset = Vector3(0.025 * ak, -0.095 * ak, -0.11 * ak)
		elif _action_anim_kind == 2:
			action_vm_offset = Vector3(-0.04 * ak, 0.03 * ak, -0.14 * ak)
	var view_offset := bob_offset + action_vm_offset
	var vm_settle := minf(1.0, delta * (18.0 if _action_anim_timer > 0.0 else 14.0))
	var stow_offset := Vector3(0.025, -0.26, 0.08)
	var fl_target := (FLASHLIGHT_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "flashlight") else (FLASHLIGHT_VIEW_REST + view_offset)
	var rad_target := (RADAR_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "radar") else (RADAR_VIEW_REST + view_offset)
	var o2_target := (OXYGEN_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "oxygen") else (OXYGEN_VIEW_REST + view_offset)
	var wb_target := (WATER_BOTTLE_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "water_bottle") else (WATER_BOTTLE_VIEW_REST + view_offset)
	var mk_target := (MEDKIT_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "medkit") else (MEDKIT_VIEW_REST + view_offset)
	var ad_target := (ANTIDOTE_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "antidote") else (ANTIDOTE_VIEW_REST + view_offset)
	var bat_target := (BATTERY_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "battery") else (BATTERY_VIEW_REST + view_offset)
	var rc_target := (ROVER_CASE_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "rover_case") else (ROVER_CASE_VIEW_REST + view_offset)
	var ra_target := (ROVER_AKI_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "rover_aki") else (ROVER_AKI_VIEW_REST + view_offset)
	var fc_target := (FUEL_CAN_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "fuel_can") else (FUEL_CAN_VIEW_REST + view_offset)
	var tb_target := (TOOLBOX_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "toolbox") else (TOOLBOX_VIEW_REST + view_offset)
	var flr_target := (FLARE_GUN_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "flare_gun") else (FLARE_GUN_VIEW_REST + view_offset)
	var wm_target := (WARMER_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "warmer") else (WARMER_VIEW_REST + view_offset)
	var tbk_target := (TUTORIAL_BOOK_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "tutorial_book") else (TUTORIAL_BOOK_VIEW_REST + view_offset)
	var rv_target := (REVIVAL_VIEW_REST + stow_offset) if (_stow_timer > 0.0 and _stow_item == "revival") else (REVIVAL_VIEW_REST + view_offset)

	flashlight_model.position = flashlight_model.position.lerp(fl_target, vm_settle)
	if flashlight_broken_model != null:
		flashlight_broken_model.position = flashlight_model.position
	radar_model.position = radar_model.position.lerp(rad_target, vm_settle)
	oxygen_model.position = oxygen_model.position.lerp(o2_target, vm_settle)
	water_bottle_model.position = water_bottle_model.position.lerp(wb_target, vm_settle)
	medkit_model.position = medkit_model.position.lerp(mk_target, vm_settle)
	if antidote_model != null:
		antidote_model.position = antidote_model.position.lerp(ad_target, vm_settle)
	if rover_case_model != null:
		rover_case_model.position = rover_case_model.position.lerp(rc_target, vm_settle)
	if rover_aki_model != null:
		rover_aki_model.position = rover_aki_model.position.lerp(ra_target, vm_settle)
		if rover_aki_broken_model != null:
			rover_aki_broken_model.position = rover_aki_model.position
	if fuel_can_model != null:
		fuel_can_model.position = fuel_can_model.position.lerp(fc_target, vm_settle)
	if toolbox_model != null:
		toolbox_model.position = toolbox_model.position.lerp(tb_target, vm_settle)
	if flare_gun_model != null:
		flare_gun_model.position = flare_gun_model.position.lerp(flr_target, vm_settle)
	if warmer_model != null:
		warmer_model.position = warmer_model.position.lerp(wm_target, vm_settle)
	if tutorial_book_model != null:
		tutorial_book_model.position = tutorial_book_model.position.lerp(tbk_target, vm_settle)
	if revival_model != null:
		revival_model.position = revival_model.position.lerp(rv_target, vm_settle)
	battery_model.position = battery_model.position.lerp(bat_target, vm_settle)
	if battery_broken_model != null:
		battery_broken_model.position = battery_model.position
	black_box_model.position = black_box_model.position.lerp(BLACK_BOX_VIEW_REST + bob_offset * 0.7 + action_vm_offset, minf(1.0, delta * (14.0 if _action_anim_timer > 0.0 else 10.0)))

	if is_dead:
		var fall_u := clampf(_dead_fall_angle / 1.48, 0.0, 1.0)
		head.position.y = lerpf(head.position.y, lerpf(STAND_HEAD_Y, 0.25, fall_u), minf(1.0, delta * 10.0))
		camera.rotation.x = lerpf(camera.rotation.x, -0.32 * fall_u, minf(1.0, delta * 8.0))
		camera.rotation.z = lerpf(camera.rotation.z, 0.24 * fall_u, minf(1.0, delta * 8.0))
		camera.position = camera.position.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
		camera.fov = lerpf(camera.fov, base_camera_fov, minf(1.0, delta * 8.0))
	elif is_using_telescope:
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, minf(1.0, delta * 10.0))
		camera.rotation.x = lerpf(camera.rotation.x, 0.0, minf(1.0, delta * 10.0))
		camera.fov = lerpf(camera.fov, _telescope_zoom_fov, minf(1.0, delta * 12.0))
		_sync_active_telescope_aim()
	elif poison_level > 0.005:
		var fatal_boost := 1.0 if not _in_fatal_toxic_zone else 1.55
		_dizzy_phase += delta * (4.1 if _in_fatal_toxic_zone else 2.6)
		var d_amp := poison_level * fatal_boost
		var dizzy_roll := sin(_dizzy_phase) * 0.085 * d_amp
		var dizzy_pitch := cos(_dizzy_phase * 0.75) * 0.038 * d_amp
		var dizzy_x := sin(_dizzy_phase * 0.9) * 0.055 * d_amp
		if _in_fatal_toxic_zone:
			dizzy_roll += sin(_dizzy_phase * 3.1) * 0.032
			dizzy_pitch += cos(_dizzy_phase * 2.7) * 0.022
		camera.rotation.z = lerpf(camera.rotation.z, dizzy_roll, minf(1.0, delta * 8.5))
		camera.rotation.x = lerpf(camera.rotation.x, dizzy_pitch + action_cam_pitch, minf(1.0, delta * 10.0))
		camera.position.x = lerpf(camera.position.x, dizzy_x, minf(1.0, delta * 8.5))
		camera.position.y = lerpf(camera.position.y, target_cam_y + action_cam_y, minf(1.0, delta * 12.0))
		camera.position.z = lerpf(camera.position.z, action_cam_z, minf(1.0, delta * 12.0))
		camera.fov = lerpf(camera.fov, base_camera_fov + sin(_dizzy_phase * 1.15) * (10.5 if _in_fatal_toxic_zone else 7.5) * poison_level, minf(1.0, delta * 6.0))
	else:
		var cam_settle := minf(1.0, delta * (14.0 if _action_anim_timer > 0.0 else 8.0))
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, cam_settle)
		camera.rotation.x = lerpf(camera.rotation.x, action_cam_pitch, cam_settle)
		camera.position.x = lerpf(camera.position.x, 0.0, cam_settle)
		camera.position.y = lerpf(camera.position.y, target_cam_y + action_cam_y, cam_settle)
		camera.position.z = lerpf(camera.position.z, action_cam_z, cam_settle)
		camera.fov = lerpf(camera.fov, base_camera_fov, minf(1.0, delta * 8.0))

	if _stow_timer > 0.0:
		_stow_timer = maxf(0.0, _stow_timer - delta)
		if _stow_timer <= 0.0:
			_stow_item = ""
			_apply_flashlight_visuals(true)


func _animate_astronaut_body(delta: float) -> void:
	if is_driving_rover or is_passenger_rover:
		astro_root.position.y = lerpf(astro_root.position.y, -0.32, minf(1.0, delta * 14.0))
		astro_root.rotation.x = lerpf(astro_root.rotation.x, 0.0, minf(1.0, delta * 12.0))
		astro_leg_l.rotation.x = lerpf(astro_leg_l.rotation.x, 1.15, minf(1.0, delta * 12.0))
		astro_leg_r.rotation.x = lerpf(astro_leg_r.rotation.x, 1.15, minf(1.0, delta * 12.0))
		var arm_pose := 0.42 if is_passenger_rover else 1.05
		var rover_torso_x := 0.0
		var rover_arm_r_x := arm_pose
		var rover_arm_r_z := 0.0
		if _action_anim_timer > 0.0:
			var r_u := clampf(1.0 - (_action_anim_timer / maxf(0.01, _action_anim_dur)), 0.0, 1.0)
			var r_k := pow(clampf(sin(r_u * PI), 0.0, 1.0), 0.78)
			if _action_anim_kind == 1:
				rover_arm_r_x = arm_pose + 0.56 * r_k
				rover_arm_r_z = 0.22 * r_k
			elif _action_anim_kind == 2:
				rover_arm_r_x = arm_pose + (0.64 * r_k if r_u >= 0.2 else -0.22 * sin((r_u / 0.2) * PI))
				rover_arm_r_z = 0.38 * r_k
		var r_settle := minf(1.0, delta * (20.0 if _action_anim_timer > 0.0 else 12.0))
		astro_torso.rotation.x = lerpf(astro_torso.rotation.x, rover_torso_x, r_settle)
		astro_arm_l.rotation.x = lerpf(astro_arm_l.rotation.x, arm_pose, r_settle)
		astro_arm_l.rotation.z = lerpf(astro_arm_l.rotation.z, 0.0, r_settle)
		astro_arm_r.rotation.x = lerpf(astro_arm_r.rotation.x, rover_arm_r_x, r_settle)
		astro_arm_r.rotation.z = lerpf(astro_arm_r.rotation.z, rover_arm_r_z, r_settle)
		return
	var breath := sin(_idle_phase)
	var sway_slow := cos(_idle_phase * 0.5)
	if is_dead:
		if _dead_fall_angle <= 0.001 and _dead_fall_ang_vel <= 0.001:
			_dead_fall_angle = 0.05
			_dead_fall_ang_vel = 1.85
			_dead_impact_bounced = false
		var target_prone_pitch := _compute_prone_terrain_pitch()
		if _dead_fall_angle < target_prone_pitch or absf(_dead_fall_ang_vel) > 0.04:
			var gravity_torque := (sin(clampf(_dead_fall_angle, 0.22, 1.57)) * 22.0 + 10.5) * delta
			_dead_fall_ang_vel += gravity_torque
			_dead_fall_angle += _dead_fall_ang_vel * delta
			if _dead_fall_angle >= target_prone_pitch:
				_dead_fall_angle = target_prone_pitch
				if not _dead_impact_bounced and _dead_fall_ang_vel > 1.65:
					_dead_fall_ang_vel = -_dead_fall_ang_vel * 0.24
					_dead_impact_bounced = true
				else:
					_dead_fall_ang_vel = 0.0
		var fall_u := clampf(_dead_fall_angle / maxf(0.1, target_prone_pitch), 0.0, 1.0)
		astro_root.position.y = lerpf(astro_root.position.y, lerpf(0.0, 0.19, fall_u) - _quicksand_sink_depth * 0.6, minf(1.0, delta * 14.0))
		astro_root.rotation.x = -_dead_fall_angle
		astro_root.rotation.z = lerpf(astro_root.rotation.z, _dead_fall_roll * fall_u, minf(1.0, delta * 9.0))
		var limp_t := minf(1.0, delta * 8.0)
		astro_helmet.rotation.x = lerpf(astro_helmet.rotation.x, -0.24 * fall_u, limp_t)
		astro_helmet.rotation.z = lerpf(astro_helmet.rotation.z, 0.18 * fall_u, limp_t)
		astro_arm_l.rotation.x = lerpf(astro_arm_l.rotation.x, -0.34 * fall_u, limp_t)
		astro_arm_l.rotation.z = lerpf(astro_arm_l.rotation.z, -0.28 * fall_u, limp_t)
		astro_arm_r.rotation.x = lerpf(astro_arm_r.rotation.x, -0.26 * fall_u, limp_t)
		astro_arm_r.rotation.z = lerpf(astro_arm_r.rotation.z, 0.30 * fall_u, limp_t)
		astro_leg_l.rotation.x = lerpf(astro_leg_l.rotation.x, 0.14 * fall_u, limp_t)
		astro_leg_r.rotation.x = lerpf(astro_leg_r.rotation.x, -0.08 * fall_u, limp_t)
		return
	_dead_fall_angle = 0.0
	_dead_fall_ang_vel = 0.0
	_dead_impact_bounced = false
	var target_root_y := (-0.35 if is_crouching else 0.0) - _quicksand_sink_depth
	var target_torso_x := 0.0
	var target_helmet_x := head_pitch + sin(_idle_phase - 0.45) * 0.024

	astro_torso.position.y = breath * 0.014
	astro_torso.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.012, 1.0 + breath * 0.024)
	astro_helmet.position.y = 1.46 + breath * 0.022
	astro_arm_l.position.y = 1.35 + breath * 0.018
	astro_arm_r.position.y = 1.35 + breath * 0.018

	var horiz_delta := Vector2(global_position.x - _prev_pos.x, global_position.z - _prev_pos.z)
	_prev_pos = global_position
	var ws_anim := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var ds_anim := ws_anim.get_node_or_null("DropshipSAR") as Node3D if (ws_anim != null and dropship_aboard and (ws_anim.get("is_dropship_descending") == true or ws_anim.get("is_dropship_ascending") == true)) else null
	if ds_anim != null:
		var cur_ship_local: Vector3 = ds_anim.global_transform.affine_inverse() * global_position
		if _was_ship_anim_local:
			horiz_delta = Vector2(cur_ship_local.x - _prev_ship_local_pos.x, cur_ship_local.z - _prev_ship_local_pos.z)
		else:
			horiz_delta = Vector2.ZERO
		_prev_ship_local_pos = cur_ship_local
		_was_ship_anim_local = true
	else:
		_was_ship_anim_local = false
	var raw_horiz_speed := horiz_delta.length() / maxf(0.0001, delta)
	var horiz_speed := raw_horiz_speed
	if not is_multiplayer_authority():
		if horiz_delta.length() > 0.002:
			_remote_anim_speed = lerpf(_remote_anim_speed, clampf(raw_horiz_speed, 0.8, 9.0), minf(1.0, delta * 14.0))
			_remote_move_hold = 0.16
		else:
			_remote_move_hold = maxf(0.0, _remote_move_hold - delta)
			if _remote_move_hold <= 0.0:
				_remote_anim_speed = lerpf(_remote_anim_speed, 0.0, minf(1.0, delta * 10.0))
		horiz_speed = _remote_anim_speed

	var carrying_bb := has_black_box and active_item == "black_box"
	var holding_raised := carrying_bb or (has_flashlight and flashlight_on) or (has_radar and active_item == "radar") or (has_oxygen_canister and active_item == "oxygen") or (has_water_bottle and active_item == "water_bottle") or (has_medkit and active_item == "medkit") or (has_antidote and active_item == "antidote") or (has_battery_pack and active_item == "battery")
	var target_arm_r_x := 1.05 if carrying_bb else (1.15 + clampf(head_pitch * 0.55, -0.55, 0.55))
	var settle := minf(1.0, delta * 10.0)
	var base_arm_l_x := 0.0
	var base_arm_l_z := 0.0
	var base_arm_r_x := 0.0
	var base_arm_r_z := 0.0
	var target_torso_z := 0.0
	var target_helmet_z := 0.0
	if horiz_speed > 0.3:
		_walk_phase += delta * clampf(horiz_speed, 1.0, 9.0) * 2.1
		var swing := sin(_walk_phase) * minf(0.55, horiz_speed * 0.085)
		astro_leg_l.rotation.x = swing
		astro_leg_r.rotation.x = -swing
		base_arm_l_x = target_arm_r_x + swing * 0.14 if carrying_bb else -swing * 0.72
		base_arm_l_z = 0.14 if carrying_bb else 0.0
		base_arm_r_x = target_arm_r_x + swing * 0.14 if holding_raised else swing * 0.72
		base_arm_r_z = -0.14 if carrying_bb else 0.0
	else:
		astro_leg_l.rotation.x = lerpf(astro_leg_l.rotation.x, 0.0, settle)
		astro_leg_r.rotation.x = lerpf(astro_leg_r.rotation.x, 0.0, settle)
		base_arm_l_x = (target_arm_r_x + breath * 0.024) if carrying_bb else sin(_idle_phase * 0.5) * 0.038
		base_arm_l_z = 0.14 if carrying_bb else (-0.045 - breath * 0.022)
		base_arm_r_x = (target_arm_r_x + breath * 0.024) if holding_raised else (-sin(_idle_phase * 0.5) * 0.038)
		base_arm_r_z = -0.14 if carrying_bb else (0.045 + breath * 0.022)
		target_torso_z = sway_slow * 0.014
		target_helmet_z = sway_slow * 0.018

	var pose_settle := settle
	if _action_anim_timer > 0.0:
		var u := clampf(1.0 - (_action_anim_timer / maxf(0.01, _action_anim_dur)), 0.0, 1.0)
		pose_settle = minf(1.0, delta * 24.0)
		if _action_anim_kind == 1:
			# Reach forward with the right hand/arm only so torso, head, and body stay steady.
			var reach_k := pow(clampf(sin(u * PI), 0.0, 1.0), 0.72)
			base_arm_r_x = lerpf(base_arm_r_x, 1.54 + clampf(head_pitch * 0.35, -0.35, 0.35), reach_k)
			base_arm_r_z = lerpf(base_arm_r_z, -0.18, reach_k)
		elif _action_anim_kind == 2:
			# Brief back-swing windup followed by crisp forward push/toss with the right arm only.
			if u < 0.22:
				var wind_k := sin((u / 0.22) * PI)
				base_arm_r_x = lerpf(base_arm_r_x, -0.25, wind_k * 0.7)
				base_arm_r_z = lerpf(base_arm_r_z, 0.12, wind_k * 0.65)
			else:
				var toss_k := pow(clampf(sin(((u - 0.20) / 0.80) * PI), 0.0, 1.0), 0.72)
				base_arm_r_x = lerpf(base_arm_r_x, 1.56 + clampf(head_pitch * 0.3, -0.3, 0.35), toss_k)
				base_arm_r_z = lerpf(base_arm_r_z, -0.26, toss_k)

	astro_root.position.y = lerpf(astro_root.position.y, target_root_y, pose_settle)
	astro_root.rotation.x = lerpf(astro_root.rotation.x, 0.0, minf(1.0, delta * 12.0))
	astro_root.rotation.z = lerpf(astro_root.rotation.z, 0.0, minf(1.0, delta * 12.0))
	astro_torso.rotation.x = lerpf(astro_torso.rotation.x, target_torso_x, pose_settle)
	astro_torso.rotation.z = lerpf(astro_torso.rotation.z, target_torso_z, pose_settle)
	astro_helmet.rotation.x = lerpf(astro_helmet.rotation.x, target_helmet_x, pose_settle)
	astro_helmet.rotation.z = lerpf(astro_helmet.rotation.z, target_helmet_z, pose_settle)
	astro_arm_l.rotation.x = lerpf(astro_arm_l.rotation.x, base_arm_l_x, pose_settle)
	astro_arm_l.rotation.z = lerpf(astro_arm_l.rotation.z, base_arm_l_z, pose_settle)
	astro_arm_r.rotation.x = lerpf(astro_arm_r.rotation.x, base_arm_r_x, pose_settle)
	astro_arm_r.rotation.z = lerpf(astro_arm_r.rotation.z, base_arm_r_z, pose_settle)


func _get_interact_target() -> Node:
	if not interact_ray.is_colliding():
		return null
	var node := interact_ray.get_collider() as Node
	while node != null:
		if node.has_method("interact") and node.has_method("get_interact_prompt"):
			if node is CharacterBody3D and node.has_method("take_damage") and node.get("is_dead") != true:
				return null
			return node
		node = node.get_parent()
	return null


func get_current_move_speed() -> float:
	var speed := WALK_SPEED
	if is_crouching:
		speed = CROUCH_SPEED
	elif Input.is_action_pressed("sprint") and oxygen > 0.0 and not has_black_box and not is_in_water() and not is_in_quicksand():
		speed = SPRINT_SPEED
	if has_black_box:
		speed *= BLACK_BOX_SPEED_MULT
	if is_in_water():
		speed *= WATER_WADE_SPEED_MULT
	if is_trapped_in_quicksand():
		speed *= lerpf(QUICKSAND_SPEED_MULT, 0.06, clampf(_quicksand_sink_depth, 0.0, 1.0))
	return speed


func _trigger_dropship_exit_impulse(ws_desc: Node) -> void:
	var ship_vel: Vector3 = ws_desc.get("dropship_velocity")
	var ship_node := ws_desc.get_node_or_null("DropshipSAR") as Node3D
	var exit_fwd := Vector3.ZERO
	if ship_node != null:
		exit_fwd = ship_node.global_transform.basis * Vector3(0.0, 0.0, 1.0)
		exit_fwd.y = 0.0
		if exit_fwd.length_squared() > 0.001:
			exit_fwd = exit_fwd.normalized()
	_dropship_exit_vel = Vector3(ship_vel.x, 0.0, ship_vel.z) + exit_fwd * 4.2
	_dropship_exit_grace = 0.45
	velocity.y = minf(velocity.y, ship_vel.y - 5.0)


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if not is_multiplayer_authority():
		if dropship_aboard and not is_driving_rover and not is_passenger_rover and is_inside_tree():
			var ws_r := get_tree().get_first_node_in_group("world_sector")
			var ds_r := ws_r.get_node_or_null("DropshipSAR") as Node3D if ws_r != null else null
			if ds_r != null and (ws_r.get("is_dropship_descending") == true or ws_r.get("is_dropship_ascending") == true):
				global_position = ds_r.global_transform * dropship_local_pos
		return

	if is_dead:
		if is_using_telescope:
			exit_telescope()
		if is_driving_rover:
			var dr := _resolve_active_rover()
			if dr != null and dr.has_method("request_exit_rover") and not _dead_exit_requested:
				_dead_exit_requested = true
				dr.request_exit_rover(self)
		elif is_passenger_rover:
			var pr := _resolve_active_rover()
			if pr != null and pr.has_method("request_exit_rover_passenger") and not _dead_exit_requested:
				_dead_exit_requested = true
				pr.request_exit_rover_passenger(self)
		else:
			_dead_exit_requested = false
		var was_air := not is_on_floor()
		if was_air:
			var dead_g := FALL_FAST_GRAVITY_MULT if velocity.y < -4.8 else 1.0
			velocity.y = maxf(-TERMINAL_FALL_SPEED, velocity.y - _gravity * dead_g * delta)
			velocity.x = move_toward(velocity.x, 0.0, delta * 0.45)
			velocity.z = move_toward(velocity.z, 0.0, delta * 0.45)
		else:
			var fl_n := get_floor_normal()
			if fl_n.y < 0.88:
				var slope_dir := Vector3(fl_n.x, 0.0, fl_n.z)
				if slope_dir.length_squared() > 0.001:
					slope_dir = slope_dir.normalized()
					velocity.x += slope_dir.x * _gravity * (1.0 - fl_n.y) * 1.45 * delta
					velocity.z += slope_dir.z * _gravity * (1.0 - fl_n.y) * 1.45 * delta
			velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * delta * 2.1)
			velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED * delta * 2.1)
		var pre_vy := velocity.y
		move_and_slide()
		if was_air and is_on_floor() and pre_vy < -3.5:
			_dead_fall_ang_vel = maxf(_dead_fall_ang_vel, clampf(-pre_vy * 0.35, 1.5, 6.0))
		return
	_dead_exit_requested = false

	if is_driving_rover:
		_was_airborne = false
		_max_fall_speed = 0.0
		var rover := _resolve_active_rover()
		if rover == null:
			exit_rover(global_position + Vector3.UP * 1.2)
			return
		var ui_locked_r := _is_ui_menu_open()
		var throttle := 0.0
		var steer := 0.0
		var brake := false
		if not ui_locked_r:
			throttle = (1.0 if Input.is_action_pressed("move_forward") else 0.0) - (1.0 if Input.is_action_pressed("move_backward") else 0.0)
			steer = (1.0 if Input.is_action_pressed("move_left") else 0.0) - (1.0 if Input.is_action_pressed("move_right") else 0.0)
			brake = Input.is_action_pressed("jump")
		if rover.has_method("set_drive_controls"):
			rover.set_drive_controls(throttle, steer, brake)
		_sync_to_rover_seat(rover, false)
		_is_sprinting = false
		_update_vitals(delta)
		return

	if is_passenger_rover:
		_was_airborne = false
		_max_fall_speed = 0.0
		var rover_p := _resolve_active_rover()
		if rover_p == null:
			exit_rover_passenger(global_position + Vector3.UP * 1.2)
			return
		_sync_to_rover_seat(rover_p, true)
		_is_sprinting = false
		_update_vitals(delta)
		return

	if debug_fly:
		_was_airborne = false
		_max_fall_speed = 0.0
		var ui_locked_fly := _is_ui_menu_open()
		head.position.y = lerpf(head.position.y, STAND_HEAD_Y, minf(1.0, delta * 12.0))
		_update_vitals(delta)
		var fly_spd := DEBUG_FLY_FAST_SPEED if (not ui_locked_fly and Input.is_action_pressed("sprint")) else DEBUG_FLY_SPEED
		var raw_fly := Vector2.ZERO if ui_locked_fly else Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		var horiz_fly := (transform.basis * Vector3(raw_fly.x, 0.0, raw_fly.y)).normalized()
		var vert_fly := 0.0
		if not ui_locked_fly:
			if Input.is_action_pressed("jump"):
				vert_fly += 1.0
			if Input.is_action_pressed("crouch"):
				vert_fly -= 1.0
		velocity = horiz_fly * fly_spd + Vector3(0.0, vert_fly * fly_spd * 0.8, 0.0)
		global_position += velocity * delta
		_enforce_perimeter_safety_pushback(delta)
		return

	var ws_desc := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var ship_in_flight: bool = ws_desc != null and (ws_desc.get("is_dropship_descending") == true or ws_desc.get("is_dropship_ascending") == true)
	var aboard_descending: bool = (
		_dropship_exit_grace <= 0.0
		and ship_in_flight
		and ws_desc.has_method("is_player_aboard_dropship")
		and ws_desc.call("is_player_aboard_dropship", self) == true
	)
	dropship_aboard = aboard_descending
	if aboard_descending:
		_was_airborne = false
		_max_fall_speed = 0.0
		_fall_peak_y = global_position.y
		_dropship_exit_vel = Vector3.ZERO
	elif _was_aboard_descending and ship_in_flight:
		_trigger_dropship_exit_impulse(ws_desc)
	_was_aboard_descending = aboard_descending
	_dropship_exit_grace = maxf(0.0, _dropship_exit_grace - delta)

	if not is_on_floor():
		var grav_mult: float = 1.0
		if not aboard_descending and velocity.y < -4.8:
			grav_mult = lerpf(1.0, FALL_FAST_GRAVITY_MULT, clampf((-velocity.y - 4.8) / 3.5, 0.0, 1.0))
		var eff_grav: float = _gravity * (0.25 if (aboard_descending and velocity.y <= 0.0) else grav_mult)
		velocity.y = maxf(-TERMINAL_FALL_SPEED, velocity.y - eff_grav * delta)
		if aboard_descending:
			velocity.y = maxf(velocity.y, -2.5)
	elif aboard_descending and velocity.y < 0.0:
		velocity.y = 0.0
		if not aboard_descending:
			if not _was_airborne:
				_was_airborne = true
				_fall_peak_y = global_position.y
				_max_fall_speed = 0.0
			else:
				_fall_peak_y = maxf(_fall_peak_y, global_position.y)
			_max_fall_speed = maxf(_max_fall_speed, -velocity.y)

	if is_using_telescope:
		is_crouching = false
		_is_sprinting = false
		_update_vitals(delta)
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED)
		move_and_slide()
		return

	_quicksand_escape_grace = maxf(0.0, _quicksand_escape_grace - delta)
	_quicksand_feedback_timer = maxf(0.0, _quicksand_feedback_timer - delta)
	var trapped_qs := is_trapped_in_quicksand()
	if trapped_qs and not _was_trapped_quicksand:
		_randomize_quicksand_green_zone()
	_was_trapped_quicksand = trapped_qs
	if trapped_qs:
		_quicksand_sink_depth = minf(0.92, _quicksand_sink_depth + delta * 0.22)
		_quicksand_bar_pos += _quicksand_bar_dir * QUICKSAND_BAR_SPEED * delta
		if _quicksand_bar_pos >= 1.0:
			_quicksand_bar_pos = 1.0
			_quicksand_bar_dir = -1.0
		elif _quicksand_bar_pos <= 0.0:
			_quicksand_bar_pos = 0.0
			_quicksand_bar_dir = 1.0
	else:
		if _quicksand_zone_count <= 0:
			_quicksand_escape_hits = 0
		_quicksand_sink_depth = maxf(0.0, _quicksand_sink_depth - delta * 2.1)

	var ui_locked := _is_ui_menu_open()
	if not ui_locked and Input.is_action_just_pressed("jump"):
		if trapped_qs:
			_attempt_quicksand_timing_hit()
		elif is_on_floor():
			velocity.y = JUMP_VELOCITY

	is_crouching = false if ui_locked else Input.is_action_pressed("crouch")
	var target_head_y := maxf(0.28, (CROUCH_HEAD_Y if is_crouching else STAND_HEAD_Y) - _quicksand_sink_depth)
	head.position.y = lerpf(head.position.y, target_head_y, minf(1.0, delta * 12.0))

	var speed := get_current_move_speed()
	var raw_dir := Vector2.ZERO if ui_locked else Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	_is_sprinting = (speed == SPRINT_SPEED) and not is_crouching and oxygen > 0.0 and not has_black_box and not is_in_water() and not is_in_quicksand() and raw_dir.length() > 0.1
	_update_vitals(delta)

	var input_dir := raw_dir
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var air_drift := Vector3.ZERO
	if _dropship_exit_vel.length_squared() > 0.001 and (not is_on_floor() or _dropship_exit_grace > 0.0):
		air_drift = _dropship_exit_vel
		_dropship_exit_vel = _dropship_exit_vel.move_toward(Vector3.ZERO, delta * 1.6)
	elif is_on_floor():
		_dropship_exit_vel = Vector3.ZERO

	var kb_horiz := _knockback_vel
	if _knockback_vel.length_squared() > 0.001:
		var kb_decay := 3.2 if not is_on_floor() else 14.0
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, delta * kb_decay)

	if direction != Vector3.ZERO:
		velocity.x = direction.x * speed + air_drift.x + kb_horiz.x
		velocity.z = direction.z * speed + air_drift.z + kb_horiz.z
	else:
		velocity.x = move_toward(velocity.x, air_drift.x + kb_horiz.x, speed + kb_horiz.length())
		velocity.z = move_toward(velocity.z, air_drift.z + kb_horiz.z, speed + kb_horiz.length())

	var pre_pos := global_position
	var pre_vel := velocity
	var was_on_floor := is_on_floor()
	move_and_slide()
	if was_on_floor and Vector2(pre_vel.x, pre_vel.z).length() > 0.1:
		_try_stair_step(pre_pos, pre_vel, delta)
	_enforce_perimeter_safety_pushback(delta)
	if aboard_descending and ws_desc != null:
		var ds_after := ws_desc.get_node_or_null("DropshipSAR") as Node3D
		if ds_after != null:
			dropship_local_pos = ds_after.global_transform.affine_inverse() * global_position

	if aboard_descending and ship_in_flight and ws_desc.has_method("is_player_aboard_dropship") and ws_desc.call("is_player_aboard_dropship", self) != true:
		_trigger_dropship_exit_impulse(ws_desc)
		_was_aboard_descending = false
		_was_airborne = true
		_fall_peak_y = global_position.y
		_max_fall_speed = maxf(_max_fall_speed, -velocity.y)
		velocity.x += _dropship_exit_vel.x
		velocity.z += _dropship_exit_vel.z

	if is_on_floor() and _was_airborne:
		_was_airborne = false
		if not is_in_water() and not is_in_quicksand():
			var fall_drop := maxf(0.0, _fall_peak_y - global_position.y)
			if fall_drop > FALL_SAFE_HEIGHT or (_max_fall_speed > FALL_SAFE_SPEED and fall_drop > 2.5):
				var excess := maxf(fall_drop - FALL_SAFE_HEIGHT, (_max_fall_speed - FALL_SAFE_SPEED) * 0.45)
				var fall_dmg := clampf(excess * FALL_DAMAGE_PER_METER, 8.0, 100.0)
				take_damage(fall_dmg)
				camera.position.y -= minf(0.28, excess * 0.04)
		_max_fall_speed = 0.0

	_update_footstep_audio(delta, pre_pos)


func _init_footstep_audio() -> void:
	_step_ground_a_stream = _make_footstep_wav(0)
	_step_ground_b_stream = _make_footstep_wav(4)
	_step_wet_stream = _make_footstep_wav(1)
	_step_metal_a_stream = _make_footstep_wav(2)
	_step_metal_b_stream = _make_footstep_wav(3)
	_step_wood_a_stream = _make_footstep_wav(5)
	_step_wood_b_stream = _make_footstep_wav(6)
	_footstep_audio = AudioStreamPlayer3D.new()
	_footstep_audio.name = "FootstepAudio"
	_footstep_audio.stream = _step_ground_a_stream
	_footstep_audio.max_distance = 22.0
	_footstep_audio.volume_db = -6.0
	add_child(_footstep_audio)


func _make_footstep_wav(surface_kind: int) -> AudioStreamWAV:
	# surface_kind: 0/4 = dry dirt/gravel A & B, 1 = wet/water/quicksand, 2/3 = iron deck A & B, 5/6 = wooden plank A & B
	var rate := 22050
	var dur := 0.18 if surface_kind == 1 else (0.15 if (surface_kind == 2 or surface_kind == 3) else (0.17 if (surface_kind == 5 or surface_kind == 6) else 0.16))
	var count := maxi(256, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2099 + surface_kind * 1974
	var lp := 0.0
	var lp2 := 0.0
	var bp := 0.0
	var hp_last := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * (14.5 if surface_kind == 1 else 21.0)) * minf(1.0, t / 0.005)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.28 if surface_kind == 1 else (0.11 if (surface_kind == 0 or surface_kind == 4) else 0.18))
		lp2 = lerpf(lp2, lp, 0.14)
		var mid := raw - lp
		bp = lerpf(bp, mid, 0.22 if (surface_kind == 0 or surface_kind == 4) else 0.35)
		var high := raw - hp_last
		hp_last = lerpf(hp_last, raw, 0.42)
		var sample := 0.0
		if surface_kind == 1:
			var squelch := sin(TAU * lerpf(210.0, 95.0, minf(1.0, t * 7.0)) * t) * 0.32
			sample = (bp * 0.72 + lp * 0.35 + squelch) * env
		elif surface_kind == 2 or surface_kind == 3:
			# Crisp iron ship-grating clack: boot knock + fast-damped high-mid clink + subtle grate chatter
			var alt := 1.06 if surface_kind == 3 else 1.0
			var knock := sin(TAU * lerpf(132.0 * alt, 56.0, minf(1.0, t * 18.0)) * t) * 0.56 * exp(-t * 32.0)
			var hull := sin(TAU * (108.0 * alt) * t) * 0.22 * exp(-t * 21.0)
			var clink := (
				sin(TAU * (615.0 * alt) * t) * 0.26 * exp(-t * 34.0)
				+ sin(TAU * (985.0 * alt) * t) * 0.22 * exp(-t * 40.0)
				+ sin(TAU * (1540.0 * alt) * t) * 0.16 * exp(-t * 48.0)
				+ sin(TAU * (2280.0 * alt) * t) * 0.10 * exp(-t * 58.0)
			)
			var snap_grit := (bp * 0.46 + high * 0.28) * exp(-t * 46.0)
			var grate_chatter_t := 0.022 if surface_kind == 2 else 0.026
			var chatter := (high * 0.34 + sin(TAU * (1380.0 * alt) * t) * 0.14) * exp(-absf(t - grate_chatter_t) * 145.0)
			sample = tanh((knock + hull + clink + snap_grit + chatter) * 1.15) * minf(1.0, t / 0.0025)
		elif surface_kind == 5 or surface_kind == 6:
			# Hollow timber plank footstep (LookoutOutpost): ~97Hz board thump + ~226Hz box body + ~528Hz wood knock + ~105ms toe tap
			var alt_w := 1.05 if surface_kind == 6 else 1.0
			var thump_w := sin(TAU * lerpf(122.0 * alt_w, 86.0 * alt_w, minf(1.0, t * 24.0)) * t) * 0.58 * exp(-t * 32.0)
			var body_w := (
				sin(TAU * (138.0 * alt_w) * t) * 0.14 * exp(-t * 34.0)
				+ sin(TAU * (226.0 * alt_w) * t) * 0.24 * exp(-t * 38.0)
			)
			var knock_w := sin(TAU * (528.0 * alt_w) * t) * 0.22 * exp(-t * 48.0)
			var grain_w := (bp * 0.32 + lp * 0.26) * exp(-t * 50.0)
			var toe_t := 0.104 if surface_kind == 5 else 0.112
			var toe_env := exp(-pow((t - toe_t) / 0.017, 2.0))
			var toe_tap := (
				sin(TAU * (108.0 * alt_w) * t) * 0.17
				+ sin(TAU * (240.0 * alt_w) * t) * 0.08
				+ sin(TAU * (512.0 * alt_w) * t) * 0.06
				+ bp * 0.08
			) * toe_env
			sample = tanh((thump_w + body_w + knock_w + grain_w + toe_tap) * 0.96) * minf(1.0, t / 0.0025)
		else:
			# Soft natural dry soil/dust step: warm low thud + mellow band-limited earth scuff without harsh high fizz
			var alt_g := 1.04 if surface_kind == 4 else 1.0
			var heel_env := exp(-pow((t - 0.026) / 0.028, 2.0)) * minf(1.0, t / 0.010)
			var scuff_env := exp(-pow((t - 0.072) / 0.038, 2.0)) * 0.55
			var thump := sin(TAU * lerpf(72.0 * alt_g, 34.0 * alt_g, minf(1.0, t * 13.0)) * t) * 0.22 * exp(-t * 25.0)
			var soft_earth := (lp2 * 0.58 + lp * 0.34 + bp * 0.16) * (heel_env + scuff_env)
			sample = tanh((thump + soft_earth) * 0.78) * minf(1.0, t / 0.008)
		pcm.encode_s16(i * 2, clampi(int(clampf(sample, -1.0, 1.0) * 28000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _classify_surface_node_chain(n: Node) -> String:
	var names: Array[String] = []
	var cur := n
	var depth := 0
	while cur != null and depth < 6:
		names.append(str(cur.name))
		cur = cur.get_parent()
		depth += 1
	for nm: String in names:
		if nm.contains("LookoutOutpost") or nm.contains("TowerMesh") or nm.contains("prop_lookout_outpost") or nm.contains("Wood") or nm.contains("Plank"):
			return "wood"
	for nm: String in names:
		if nm.contains("Dropship") or nm.contains("ResearchOutpost") or nm.contains("Door") or nm.contains("Ramp") or nm.contains("Metal"):
			return "metal"
	return ""


func _detect_floor_surface() -> String:
	if is_in_water() or is_in_quicksand():
		return "wet"
	if is_in_cabin():
		return "metal"
	var col := get_last_slide_collision()
	if col != null and col.get_normal().y >= 0.55:
		var hit_surf := _classify_surface_node_chain(col.get_collider() as Node)
		if not hit_surf.is_empty():
			return hit_surf
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.25, global_position + Vector3.DOWN * 0.45, 1)
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var ray_surf := _classify_surface_node_chain(hit.get("collider") as Node)
				if not ray_surf.is_empty():
					return ray_surf
	return "ground"


func _is_standing_on_metal() -> bool:
	return _detect_floor_surface() == "metal"


func _is_standing_on_wood() -> bool:
	return _detect_floor_surface() == "wood"


func _update_footstep_audio(delta: float, pre_pos: Vector3) -> void:
	if _footstep_audio == null or not is_inside_tree():
		return
	var actual_horiz := Vector2(global_position.x - pre_pos.x, global_position.z - pre_pos.z).length() / maxf(0.0001, delta)
	var stride := 1.15 if is_crouching else (1.72 if _is_sprinting else 1.45)
	if not is_on_floor() or actual_horiz < 0.45:
		_footstep_dist = stride * 0.65
		return
	_footstep_dist += actual_horiz * delta
	if _footstep_dist < stride:
		return
	_footstep_dist -= stride
	_footstep_side = 1 - _footstep_side
	var surf := _detect_floor_surface()
	if surf == "wet":
		_footstep_audio.stream = _step_wet_stream
	elif surf == "wood":
		_footstep_audio.stream = _step_wood_a_stream if _footstep_side == 0 else _step_wood_b_stream
	elif surf == "metal":
		_footstep_audio.stream = _step_metal_a_stream if _footstep_side == 0 else _step_metal_b_stream
	else:
		_footstep_audio.stream = _step_ground_a_stream if _footstep_side == 0 else _step_ground_b_stream
	var base_pitch := 1.06 if _is_sprinting else (0.86 if is_crouching else 0.96)
	_footstep_audio.pitch_scale = base_pitch + (0.05 if _footstep_side == 0 else -0.04) + randf_range(-0.03, 0.03)
	var surf_db := 1.0 if surf == "wet" else (0.5 if (surf == "metal" or surf == "wood") else -4.2)
	_footstep_audio.volume_db = (-11.5 if is_crouching else (-2.8 if _is_sprinting else -5.5)) + surf_db
	_footstep_audio.play()


func set_in_cabin(inside: bool) -> void:
	_cabin_zone_count = maxi(0, _cabin_zone_count + (1 if inside else -1))


func is_in_cabin() -> bool:
	return _cabin_zone_count > 0


func set_in_water(inside: bool) -> void:
	_water_zone_count = maxi(0, _water_zone_count + (1 if inside else -1))


func is_in_water() -> bool:
	return _water_zone_count > 0


func set_in_quicksand(inside: bool) -> void:
	var prev_count: int = _quicksand_zone_count
	_quicksand_zone_count = maxi(0, _quicksand_zone_count + (1 if inside else -1))
	if prev_count <= 0 and _quicksand_zone_count > 0:
		_quicksand_escape_hits = 0
		_randomize_quicksand_green_zone()
	elif _quicksand_zone_count <= 0:
		_quicksand_escape_hits = 0


func is_in_quicksand() -> bool:
	return _quicksand_zone_count > 0 and not debug_fly


func is_trapped_in_quicksand() -> bool:
	return is_in_quicksand() and _quicksand_escape_grace <= 0.0 and not is_driving_rover and not is_passenger_rover and not is_dead


func _randomize_quicksand_green_zone() -> void:
	var idx: int = clampi(_quicksand_escape_hits, 0, QUICKSAND_GREEN_WIDTHS.size() - 1)
	var width: float = float(QUICKSAND_GREEN_WIDTHS[idx])
	var margin: float = 0.06
	var max_start: float = maxf(margin, 1.0 - margin - width)
	_quicksand_green_min = randf_range(margin, max_start)
	_quicksand_green_max = _quicksand_green_min + width


func get_quicksand_green_bounds() -> Vector2:
	return Vector2(_quicksand_green_min, _quicksand_green_max)


func _attempt_quicksand_timing_hit() -> bool:
	var bounds := get_quicksand_green_bounds()
	var in_green := _quicksand_bar_pos >= bounds.x and _quicksand_bar_pos <= bounds.y
	_quicksand_feedback_timer = 0.35
	if in_green:
		_quicksand_feedback_ok = true
		_quicksand_escape_hits += 1
		_quicksand_sink_depth = maxf(0.0, _quicksand_sink_depth - 0.24)
		if _quicksand_escape_hits >= QUICKSAND_ESCAPE_HITS_REQUIRED:
			_quicksand_escape_hits = 0
			_quicksand_sink_depth = 0.0
			_quicksand_escape_grace = QUICKSAND_ESCAPE_GRACE
			velocity.y = JUMP_VELOCITY * 1.15
			_play_quicksand_sfx(2)
		else:
			_randomize_quicksand_green_zone()
			velocity.y = JUMP_VELOCITY * QUICKSAND_JUMP_MULT
			_play_quicksand_sfx(0)
		return true
	_quicksand_feedback_ok = false
	_quicksand_escape_hits = maxi(0, _quicksand_escape_hits - 1)
	_randomize_quicksand_green_zone()
	_quicksand_sink_depth = minf(0.92, _quicksand_sink_depth + 0.14)
	velocity.y = minf(velocity.y, 0.0)
	_play_quicksand_sfx(1)
	return false


func _play_quicksand_sfx(kind: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _quicksand_sfx_player == null:
		_quicksand_sfx_player = AudioStreamPlayer.new()
		_quicksand_sfx_player.name = "QuicksandSfx"
		_quicksand_sfx_player.volume_db = -9.0
		add_child(_quicksand_sfx_player)
	var rate: int = 22050
	var dur: float = 0.24 if kind == 2 else 0.13
	var cnt: int = int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(cnt * 2)
	for i: int in range(cnt):
		var u: float = float(i) / float(rate)
		var env: float = (1.0 - float(i) / float(cnt)) * minf(1.0, float(i) / 110.0)
		var freq: float = 190.0
		if kind == 0:
			freq = 620.0 if u < 0.06 else 840.0
		elif kind == 2:
			freq = 540.0 if u < 0.08 else (780.0 if u < 0.16 else 1040.0)
		else:
			freq = lerpf(240.0, 125.0, u / dur)
		var s: float = sin(TAU * freq * u) * 0.45 * env
		pcm.encode_s16(i * 2, clampi(int(s * 32767.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_quicksand_sfx_player.stream = wav
	_quicksand_sfx_player.play()


func is_god_mode() -> bool:
	return immortal


func get_weather_type() -> int:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	if ws != null:
		return int(ws.get("current_weather"))
	return 0


func get_lightning_strike_chance() -> float:
	# Base outdoor storm strike risk: 4%; holding electronics raises it up to 38%.
	if active_item == "flashlight" and has_flashlight:
		return 0.38 if flashlight_on else 0.22
	if active_item == "radar" and has_radar:
		return 0.38 if radar_on else 0.22
	if active_item == "warmer" and has_warmer:
		return 0.32 if warmer_on else 0.18
	if active_item == "battery" and has_battery_pack:
		return 0.24
	if has_radar or has_flashlight or has_warmer:
		return 0.08
	return 0.04


func on_lightning_struck(dmg: float = 28.0) -> void:
	take_damage(dmg)


func take_damage(amount: float) -> void:
	if immortal or is_dead:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not is_multiplayer_authority():
		return
	health = maxf(0.0, health - maxf(0.0, amount))
	if health <= 0.0:
		_trigger_death()


func force_kill_from_supernova() -> void:
	if is_dead:
		return
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not is_multiplayer_authority():
		return
	health = 0.0
	_trigger_death()


func _compute_prone_terrain_pitch() -> float:
	if not is_inside_tree():
		return 1.48
	var fwd := -global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return 1.48
	fwd = fwd.normalized()
	var y_feet := global_position.y
	var y_chest := y_feet
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space != null:
		var q_c := PhysicsRayQueryParameters3D.create(global_position + fwd * 1.15 + Vector3.UP * 1.6, global_position + fwd * 1.15 + Vector3.DOWN * 2.4, 1)
		q_c.exclude = [get_rid()]
		var hit_c := space.intersect_ray(q_c)
		if not hit_c.is_empty():
			y_chest = (hit_c["position"] as Vector3).y
	else:
		var ws := get_tree().get_first_node_in_group("world_sector")
		if ws != null and ws.has_method("sample_height"):
			y_chest = float(ws.call("sample_height", global_position.x + fwd.x * 1.15, global_position.z + fwd.z * 1.15))
	var slope_pitch := clampf(atan2(y_chest - y_feet, 1.15), -0.45, 0.45)
	return clampf(1.48 - slope_pitch, 1.05, 1.88)


func _trigger_death() -> void:
	if is_dead:
		return
	is_dead = true
	_dead_exit_requested = false
	_rover_supply_pending = false
	debug_fly = false
	is_crouching = false
	_is_sprinting = false
	_dead_fall_angle = 0.04
	_dead_fall_ang_vel = clampf(Vector2(velocity.x, velocity.z).length() * 0.55 + 1.55, 1.55, 5.4)
	_dead_fall_roll = randf_range(-0.14, 0.14)
	_dead_impact_bounced = false
	_was_dead_visual = true
	_sync_dead_body_shape(true)
	collision_layer = 2
	collision_mask = _saved_collision_mask if _saved_collision_mask != 0 else 1
	_poison_timer = 0.0
	poison_level = 0.0
	slot_tool_power = PackedByteArray([0, 0, 0, 0, 0, 0, 0])
	slot_tool_shock = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	_sync_tool_state_from_slots()
	camera.rotation = Vector3.ZERO
	camera.fov = 75.0
	_snapshot_dead_loot()
	_apply_flashlight_visuals(true)
	if is_multiplayer_authority():
		if _third_person:
			_third_person = false
			_update_camera_mode()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _snapshot_dead_loot() -> void:
	loot_items.clear()
	var had_bb := has_black_box or (stowed_heavy_item == "black_box")
	if had_bb:
		has_black_box = false
		stowed_heavy_item = ""
		_drop_black_box_on_death()
	var slots := get_slots()
	for i in range(slots.size()):
		var kind := slots[i]
		if kind.is_empty():
			continue
		loot_items.append(_loot_entry_for_slot(i, kind))
	if not stowed_heavy_item.is_empty():
		loot_items.append({"kind": stowed_heavy_item})
	dead_loot_json = JSON.stringify(loot_items)


func _drop_black_box_on_death() -> void:
	if not is_inside_tree():
		return
	var drop_pos := global_position + Vector3.UP * 0.55
	var ws := get_tree().get_first_node_in_group("world_sector")
	if ws != null:
		var ship2 := Vector2(0.0, 17.0)
		var off := Vector2(drop_pos.x - ship2.x, drop_pos.z - ship2.y)
		if off.length() > 985.0:
			var clamped := ship2 + off.normalized() * 985.0
			drop_pos.x = clamped.x
			drop_pos.z = clamped.y
			if ws.has_method("sample_height"):
				drop_pos.y = float(ws.call("sample_height", clamped.x, clamped.y)) + 0.55
	var drop_xf := Transform3D(Basis.IDENTITY, drop_pos)
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_drop_item.rpc_id(1, "black_box", drop_xf, Vector3(0.0, 0.8, 0.0), Vector3.ZERO, false, 100.0, false, 0.0)
	else:
		_spawn_world_item("black_box", drop_xf, Vector3(0.0, 0.8, 0.0), Vector3.ZERO, false, 100.0, false, 0.0)


func get_loot_capacity() -> int:
	return get_total_selectable_slots()


func _refresh_dead_loot_from_json() -> void:
	var parsed: Variant = JSON.parse_string(dead_loot_json)
	if parsed is Array:
		loot_items.clear()
		for item in parsed:
			if item is Dictionary:
				loot_items.append(item)


func get_interact_prompt() -> String:
	if not is_dead:
		return ""
	_refresh_dead_loot_from_json()
	if _dead_searched and loot_items.is_empty():
		return "[E] Search Fallen Crewmate (Empty)"
	return "[E] Search Fallen Crewmate"


func get_interact_prompt_for(interactor: Node) -> String:
	if not is_dead:
		return ""
	if interactor != null and interactor != self and not bool(interactor.get("is_dead")):
		if str(interactor.get("active_item")) == "revival" and bool(interactor.get("has_revival")):
			return "[LMB] Revive Crewmate (20% HP) | [E] Search"
		if bool(interactor.get("has_revival")):
			return "[E] Search / Revive Crewmate"
	return get_interact_prompt()


func interact() -> void:
	pass


func interact_with(interactor: Node) -> void:
	if not is_dead or interactor == null:
		return
	_refresh_dead_loot_from_json()
	_dead_searched = true
	var menu := get_tree().get_first_node_in_group("loot_menu")
	if menu != null and menu.has_method("open_for_survivor"):
		menu.open_for_survivor(self, interactor)


func request_take_item(index: int, interactor: Node) -> String:
	if not is_dead or interactor == null:
		return "Unavailable"
	_refresh_dead_loot_from_json()
	if index < 0 or index >= loot_items.size():
		return "Item no longer available"
	var entry: Dictionary = loot_items[index]
	var kind := str(entry.get("kind", ""))
	if interactor.has_method("get_pickup_block_reason"):
		var reason: String = interactor.get_pickup_block_reason(kind)
		if not reason.is_empty():
			return reason
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_take_dead_loot.rpc_id(1, index, interactor.get_path())
	else:
		_complete_dead_take(index, interactor)
	return ""


@rpc("any_peer", "call_local", "reliable")
func _rpc_take_dead_loot(index: int, player_path: NodePath) -> void:
	if not multiplayer.is_server() or not is_dead:
		return
	var looter := get_node_or_null(player_path)
	if looter == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and looter.get_multiplayer_authority() != sender_id:
		return
	_complete_dead_take(index, looter)


func _complete_dead_take(index: int, looter: Node) -> void:
	_refresh_dead_loot_from_json()
	if index < 0 or index >= loot_items.size():
		return
	var entry: Dictionary = loot_items[index]
	if not SURVIVOR_LOOT_HELPER.grant_item_to_player(entry, looter):
		return
	loot_items.remove_at(index)
	_dead_searched = true
	dead_loot_json = JSON.stringify(loot_items)
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_sync_dead_loot.rpc(dead_loot_json, true)
	else:
		loot_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_dead_loot(json_str: String, searched: bool) -> void:
	dead_loot_json = json_str
	_dead_searched = searched
	_refresh_dead_loot_from_json()
	loot_changed.emit()


func heal(amount: float) -> void:
	health = minf(MAX_HEALTH, health + maxf(0.0, amount))


func restore_oxygen(amount: float) -> void:
	oxygen = minf(MAX_OXYGEN, oxygen + maxf(0.0, amount))


@rpc("any_peer", "call_local", "reliable")
func _rpc_restore_oxygen(amount: float) -> void:
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != 0 and sender_id != 1:
		return
	restore_oxygen(amount)


func _update_vitals(delta: float) -> void:
	if immortal:
		health = MAX_HEALTH
		oxygen = MAX_OXYGEN
		hydration = MAX_HYDRATION
		cold = 0.0
		poison_level = 0.0
		_poison_timer = 0.0
		return
	# Blend survival rates with precisely the same weather transition as the atmosphere.
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var weather := get_weather_type()
	var weights := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	weights[clampi(weather, 0, 5)] = 1.0
	if ws != null and ws.has_method("get_weather_weights"):
		weights = ws.call("get_weather_weights")
	var heat_weight := weights[1]
	var indoors := is_in_cabin()
	if indoors:
		if not is_dead:
			oxygen = minf(MAX_OXYGEN, oxygen + OXYGEN_REFILL_INDOORS_RATE * delta)
	else:
		var drain := OXYGEN_DRAIN_SPRINT if _is_sprinting else OXYGEN_DRAIN_WALK
		if is_driving_rover or is_passenger_rover:
			drain *= ROVER_SEATED_OXYGEN_MULT
		oxygen = maxf(0.0, oxygen - drain * delta)
	var hyd_drain := HYDRATION_DRAIN_SPRINT if _is_sprinting else HYDRATION_DRAIN_WALK
	if is_driving_rover or is_passenger_rover:
		hyd_drain *= ROVER_SEATED_HYDRATION_MULT
	if not indoors:
		hyd_drain *= lerpf(1.0, HOT_HYDRATION_MULT, heat_weight)
		if ws != null and ws.has_method("get_biome_at") and int(ws.call("get_biome_at", global_position.x, global_position.z)) == 2:
			hyd_drain *= FOREST_HYDRATION_MULT
	hydration = maxf(0.0, hydration - hyd_drain * delta)

	# Cold, rain and heat effects all ramp instead of jumping at the boundary.
	if indoors:
		cold = maxf(0.0, cold - COLD_WARM_INDOORS_RATE * delta)
	else:
		var hr := float(ws.call("get_time_hours")) if (ws != null and ws.has_method("get_time_hours")) else 10.0
		var cold_rate := 0.0
		for i in range(weights.size()):
			cold_rate += weights[i] * _outdoor_cold_rate(i, hr)
		cold = clampf(cold + cold_rate * delta, 0.0, MAX_COLD)
	if _has_powered_tool("warmer"):
		cold = maxf(0.0, cold - WARMER_COLD_REDUCE_RATE * delta)
	if oxygen <= 0.0:
		take_damage(SUFFOCATION_DPS * delta)
	if hydration <= 0.0:
		take_damage(DEHYDRATION_DPS * delta)
	if cold >= 90.0:
		take_damage(COLD_DPS * delta)
	if is_trapped_in_quicksand() and _quicksand_sink_depth >= 0.78:
		take_damage(QUICKSAND_SUFFOCATION_DPS * delta)
	if is_in_water() and not debug_fly and not is_driving_rover and not is_passenger_rover:
		_handle_pond_immersion(delta)
	_update_electrical_shock(delta)
	if _poison_timer > 0.0:
		var poison_step := minf(delta, _poison_timer)
		_poison_timer = maxf(0.0, _poison_timer - poison_step)
		poison_level = clampf(_poison_timer / POISON_DURATION, 0.0, 1.0)
		take_damage(POISON_DPS * poison_step)
	elif poison_level > 0.0:
		poison_level = 0.0

	if not is_dead:
		_drain_inventory_tools(delta)

	if _antidote_feedback_timer > 0.0:
		_antidote_feedback_timer = maxf(0.0, _antidote_feedback_timer - delta)
		if _antidote_feedback_timer <= 0.0:
			_antidote_feedback_text = ""

	var tinfo := _get_world_toxic_info()
	var t_zone := str(tinfo.get("zone", "safe"))
	_in_fatal_toxic_zone = (t_zone == "fatal")
	if t_zone == "warning" or t_zone == "fatal":
		var t_nausea := float(tinfo.get("nausea_level", 0.0))
		if t_nausea > 0.0:
			_poison_timer = maxf(_poison_timer, POISON_DURATION * t_nausea)
			poison_level = clampf(_poison_timer / POISON_DURATION, 0.0, 1.0)
		var t_dps := float(tinfo.get("dps", 0.0))
		if t_dps > 0.0:
			take_damage(t_dps * delta)


func _enforce_perimeter_safety_pushback(delta: float) -> void:
	var ws := get_tree().get_first_node_in_group("world_sector") if is_inside_tree() else null
	var origin2 := Vector2(0.0, 17.0)
	var safety_r := 1240.0
	var max_edge_r := 1268.0
	if ws != null:
		var dp: Variant = ws.get("DROPSHIP_POS")
		if dp is Vector2:
			origin2 = dp as Vector2
		var sr: Variant = ws.get("MESH_SAFETY_RADIUS")
		if sr is float or sr is int:
			safety_r = float(sr)
		var hs: Variant = ws.get("TERRAIN_HALF_SPAN")
		if hs is float or hs is int:
			max_edge_r = float(hs) - 12.0
	var offset := Vector2(global_position.x - origin2.x, global_position.z - origin2.y)
	var dist := offset.length()
	if dist <= safety_r or dist < 0.001:
		return
	var outward := offset / dist
	var push_speed := clampf((dist - safety_r) * 2.2, 4.0, 24.0)
	global_position.x -= outward.x * push_speed * delta
	global_position.z -= outward.y * push_speed * delta
	var after_off := Vector2(global_position.x - origin2.x, global_position.z - origin2.y)
	if after_off.length() > max_edge_r:
		var clamped := origin2 + after_off.normalized() * max_edge_r
		global_position.x = clamped.x
		global_position.z = clamped.y
	var vel2 := Vector2(velocity.x, velocity.z)
	var out_vel := vel2.dot(outward)
	if out_vel > 0.0:
		velocity.x -= outward.x * out_vel
		velocity.z -= outward.y * out_vel


func _handle_pond_immersion(delta: float) -> void:
	var slots := get_slots()
	if active_slot >= 0 and active_slot < slots.size():
		var held_kind := slots[active_slot]
		if ELECTRICAL_ITEMS.has(held_kind) and not get_slot_tool_broken(active_slot) and get_slot_tool_shock(active_slot) <= 0.0:
			_set_slot_tool_state(active_slot, get_slot_tool_battery(active_slot), false, false, TOOL_SHORT_CIRCUIT_DURATION)
			_sync_tool_state_from_slots()
			_apply_flashlight_visuals(true)
			_play_short_circuit_sound()
	if not immortal:
		_poison_timer = maxf(_poison_timer, POISON_DURATION * POND_NAUSEA_MIN_LEVEL)
		poison_level = clampf(_poison_timer / POISON_DURATION, 0.0, 1.0)
		take_damage(POND_HEALTH_DPS * delta)


func _update_electrical_shock(delta: float) -> void:
	_electric_zap_cooldown = maxf(0.0, _electric_zap_cooldown - delta)
	if is_dead:
		return
	var slots := get_slots()
	var shocking_any := false
	var finished_any := false
	for i in range(slots.size()):
		if not ELECTRICAL_ITEMS.has(slots[i]):
			continue
		var shock_t := get_slot_tool_shock(i)
		if shock_t <= 0.0:
			continue
		shocking_any = true
		var next_t := maxf(0.0, shock_t - delta)
		if next_t <= 0.0:
			_set_slot_tool_state(i, get_slot_tool_battery(i), false, true, 0.0)
			finished_any = true
		else:
			_set_slot_tool_state(i, get_slot_tool_battery(i), false, false, next_t)
	if shocking_any:
		apply_electric_shock_damage(ELECTRIC_SHOCK_DPS * delta)
	if shocking_any or finished_any:
		_sync_tool_state_from_slots()
		if finished_any:
			_apply_flashlight_visuals(true)


func apply_electric_shock_damage(amount: float) -> void:
	if is_dead or immortal or amount <= 0.0:
		return
	take_damage(amount)
	if _electric_zap_cooldown <= 0.0:
		_electric_zap_cooldown = 0.28
		_play_short_circuit_sound()


func _play_short_circuit_sound() -> void:
	if not is_inside_tree():
		return
	var player_audio := get_node_or_null("ShortCircuitAudio") as AudioStreamPlayer3D
	if player_audio == null:
		player_audio = AudioStreamPlayer3D.new()
		player_audio.name = "ShortCircuitAudio"
		player_audio.max_distance = 18.0
		player_audio.volume_db = -2.0
		var sample_rate := 22050
		var count := int(float(sample_rate) * 0.36)
		var pcm := PackedByteArray()
		pcm.resize(count * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9417
		for i in range(count):
			var t := float(i) / float(sample_rate)
			var env := exp(-t * 9.5)
			var buzz := sin(TAU * lerpf(820.0, 140.0, t / 0.36) * t) * 0.35
			var crackle := (rng.randf_range(-1.0, 1.0) if rng.randf() < 0.35 else 0.0) * 0.65
			var val := clampf((buzz + crackle) * env, -1.0, 1.0)
			pcm.encode_s16(i * 2, clampi(int(val * 28000.0), -32767, 32767))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = sample_rate
		wav.data = pcm
		player_audio.stream = wav
		add_child(player_audio)
	player_audio.play()


func _outdoor_cold_rate(weather: int, hour: float) -> float:
	match weather:
		1: # Heatwave
			return -14.0
		2: # Rain
			return 0.45
		3, 5: # Thunderstorm, fog
			return 0.72
		4: # Snow
			return 1.05
	return 0.16 if hour >= 18.5 else -4.5


func _drain_inventory_tools(delta: float) -> void:
	var slots := get_slots()
	var changed := false
	var depleted := false
	for i in range(slots.size()):
		if not POWERED_TOOLS.has(slots[i]) or not get_slot_tool_power(i):
			continue
		var rate := 0.0
		match slots[i]:
			"flashlight":
				if active_item == "flashlight" and active_slot == i:
					rate = FLASHLIGHT_DRAIN_PER_SEC
			"radar":
				rate = RADAR_DRAIN_PER_SEC
			"warmer":
				rate = WARMER_DRAIN_PER_SEC
		if rate > 0.0:
			var battery := maxf(0.0, get_slot_tool_battery(i) - rate * delta)
			_set_slot_tool_state(i, battery, true)
			changed = true
			depleted = depleted or battery <= 0.0
	if changed:
		_sync_tool_state_from_slots()
	if depleted:
		_apply_flashlight_visuals(true)


func _try_stair_step(pre_pos: Vector3, pre_vel: Vector3, delta: float) -> void:
	# Step smoothly over low thresholds/curbs up to MAX_STEP_HEIGHT when blocked horizontally.
	var horiz_vel := Vector3(pre_vel.x, 0.0, pre_vel.z)
	var moved_horiz := Vector2(global_position.x - pre_pos.x, global_position.z - pre_pos.z).length()
	var expected_horiz := horiz_vel.length() * delta
	if expected_horiz < 0.001 or moved_horiz >= expected_horiz * 0.85:
		return

	var step_motion := horiz_vel * delta
	var up_xform := Transform3D(global_transform.basis, pre_pos)
	if test_move(up_xform, Vector3.UP * MAX_STEP_HEIGHT):
		return

	up_xform.origin += Vector3.UP * MAX_STEP_HEIGHT
	if test_move(up_xform, step_motion):
		return

	var down_xform := Transform3D(up_xform.basis, up_xform.origin + step_motion)
	var down_col := KinematicCollision3D.new()
	if test_move(down_xform, Vector3.DOWN * MAX_STEP_HEIGHT, down_col):
		if down_col.get_normal().y >= 0.7:
			global_position = down_xform.origin + down_col.get_travel()
			velocity.x = pre_vel.x
			velocity.z = pre_vel.z
			apply_floor_snap()
