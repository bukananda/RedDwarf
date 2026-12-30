extends Node3D

## Controls Red Dwarf Sector 01 atmosphere and deterministic seed-based
## procedural valley generation (terrain, carved alien ponds, outpost, flora, and rocks).

signal dropship_ascent_finished

const POND_WATER_SHADER := preload("res://assets/shaders/alien_pond_water.gdshader")
const POND_ZONE_SCRIPT := preload("res://scripts/pond_water_zone.gd")
const POND_SCOOP_SCRIPT := preload("res://scripts/pond_scoop_zone.gd")
const QUICKSAND_SHADER := preload("res://assets/shaders/alien_quicksand.gdshader")
const QUICKSAND_ZONE_SCRIPT := preload("res://scripts/quicksand_zone.gd")
const SOIL_ALBEDO_TEX: Texture2D = preload("res://assets/textures/alien_soil_albedo.png")
const SOIL_NORMAL_TEX: Texture2D = preload("res://assets/textures/alien_soil_normal.png")
const SOIL_ROUGH_TEX: Texture2D = preload("res://assets/textures/alien_soil_rough.png")

const KIPAS_SCENES := [
	preload("res://assets/models/flora_kipas_hitam_01.glb"),
	preload("res://assets/models/flora_kipas_hitam_02.glb"),
	preload("res://assets/models/flora_kipas_hitam_03.glb"),
]
const SEMAK_SCENES := [
	preload("res://assets/models/flora_semak_tanduk_01.glb"),
	preload("res://assets/models/flora_semak_tanduk_02.glb"),
]
const JAMUR_SCENES := [
	preload("res://assets/models/flora_jamur_payung_01.glb"),
	preload("res://assets/models/flora_jamur_payung_02.glb"),
]
const SPIRAL_SCENES := [
	preload("res://assets/models/flora_spiral_menara_01.glb"),
	preload("res://assets/models/flora_spiral_menara_02.glb"),
]
const SPORA_SCENES := [
	preload("res://scenes/flora_spora_getar_01.tscn"),
	preload("res://scenes/flora_spora_getar_02.tscn"),
]
const FLUOR_SCENES := [
	preload("res://assets/models/flora_fluoresen_01.glb"),
	preload("res://assets/models/flora_fluoresen_02.glb"),
]
const CORONG_PENDAR_SCENE := preload("res://assets/models/flora_corong_pendar_01.glb")
const FLORA_BOMB_POD_SCENE := preload("res://scenes/flora_bomb_pod.tscn")
const GIANT_TREE_SCENES := [
	preload("res://assets/models/flora_giant_tree_01.glb"),
	preload("res://assets/models/flora_giant_tree_02.glb"),
	preload("res://assets/models/flora_giant_tree_03.glb"),
]
const GRASS_SCENES := [
	preload("res://assets/models/flora_grass_clump_01.glb"),
	preload("res://assets/models/flora_grass_tall_02.glb"),
	preload("res://assets/models/flora_grass_patch_03.glb"),
	preload("res://assets/models/flora_grass_savanna_tall_04.glb"),
	preload("res://assets/models/flora_grass_medium_05.glb"),
]
const GRASS_VARIANT_SAVANNA_TALL: int = 3
const GRASS_VARIANT_MEDIUM: int = 4
const SURVIVOR_LYING_SCENE := preload("res://assets/models/char_survivor_lying.glb")
const SURVIVOR_LYING_2_SCENE := preload("res://assets/models/char_survivor_lying_2.glb")
const SURVIVOR_LOOT_SCRIPT := preload("res://scripts/survivor_lootable.gd")
const LOOKOUT_OUTPOST_SCENE := preload("res://scenes/lookout_outpost.tscn")
const BTS_RELAY_SCENE := preload("res://scenes/bts_relay_site.tscn")
const STALKER_WAVE_HOURS: Array[float] = [1.0, 1.5, 2.0]
const SANDWORM_WAVE_HOURS: Array[float] = [1.0, 1.75]
const STALKER_NIGHT_BONUS_HOUR: float = 18.0
const STALKER_MIN_POST_LANDING_GRACE_SEC: float = 25.0
const CLIFF_SCENES := [
	preload("res://assets/models/env_cliff_ridge_01.glb"),
	preload("res://assets/models/env_cliff_ridge_02.glb"),
]
const ROCK_SCENES := [
	preload("res://assets/models/env_rock_01.glb"),
	preload("res://assets/models/env_rock_02.glb"),
	preload("res://assets/models/env_rock_03.glb"),
]

const DROPSHIP_POS := Vector2(0.0, 17.0)
const TERRAIN_STEP: float = 4.0
const CHUNK_CELLS: int = 64
const CHUNK_COUNT: int = 10
const TERRAIN_HALF_SPAN: float = float(CHUNK_CELLS * CHUNK_COUNT) * TERRAIN_STEP * 0.5 # 1280m radius -> 2560m total span
const TERRAIN_MIN_X: float = DROPSHIP_POS.x - TERRAIN_HALF_SPAN
const TERRAIN_MAX_X: float = DROPSHIP_POS.x + TERRAIN_HALF_SPAN
const TERRAIN_MIN_Z: float = DROPSHIP_POS.y - TERRAIN_HALF_SPAN
const TERRAIN_MAX_Z: float = DROPSHIP_POS.y + TERRAIN_HALF_SPAN
const VALLEY_PLAYABLE_RADIUS: float = 1000.0 # 2 km diameter safe main sector (0 - 1000m)
const TOXIC_WARNING_OUTER_RADIUS: float = 1060.0 # 1000 - 1060m warning belt
const TOXIC_FATAL_OUTER_RADIUS: float = 1220.0 # 1060 - 1220m extreme fatal belt
const MESH_SAFETY_RADIUS: float = 1240.0 # > 1240m steep cliff + soft pushback inside 1280m mesh

const DROPSHIP_FLAT_INNER: float = 6.2
const DROPSHIP_FLAT_OUTER: float = 12.5
const OUTPOST_FLAT_INNER: float = 7.8
const OUTPOST_FLAT_OUTER: float = 15.0
const BTS_SITE_COUNT: int = 3
const BTS_PAD_INNER: float = 13.5
const BTS_PAD_OUTER: float = 21.0
const BTS_PROP_CLEAR: float = 16.5
const BTS_MIN_SEPARATION: float = 205.0
const MIN_OUTPOST_SEPARATION: float = 165.0
const MIN_OUTPOST_DROPSHIP_DIST: float = 135.0
const OASIS_BIOME_RADIUS: float = 88.0

const START_TIME_HOURS: float = 6.0
const HOURS_PER_CYCLE: float = 16.0 # 16-hour mission window (48m real time at 3s / game min)

const ATMO_STOPS := [
	{
		"hour": 0.0,
		"sky_top": Color(0.002, 0.002, 0.006),
		"sky_horizon": Color(0.012, 0.003, 0.006),
		"ground_horizon": Color(0.004, 0.002, 0.004),
		"ambient": Color(0.012, 0.010, 0.018),
		"ambient_energy": 0.010,
		"fog": Color(0.008, 0.004, 0.007),
		"fog_density": 0.0085,
		"sun": Color(0.35, 0.10, 0.14),
		"sun_energy": 0.005,
		"bio_energy": 2.65,
	},
	{
		"hour": 4.5,
		"sky_top": Color(0.002, 0.002, 0.006),
		"sky_horizon": Color(0.012, 0.003, 0.006),
		"ground_horizon": Color(0.004, 0.002, 0.004),
		"ambient": Color(0.012, 0.010, 0.018),
		"ambient_energy": 0.010,
		"fog": Color(0.008, 0.004, 0.007),
		"fog_density": 0.0085,
		"sun": Color(0.35, 0.10, 0.14),
		"sun_energy": 0.005,
		"bio_energy": 2.65,
	},
	{
		"hour": 5.3,
		"sky_top": Color(0.05, 0.06, 0.14),
		"sky_horizon": Color(0.28, 0.12, 0.14),
		"ground_horizon": Color(0.14, 0.07, 0.09),
		"ambient": Color(0.20, 0.13, 0.16),
		"ambient_energy": 0.24,
		"fog": Color(0.18, 0.10, 0.12),
		"fog_density": 0.0055,
		"sun": Color(0.85, 0.42, 0.30),
		"sun_energy": 0.32,
		"bio_energy": 1.45,
	},
	{
		"hour": 6.0,
		"sky_top": Color(0.20, 0.24, 0.40),
		"sky_horizon": Color(0.86, 0.50, 0.34),
		"ground_horizon": Color(0.46, 0.24, 0.20),
		"ambient": Color(0.54, 0.40, 0.38),
		"ambient_energy": 0.88,
		"fog": Color(0.58, 0.34, 0.26),
		"fog_density": 0.0020,
		"sun": Color(1.0, 0.72, 0.50),
		"sun_energy": 1.15,
		"bio_energy": 0.38,
	},
	{
		"hour": 9.5,
		"sky_top": Color(0.28, 0.35, 0.50),
		"sky_horizon": Color(0.80, 0.56, 0.42),
		"ground_horizon": Color(0.46, 0.28, 0.24),
		"ambient": Color(0.58, 0.47, 0.45),
		"ambient_energy": 1.06,
		"fog": Color(0.54, 0.38, 0.31),
		"fog_density": 0.0014,
		"sun": Color(1.0, 0.85, 0.70),
		"sun_energy": 1.70,
		"bio_energy": 0.20,
	},
	{
		"hour": 13.0,
		"sky_top": Color(0.32, 0.39, 0.54),
		"sky_horizon": Color(0.76, 0.54, 0.44),
		"ground_horizon": Color(0.48, 0.30, 0.25),
		"ambient": Color(0.62, 0.50, 0.48),
		"ambient_energy": 1.15,
		"fog": Color(0.54, 0.36, 0.30),
		"fog_density": 0.0013,
		"sun": Color(1.0, 0.88, 0.78),
		"sun_energy": 1.95,
		"bio_energy": 0.15,
	},
	{
		"hour": 17.5,
		"sky_top": Color(0.14, 0.06, 0.14),
		"sky_horizon": Color(0.68, 0.24, 0.14),
		"ground_horizon": Color(0.34, 0.12, 0.10),
		"ambient": Color(0.46, 0.22, 0.18),
		"ambient_energy": 0.72,
		"fog": Color(0.38, 0.15, 0.12),
		"fog_density": 0.0038,
		"sun": Color(1.0, 0.48, 0.26),
		"sun_energy": 1.05,
		"bio_energy": 1.15,
	},
	{
		"hour": 19.0,
		"sky_top": Color(0.003, 0.003, 0.008),
		"sky_horizon": Color(0.018, 0.005, 0.009),
		"ground_horizon": Color(0.006, 0.003, 0.005),
		"ambient": Color(0.016, 0.012, 0.022),
		"ambient_energy": 0.014,
		"fog": Color(0.010, 0.005, 0.009),
		"fog_density": 0.0085,
		"sun": Color(0.40, 0.12, 0.16),
		"sun_energy": 0.008,
		"bio_energy": 2.55,
	},
	{
		"hour": 20.5,
		"sky_top": Color(0.002, 0.002, 0.006),
		"sky_horizon": Color(0.012, 0.003, 0.006),
		"ground_horizon": Color(0.004, 0.002, 0.004),
		"ambient": Color(0.012, 0.010, 0.018),
		"ambient_energy": 0.010,
		"fog": Color(0.008, 0.004, 0.007),
		"fog_density": 0.0085,
		"sun": Color(0.35, 0.10, 0.14),
		"sun_energy": 0.005,
		"bio_energy": 2.65,
	},
	{
		"hour": 24.0,
		"sky_top": Color(0.002, 0.002, 0.006),
		"sky_horizon": Color(0.012, 0.003, 0.006),
		"ground_horizon": Color(0.004, 0.002, 0.004),
		"ambient": Color(0.012, 0.010, 0.018),
		"ambient_energy": 0.010,
		"fog": Color(0.008, 0.004, 0.007),
		"fog_density": 0.0085,
		"sun": Color(0.35, 0.10, 0.14),
		"sun_energy": 0.005,
		"bio_energy": 2.65,
	},
]

const REAL_SECONDS_PER_GAME_MINUTE: float = 3.0

@export var cycle_duration_seconds: float = HOURS_PER_CYCLE * 60.0 * REAL_SECONDS_PER_GAME_MINUTE # 2880s = 1 game min / 3s real time
@export var mission_progress: float = 0.0
@export var start_time_hours: float = START_TIME_HOURS
@export var without_timer: bool = false
@export var timer_expired: bool = false
@export var world_seed: int = 104729:
	set(v):
		if world_seed == v:
			return
		world_seed = v
		if is_node_ready() and v > 0 and v != _generated_seed and v != _pending_staged_seed:
			apply_world_seed(v)
@export var flat_world: bool = false:
	set(v):
		if flat_world == v:
			return
		flat_world = v
		if is_node_ready() and _generated_seed > 0 and _generated_flat_world != v and _pending_staged_seed != _generated_seed:
			apply_world_seed(_generated_seed)

enum BiomeType { PLAINS, SAVANNA, FOREST, OASIS }
enum WeatherType { CLEAR, HOT, RAIN, THUNDERSTORM, SNOW, FOGGY }

const WEATHER_NAMES := ["Clear", "Heatwave", "Rain", "Thunderstorm", "Snow", "Foggy"]
# Weather follows the in-game clock, not an independent real-time countdown.
const WEATHER_CHANGE_INTERVAL_HOURS: float = 2.0
const WEATHER_TRANSITION_HOURS: float = 20.0 / 60.0
const WEATHER_KIND_COUNT: int = 6
const WEATHER_TARGET_INDEX: int = 6
const WEATHER_START_INDEX: int = 7
const WEATHER_PROGRESS_INDEX: int = 8
const WEATHER_SETTLED: float = -1.0
const WEATHER_MANUAL: float = -2.0
const MENU_WEATHER_TRANSITION_SECONDS: float = 1.8
const WEATHER_CLOUD_COUNTS := [26.0, 16.0, 76.0, 96.0, 80.0, 44.0]
const WEATHER_CLOUD_SWELL := [1.0, 0.82, 1.38, 1.52, 1.38, 1.0]
# wind dB/pitch, strong wind dB/pitch, rain dB/pitch
const WEATHER_AUDIO_PROFILES := [
	[-14.5, 0.96, -80.0, 1.00, -80.0, 1.00],
	[-10.5, 1.06, -4.5, 1.05, -80.0, 1.00],
	[-9.5, 1.00, -16.5, 0.94, -6.0, 0.96],
	[-8.0, 1.08, -6.0, 1.08, -3.5, 1.05],
	[-14.0, 1.03, -80.0, 1.00, -80.0, 1.00],
	[-30.0, 0.85, -80.0, 1.00, -80.0, 1.00],
]
const LIGHTNING_MIN_INTERVAL: float = 9.5
const LIGHTNING_MAX_INTERVAL: float = 19.5
const LIGHTNING_GROUND_STRIKE_CHANCE: float = 0.36
const DROPSHIP_LANDED_POS := Vector3(0.0, 0.0, 17.0)
const DROPSHIP_LANDED_YAW: float = PI
const DROPSHIP_DESCENT_START_POS := Vector3(-42.0, 185.0, 88.0)
const DROPSHIP_DESCENT_DURATION: float = 24.0
const DROPSHIP_ASCENT_END_POS := Vector3(18.0, 240.0, 96.0)
const DROPSHIP_ASCENT_DURATION: float = 9.5

@export var cycle_active: bool = false
@export var is_dropship_descending: bool = false
@export var descent_progress: float = 1.0
@export var descent_paused: bool = false
@export var is_dropship_ascending: bool = false
@export var ascent_progress: float = 0.0
# Atomic replicated state: six source-weather weights, destination, start hour, manual progress.
# Source weights preserve the current atmosphere when a transition is interrupted.
@export var weather_transition_state: PackedFloat32Array = PackedFloat32Array([1, 0, 0, 0, 0, 0, 0, WEATHER_SETTLED, 1])
var current_weather: int:
	get:
		return clampi(int(weather_transition_state[WEATHER_TARGET_INDEX]), WeatherType.CLEAR, WeatherType.FOGGY)
	set(v):
		var clamped := clampi(v, WeatherType.CLEAR, WeatherType.FOGGY)
		weather_transition_state = _make_weather_state(_single_weather_weights(clamped), clamped, WEATHER_SETTLED, 1.0)
@export var weather_locked: bool = false
@export var debug_time_freeze: bool = false
var _manual_transition_duration: float = -1.0
var lightning_flash: float = 0.0
var spawn_lushness: int = 1
var ponds: Array[Dictionary] = []
var quicksands: Array[Dictionary] = []
var outposts: Array[Dictionary] = []
var bts_sites: Array[Dictionary] = []
var loot_boxes: Array[Dictionary] = []
var outpost_origin: Vector3 = Vector3(-20.0, 0.75, -34.0)

var _generated_seed: int = -1
var _pending_staged_seed: int = -1
var _staged_rng := RandomNumberGenerator.new()
var _staged_seed: int = 104729
var _noise_main := FastNoiseLite.new()
var _noise_detail := FastNoiseLite.new()
var _noise_biome := FastNoiseLite.new()
var _noise_ridge := FastNoiseLite.new()
var _outpost_pos := Vector2(-20.0, -34.0)
var _outpost_y: float = 0.0
var _outpost_yaw: float = 0.38
var _oasis_pos := Vector2(320.0, -240.0)
var _oasis_lake_radius: float = 30.0
var _oasis_outpost_pos := Vector2(372.0, -240.0)
var _outpost_template: Node3D = null
var _survivor2_pos := Vector2(-9.6, -24.1)
var _survivor_avoid_points: Array[Vector2] = []
var _bio_lights: Array[OmniLight3D] = []
var _ground_mat: Material = null
var _procedural_ground: Node3D = null
var _procedural_ponds: Node3D = null
var _procedural_quicksands: Node3D = null
var _procedural_clouds: Node3D = null
var _cloud_items: Array[Dictionary] = []
var _cloud_mat: StandardMaterial3D = null
var _cloud_meshes: Array[Mesh] = []
var _weather_fx_root: Node3D = null
var _weather_heightfield: GPUParticlesCollisionHeightField3D = null
var _rain_particles: GPUParticles3D = null
var _rain_far_particles: GPUParticles3D = null
var _snow_particles: GPUParticles3D = null
var _snow_far_particles: GPUParticles3D = null
var _heat_dust_particles: GPUParticles3D = null
var _lightning_bolt: MeshInstance3D = null
var _next_weather_change_hour: float = WEATHER_CHANGE_INTERVAL_HOURS
var _weather_schedule_rng := RandomNumberGenerator.new()
var _last_cloud_weather_weights := PackedFloat32Array()
var _lightning_timer: float = 8.5
var _lightning_bolt_timer: float = 0.0
var _weather_rng := RandomNumberGenerator.new()
var _ambient_wind_audio: AudioStreamPlayer = null
var _ambient_strong_wind_audio: AudioStreamPlayer = null
var _ambient_rain_audio: AudioStreamPlayer = null
var _ambient_thunder_audio: AudioStreamPlayer = null
var _thunder_strike_stream: AudioStreamWAV = null
var _thunder_rumble_stream: AudioStreamWAV = null
var _last_lightning_was_ground: bool = false
var _lightning_afterflash_timer: float = 0.0
var _lightning_afterflash_strength: float = 0.0
var _procedural_outposts: Node3D = null
var _procedural_bts: Node3D = null
var _procedural_props: Node3D = null
var _procedural_grass: Node3D = null
var _procedural_forest_mm: Node3D = null
var _procedural_fireflies: Node3D = null
var _firefly_mat: ShaderMaterial = null
var _firefly_mesh: SphereMesh = null
var _firefly_count: int = 0
var _firefly_biome_counts: Array[int] = [0, 0, 0, 0]
var _firefly_activity: float = 0.0
var _grass_meshes: Array[Mesh] = []
var _forest_flora_meshes: Array[Mesh] = []
var _forest_flora_colliders: Array[Dictionary] = []
var _grass_biome_counts: Array[int] = [0, 0, 0, 0]
var _giant_tree_variant_counts: Array[int] = [0, 0, 0]
var _forest_mm_count: int = 0
var _terrain_heights: PackedFloat32Array = PackedFloat32Array()
var _terrain_grid_cols: int = 0
var _terrain_grid_rows: int = 0
var dropship_velocity: Vector3 = Vector3.ZERO
var _cabin_ride_items: Array[RigidBody3D] = []
var _descent_thrusters: Array[MeshInstance3D] = []
var _descent_audio: AudioStreamPlayer3D = null
var _visual_descent_progress: float = 1.0
var _visual_ascent_progress: float = 0.0
var _ascent_hold_in_clouds: bool = false
var exit_supernova_collapse: float = 0.0
var exit_supernova_blast: float = 0.0
var exit_supernova_origin: Vector3 = Vector3(165.0, 120.0, 60.0)

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var dropship_sar: Node3D = $DropshipSAR
@onready var dropship_doors: Node3D = $DropshipSAR/DropshipDoorSystem
@onready var static_ground: Node3D = $Ground
@onready var research_outpost: Node3D = $ResearchOutpost
@onready var flora_root: Node3D = $AlienFloraSamples
@onready var rocks_root: Node3D = $CoverRocks
@onready var cliffs_root: Node3D = $ValleyCliffs
@onready var survivor2: Node3D = $Survivors/Survivor2
@onready var survivor_lean_rock: Node3D = $Survivors/SurvivorLeanRock
@onready var survivor_lying1: Node3D = $Survivors/SurvivorLying1
var _stalker_elapsed_seconds: float = 0.0
var _stalker_wave_index: int = 0
var _sandworm_wave_index: int = 0
var _stalker_night_spawned: bool = false
var _stalker_spawn_rng := RandomNumberGenerator.new()
var _generated_flat_world: bool = false
var _early_monster_spawn: bool = false


func _ready() -> void:
	process_priority = 110
	if research_outpost != null and _outpost_template == null:
		_outpost_template = research_outpost.duplicate() as Node3D
	var static_mesh := static_ground.get_node_or_null("TerrainSector01") as MeshInstance3D
	if static_mesh != null:
		_ground_mat = static_mesh.material_override
	if _ground_mat == null:
		_ground_mat = _build_ground_material()
	_disable_static_ground()
	if world_seed <= 0:
		world_seed = 104729
	_weather_rng.seed = world_seed + 911
	_weather_schedule_rng.seed = world_seed ^ 0x57454154
	_ensure_weather_fx()
	_ensure_weather_audio()
	apply_world_seed(world_seed)
	_apply_atmosphere(mission_progress)


func _exit_tree() -> void:
	if _outpost_template != null and is_instance_valid(_outpost_template):
		_outpost_template.free()
		_outpost_template = null


func _process(delta: float) -> void:
	var authoritative := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	if authoritative:
		_advance_manual_weather(delta)
		_step_delayed_stalker_spawns(delta)
	if cycle_active and not debug_time_freeze and authoritative:
		if without_timer:
			mission_progress += delta / maxf(1.0, cycle_duration_seconds)
		else:
			mission_progress = minf(1.0, mission_progress + delta / maxf(1.0, cycle_duration_seconds))
			if mission_progress >= 1.0 and not is_dropship_ascending and not timer_expired:
				timer_expired = true
				exit_supernova_origin = get_sun_direction(get_time_hours()) * 2250.0
		if not weather_locked:
			_advance_weather_schedule()
	if timer_expired and not is_dropship_ascending:
		exit_supernova_blast = minf(1.0, exit_supernova_blast + delta * 1.45)

	_drift_clouds(delta)
	_update_weather_fx(delta)
	_update_weather_audio(delta, false)
	_process_thunderstorm(delta)
	_update_descent_fx(delta)
	_sync_cabin_items_to_dropship()
	_apply_atmosphere(mission_progress)


func _physics_process(delta: float) -> void:
	_step_dropship_descent(delta)

func set_cycle_active(active: bool) -> void:
	cycle_active = active


func reset_cycle() -> void:
	finish_dropship_ascent_immediately()
	finish_dropship_descent_immediately()
	cycle_active = false
	debug_time_freeze = false
	without_timer = false
	timer_expired = false
	exit_supernova_collapse = 0.0
	exit_supernova_blast = 0.0
	weather_locked = false
	_manual_transition_duration = -1.0
	lightning_flash = 0.0
	mission_progress = 0.0
	start_time_hours = START_TIME_HOURS
	_next_weather_change_hour = WEATHER_CHANGE_INTERVAL_HOURS
	_stalker_elapsed_seconds = 0.0
	_stalker_wave_index = 0
	_sandworm_wave_index = 0
	_stalker_night_spawned = false
	_early_monster_spawn = false
	for gp in [_rain_particles, _rain_far_particles, _snow_particles, _snow_far_particles, _heat_dust_particles]:
		if gp != null:
			gp.restart()
			gp.emitting = false
	var rain_cols: Array = get_tree().get_nodes_in_group("rain_collectors") if is_inside_tree() else []
	for rc in rain_cols:
		if is_instance_valid(rc) and rc.has_method("reset_empty"):
			rc.call("reset_empty")
	set_weather(WeatherType.CLEAR, false, true)
	_apply_atmosphere(0.0)


func configure_session(start_hour: float, freeze_time: bool, weather_choice: int, early_monsters: bool = false, p_without_timer: bool = false) -> void:
	_early_monster_spawn = early_monsters
	mission_progress = 0.0
	timer_expired = false
	without_timer = p_without_timer
	exit_supernova_collapse = 0.0
	exit_supernova_blast = 0.0
	set_time_hours(start_hour)
	debug_time_freeze = freeze_time
	cycle_active = not freeze_time
	_weather_schedule_rng.seed = world_seed ^ 0x57454154
	_weather_rng.seed = world_seed + 911
	_manual_transition_duration = -1.0
	if weather_choice >= 0 and weather_choice <= WeatherType.FOGGY:
		set_weather(weather_choice, true, true)
	else:
		set_weather(WeatherType.CLEAR, false, true)

func set_time_hours(hour: float) -> void:
	# A custom time jump must not rewind or abruptly complete a weather blend,
	# nor alter the remaining 16-hour mission timer progress.
	var was_auto := weather_transition_state[WEATHER_START_INDEX] >= 0.0
	var old_progress := _get_weather_linear_progress()
	if was_auto:
		if old_progress < 1.0:
			var state := weather_transition_state.duplicate()
			state[WEATHER_START_INDEX] = WEATHER_MANUAL
			state[WEATHER_PROGRESS_INDEX] = old_progress
			weather_transition_state = state
		else:
			var settled := current_weather
			current_weather = settled
	start_time_hours = fposmod(hour - get_raw_elapsed_hours(), 24.0)
	_next_weather_change_hour = get_raw_elapsed_hours() + WEATHER_CHANGE_INTERVAL_HOURS
	_sync_weather_emitters()
	_apply_atmosphere(mission_progress)


func set_weather(w: int, lock_weather: bool = true, initialize: bool = false, transition_seconds: float = -1.0) -> void:
	var target := clampi(w, WeatherType.CLEAR, WeatherType.FOGGY)
	weather_locked = lock_weather
	_next_weather_change_hour = get_raw_elapsed_hours() + WEATHER_CHANGE_INTERVAL_HOURS
	if initialize:
		# The initial preset for a new mission is not a change of active weather.
		_manual_transition_duration = -1.0
		current_weather = target
		lightning_flash = 0.0
		_lightning_afterflash_timer = 0.0
		_lightning_afterflash_strength = 0.0
		_lightning_bolt_timer = 0.0
		if _lightning_bolt != null:
			_lightning_bolt.visible = false
		_lightning_timer = _weather_rng.randf_range(6.0, 12.5)
		_sync_weather_emitters()
		_update_weather_audio(1.0, true)
		_apply_atmosphere(mission_progress)
		return
	if current_weather == target and _get_weather_linear_progress() >= 1.0:
		_manual_transition_duration = -1.0
		return
	var source := get_weather_weights()
	if target == WeatherType.THUNDERSTORM and source[WeatherType.THUNDERSTORM] < 0.001:
		_lightning_timer = _weather_rng.randf_range(6.0, 12.5)
	# F6 / lobby selection starts at the currently rendered mixture, not at a snapped preset.
	# Real-time progress permits the same fade even with a frozen game clock.
	_manual_transition_duration = transition_seconds
	weather_transition_state = _make_weather_state(source, target, WEATHER_MANUAL, 0.0)
	_sync_weather_emitters()
	_apply_atmosphere(mission_progress)


func _single_weather_weights(w: int) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	weights.resize(WEATHER_KIND_COUNT)
	weights[clampi(w, WeatherType.CLEAR, WeatherType.FOGGY)] = 1.0
	return weights


func _make_weather_state(source: PackedFloat32Array, target: int, start_hour: float, progress: float) -> PackedFloat32Array:
	var state := source.duplicate()
	state.append(float(target))
	state.append(start_hour)
	state.append(progress)
	return state


func _advance_manual_weather(delta: float) -> void:
	if weather_transition_state[WEATHER_START_INDEX] != WEATHER_MANUAL:
		return
	var linear_progress := weather_transition_state[WEATHER_PROGRESS_INDEX]
	if linear_progress >= 1.0:
		_manual_transition_duration = -1.0
		return
	var default_duration := maxf(0.1, cycle_duration_seconds * WEATHER_TRANSITION_HOURS / HOURS_PER_CYCLE)
	var duration_seconds := _manual_transition_duration if _manual_transition_duration > 0.0 else default_duration
	var state := weather_transition_state.duplicate()
	state[WEATHER_PROGRESS_INDEX] = minf(1.0, linear_progress + maxf(0.0, delta) / duration_seconds)
	weather_transition_state = state
	if state[WEATHER_PROGRESS_INDEX] >= 1.0:
		_manual_transition_duration = -1.0


func _advance_weather_schedule() -> void:
	var elapsed := get_raw_elapsed_hours()
	# The scheduled time is when the next weather is FULLY established.
	# Start its 20-minute blend before the exact two-hour boundary.
	while elapsed + 0.00001 >= _next_weather_change_hour - WEATHER_TRANSITION_HOURS and (without_timer or _next_weather_change_hour <= HOURS_PER_CYCLE + 0.00001):
		var previous := current_weather
		var next_weather := (previous + _weather_schedule_rng.randi_range(1, WEATHER_KIND_COUNT - 1)) % WEATHER_KIND_COUNT
		var start_elapsed := _next_weather_change_hour - WEATHER_TRANSITION_HOURS
		weather_transition_state = _make_weather_state(_single_weather_weights(previous), next_weather, start_elapsed, 0.0)
		_next_weather_change_hour += WEATHER_CHANGE_INTERVAL_HOURS
		if previous != WeatherType.THUNDERSTORM and next_weather == WeatherType.THUNDERSTORM:
			_lightning_timer = _weather_rng.randf_range(6.0, 12.5)


func _get_weather_linear_progress() -> float:
	var start_hour := weather_transition_state[WEATHER_START_INDEX]
	if start_hour == WEATHER_MANUAL:
		return clampf(weather_transition_state[WEATHER_PROGRESS_INDEX], 0.0, 1.0)
	if start_hour < 0.0:
		return 1.0
	return clampf((get_raw_elapsed_hours() - start_hour) / WEATHER_TRANSITION_HOURS, 0.0, 1.0)


func get_weather_blend() -> float:
	return smoothstep(0.0, 1.0, _get_weather_linear_progress())


func get_weather_weights() -> PackedFloat32Array:
	var mix_amount := get_weather_blend()
	if mix_amount >= 1.0:
		return _single_weather_weights(current_weather)
	var weights := PackedFloat32Array()
	weights.resize(WEATHER_KIND_COUNT)
	for i in range(WEATHER_KIND_COUNT):
		weights[i] = weather_transition_state[i] * (1.0 - mix_amount)
	weights[current_weather] += mix_amount
	return weights


func get_weather_blend_state() -> Vector3:
	# Compact diagnostic view; use get_weather_weights() for full visual/survival blending.
	var dominant := 0
	for i in range(1, WEATHER_KIND_COUNT):
		if weather_transition_state[i] > weather_transition_state[dominant]:
			dominant = i
	return Vector3(dominant, current_weather, get_weather_blend())


func get_weather_weight(w: int) -> float:
	if w < 0 or w >= WEATHER_KIND_COUNT:
		return 0.0
	var blend := get_weather_blend()
	return weather_transition_state[w] * (1.0 - blend) + (blend if w == current_weather else 0.0)


func get_weather_name(w: int = -1) -> String:
	if w >= 0:
		return WEATHER_NAMES[clampi(w, WeatherType.CLEAR, WeatherType.FOGGY)]
	if get_weather_blend() < 1.0:
		var state := get_weather_blend_state()
		if int(state.x) != current_weather:
			return "%s → %s" % [WEATHER_NAMES[int(state.x)], WEATHER_NAMES[current_weather]]
		return "Transition → %s" % WEATHER_NAMES[current_weather]
	return WEATHER_NAMES[current_weather]


func get_weather_heat_strength() -> float:
	return 0.85 * get_weather_weight(WeatherType.HOT)

func get_lightning_strike_interval_triggered(force_strike: bool = false) -> Dictionary:
	# Evaluates outdoor lightning exposure & strike roll (exposed for verification).
	var players := get_tree().get_nodes_in_group("players")
	var best_result := {"hit": false, "player": null, "chance": 0.0}
	for p in players:
		if not is_instance_valid(p):
			continue
		if bool(p.get("is_dead")) or bool(p.get("immortal")) or bool(p.get("debug_fly")):
			continue
		if p.has_method("is_in_cabin") and bool(p.call("is_in_cabin")):
			continue
		var chance: float = float(p.call("get_lightning_strike_chance")) if p.has_method("get_lightning_strike_chance") else 0.04
		var roll := 0.0 if force_strike else _weather_rng.randf()
		if roll < chance:
			best_result = {"hit": true, "player": p, "chance": chance}
			break
		elif chance > float(best_result["chance"]):
			best_result = {"hit": false, "player": p, "chance": chance}
	return best_result


func get_raw_elapsed_hours() -> float:
	return maxf(0.0, mission_progress) * HOURS_PER_CYCLE


func get_remaining_hours() -> float:
	if without_timer:
		return -1.0
	return maxf(0.0, HOURS_PER_CYCLE - get_raw_elapsed_hours())


func get_formatted_remaining_time() -> String:
	if without_timer:
		return "Unlimited"
	var rem_h := get_remaining_hours()
	if rem_h <= 0.0001:
		return "00:00"
	var rem_mins := maxi(1, int(ceil(rem_h * 60.0)))
	return "%02d:%02d" % [rem_mins / 60, rem_mins % 60]


func get_time_hours() -> float:
	return fposmod(start_time_hours + get_raw_elapsed_hours(), 24.0)


func get_formatted_time() -> String:
	var total_minutes := int(floor(get_time_hours() * 60.0 + 0.0001)) % 1440
	var hh := total_minutes / 60
	var mm := total_minutes % 60
	return "%02d:%02d" % [hh, mm]


func get_phase_label() -> String:
	var h := get_time_hours()
	if h < 5.0:
		return "Midnight"
	elif h < 7.5:
		return "Dawn"
	elif h < 11.0:
		return "Morning"
	elif h < 15.0:
		return "Noon"
	elif h < 17.5:
		return "Afternoon"
	elif h < 19.0:
		return "Dusk"
	return "Night"


func set_pending_staged_seed(seed_value: int) -> void:
	_pending_staged_seed = seed_value if seed_value > 0 else 104729


func apply_world_seed(seed_value: int, flat_override: int = -1) -> void:
	apply_world_seed_stage(0, seed_value, flat_override)
	apply_world_seed_stage(1, seed_value, flat_override)
	apply_world_seed_stage(2, seed_value, flat_override)


func apply_world_seed_stage(stage: int, seed_value: int, flat_override: int = -1) -> void:
	if stage == 0:
		var resolved_seed := seed_value if seed_value > 0 else 104729
		if flat_override >= 0:
			var target_flat := (flat_override == 1)
			_generated_flat_world = target_flat
			flat_world = target_flat
		else:
			_generated_flat_world = flat_world
		world_seed = resolved_seed
		_generated_seed = resolved_seed
		_staged_seed = resolved_seed
		_pending_staged_seed = -1
		_stalker_elapsed_seconds = 0.0
		_stalker_wave_index = 0
		_sandworm_wave_index = 0
		_stalker_night_spawned = false
		_stalker_spawn_rng.seed = abs(hash("%d:stalker_waves" % resolved_seed))

		_staged_rng = RandomNumberGenerator.new()
		_staged_rng.seed = resolved_seed
		var lush_roll := _staged_rng.randf()
		spawn_lushness = 0 if lush_roll < 0.28 else (1 if lush_roll < 0.62 else 2)
		_configure_noises(resolved_seed)
		_plan_oasis(_staged_rng)
		_plan_outposts(_staged_rng)
		_plan_ponds(_staged_rng)
		_plan_quicksands(_staged_rng)
		_plan_bts_sites(resolved_seed)
	elif stage == 1:
		_rebuild_terrain_mesh()
		_rebuild_ponds()
		_rebuild_quicksands()
		_rebuild_clouds(_staged_rng)
		_place_bts_sites()
		_place_outpost_and_actors(_staged_rng)
		_plan_loot_boxes(_staged_seed)
	elif stage == 2:
		_place_flora_and_rocks(_staged_rng)
		_rebuild_procedural_props(_staged_rng)
		_rebuild_grass_field(_staged_rng)
		_rebuild_forest_undergrowth_multimesh(_staged_rng)
		_rebuild_fireflies(_staged_rng)
		_spawn_corong_pendar(_staged_seed)
		_roll_all_survivor_loot(_staged_seed)
		_refresh_bio_lights()
		_apply_atmosphere(mission_progress)


func _roll_all_survivor_loot(seed_value: int) -> void:
	var targets: Array[Node] = []
	var out_surv := get_node_or_null("ResearchOutpost/SurvivorOutpost")
	if out_surv != null:
		targets.append(out_surv)
	if _procedural_outposts != null:
		for child in _procedural_outposts.get_children():
			var extra_surv := child.get_node_or_null("SurvivorOutpost")
			if extra_surv != null:
				targets.append(extra_surv)
	if survivor2 != null:
		targets.append(survivor2)
	if survivor_lying1 != null:
		targets.append(survivor_lying1)
	if _procedural_props != null:
		for child in _procedural_props.get_children():
			if str(child.name).begins_with("ProcSurvivorLying"):
				targets.append(child)
	for t in targets:
		if t.has_method("roll_loot"):
			t.roll_loot(seed_value)


func sample_height(x: float, z: float) -> float:
	var h := _raw_noise_height(x, z)

	# Carve natural alien pond basins with a 360-degree raised earthen shore collar
	for p in ponds:
		h = _sample_pond_sculpt(x, z, h, p)

	# Carve subtle shallow sunken bowls for darker quicksand mud traps
	for q in quicksands:
		h = _sample_quicksand_sculpt(x, z, h, q)

	# Flatten landing pad for DropshipSAR (deck level y = 0.0)
	h = _sample_pad_flatten(x, z, h, DROPSHIP_POS, 0.0, DROPSHIP_FLAT_INNER, DROPSHIP_FLAT_OUTER)

	# Flatten landing pads for all ResearchOutposts so doorways sit flush
	for op in outposts:
		h = _sample_pad_flatten(x, z, h, op["pos"], float(op["y"]), OUTPOST_FLAT_INNER, OUTPOST_FLAT_OUTER)
	for site in bts_sites:
		h = _sample_pad_flatten(x, z, h, site["pos"], float(site["y"]), BTS_PAD_INNER, BTS_PAD_OUTER)

	return h


func sample_mesh_height(x: float, z: float) -> float:
	if _terrain_heights.is_empty() or _terrain_grid_cols <= 0 or _terrain_grid_rows <= 0:
		return sample_height(x, z)
	var gx: float = (x - TERRAIN_MIN_X) / TERRAIN_STEP
	var gz: float = (z - TERRAIN_MIN_Z) / TERRAIN_STEP
	if gx < 0.0 or gz < 0.0 or gx >= float(_terrain_grid_cols) or gz >= float(_terrain_grid_rows):
		return sample_height(x, z)
	var ix: int = clampi(int(floor(gx)), 0, _terrain_grid_cols - 1)
	var iz: int = clampi(int(floor(gz)), 0, _terrain_grid_rows - 1)
	var fx: float = gx - float(ix)
	var fz: float = gz - float(iz)
	var stride: int = _terrain_grid_cols + 1
	var row0: int = iz * stride
	var row1: int = (iz + 1) * stride
	var h00: float = _terrain_heights[row0 + ix]
	var h10: float = _terrain_heights[row0 + ix + 1]
	var h01: float = _terrain_heights[row1 + ix]
	var h11: float = _terrain_heights[row1 + ix + 1]
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func _sample_grounded_y(pos2: Vector2, footprint_r: float, embed_depth: float) -> float:
	var min_y: float = sample_mesh_height(pos2.x, pos2.y)
	if footprint_r > 0.05:
		var d: float = footprint_r * 0.7071
		for off: Vector2 in [
			Vector2(footprint_r, 0.0), Vector2(-footprint_r, 0.0),
			Vector2(0.0, footprint_r), Vector2(0.0, -footprint_r),
			Vector2(d, d), Vector2(-d, d), Vector2(d, -d), Vector2(-d, -d),
		]:
			min_y = minf(min_y, sample_mesh_height(pos2.x + off.x, pos2.y + off.y))
	return min_y - embed_depth


func _sample_pond_sculpt(x: float, z: float, h: float, p: Dictionary) -> float:
	var center: Vector2 = p["pos"]
	var rad: float = float(p["radius"])
	var outer_r := rad * 1.90
	var raw_dist := Vector2(x, z).distance_to(center)
	if raw_dist >= outer_r:
		return h
	var warp := _noise_detail.get_noise_2d(x * 1.35 + float(p["warp_off"]), z * 1.35) * 0.10
	var eff_r := maxf(0.5, rad * (1.0 + warp))
	var norm_d := raw_dist / eff_r
	var water_y: float = float(p["water_y"])
	var floor_y: float = water_y - float(p["depth"])
	var shore_lip_y: float = water_y + 0.06
	var rim_min_y: float = water_y + 0.56
	if norm_d < 0.84:
		var t := clampf(norm_d / 0.84, 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		return lerpf(floor_y, shore_lip_y, pow(s, 1.15))
	elif norm_d < 1.24:
		var t := clampf((norm_d - 0.84) / (1.24 - 0.84), 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		var collar_y := maxf(h, rim_min_y)
		return lerpf(shore_lip_y, collar_y, s)
	elif norm_d < 1.72:
		var t := clampf((norm_d - 1.24) / (1.72 - 1.24), 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		var collar_y := maxf(h, rim_min_y)
		return lerpf(collar_y, h, s)
	return h


func _sample_pad_flatten(
	x: float,
	z: float,
	h: float,
	center: Vector2,
	target_y: float,
	inner_r: float,
	outer_r: float
) -> float:
	var dist := Vector2(x - center.x, z - center.y).length()
	if dist >= outer_r:
		return h
	var t := clampf((dist - inner_r) / maxf(0.1, outer_r - inner_r), 0.0, 1.0)
	var smooth := t * t * (3.0 - 2.0 * t)
	return lerpf(target_y, h, smooth)


func _sample_quicksand_sculpt(x: float, z: float, h: float, q: Dictionary) -> float:
	var center: Vector2 = q["pos"]
	var rad: float = float(q["radius"])
	var outer_r := rad * 1.48
	var raw_dist := Vector2(x, z).distance_to(center)
	if raw_dist >= outer_r:
		return h
	var warp := _noise_detail.get_noise_2d(x * 1.55 + float(q["warp_off"]), z * 1.55) * 0.14
	var eff_r := maxf(1.2, rad * (1.0 + warp))
	var norm_d := raw_dist / eff_r
	if norm_d >= 1.32:
		return h
	var base_y := float(q["base_y"])
	if norm_d < 0.85:
		var t := clampf(norm_d / 0.85, 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		return lerpf(base_y - 0.30, base_y - 0.05, s)
	var t_rim := clampf((norm_d - 0.85) / (1.32 - 0.85), 0.0, 1.0)
	var s_rim := t_rim * t_rim * (3.0 - 2.0 * t_rim)
	return lerpf(base_y - 0.05, h, s_rim)


func is_point_in_quicksand(x: float, z: float, margin: float = 0.5) -> bool:
	for q in quicksands:
		var center: Vector2 = q["pos"]
		if Vector2(x, z).distance_to(center) <= float(q["radius"]) + margin:
			return true
	return false


func get_quicksand_info() -> Array[Dictionary]:
	return quicksands.duplicate(true)


func get_cloud_count() -> int:
	var vis := 0
	for item in _cloud_items:
		var mi := item["node"] as MeshInstance3D
		if mi != null and is_instance_valid(mi) and mi.visible:
			vis += 1
	return vis


func get_giant_tree_variant_counts() -> Array[int]:
	return _giant_tree_variant_counts.duplicate()


func get_pond_info() -> Array[Dictionary]:
	return ponds.duplicate(true)


func get_outpost_info() -> Array[Dictionary]:
	return outposts.duplicate(true)


func get_bts_site_info() -> Array[Dictionary]:
	return bts_sites.duplicate(true)


func get_loot_box_info() -> Array[Dictionary]:
	return loot_boxes.duplicate(true)


func is_point_in_pond(x: float, z: float, margin: float = 0.5) -> bool:
	for p in ponds:
		var center: Vector2 = p["pos"]
		if Vector2(x, z).distance_to(center) <= float(p["radius"]) + margin:
			return true
	return false


func _is_near_any_outpost(pos: Vector2, min_dist: float) -> bool:
	for op in outposts:
		if pos.distance_to(op["pos"]) < min_dist:
			return true
	return false


func _is_near_any_structure(pos: Vector2, min_dist: float) -> bool:
	if _is_near_any_outpost(pos, min_dist):
		return true
	for site in bts_sites:
		if pos.distance_to(site["pos"]) < maxf(min_dist, BTS_PROP_CLEAR):
			return true
	return false


func _build_ground_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.92, 0.85, 0.88, 1.0)
	mat.albedo_texture = SOIL_ALBEDO_TEX
	mat.roughness_texture = SOIL_ROUGH_TEX
	mat.normal_enabled = true
	mat.normal_texture = SOIL_NORMAL_TEX
	mat.uv1_scale = Vector3.ONE
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat


func _disable_static_ground() -> void:
	static_ground.visible = false
	var stack: Array[Node] = [static_ground]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CollisionObject3D:
			(n as CollisionObject3D).collision_layer = 0
			(n as CollisionObject3D).collision_mask = 0
		for child in n.get_children():
			stack.append(child)


func _configure_noises(seed_value: int) -> void:
	_noise_main.seed = seed_value
	_noise_main.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_main.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_main.fractal_octaves = 4
	_noise_main.frequency = 0.0085

	_noise_detail.seed = seed_value + 7919
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.fractal_octaves = 2
	_noise_detail.frequency = 0.045

	_noise_biome.seed = seed_value + 31337
	_noise_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_biome.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_biome.fractal_octaves = 2
	_noise_biome.frequency = 0.0022

	_noise_ridge.seed = seed_value + 51407
	_noise_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise_ridge.fractal_octaves = 3
	_noise_ridge.frequency = 0.0026


func get_spawn_lushness_label() -> String:
	match spawn_lushness:
		0:
			return "Arid"
		2:
			return "Lush"
		_:
			return "Moderate"


func _sample_biome_value(x: float, z: float) -> float:
	var b := _noise_biome.get_noise_2d(x, z)
	var warp := _noise_detail.get_noise_2d(x * 0.28, z * 0.28) * 0.055
	var raw_v := b + warp
	var d_spawn := Vector2(x - DROPSHIP_POS.x, z - DROPSHIP_POS.y).length()
	if d_spawn < 115.0:
		var spawn_t := 1.0 - smoothstep(28.0, 115.0, d_spawn)
		var target_v := 0.22 if spawn_lushness == 0 else (-0.26 if spawn_lushness == 2 else 0.0)
		raw_v = lerpf(raw_v, target_v, spawn_t * 0.88)
	return raw_v


func get_oasis_info() -> Dictionary:
	return {
		"pos": _oasis_pos,
		"lake_radius": _oasis_lake_radius,
		"biome_radius": OASIS_BIOME_RADIUS,
		"outpost_pos": _oasis_outpost_pos,
	}


func get_biome_at(x: float, z: float) -> int:
	var oasis_d := Vector2(x, z).distance_to(_oasis_pos)
	var oasis_warp := _noise_detail.get_noise_2d(x * 0.16, z * 0.16) * 11.0
	if oasis_d < OASIS_BIOME_RADIUS + oasis_warp:
		return BiomeType.OASIS
	var v := _sample_biome_value(x, z)
	if v < -0.09:
		return BiomeType.FOREST
	elif v <= 0.09:
		return BiomeType.SAVANNA
	return BiomeType.PLAINS


func get_biome_name(biome_id: int) -> String:
	match biome_id:
		BiomeType.OASIS:
			return "Oasis"
		BiomeType.FOREST:
			return "Forest"
		BiomeType.SAVANNA:
			return "Savanna"
		_:
			return "Plains"


func _sample_biome_weights(x: float, z: float) -> Vector3:
	# Returns Vector3(plains_w, savanna_w, forest_w) summing cleanly to 1.0
	var v := _sample_biome_value(x, z)
	var forest_w := 1.0 - smoothstep(-0.14, -0.04, v)
	var plains_w := smoothstep(0.04, 0.14, v)
	var savanna_w := maxf(0.0, 1.0 - forest_w - plains_w)
	return Vector3(plains_w, savanna_w, forest_w)


func get_perimeter_radial_dist(world_pos: Vector3) -> float:
	return Vector2(world_pos.x - DROPSHIP_POS.x, world_pos.z - DROPSHIP_POS.y).length()


func get_toxic_zone_info(world_pos: Vector3) -> Dictionary:
	var dist := get_perimeter_radial_dist(world_pos)
	if dist <= VALLEY_PLAYABLE_RADIUS:
		return {
			"dist": dist,
			"zone": "safe",
			"intensity": 0.0,
			"fatal_depth": 0.0,
			"dps": 0.0,
			"nausea_level": 0.0,
		}
	if dist <= TOXIC_WARNING_OUTER_RADIUS:
		var t := clampf((dist - VALLEY_PLAYABLE_RADIUS) / maxf(1.0, TOXIC_WARNING_OUTER_RADIUS - VALLEY_PLAYABLE_RADIUS), 0.0, 1.0)
		return {
			"dist": dist,
			"zone": "warning",
			"intensity": t,
			"fatal_depth": 0.0,
			"dps": lerpf(6.0, 10.0, t),
			"nausea_level": lerpf(0.45, 0.78, t),
		}
	var fatal_depth := clampf((dist - TOXIC_WARNING_OUTER_RADIUS) / maxf(1.0, TOXIC_FATAL_OUTER_RADIUS - TOXIC_WARNING_OUTER_RADIUS), 0.0, 1.0)
	return {
		"dist": dist,
		"zone": "fatal",
		"intensity": 1.0,
		"fatal_depth": fatal_depth,
		"dps": lerpf(20.0, 60.0, fatal_depth),
		"nausea_level": 1.0,
	}


func _raw_noise_height(x: float, z: float) -> float:
	var main_amp := 1.15 if flat_world else 6.4
	var detail_amp := 0.24 if flat_world else 0.78
	var ridge_amp := 1.8 if flat_world else 34.0
	var toxic_slope := 0.025 if flat_world else 0.06
	var base_bias := -0.08 if flat_world else -0.18
	var n1 := _noise_main.get_noise_2d(x, z) * main_amp
	var n2 := _noise_detail.get_noise_2d(x, z) * detail_amp
	var bw := _sample_biome_weights(x, z)
	var relief_scale := bw.x * 0.68 + bw.y * 0.90 + bw.z * 1.15
	# Internal mountain ridges & highland passes (flattened into gentle swells in Flat World mode)
	var radial := Vector2(x - DROPSHIP_POS.x, z - DROPSHIP_POS.y).length()
	var calm_center := clampf((radial - 22.0) / 55.0, 0.18, 1.0)
	var oasis_d := Vector2(x, z).distance_to(_oasis_pos)
	var oasis_calm := clampf((oasis_d - 42.0) / 55.0, 0.22, 1.0)
	var ridge_calm := clampf((radial - 58.0) / 85.0, 0.0, 1.0) * clampf((oasis_d - 52.0) / 55.0, 0.0, 1.0)
	var ridge_raw := _noise_ridge.get_noise_2d(x, z)
	var mountain := pow(clampf((ridge_raw - 0.18) / 0.82, 0.0, 1.0), 1.75) * ridge_amp * ridge_calm
	# Passable toxic wasteland slope (1000-1240m) followed by steep safety cliff wall (>1240m)
	var toxic_swell := clampf(radial - VALLEY_PLAYABLE_RADIUS, 0.0, MESH_SAFETY_RADIUS - VALLEY_PLAYABLE_RADIUS) * toxic_slope
	var edge_cliff := maxf(0.0, radial - MESH_SAFETY_RADIUS) * 1.35
	return (n1 + n2) * calm_center * oasis_calm * relief_scale + mountain + toxic_swell + edge_cliff + base_bias


func _plan_oasis(rng: RandomNumberGenerator) -> void:
	_oasis_lake_radius = rng.randf_range(26.0, 34.0)
	var best_pos := DROPSHIP_POS + Vector2(310.0, -250.0)
	var best_h := 9999.0
	for _attempt in range(44):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(210.0, 560.0)
		var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
		# Evaluate un-flattened valley floor height directly via main noise + ridge so oasis nests between mountains
		var h_est := _noise_main.get_noise_2d(cand.x, cand.y) * 5.0 + pow(clampf((_noise_ridge.get_noise_2d(cand.x, cand.y) - 0.18) / 0.82, 0.0, 1.0), 1.75) * 24.0
		if h_est < best_h:
			best_h = h_est
			best_pos = cand
		if h_est <= 2.2:
			best_pos = cand
			break
	_oasis_pos = best_pos


func _plan_outposts(rng: RandomNumberGenerator) -> void:
	outposts.clear()
	var target_count := rng.randi_range(13, 15)
	var base_ang := rng.randf_range(0.0, TAU)

	# 1. Place primary Black Box ResearchOutpost in outer expedition ring well clear of Oasis
	for attempt in range(56):
		var ang := base_ang + rng.randf_range(-0.45, 0.45)
		var rad := rng.randf_range(440.0, 815.0)
		var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * rad
		if cand.distance_to(_oasis_pos) < MIN_OUTPOST_SEPARATION + _oasis_lake_radius + 40.0:
			continue
		var raw_h := _raw_noise_height(cand.x, cand.y)
		if attempt < 42 and raw_h > 7.5:
			continue
		var oy := clampf(raw_h, -5.0, 12.0)
		var yaw := atan2(DROPSHIP_POS.x - cand.x, DROPSHIP_POS.y - cand.y) + rng.randf_range(-0.75, 0.75)
		outposts.append({"pos": cand, "y": oy, "yaw": yaw, "is_oasis": false})
		break

	if outposts.is_empty():
		var away := (DROPSHIP_POS - _oasis_pos).normalized()
		if away.length_squared() < 0.1:
			away = Vector2(0.0, -1.0)
		var fb := DROPSHIP_POS + away * 540.0
		outposts.append({
			"pos": fb,
			"y": clampf(_raw_noise_height(fb.x, fb.y), -5.0, 12.0),
			"yaw": atan2(DROPSHIP_POS.x - fb.x, DROPSHIP_POS.y - fb.y),
			"is_oasis": false,
		})

	# 2. Place guaranteed Oasis Outpost right on the lush shore beside the Oasis lake
	var oasis_placed := false
	for _attempt in range(48):
		var o_ang := rng.randf_range(0.0, TAU)
		var o_dist := _oasis_lake_radius + rng.randf_range(21.0, 32.0)
		var ocand := _oasis_pos + Vector2(cos(o_ang), sin(o_ang)) * o_dist
		if ocand.distance_to(DROPSHIP_POS) < MIN_OUTPOST_DROPSHIP_DIST:
			continue
		if _is_near_any_outpost(ocand, MIN_OUTPOST_SEPARATION):
			continue
		var o_h := clampf(_raw_noise_height(ocand.x, ocand.y), -4.5, 9.0)
		var o_yaw := atan2(_oasis_pos.x - ocand.x, _oasis_pos.y - ocand.y) + rng.randf_range(-0.45, 0.45)
		outposts.append({"pos": ocand, "y": o_h, "yaw": o_yaw, "is_oasis": true})
		_oasis_outpost_pos = ocand
		oasis_placed = true
		break

	if not oasis_placed:
		var dir_out := (_oasis_pos - DROPSHIP_POS).normalized()
		var ocand := _oasis_pos + dir_out * (_oasis_lake_radius + 26.0)
		outposts.append({
			"pos": ocand,
			"y": clampf(_raw_noise_height(ocand.x, ocand.y), -4.5, 9.0),
			"yaw": atan2(_oasis_pos.x - ocand.x, _oasis_pos.y - ocand.y),
			"is_oasis": true,
		})
		_oasis_outpost_pos = ocand

	# 3. High-Altitude Mountain Lookout Outposts (5-6 Firewatch towers on elevated ridges with telescopes)
	var lookout_target := rng.randi_range(5, 6)
	for lk in range(lookout_target):
		var best_cand := Vector2.ZERO
		var best_h := -9999.0
		var lk_sector := base_ang + (float(lk) + rng.randf_range(0.15, 0.85)) * (TAU / float(lookout_target))
		for _attempt in range(110):
			var ang := lk_sector + rng.randf_range(-0.65, 0.65)
			var rad := rng.randf_range(210.0, 835.0)
			var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * rad
			if cand.distance_to(DROPSHIP_POS) < MIN_OUTPOST_DROPSHIP_DIST:
				continue
			if cand.distance_to(_oasis_pos) < _oasis_lake_radius + 95.0:
				continue
			if _is_near_any_outpost(cand, MIN_OUTPOST_SEPARATION):
				continue
			var raw_h := _raw_noise_height(cand.x, cand.y)
			if raw_h > best_h:
				best_h = raw_h
				best_cand = cand
			if raw_h >= 12.5:
				break
		if best_h > -999.0:
			var ly := clampf(best_h, 5.0, 34.0)
			var l_yaw := atan2(DROPSHIP_POS.x - best_cand.x, DROPSHIP_POS.y - best_cand.y) + rng.randf_range(-0.6, 0.6)
			outposts.append({"pos": best_cand, "y": ly, "yaw": l_yaw, "is_oasis": false, "is_lookout": true})

	# 4. Remaining Valley Research Outposts distributed across 360 degrees
	var remaining := maxi(0, target_count - outposts.size())
	var mid_ang := base_ang + rng.randf_range(0.3, 1.1)
	for j in range(remaining):
		var placed := false
		for attempt in range(72):
			var sector_ang := mid_ang + float(j) * (TAU / float(maxi(1, remaining)))
			var ang := sector_ang + rng.randf_range(-0.55, 0.55) if attempt < 48 else rng.randf_range(0.0, TAU)
			var rad := rng.randf_range(160.0, 790.0)
			var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * rad
			if cand.distance_to(DROPSHIP_POS) < MIN_OUTPOST_DROPSHIP_DIST:
				continue
			if cand.distance_to(_oasis_pos) < _oasis_lake_radius + 95.0:
				continue
			if _is_near_any_outpost(cand, MIN_OUTPOST_SEPARATION):
				continue
			var raw_h := _raw_noise_height(cand.x, cand.y)
			if attempt < 48 and raw_h > 8.5:
				continue
			var oy := clampf(raw_h, -5.0, 14.0)
			var yaw := atan2(DROPSHIP_POS.x - cand.x, DROPSHIP_POS.y - cand.y) + rng.randf_range(-0.75, 0.75)
			outposts.append({"pos": cand, "y": oy, "yaw": yaw, "is_oasis": false, "is_lookout": false})
			placed = true
			break
		if not placed:
			# Relaxed spacing pass if valley sectors were dense
			for _fallback in range(40):
				var fcand := DROPSHIP_POS + Vector2(cos(rng.randf_range(0.0, TAU)), sin(rng.randf_range(0.0, TAU))) * rng.randf_range(180.0, 810.0)
				if fcand.distance_to(DROPSHIP_POS) < MIN_OUTPOST_DROPSHIP_DIST or fcand.distance_to(_oasis_pos) < _oasis_lake_radius + 90.0:
					continue
				if _is_near_any_outpost(fcand, 125.0):
					continue
				var f_h := clampf(_raw_noise_height(fcand.x, fcand.y), -5.0, 16.0)
				outposts.append({"pos": fcand, "y": f_h, "yaw": rng.randf_range(0.0, TAU), "is_oasis": false, "is_lookout": false})
				break

	var primary: Dictionary = outposts[0]
	_outpost_pos = primary["pos"]
	_outpost_y = float(primary["y"])
	_outpost_yaw = float(primary["yaw"])
	outpost_origin = Vector3(_outpost_pos.x, _outpost_y - 0.03, _outpost_pos.y)


func _plan_ponds(rng: RandomNumberGenerator) -> void:
	ponds.clear()

	# 1. Central Oasis Small Lake (large water basin with smooth raised rim & Oasis Outpost nearby)
	var min_lake_rim := _raw_noise_height(_oasis_pos.x, _oasis_pos.y)
	for k in range(16):
		var l_ang := (float(k) / 16.0) * TAU
		var sx := _oasis_pos.x + cos(l_ang) * (_oasis_lake_radius * 1.12)
		var sz := _oasis_pos.y + sin(l_ang) * (_oasis_lake_radius * 1.12)
		min_lake_rim = minf(min_lake_rim, _raw_noise_height(sx, sz))
	ponds.append({
		"pos": _oasis_pos,
		"radius": _oasis_lake_radius,
		"depth": rng.randf_range(2.25, 2.95),
		"water_y": min_lake_rim - 0.30,
		"warp_off": rng.randf_range(0.0, 200.0),
		"is_oasis": true,
	})

	# 2. Additional Valley Ponds scattered across 2km (including 1 visible near-spawn pond on non-arid/lucky seeds)
	var target_count := rng.randi_range(8, 10)
	for i_p in range(target_count):
		for attempt in range(64):
			var ang := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(44.0, 82.0) if (i_p == 0 and spawn_lushness >= 1) else rng.randf_range(95.0, 820.0)
			var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
			var px := cand.x
			var pz := cand.y
			var rad := rng.randf_range(9.5, 15.8)
			if cand.distance_to(DROPSHIP_POS) < rad + 22.0:
				continue
			if _is_near_any_outpost(cand, rad + 20.0):
				continue
			var overlaps := false
			for existing in ponds:
				if cand.distance_to(existing["pos"]) < rad + float(existing["radius"]) + 34.0:
					overlaps = true
					break
			if overlaps:
				continue
			var min_rim := _raw_noise_height(px, pz)
			var max_rim := min_rim
			for k in range(12):
				var r_ang := (float(k) / 12.0) * TAU
				var sx := px + cos(r_ang) * (rad * 1.15)
				var sz := pz + sin(r_ang) * (rad * 1.15)
				var rh := _raw_noise_height(sx, sz)
				min_rim = minf(min_rim, rh)
				max_rim = maxf(max_rim, rh)
			if attempt < 48 and max_rim > 5.8:
				continue
			ponds.append({
				"pos": cand,
				"radius": rad,
				"depth": rng.randf_range(1.45, 2.05),
				"water_y": min_rim - 0.28,
				"warp_off": rng.randf_range(0.0, 200.0),
				"is_oasis": false,
			})
			break


func _plan_quicksands(rng: RandomNumberGenerator) -> void:
	quicksands.clear()
	var target_count := rng.randi_range(15, 20)
	for _i in range(target_count):
		for attempt in range(88):
			var ang := rng.randf_range(0.0, TAU)
			var dist := rng.randf_range(38.0, 825.0)
			var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
			var qx := cand.x
			var qz := cand.y
			var rad := rng.randf_range(9.5, 16.5)
			if cand.distance_to(DROPSHIP_POS) < rad + 26.0:
				continue
			if _is_near_any_outpost(cand, rad + 22.0):
				continue
			if is_point_in_pond(qx, qz, rad + 6.5):
				continue
			var overlap_q := false
			for ex in quicksands:
				if cand.distance_to(ex["pos"]) < rad + float(ex["radius"]) + 14.0:
					overlap_q = true
					break
			if overlap_q:
				continue
			var h_c := _raw_noise_height(qx, qz)
			if h_c > 8.5:
				continue
			var min_h := h_c
			var max_h := h_c
			for k in range(8):
				var r_ang := (float(k) / 8.0) * TAU
				var rh := _raw_noise_height(qx + cos(r_ang) * rad, qz + sin(r_ang) * rad)
				min_h = minf(min_h, rh)
				max_h = maxf(max_h, rh)
			if max_h - min_h > 3.4 and attempt < 68:
				continue
			quicksands.append({
				"pos": cand,
				"radius": rad,
				"base_y": lerpf(min_h, h_c, 0.45),
				"warp_off": rng.randf_range(0.0, 200.0),
			})
			break


func _bts_site_is_clear(pos: Vector2) -> bool:
	var radial := pos.distance_to(DROPSHIP_POS)
	if radial < 88.0 or radial > VALLEY_PLAYABLE_RADIUS - BTS_PAD_OUTER - 30.0:
		return false
	if _is_near_any_outpost(pos, 72.0):
		return false
	# Keep the entire graded pad away from the sculpted water and mud rims.
	for pond in ponds:
		if pos.distance_to(pond["pos"]) < float(pond["radius"]) * 1.9 + BTS_PAD_OUTER + 4.0:
			return false
	for mud in quicksands:
		if pos.distance_to(mud["pos"]) < float(mud["radius"]) * 1.32 + BTS_PAD_OUTER + 4.0:
			return false
	for site in bts_sites:
		if pos.distance_to(site["pos"]) < BTS_MIN_SEPARATION:
			return false
	return true


func _plan_bts_sites(seed_value: int) -> void:
	bts_sites.clear()
	# Independent RNG so research outposts, ponds and quicksand retain their original seeds.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x425453
	var base_angle := rng.randf_range(0.0, TAU)
	for i in range(BTS_SITE_COUNT):
		var best := {}
		var best_score := INF
		for attempt in range(220):
			# One close landmark, the other relays at distributed expedition ranges.
			var ang := base_angle + float(i) * TAU / float(BTS_SITE_COUNT) + rng.randf_range(-0.85, 0.85)
			var radial := rng.randf_range(96.0, 151.0) if i == 0 else rng.randf_range(340.0, 790.0)
			if attempt >= 75:
				ang = rng.randf_range(0.0, TAU)
			if attempt >= 155:
				radial = rng.randf_range(96.0, 230.0) if i == 0 else rng.randf_range(240.0, 850.0)
			var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * radial
			if not _bts_site_is_clear(cand):
				continue
			var height := _raw_noise_height(cand.x, cand.y)
			var low := height
			var high := height
			for k in range(8):
				var bearing := float(k) * TAU / 8.0
				var edge := cand + Vector2(cos(bearing), sin(bearing)) * BTS_PAD_OUTER
				var edge_h := _raw_noise_height(edge.x, edge.y)
				low = minf(low, edge_h)
				high = maxf(high, edge_h)
			# Prefer naturally level ground for a sensible compound and approachable slopes.
			var score := (high - low) * 2.0 + maxf(0.0, height - 10.0) * 0.5
			if get_biome_at(cand.x, cand.y) == BiomeType.FOREST:
				score += 1.5
			if i == 0 and radial > 151.0:
				score += 5.0 + (radial - 151.0) * 0.1
			if score < best_score:
				best_score = score
				best = {"pos": cand, "y": height, "yaw": atan2(DROPSHIP_POS.x - cand.x, DROPSHIP_POS.y - cand.y)}
			if attempt >= 55 and best_score < 1.4:
				break
		if not best.is_empty():
			bts_sites.append(best)


func _plan_loot_boxes(seed_value: int) -> void:
	loot_boxes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x4C4F4F54
	var target_count: int = rng.randi_range(14, 18)
	# Tiered rings across the 925m valley: 3 near spawn, ~8 mid-sector, rest in outer wilds.
	var zones: Array[Vector2] = [
		Vector2(52.0, 175.0),
		Vector2(185.0, 540.0),
		Vector2(550.0, 840.0),
	]
	for idx in range(target_count):
		var z_range: Vector2 = zones[0] if idx < 3 else (zones[1] if idx < 11 else zones[2])
		for attempt in range(96):
			var ang := rng.randf_range(0.0, TAU)
			var dist := lerpf(z_range.x, z_range.y, sqrt(rng.randf()))
			var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
			if cand.distance_to(DROPSHIP_POS) < 48.0:
				continue
			if _is_near_any_structure(cand, 22.0):
				continue
			if is_point_in_pond(cand.x, cand.y, 3.8) or is_point_in_quicksand(cand.x, cand.y, 3.8):
				continue
			var too_close := false
			for lb in loot_boxes:
				if cand.distance_to(lb["pos"]) < 85.0:
					too_close = true
					break
			if too_close:
				continue
			for av in _survivor_avoid_points:
				if cand.distance_to(av) < 10.0:
					too_close = true
					break
			if too_close:
				continue
			var hc := sample_height(cand.x, cand.y)
			var h_min := hc
			var h_max := hc
			for k in range(4):
				var b_ang := float(k) * (TAU / 4.0)
				var eh := sample_height(cand.x + cos(b_ang) * 1.5, cand.y + sin(b_ang) * 1.5)
				h_min = minf(h_min, eh)
				h_max = maxf(h_max, eh)
			if h_max - h_min > 1.25 and attempt < 72:
				continue
			var yaw := rng.randf_range(0.0, TAU)
			loot_boxes.append({
				"pos": cand,
				"y": hc,
				"yaw": yaw,
				"seed": seed_value ^ ((idx + 1) * 7919),
			})
			_survivor_avoid_points.append(cand)
			break


func _place_bts_sites() -> void:
	if is_instance_valid(_procedural_bts):
		remove_child(_procedural_bts)
		_procedural_bts.queue_free()
	_procedural_bts = Node3D.new()
	_procedural_bts.name = "ProceduralBTSSites"
	add_child(_procedural_bts)
	for i in range(bts_sites.size()):
		var site: Dictionary = bts_sites[i]
		var pos: Vector2 = site["pos"]
		var relay := BTS_RELAY_SCENE.instantiate() as Node3D
		relay.name = "BTSRelay_%02d" % (i + 1)
		relay.position = Vector3(pos.x, float(site["y"]), pos.y)
		relay.rotation.y = float(site["yaw"])
		_procedural_bts.add_child(relay)
		relay.get_node("Gardu/WiringPanel").configure(world_seed, i + 1)


func _rebuild_terrain_mesh() -> void:
	if _procedural_ground != null:
		remove_child(_procedural_ground)
		_procedural_ground.queue_free()
		_procedural_ground = null

	var root_ground := Node3D.new()
	root_ground.name = "ProceduralGround"
	add_child(root_ground)
	_procedural_ground = root_ground

	var cols := CHUNK_COUNT * CHUNK_CELLS
	var rows := CHUNK_COUNT * CHUNK_CELLS
	var stride := cols + 1
	var total_verts := stride * (rows + 1)

	var heights := PackedFloat32Array()
	heights.resize(total_verts)
	var colors := PackedColorArray()
	colors.resize(total_verts)

	var col_plains := Color(1.00, 0.80, 0.74)
	var col_savanna := Color(1.02, 0.92, 0.70)
	var col_forest := Color(0.56, 0.70, 0.64)
	var col_oasis := Color(0.38, 0.78, 0.66)
	var mountain_rock := Color(0.76, 0.56, 0.48)
	var peak_col := Color(1.06, 0.88, 0.78)
	var wet_mud := Color(0.32, 0.40, 0.44)

	# Pass 1: Fast vectorized raw noise height & smooth biome/mountain albedo tint
	for iz in range(rows + 1):
		var z := TERRAIN_MIN_Z + float(iz) * TERRAIN_STEP
		var row_off := iz * stride
		for ix in range(cols + 1):
			var x := TERRAIN_MIN_X + float(ix) * TERRAIN_STEP
			var h := _raw_noise_height(x, z)
			heights[row_off + ix] = h
			var bw := _sample_biome_weights(x, z)
			var biome_col := col_plains * bw.x + col_savanna * bw.y + col_forest * bw.z
			var oasis_d := Vector2(x, z).distance_to(_oasis_pos)
			if oasis_d < OASIS_BIOME_RADIUS + 18.0:
				var oasis_t := 1.0 - smoothstep(OASIS_BIOME_RADIUS * 0.55, OASIS_BIOME_RADIUS + 16.0, oasis_d)
				biome_col = biome_col.lerp(col_oasis, oasis_t * 0.92)
			var slope_t := clampf((h - 4.5) / 10.0, 0.0, 1.0)
			var peak_t := clampf((h - 14.0) / 14.0, 0.0, 1.0)
			var c := biome_col.lerp(mountain_rock, slope_t * 0.78).lerp(peak_col, peak_t * 0.68)
			var radial_p := Vector2(x - DROPSHIP_POS.x, z - DROPSHIP_POS.y).length()
			if radial_p > VALLEY_PLAYABLE_RADIUS - 12.0:
				var warn_t := smoothstep(VALLEY_PLAYABLE_RADIUS - 12.0, TOXIC_WARNING_OUTER_RADIUS, radial_p)
				var fatal_t := smoothstep(TOXIC_WARNING_OUTER_RADIUS, TOXIC_FATAL_OUTER_RADIUS, radial_p)
				c = c.lerp(Color(0.32, 0.30, 0.12), warn_t * 0.65).lerp(Color(0.14, 0.20, 0.07), fatal_t * 0.78)
			colors[row_off + ix] = c

	# Pass 2: Localize pond carving & shoreline wet-mud staining
	for p in ponds:
		var center: Vector2 = p["pos"]
		var rad: float = float(p["radius"])
		var outer_r := rad * 1.90
		var ix_min := maxi(0, int(floor((center.x - outer_r - TERRAIN_MIN_X) / TERRAIN_STEP)))
		var ix_max := mini(cols, int(ceil((center.x + outer_r - TERRAIN_MIN_X) / TERRAIN_STEP)))
		var iz_min := maxi(0, int(floor((center.y - outer_r - TERRAIN_MIN_Z) / TERRAIN_STEP)))
		var iz_max := mini(rows, int(ceil((center.y + outer_r - TERRAIN_MIN_Z) / TERRAIN_STEP)))
		for iz in range(iz_min, iz_max + 1):
			var z := TERRAIN_MIN_Z + float(iz) * TERRAIN_STEP
			var row_off := iz * stride
			for ix in range(ix_min, ix_max + 1):
				var x := TERRAIN_MIN_X + float(ix) * TERRAIN_STEP
				var idx := row_off + ix
				var carved_h := _sample_pond_sculpt(x, z, heights[idx], p)
				heights[idx] = carved_h
				var d := Vector2(x, z).distance_to(center)
				if d < rad * 1.45:
					var radial_fade := clampf(1.0 - maxf(0.0, d - rad * 0.95) / (rad * 0.50), 0.0, 1.0)
					var wetness := clampf(1.0 - (carved_h - float(p["water_y"])) / 0.65, 0.0, 1.0)
					colors[idx] = colors[idx].lerp(wet_mud, maxf(wetness, radial_fade * 0.45) * 0.94)

	# Pass 2b: Carve shallow basins & noticeably darker silt staining around Quicksand areas
	var quicksand_rim := Color(0.28, 0.18, 0.15)
	var quicksand_core := Color(0.11, 0.072, 0.064)
	for q in quicksands:
		var q_center: Vector2 = q["pos"]
		var q_rad: float = float(q["radius"])
		var q_outer := q_rad * 1.68
		var q_ix_min := maxi(0, int(floor((q_center.x - q_outer - TERRAIN_MIN_X) / TERRAIN_STEP)))
		var q_ix_max := mini(cols, int(ceil((q_center.x + q_outer - TERRAIN_MIN_X) / TERRAIN_STEP)))
		var q_iz_min := maxi(0, int(floor((q_center.y - q_outer - TERRAIN_MIN_Z) / TERRAIN_STEP)))
		var q_iz_max := mini(rows, int(ceil((q_center.y + q_outer - TERRAIN_MIN_Z) / TERRAIN_STEP)))
		for iz in range(q_iz_min, q_iz_max + 1):
			var z := TERRAIN_MIN_Z + float(iz) * TERRAIN_STEP
			var row_off := iz * stride
			for ix in range(q_ix_min, q_ix_max + 1):
				var x := TERRAIN_MIN_X + float(ix) * TERRAIN_STEP
				var idx := row_off + ix
				heights[idx] = _sample_quicksand_sculpt(x, z, heights[idx], q)
				var qd := Vector2(x, z).distance_to(q_center)
				if qd < q_outer:
					var rim_t := 1.0 - smoothstep(q_rad * 0.72, q_outer, qd)
					var core_t := 1.0 - smoothstep(q_rad * 0.18, q_rad * 0.98, qd)
					var stain := quicksand_rim.lerp(quicksand_core, core_t)
					colors[idx] = colors[idx].lerp(stain, clampf(rim_t * 0.96, 0.0, 0.98))

	# Pass 3: Localize landing pad flattening around Dropship + every Outpost
	var pads: Array[Dictionary] = [{"pos": DROPSHIP_POS, "y": 0.0, "inner": DROPSHIP_FLAT_INNER, "outer": DROPSHIP_FLAT_OUTER}]
	for op in outposts:
		pads.append({"pos": op["pos"], "y": float(op["y"]), "inner": OUTPOST_FLAT_INNER, "outer": OUTPOST_FLAT_OUTER})
	for site in bts_sites:
		pads.append({"pos": site["pos"], "y": float(site["y"]), "inner": BTS_PAD_INNER, "outer": BTS_PAD_OUTER})
	for pad in pads:
		var pc: Vector2 = pad["pos"]
		var py: float = float(pad["y"])
		var inner_r: float = float(pad["inner"])
		var outer_r: float = float(pad["outer"])
		var ix_min := maxi(0, int(floor((pc.x - outer_r - TERRAIN_MIN_X) / TERRAIN_STEP)))
		var ix_max := mini(cols, int(ceil((pc.x + outer_r - TERRAIN_MIN_X) / TERRAIN_STEP)))
		var iz_min := maxi(0, int(floor((pc.y - outer_r - TERRAIN_MIN_Z) / TERRAIN_STEP)))
		var iz_max := mini(rows, int(ceil((pc.y + outer_r - TERRAIN_MIN_Z) / TERRAIN_STEP)))
		for iz in range(iz_min, iz_max + 1):
			var z := TERRAIN_MIN_Z + float(iz) * TERRAIN_STEP
			var row_off := iz * stride
			for ix in range(ix_min, ix_max + 1):
				var x := TERRAIN_MIN_X + float(ix) * TERRAIN_STEP
				var idx := row_off + ix
				heights[idx] = _sample_pad_flatten(x, z, heights[idx], pc, py, inner_r, outer_r)

	_terrain_heights = heights
	_terrain_grid_cols = cols
	_terrain_grid_rows = rows

	# Pass 4: Build 8x8 spatial chunks using preallocated PackedArrays + per-chunk ConcavePolygonShape3D
	var quad_count := CHUNK_CELLS * CHUNK_CELLS
	var chunk_vert_count := quad_count * 6
	for cz in range(CHUNK_COUNT):
		var z_start := cz * CHUNK_CELLS
		for cx in range(CHUNK_COUNT):
			var x_start := cx * CHUNK_CELLS
			var verts := PackedVector3Array()
			verts.resize(chunk_vert_count)
			var norms := PackedVector3Array()
			norms.resize(chunk_vert_count)
			var uvs := PackedVector2Array()
			uvs.resize(chunk_vert_count)
			var vcols := PackedColorArray()
			vcols.resize(chunk_vert_count)

			var vi := 0
			for lz in range(CHUNK_CELLS):
				var iz := z_start + lz
				var z0 := TERRAIN_MIN_Z + float(iz) * TERRAIN_STEP
				var z1 := z0 + TERRAIN_STEP
				var row0 := iz * stride
				var row1 := (iz + 1) * stride
				for lx in range(CHUNK_CELLS):
					var ix := x_start + lx
					var x0 := TERRAIN_MIN_X + float(ix) * TERRAIN_STEP
					var x1 := x0 + TERRAIN_STEP

					var i00 := row0 + ix
					var i10 := row0 + ix + 1
					var i01 := row1 + ix
					var i11 := row1 + ix + 1

					var v00 := Vector3(x0, heights[i00], z0)
					var v10 := Vector3(x1, heights[i10], z0)
					var v01 := Vector3(x0, heights[i01], z1)
					var v11 := Vector3(x1, heights[i11], z1)

					var uv00 := Vector2(x0 * 0.14, z0 * 0.14)
					var uv10 := Vector2(x1 * 0.14, z0 * 0.14)
					var uv01 := Vector2(x0 * 0.14, z1 * 0.14)
					var uv11 := Vector2(x1 * 0.14, z1 * 0.14)

					var c00 := colors[i00]
					var c10 := colors[i10]
					var c01 := colors[i01]
					var c11 := colors[i11]

					var n1 := (v01 - v00).cross(v10 - v00).normalized()
					var n2 := (v01 - v10).cross(v11 - v10).normalized()

					verts[vi] = v00; norms[vi] = n1; uvs[vi] = uv00; vcols[vi] = c00; vi += 1
					verts[vi] = v10; norms[vi] = n1; uvs[vi] = uv10; vcols[vi] = c10; vi += 1
					verts[vi] = v01; norms[vi] = n1; uvs[vi] = uv01; vcols[vi] = c01; vi += 1

					verts[vi] = v10; norms[vi] = n2; uvs[vi] = uv10; vcols[vi] = c10; vi += 1
					verts[vi] = v11; norms[vi] = n2; uvs[vi] = uv11; vcols[vi] = c11; vi += 1
					verts[vi] = v01; norms[vi] = n2; uvs[vi] = uv01; vcols[vi] = c01; vi += 1

			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_COLOR] = vcols

			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

			var mi := MeshInstance3D.new()
			mi.name = "TerrainChunk_%d_%d" % [cx, cz]
			mi.mesh = mesh
			mi.visibility_range_end = 1850.0
			if _ground_mat != null:
				mi.material_override = _ground_mat
			root_ground.add_child(mi)

			var body := StaticBody3D.new()
			body.name = "TerrainCol_%d_%d" % [cx, cz]
			body.collision_layer = 1
			body.collision_mask = 0
			var col_shape := CollisionShape3D.new()
			var trimesh := ConcavePolygonShape3D.new()
			trimesh.set_faces(verts)
			col_shape.shape = trimesh
			body.add_child(col_shape)
			root_ground.add_child(body)


func _rebuild_ponds() -> void:
	if _procedural_ponds != null:
		remove_child(_procedural_ponds)
		_procedural_ponds.queue_free()
		_procedural_ponds = null

	var ponds_node := Node3D.new()
	ponds_node.name = "ProceduralPonds"
	add_child(ponds_node)
	_procedural_ponds = ponds_node

	var water_mat := ShaderMaterial.new()
	water_mat.shader = POND_WATER_SHADER

	for i in range(ponds.size()):
		var p: Dictionary = ponds[i]
		var center: Vector2 = p["pos"]
		var rad: float = float(p["radius"])
		var water_y: float = float(p["water_y"])

		var holder := Node3D.new()
		var is_oasis := bool(p.get("is_oasis", false))
		holder.name = "OasisLake" if is_oasis else ("Pond_%d" % (i + 1))
		holder.position = Vector3(center.x, water_y, center.y)
		ponds_node.add_child(holder)

		var water_mesh := _create_pond_disc_mesh(rad * 0.96, 14 if is_oasis else 8, 48 if is_oasis else 32)
		var mi := MeshInstance3D.new()
		mi.name = "WaterSurface"
		mi.mesh = water_mesh
		mi.material_override = water_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

		var bio := OmniLight3D.new()
		bio.name = "PondBioLight"
		bio.position = Vector3(0.0, 0.65, 0.0)
		bio.light_color = Color(0.14, 0.72, 0.76)
		bio.light_energy = 0.45
		bio.omni_range = rad * 1.25
		bio.add_to_group("bio_lights")
		holder.add_child(bio)

		var area := Area3D.new()
		area.name = "PondZone"
		area.collision_layer = 0
		area.collision_mask = 3
		area.set_script(POND_ZONE_SCRIPT)
		var shape_node := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = rad * 0.84
		cyl.height = 2.4
		shape_node.shape = cyl
		shape_node.position = Vector3(0.0, -0.2, 0.0)
		area.add_child(shape_node)
		holder.add_child(area)

		var scoop_area := Area3D.new()
		scoop_area.name = "PondScoopZone"
		scoop_area.collision_layer = 2
		scoop_area.collision_mask = 0
		scoop_area.set_script(POND_SCOOP_SCRIPT)
		var scoop_shape_node := CollisionShape3D.new()
		var scoop_cyl := CylinderShape3D.new()
		scoop_cyl.radius = rad * 0.96
		scoop_cyl.height = 0.36
		scoop_shape_node.shape = scoop_cyl
		scoop_shape_node.position = Vector3(0.0, 0.04, 0.0)
		scoop_area.add_child(scoop_shape_node)
		holder.add_child(scoop_area)


func _create_pond_disc_mesh(radius: float, rings: int, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r in range(rings):
		var nr0 := float(r) / float(rings)
		var nr1 := float(r + 1) / float(rings)
		var r0 := nr0 * radius
		var r1 := nr1 * radius
		for s in range(segments):
			var ns0 := float(s) / float(segments)
			var ns1 := float(s + 1) / float(segments)
			var a0 := ns0 * TAU
			var a1 := ns1 * TAU
			var p00 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
			var p10 := Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
			var p01 := Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
			var p11 := Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)

			if r > 0:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(nr0, ns0))
				st.add_vertex(p00)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(nr1, ns0))
				st.add_vertex(p10)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(nr0, ns1))
				st.add_vertex(p01)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(nr1, ns0))
			st.add_vertex(p10)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(nr1, ns1))
			st.add_vertex(p11)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(nr0, ns1))
			st.add_vertex(p01)

	return st.commit()


func _rebuild_quicksands() -> void:
	if _procedural_quicksands != null:
		remove_child(_procedural_quicksands)
		_procedural_quicksands.queue_free()
		_procedural_quicksands = null

	var qs_node := Node3D.new()
	qs_node.name = "ProceduralQuicksands"
	add_child(qs_node)
	_procedural_quicksands = qs_node

	var qs_mat := ShaderMaterial.new()
	qs_mat.shader = QUICKSAND_SHADER

	for i in range(quicksands.size()):
		var q: Dictionary = quicksands[i]
		var center: Vector2 = q["pos"]
		var rad: float = float(q["radius"])
		var warp_off: float = float(q["warp_off"])

		var holder := Node3D.new()
		holder.name = "Quicksand_%d" % (i + 1)
		holder.position = Vector3(center.x, 0.0, center.y)
		qs_node.add_child(holder)

		var qs_mesh := _create_quicksand_mesh(center, rad * 1.04, warp_off, 10, 32)
		var mi := MeshInstance3D.new()
		mi.name = "QuicksandSurface"
		mi.mesh = qs_mesh
		mi.material_override = qs_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

		var area := Area3D.new()
		area.name = "QuicksandZone"
		area.collision_layer = 0
		area.collision_mask = 1
		area.set_script(QUICKSAND_ZONE_SCRIPT)
		var shape_node := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = rad * 0.94
		cyl.height = 3.6
		shape_node.shape = cyl
		shape_node.position = Vector3(0.0, float(q["base_y"]) + 0.4, 0.0)
		area.add_child(shape_node)
		holder.add_child(area)


func _create_quicksand_mesh(center: Vector2, radius: float, warp_off: float, rings: int, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sample_local := func(nr: float, ang: float) -> Vector3:
		var raw_r := nr * radius
		var raw_x := center.x + cos(ang) * raw_r
		var raw_z := center.y + sin(ang) * raw_r
		var warp := _noise_detail.get_noise_2d(raw_x * 1.55 + warp_off, raw_z * 1.55) * 0.14
		var eff_r := raw_r * (1.0 + warp)
		var lx := cos(ang) * eff_r
		var lz := sin(ang) * eff_r
		var wy := sample_height(center.x + lx, center.y + lz) + 0.045
		return Vector3(lx, wy, lz)

	for r in range(rings):
		var nr0 := float(r) / float(rings)
		var nr1 := float(r + 1) / float(rings)
		for s in range(segments):
			var ns0 := float(s) / float(segments)
			var ns1 := float(s + 1) / float(segments)
			var a0 := ns0 * TAU
			var a1 := ns1 * TAU
			var p00: Vector3 = sample_local.call(nr0, a0)
			var p10: Vector3 = sample_local.call(nr1, a0)
			var p01: Vector3 = sample_local.call(nr0, a1)
			var p11: Vector3 = sample_local.call(nr1, a1)

			if r > 0:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(nr0, ns0))
				st.add_vertex(p00)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(nr1, ns0))
				st.add_vertex(p10)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(nr0, ns1))
				st.add_vertex(p01)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(nr1, ns0))
			st.add_vertex(p10)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(nr1, ns1))
			st.add_vertex(p11)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(nr0, ns1))
			st.add_vertex(p01)

	return st.commit()


func _ensure_cloud_resources() -> void:
	if _cloud_mat == null:
		_cloud_mat = StandardMaterial3D.new()
		_cloud_mat.albedo_color = Color(0.95, 0.86, 0.82, 0.90)
		_cloud_mat.roughness = 0.94
		_cloud_mat.metallic = 0.0
		_cloud_mat.emission_enabled = true
		_cloud_mat.emission = Color(0.32, 0.24, 0.26)
		_cloud_mat.emission_energy_multiplier = 0.35
		_cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _cloud_meshes.is_empty():
		var puff_configs := [
			[
				{"pos": Vector3(0.0, 0.6, 0.0), "scale": Vector3(11.0, 4.4, 8.5)},
				{"pos": Vector3(-8.5, -0.3, 1.8), "scale": Vector3(8.5, 3.2, 6.8)},
				{"pos": Vector3(9.0, -0.2, -1.6), "scale": Vector3(8.0, 3.4, 6.6)},
				{"pos": Vector3(2.2, 1.8, 3.2), "scale": Vector3(6.8, 3.6, 5.8)},
				{"pos": Vector3(-3.4, 1.4, -3.5), "scale": Vector3(7.2, 3.5, 6.0)},
			],
			[
				{"pos": Vector3(0.0, 0.8, 0.0), "scale": Vector3(15.0, 5.0, 10.5)},
				{"pos": Vector3(-13.5, -0.4, 2.2), "scale": Vector3(10.0, 3.5, 7.8)},
				{"pos": Vector3(13.0, -0.5, -2.5), "scale": Vector3(10.8, 3.4, 8.2)},
				{"pos": Vector3(-5.0, 2.5, -2.0), "scale": Vector3(8.4, 4.2, 7.2)},
				{"pos": Vector3(6.2, 2.1, 2.8), "scale": Vector3(7.8, 3.8, 6.8)},
				{"pos": Vector3(0.5, 3.2, 0.2), "scale": Vector3(6.2, 3.4, 5.6)},
			],
			[
				{"pos": Vector3(0.0, 0.2, 0.0), "scale": Vector3(18.0, 3.2, 9.0)},
				{"pos": Vector3(-12.5, -0.2, 3.4), "scale": Vector3(11.0, 2.6, 7.0)},
				{"pos": Vector3(12.0, 0.0, -3.2), "scale": Vector3(11.5, 2.8, 7.2)},
				{"pos": Vector3(-2.5, 1.3, 1.2), "scale": Vector3(9.0, 2.9, 6.0)},
			],
		]
		for cfg in puff_configs:
			_cloud_meshes.append(_build_cloud_cluster_mesh(cfg))


func _build_cloud_cluster_mesh(puffs: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for puff in puffs:
		var center: Vector3 = puff["pos"]
		var scl: Vector3 = puff["scale"]
		var sph := SphereMesh.new()
		sph.radius = 1.0
		sph.height = 2.0
		sph.radial_segments = 10
		sph.rings = 5
		var arr := sph.get_mesh_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k in range(0, indices.size(), 3):
			var v0 := verts[indices[k]]
			var v1 := verts[indices[k + 1]]
			var v2 := verts[indices[k + 2]]
			# Flatten undersides slightly for crisp atmospheric cloud bases
			var p0 := center + Vector3(v0.x * scl.x, (v0.y * 0.42 if v0.y < 0.0 else v0.y) * scl.y, v0.z * scl.z)
			var p1 := center + Vector3(v1.x * scl.x, (v1.y * 0.42 if v1.y < 0.0 else v1.y) * scl.y, v1.z * scl.z)
			var p2 := center + Vector3(v2.x * scl.x, (v2.y * 0.42 if v2.y < 0.0 else v2.y) * scl.y, v2.z * scl.z)
			var n := (p2 - p0).cross(p1 - p0).normalized()
			if n.length_squared() < 0.0001:
				n = Vector3.UP
			st.set_normal(n); st.add_vertex(p0)
			st.set_normal(n); st.add_vertex(p1)
			st.set_normal(n); st.add_vertex(p2)
	return st.commit()


func _rebuild_clouds(rng: RandomNumberGenerator) -> void:
	if _procedural_clouds != null:
		remove_child(_procedural_clouds)
		_procedural_clouds.queue_free()
		_procedural_clouds = null
	_cloud_items.clear()
	_ensure_cloud_resources()

	var clouds_root := Node3D.new()
	clouds_root.name = "ProceduralClouds"
	add_child(clouds_root)
	_procedural_clouds = clouds_root

	for i in range(96):
		var mi := MeshInstance3D.new()
		mi.name = "SkyCloud_%d" % i
		mi.mesh = _cloud_meshes[i % _cloud_meshes.size()]
		mi.material_override = _cloud_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 3600.0
		var span := 1350.0 if (i < 48) else 1180.0
		var cx := rng.randf_range(-span, span)
		var cz := rng.randf_range(-span, span)
		var cy := rng.randf_range(165.0, 260.0)
		var sc := rng.randf_range(4.8, 7.8) if i < 26 else rng.randf_range(7.2, 11.8)
		var base_scale := Vector3(sc, sc * rng.randf_range(0.65, 1.02), sc * rng.randf_range(0.88, 1.18))
		mi.position = Vector3(cx, cy, cz)
		mi.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
		mi.scale = base_scale
		clouds_root.add_child(mi)
		_cloud_items.append({
			"node": mi,
			"speed": rng.randf_range(2.0, 4.8),
			"base_scale": base_scale,
		})
	_sync_cloud_density(true)


func _get_target_cloud_count_for_weather() -> int:
	return int(WEATHER_CLOUD_COUNTS[current_weather])

func _sync_cloud_density(force: bool = false) -> void:
	if _cloud_items.is_empty():
		return
	var weights := get_weather_weights()
	if not force and _last_cloud_weather_weights.size() == WEATHER_KIND_COUNT:
		var largest_change := 0.0
		for j in range(WEATHER_KIND_COUNT):
			largest_change = maxf(largest_change, absf(weights[j] - _last_cloud_weather_weights[j]))
		if largest_change == 0.0 or (get_weather_blend() < 1.0 and largest_change < 0.003):
			return
	_last_cloud_weather_weights = weights
	var swell := 0.0
	for j in range(WEATHER_KIND_COUNT):
		swell += float(WEATHER_CLOUD_SWELL[j]) * weights[j]
	for i in range(_cloud_items.size()):
		var mi := _cloud_items[i]["node"] as MeshInstance3D
		if mi != null and is_instance_valid(mi):
			var coverage := 0.0
			for j in range(WEATHER_KIND_COUNT):
				if i < float(WEATHER_CLOUD_COUNTS[j]):
					coverage += weights[j]
			mi.visible = coverage > 0.0001
			var bs: Vector3 = _cloud_items[i].get("base_scale", Vector3.ONE)
			mi.scale = Vector3(bs.x * swell, bs.y * lerpf(1.0, swell, 0.55), bs.z * swell) * maxf(0.0001, coverage)


func _drift_clouds(delta: float) -> void:
	if _cloud_items.is_empty():
		return
	for item in _cloud_items:
		var mi := item["node"] as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			continue
		var spd: float = float(item["speed"])
		mi.position.x += spd * delta
		mi.position.z += spd * 0.24 * delta
		if mi.position.x > 1480.0:
			mi.position.x -= 2960.0
		if mi.position.z > 1480.0:
			mi.position.z -= 2960.0


func _orient_node_to_ground(node: Node3D, pos2: Vector2, yaw: float, y_offset: float = 0.01) -> void:
	var h_c := sample_mesh_height(pos2.x, pos2.y)
	var h_rx := sample_mesh_height(pos2.x + 0.65, pos2.y)
	var h_lx := sample_mesh_height(pos2.x - 0.65, pos2.y)
	var h_fz := sample_mesh_height(pos2.x, pos2.y + 0.65)
	var h_bz := sample_mesh_height(pos2.x, pos2.y - 0.65)
	var up := Vector3(h_lx - h_rx, 1.30, h_bz - h_fz).normalized()
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := fwd.cross(up).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	fwd = up.cross(right).normalized()
	node.basis = Basis(right, up, -fwd)
	node.position = Vector3(pos2.x, h_c + y_offset, pos2.y)


func _attach_outpost_roof_beacon(outpost_node: Node3D) -> void:
	if outpost_node == null or outpost_node.has_node("OutpostRoofBeacon"):
		return
	var beacon := Node3D.new()
	beacon.name = "OutpostRoofBeacon"
	beacon.position = Vector3(0.0, 4.7, 0.0)

	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	orb.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.22, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.20, 0.12)
	mat.emission_energy_multiplier = 4.2
	orb.material_override = mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(orb)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.22, 0.12)
	light.light_energy = 2.0
	light.omni_range = 24.0
	beacon.add_child(light)

	outpost_node.add_child(beacon)


func _ground_outpost_rain_collector(outpost_node: Node3D) -> void:
	if outpost_node == null:
		return
	var rc := outpost_node.get_node_or_null("RainCollector") as Node3D
	if rc == null:
		return
	var wp := outpost_node.transform * Vector3(3.95, 0.0, 0.65)
	var gy := sample_height(wp.x, wp.z)
	rc.position = Vector3(3.95, gy - outpost_node.position.y, 0.65)
	if rc.has_method("reset_empty"):
		rc.call("reset_empty")


func _place_outpost_and_actors(rng: RandomNumberGenerator) -> void:
	_survivor_avoid_points.clear()
	if _procedural_outposts != null:
		remove_child(_procedural_outposts)
		_procedural_outposts.queue_free()
		_procedural_outposts = null

	var outposts_node := Node3D.new()
	outposts_node.name = "ProceduralOutposts"
	add_child(outposts_node)
	_procedural_outposts = outposts_node

	if research_outpost != null:
		research_outpost.position = outpost_origin
		research_outpost.rotation = Vector3(0.0, _outpost_yaw, 0.0)
		_attach_outpost_roof_beacon(research_outpost)
		_ground_outpost_rain_collector(research_outpost)

	var template := _outpost_template if _outpost_template != null else research_outpost
	for i in range(1, outposts.size()):
		var op: Dictionary = outposts[i]
		var opos: Vector2 = op["pos"]
		if bool(op.get("is_lookout", false)):
			var lookout := LOOKOUT_OUTPOST_SCENE.instantiate() as Node3D
			if lookout == null:
				continue
			lookout.name = "LookoutOutpost_%d" % (i + 1)
			lookout.add_to_group("radar_outposts")
			var lsurv := lookout.get_node_or_null("SurvivorOutpost")
			if lsurv != null:
				lsurv.set("loot_seed_salt", 20 + i)
			lookout.position = Vector3(opos.x, float(op["y"]) - 0.02, opos.y)
			lookout.rotation = Vector3(0.0, float(op["yaw"]), 0.0)
			outposts_node.add_child(lookout)
		elif template != null:
			var clone := template.duplicate() as Node3D
			if clone == null:
				continue
			clone.name = "ResearchOutpost_%d" % (i + 1)
			clone.add_to_group("radar_outposts")
			var extra_surv := clone.get_node_or_null("SurvivorOutpost")
			if extra_surv != null:
				extra_surv.set("loot_seed_salt", 10 + i)
			clone.position = Vector3(opos.x, float(op["y"]) - 0.03, opos.y)
			clone.rotation = Vector3(0.0, float(op["yaw"]), 0.0)
			_attach_outpost_roof_beacon(clone)
			outposts_node.add_child(clone)
			_ground_outpost_rain_collector(clone)

	if survivor2 != null:
		var spos := _pick_clear_ring_point(rng, 45.0, 260.0, 14.0, 2.5)
		_survivor2_pos = spos
		var syaw := rng.randf_range(0.0, TAU)
		survivor2.position = Vector3(spos.x, sample_height(spos.x, spos.y) + 0.01, spos.y)
		survivor2.rotation = Vector3(0.0, syaw, 0.0)
		var back2 := Vector2(sin(syaw), cos(syaw))
		_survivor_avoid_points.append(spos)
		_survivor_avoid_points.append(spos - back2 * 1.1)
		if survivor_lean_rock != null:
			# Local +Z of Survivor2 is backpack (+0.74m); place boulder center at 2.04m so front face grazes pack (~+0.64m) without clipping
			var rock_pos2 := spos + back2 * 2.04
			survivor_lean_rock.position = Vector3(rock_pos2.x, sample_height(rock_pos2.x, rock_pos2.y) - 0.28, rock_pos2.y)
			survivor_lean_rock.rotation = Vector3(0.0, syaw, 0.0)
			survivor_lean_rock.scale = Vector3(1.18, 1.24, 1.18)
			_survivor_avoid_points.append(rock_pos2)

	if survivor_lying1 != null:
		var lpos := _pick_clear_ring_point(rng, 50.0, 320.0, 14.0, 2.2, 12.0)
		_orient_node_to_ground(survivor_lying1, lpos, rng.randf_range(0.0, TAU), 0.01)
		_survivor_avoid_points.append(lpos)


func get_stalker_wave_index() -> int:
	return _stalker_wave_index


func get_sandworm_wave_index() -> int:
	return _sandworm_wave_index


func _step_delayed_stalker_spawns(delta: float) -> void:
	if not visible:
		return
	var players := get_tree().get_nodes_in_group("players") if is_inside_tree() else []
	if players.is_empty():
		return
	if _early_monster_spawn:
		while _stalker_wave_index < STALKER_WAVE_HOURS.size():
			var e_min_r := 60.0 + float(_stalker_wave_index) * 20.0
			var e_max_r := 260.0 + float(_stalker_wave_index) * 110.0
			_spawn_delayed_stalker(e_min_r, e_max_r)
			_stalker_wave_index += 1
		while _sandworm_wave_index < SANDWORM_WAVE_HOURS.size():
			_spawn_delayed_sandworm()
			_sandworm_wave_index += 1
		if not _stalker_night_spawned and get_time_hours() >= STALKER_NIGHT_BONUS_HOUR:
			_stalker_night_spawned = true
			_spawn_delayed_stalker(75.0, 440.0)
		return
	if is_dropship_descending:
		return
	_stalker_elapsed_seconds += delta
	var secs_per_game_hour := 60.0 * REAL_SECONDS_PER_GAME_MINUTE
	var elapsed_game_hours := _stalker_elapsed_seconds / maxf(1.0, secs_per_game_hour)
	# Also advance with the in-game clock once the post-landing grace has passed (covers fast-forward/Custom hours).
	if _stalker_elapsed_seconds >= STALKER_MIN_POST_LANDING_GRACE_SEC and not debug_time_freeze:
		elapsed_game_hours = maxf(elapsed_game_hours, get_raw_elapsed_hours())

	while _stalker_wave_index < STALKER_WAVE_HOURS.size() and elapsed_game_hours >= STALKER_WAVE_HOURS[_stalker_wave_index]:
		var min_r := 60.0 + float(_stalker_wave_index) * 20.0
		var max_r := 260.0 + float(_stalker_wave_index) * 110.0
		_spawn_delayed_stalker(min_r, max_r)
		_stalker_wave_index += 1

	while _sandworm_wave_index < SANDWORM_WAVE_HOURS.size() and elapsed_game_hours >= SANDWORM_WAVE_HOURS[_sandworm_wave_index]:
		_spawn_delayed_sandworm()
		_sandworm_wave_index += 1

	var cur_h := get_time_hours()
	if not _stalker_night_spawned and _stalker_wave_index >= STALKER_WAVE_HOURS.size() and (cur_h >= STALKER_NIGHT_BONUS_HOUR or cur_h < 5.0) and _stalker_elapsed_seconds >= STALKER_MIN_POST_LANDING_GRACE_SEC:
		_stalker_night_spawned = true
		_spawn_delayed_stalker(75.0, 440.0)


func _spawn_delayed_stalker(min_r: float, max_r: float) -> void:
	var item_mgr := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
	if item_mgr == null or not item_mgr.has_method("spawn_drift_stalker"):
		return
	var players := get_tree().get_nodes_in_group("players")
	var chosen := Vector2.INF
	for _attempt in range(20):
		var cand := _pick_clear_ring_point(_stalker_spawn_rng, min_r, max_r, 22.0, 2.4, 24.0)
		if cand == Vector2.INF:
			continue
		var too_close := false
		for p in players:
			if p is Node3D:
				var p3 := (p as Node3D).global_position
				if cand.distance_to(Vector2(p3.x, p3.z)) < 45.0:
					too_close = true
					break
		if not too_close:
			chosen = cand
			break
	if chosen == Vector2.INF:
		chosen = _pick_clear_ring_point(_stalker_spawn_rng, min_r, max_r, 20.0, 2.6, 20.0)
	if chosen == Vector2.INF:
		return
	var sy := sample_height(chosen.x, chosen.y)
	var xf := Transform3D(Basis.from_euler(Vector3(0.0, _stalker_spawn_rng.randf_range(0.0, TAU), 0.0)), Vector3(chosen.x, sy, chosen.y))
	item_mgr.call("spawn_drift_stalker", xf)


func _spawn_delayed_sandworm() -> void:
	var item_mgr := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
	if item_mgr == null or not item_mgr.has_method("spawn_sandworm"):
		return
	var players := get_tree().get_nodes_in_group("players")
	var chosen := Vector2.INF
	for _attempt in range(28):
		var cand := _pick_clear_biome_point(_stalker_spawn_rng, BiomeType.PLAINS, 95.0, 760.0, 26.0, 4.0, 45.0)
		if cand == Vector2.INF:
			continue
		var too_close := false
		for p in players:
			if p is Node3D:
				var p3 := (p as Node3D).global_position
				if cand.distance_to(Vector2(p3.x, p3.z)) < 55.0:
					too_close = true
					break
		if not too_close:
			chosen = cand
			break
	if chosen == Vector2.INF:
		chosen = _pick_clear_ring_point(_stalker_spawn_rng, 120.0, 720.0, 24.0, 4.0, 45.0)
	if chosen == Vector2.INF:
		return
	var sy := sample_height(chosen.x, chosen.y)
	var xf := Transform3D(Basis.from_euler(Vector3(0.0, _stalker_spawn_rng.randf_range(0.0, TAU), 0.0)), Vector3(chosen.x, sy - 4.2, chosen.y))
	item_mgr.call("spawn_sandworm", xf)


func _is_valid_forest_spot(
	pos2: Vector2,
	min_dropship: float,
	struct_clear: float,
	pond_margin: float,
	max_h: float = 23.0,
	max_slope: float = 1.9
) -> bool:
	if get_biome_at(pos2.x, pos2.y) != BiomeType.FOREST:
		return false
	var radial := pos2.distance_to(DROPSHIP_POS)
	if radial < min_dropship or radial > VALLEY_PLAYABLE_RADIUS - 18.0:
		return false
	if _is_near_any_structure(pos2, struct_clear):
		return false
	if is_point_in_pond(pos2.x, pos2.y, pond_margin) or is_point_in_quicksand(pos2.x, pos2.y, pond_margin):
		return false
	var h := sample_mesh_height(pos2.x, pos2.y)
	if h > max_h:
		return false
	if absf(sample_mesh_height(pos2.x + 1.6, pos2.y) - h) > max_slope or absf(sample_mesh_height(pos2.x, pos2.y + 1.6) - h) > max_slope:
		return false
	return true


func _place_flora_and_rocks(rng: RandomNumberGenerator) -> void:
	if flora_root != null:
		var pond_idx := 0
		for child in flora_root.get_children():
			var node := child as Node3D
			if node == null:
				continue
			var n := str(node.name)
			var pos2 := Vector2.ZERO
			# Cluster umbrella mushrooms & glowing flora along pond shorelines
			if (n.begins_with("Jamur") or n.begins_with("Fluoresen")) and not ponds.is_empty():
				var p: Dictionary = ponds[pond_idx % ponds.size()]
				pond_idx += 1
				var ang := rng.randf_range(0.0, TAU)
				var edge_r := float(p["radius"]) + rng.randf_range(1.0, 3.2)
				var c: Vector2 = p["pos"]
				pos2 = c + Vector2(cos(ang) * edge_r, sin(ang) * edge_r)
				if pos2.distance_to(DROPSHIP_POS) < 22.0 or _is_near_any_structure(pos2, 12.5):
					pos2 = _pick_clear_ring_point(rng, 24.0, 175.0, 12.5, 1.4)
			else:
				var min_r := 42.0 if n.begins_with("GiantTree") else 24.0
				var pond_pad := 3.0 if n.begins_with("GiantTree") else 1.5
				pos2 = _pick_clear_ring_point(rng, min_r, 195.0, 13.0, pond_pad)
			var grounded_y := _sample_grounded_y(pos2, 1.35 * node.scale.x, 0.24 * node.scale.y) if n.begins_with("GiantTree") else _sample_grounded_y(pos2, 0.65 * node.scale.x, 0.12 * node.scale.y)
			node.position = Vector3(pos2.x, grounded_y, pos2.y)
			node.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)

	if rocks_root != null:
		for child in rocks_root.get_children():
			var rock := child as Node3D
			if rock == null:
				continue
			var rpos := _pick_clear_ring_point(rng, 22.0, 180.0, 12.5, 2.0, 5.0)
			rock.position = Vector3(rpos.x, sample_height(rpos.x, rpos.y) - 0.14, rpos.y)
			rock.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)

	if cliffs_root != null:
		var kids := cliffs_root.get_children()
		for i in range(kids.size()):
			var cliff := kids[i] as Node3D
			if cliff == null:
				continue
			var ang := (float(i) / maxf(1.0, float(kids.size()))) * TAU + rng.randf_range(-0.18, 0.18)
			var bp := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * rng.randf_range(1232.0, 1264.0)
			cliff.position = Vector3(bp.x, sample_height(bp.x, bp.y) - 2.0, bp.y)
			cliff.rotation = Vector3(0.0, atan2(DROPSHIP_POS.x - bp.x, DROPSHIP_POS.y - bp.y), 0.0)
			cliff.scale = Vector3(4.2, 4.4, 4.2)


func _pick_clear_ring_point(
	rng: RandomNumberGenerator,
	min_r: float,
	max_r: float,
	outpost_clear: float,
	pond_margin: float,
	survivor_clear: float = 4.0
) -> Vector2:
	for _attempt in range(48):
		var ang := rng.randf_range(0.0, TAU)
		var t := rng.randf()
		var dist := lerpf(min_r, max_r, sqrt(t))
		var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
		if _is_near_any_structure(cand, outpost_clear):
			continue
		var near_survivor := false
		for av in _survivor_avoid_points:
			if cand.distance_to(av) < survivor_clear:
				near_survivor = true
				break
		if near_survivor:
			continue
		if is_point_in_pond(cand.x, cand.y, pond_margin) or is_point_in_quicksand(cand.x, cand.y, pond_margin):
			continue
		return cand
	var fb_ang := rng.randf_range(0.0, TAU)
	return DROPSHIP_POS + Vector2(cos(fb_ang), sin(fb_ang)) * lerpf(min_r, max_r, 0.5)


func _pick_clear_point(
	rng: RandomNumberGenerator,
	min_x: float,
	max_x: float,
	min_z: float,
	max_z: float,
	ship_clear: float,
	outpost_clear: float,
	pond_margin: float,
	survivor_clear: float = 3.8
) -> Vector2:
	for _attempt in range(44):
		var px := rng.randf_range(min_x, max_x)
		var pz := rng.randf_range(min_z, max_z)
		var cand := Vector2(px, pz)
		if cand.distance_to(DROPSHIP_POS) < ship_clear:
			continue
		if _is_near_any_structure(cand, outpost_clear):
			continue
		var near_survivor := false
		for av in _survivor_avoid_points:
			if cand.distance_to(av) < survivor_clear:
				near_survivor = true
				break
		if near_survivor:
			continue
		if is_point_in_pond(px, pz, pond_margin) or is_point_in_quicksand(px, pz, pond_margin):
			continue
		return cand
	return Vector2(rng.randf_range(min_x, max_x), rng.randf_range(min_z, -12.0))


func _pick_clear_biome_point(
	rng: RandomNumberGenerator,
	target_biome: int,
	min_r: float,
	max_r: float,
	outpost_clear: float,
	pond_margin: float,
	survivor_clear: float = 4.0
) -> Vector2:
	for _attempt in range(72):
		var ang := rng.randf_range(0.0, TAU)
		var t := rng.randf()
		var dist := lerpf(min_r, max_r, sqrt(t))
		var cand := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
		if get_biome_at(cand.x, cand.y) != target_biome:
			continue
		if _is_near_any_structure(cand, outpost_clear):
			continue
		var near_survivor := false
		for av in _survivor_avoid_points:
			if cand.distance_to(av) < survivor_clear:
				near_survivor = true
				break
		if near_survivor:
			continue
		if is_point_in_pond(cand.x, cand.y, pond_margin) or is_point_in_quicksand(cand.x, cand.y, pond_margin):
			continue
		return cand
	return _pick_clear_ring_point(rng, min_r, max_r, outpost_clear, pond_margin, survivor_clear)


func get_procedural_prop_count() -> int:
	return _procedural_props.get_child_count() if _procedural_props != null else 0


func get_grass_instance_count() -> int:
	if _procedural_grass == null:
		return 0
	var total := 0
	for child in _procedural_grass.get_children():
		if child is MultiMeshInstance3D and (child as MultiMeshInstance3D).multimesh != null:
			total += (child as MultiMeshInstance3D).multimesh.instance_count
	return total


func get_grass_biome_counts() -> Array[int]:
	return _grass_biome_counts.duplicate()


func get_forest_undergrowth_count() -> int:
	return _forest_mm_count


func _spawn_giant_tree(props_node: Node3D, tpos: Vector2, idx: int, rng: RandomNumberGenerator, tall_bias: float = 1.0, variant_idx: int = -1) -> void:
	var chosen := variant_idx if (variant_idx >= 0 and variant_idx < GIANT_TREE_SCENES.size()) else (rng.randi() % GIANT_TREE_SCENES.size())
	var tree_scene: PackedScene = GIANT_TREE_SCENES[chosen]
	var tree := tree_scene.instantiate() as Node3D
	tree.name = "ProcGiantTree_V%d_%d" % [chosen + 1, idx]
	_giant_tree_variant_counts[chosen] += 1
	var sc := rng.randf_range(0.92, 1.48) * tall_bias
	tree.position = Vector3(tpos.x, _sample_grounded_y(tpos, 1.40 * sc, 0.24 * sc), tpos.y)
	tree.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
	tree.scale = Vector3(sc, sc, sc)
	var pod_light := OmniLight3D.new()
	pod_light.position = Vector3(0.0, 9.2 if chosen > 0 else 7.2, 0.0)
	if chosen == 1:
		pod_light.light_color = Color(0.96, 0.56, 0.16)
	elif chosen == 2:
		pod_light.light_color = Color(0.16, 0.88, 0.96)
	else:
		pod_light.light_color = Color(0.14, 0.92, 0.78)
	pod_light.light_energy = 0.65
	pod_light.omni_range = 13.5
	pod_light.add_to_group("bio_lights")
	tree.add_child(pod_light)
	props_node.add_child(tree)


func _rebuild_procedural_props(rng: RandomNumberGenerator) -> void:
	if _procedural_props != null:
		remove_child(_procedural_props)
		_procedural_props.queue_free()
		_procedural_props = null

	var props_node := Node3D.new()
	props_node.name = "ProceduralPropField"
	add_child(props_node)
	_procedural_props = props_node
	_giant_tree_variant_counts = [0, 0, 0]

	# 1. Biome-Driven Giant Trees: Full-Coverage Forest Canopy + Savanna + Plains + Oasis
	var tree_idx := 0
	var tree_step := 42.0
	var f_grid_z := -960.0
	while f_grid_z <= 960.0:
		var f_grid_x := -960.0
		while f_grid_x <= 960.0:
			var tp := Vector2(
				f_grid_x + rng.randf_range(-14.0, 14.0),
				f_grid_z + rng.randf_range(-14.0, 14.0)
			)
			if rng.randf() < 0.62 and _is_valid_forest_spot(tp, 26.0, 15.0, 4.0, 22.5, 1.55):
				_spawn_giant_tree(props_node, tp, tree_idx, rng, 1.15)
				tree_idx += 1
			f_grid_x += tree_step
		f_grid_z += tree_step

	for _sg in range(12):
		var stp := _pick_clear_biome_point(rng, BiomeType.SAVANNA, 70.0, 840.0, 20.0, 4.5)
		if sample_height(stp.x, stp.y) <= 12.0 and not _is_near_any_structure(stp, 20.0):
			var sav_v := 1 if rng.randf() < 0.65 else 0
			_spawn_giant_tree(props_node, stp, tree_idx, rng, 0.96, sav_v)
			tree_idx += 1

	for _pg in range(4):
		var ptp := _pick_clear_biome_point(rng, BiomeType.PLAINS, 90.0, 840.0, 22.0, 4.5)
		if sample_height(ptp.x, ptp.y) <= 12.0 and not _is_near_any_structure(ptp, 22.0):
			_spawn_giant_tree(props_node, ptp, tree_idx, rng, 0.92)
			tree_idx += 1

	# Lush Giant Tree oasis canopy encircling the Oasis lake (Titan Fans + Parasol Giants)
	for o_t in range(14):
		var ang := (float(o_t) / 14.0) * TAU + rng.randf_range(-0.18, 0.18)
		var dist := _oasis_lake_radius + rng.randf_range(7.0, 56.0)
		var otp := _oasis_pos + Vector2(cos(ang), sin(ang)) * dist
		if otp.distance_to(DROPSHIP_POS) < 26.0 or _is_near_any_structure(otp, 15.5) or is_point_in_pond(otp.x, otp.y, 4.0) or is_point_in_quicksand(otp.x, otp.y, 4.0):
			continue
		var oasis_v := 1 if (o_t % 3 == 1) else (0 if (o_t % 3 == 0) else 2)
		_spawn_giant_tree(props_node, otp, tree_idx, rng, 1.18, oasis_v)
		tree_idx += 1

	# 1a. Near-Spawn Living Ring (varies from sparse Arid Scrub to Lush Dense Canopy around landing pad!)
	var spawn_tree_count := 1 if spawn_lushness == 0 else (3 if spawn_lushness == 1 else 5)
	for st_i in range(spawn_tree_count):
		var base_ang := (float(st_i) / maxf(1.0, float(spawn_tree_count))) * TAU + rng.randf_range(-0.28, 0.28)
		var dist := rng.randf_range(28.0, 54.0)
		var stp := DROPSHIP_POS + Vector2(cos(base_ang), sin(base_ang)) * dist
		if _is_near_any_structure(stp, 14.5) or is_point_in_pond(stp.x, stp.y, 3.8) or is_point_in_quicksand(stp.x, stp.y, 3.5):
			continue
		if sample_height(stp.x, stp.y) > 12.0:
			continue
		var var_pick := 1 if spawn_lushness == 0 else (rng.randi() % 3)
		_spawn_giant_tree(props_node, stp, tree_idx, rng, 1.05, var_pick)
		tree_idx += 1

	var spawn_flora_count := 12 if spawn_lushness == 0 else (28 if spawn_lushness == 1 else 52)
	var spawn_flora_pools := [SEMAK_SCENES, SPORA_SCENES] if spawn_lushness == 0 else ([SEMAK_SCENES, SPORA_SCENES, KIPAS_SCENES, SPIRAL_SCENES, FLUOR_SCENES] if spawn_lushness == 1 else [KIPAS_SCENES, SPIRAL_SCENES, FLUOR_SCENES, SPORA_SCENES, JAMUR_SCENES])
	for sf_i in range(spawn_flora_count):
		var ang := rng.randf_range(0.0, TAU)
		var dist := lerpf(15.5, 52.0, sqrt(rng.randf()))
		var sfp := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
		if _is_near_any_structure(sfp, 11.0) or is_point_in_pond(sfp.x, sfp.y, 1.5) or is_point_in_quicksand(sfp.x, sfp.y, 1.4):
			continue
		if sample_height(sfp.x, sfp.y) > 12.0:
			continue
		var pool: Array = spawn_flora_pools[rng.randi() % spawn_flora_pools.size()]
		var scene: PackedScene = pool[rng.randi() % pool.size()]
		var sf_node := scene.instantiate() as Node3D
		sf_node.name = "ProcSpawnFlora_%d" % sf_i
		var sc := rng.randf_range(0.82, 1.38)
		sf_node.position = Vector3(sfp.x, _sample_grounded_y(sfp, 0.65 * sc, 0.12 * sc), sfp.y)
		sf_node.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
		sf_node.scale = Vector3(sc, sc, sc)
		if pool == FLUOR_SCENES and (sf_i % 2 == 0):
			var bio := OmniLight3D.new()
			bio.position = Vector3(0.0, 1.3, 0.0)
			bio.light_color = Color(0.10, 0.88, 0.80)
			bio.light_energy = 0.48
			bio.omni_range = 6.5
			bio.add_to_group("bio_lights")
			sf_node.add_child(bio)
		props_node.add_child(sf_node)

	# 1b. Extra Perimeter Crater Cliffs filling gaps around the outer safety rim
	for c_idx in range(6):
		var ang := ((float(c_idx) + 0.5) / 6.0) * TAU + rng.randf_range(-0.14, 0.14)
		var cp := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * rng.randf_range(1232.0, 1262.0)
		var c_scene: PackedScene = CLIFF_SCENES[c_idx % CLIFF_SCENES.size()]
		var cliff := c_scene.instantiate() as Node3D
		cliff.name = "ProcRimCliff_%d" % c_idx
		cliff.position = Vector3(cp.x, sample_height(cp.x, cp.y) - 2.2, cp.y)
		cliff.rotation = Vector3(0.0, atan2(DROPSHIP_POS.x - cp.x, DROPSHIP_POS.y - cp.y), 0.0)
		var cs := rng.randf_range(4.0, 5.0)
		cliff.scale = Vector3(cs, cs * 1.08, cs)
		props_node.add_child(cliff)

	# 2. Wetland Flora Ring around every Pond (extra lush around Oasis Lake)
	var shore_idx := 0
	for p in ponds:
		var center: Vector2 = p["pos"]
		var rad: float = float(p["radius"])
		var is_oasis := bool(p.get("is_oasis", false))
		var shore_count := rng.randi_range(22, 28) if is_oasis else rng.randi_range(6, 8)
		for _k in range(shore_count):
			var ang := rng.randf_range(0.0, TAU)
			var dist := rad + rng.randf_range(0.9, 6.5 if is_oasis else 3.4)
			var sp := center + Vector2(cos(ang) * dist, sin(ang) * dist)
			if sp.distance_to(DROPSHIP_POS) < 20.0 or _is_near_any_structure(sp, 11.5):
				continue
			if is_point_in_pond(sp.x, sp.y, 0.25):
				continue
			var pick := rng.randi_range(0, 2)
			var scene: PackedScene = JAMUR_SCENES[rng.randi() % JAMUR_SCENES.size()] if pick < 2 else FLUOR_SCENES[rng.randi() % FLUOR_SCENES.size()]
			var plant := scene.instantiate() as Node3D
			plant.name = "ProcShoreFlora_%d" % shore_idx
			shore_idx += 1
			var sc := rng.randf_range(0.90, 1.45) if is_oasis else rng.randf_range(0.85, 1.32)
			plant.position = Vector3(sp.x, sample_height(sp.x, sp.y) - 0.05, sp.y)
			plant.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			plant.scale = Vector3(sc, sc, sc)
			if pick == 2:
				var gl := OmniLight3D.new()
				gl.position = Vector3(0.0, 1.25, 0.0)
				gl.light_color = Color(0.10, 0.88, 0.80)
				gl.light_energy = 0.45
				gl.omni_range = 6.5
				gl.add_to_group("bio_lights")
				plant.add_child(gl)
			props_node.add_child(plant)

	# 2b. Shoreline Boulders around every Pond
	var shore_rock_idx := 0
	for p in ponds:
		var center: Vector2 = p["pos"]
		var rad: float = float(p["radius"])
		var is_oasis := bool(p.get("is_oasis", false))
		var rock_count := rng.randi_range(18, 24) if is_oasis else rng.randi_range(8, 11)
		for k in range(rock_count):
			var ang := (float(k) / float(rock_count)) * TAU + rng.randf_range(-0.22, 0.22)
			var dist := rad * rng.randf_range(0.94, 1.14)
			var rp := center + Vector2(cos(ang) * dist, sin(ang) * dist)
			if rp.distance_to(DROPSHIP_POS) < 20.0 or _is_near_any_structure(rp, 11.0):
				continue
			var rock := (ROCK_SCENES[rng.randi() % ROCK_SCENES.size()] as PackedScene).instantiate() as Node3D
			rock.name = "ProcShoreRock_%d" % shore_rock_idx
			shore_rock_idx += 1
			var sc := rng.randf_range(0.55, 1.05) if is_oasis else rng.randf_range(0.45, 0.82)
			rock.position = Vector3(rp.x, sample_height(rp.x, rp.y) - 0.24, rp.y)
			rock.rotation = Vector3(rng.randf_range(-0.18, 0.18), rng.randf_range(0.0, TAU), rng.randf_range(-0.18, 0.18))
			rock.scale = Vector3(sc, sc * rng.randf_range(0.75, 1.05), sc)
			props_node.add_child(rock)

	# 3. Full-Coverage Forest Flora + Biome-Clustered Oasis/Savanna/Plains Groves
	var forest_pools := [KIPAS_SCENES, SPIRAL_SCENES, FLUOR_SCENES, SPORA_SCENES, JAMUR_SCENES, SEMAK_SCENES]
	var oasis_pools := [KIPAS_SCENES, SPIRAL_SCENES, FLUOR_SCENES, SPORA_SCENES, JAMUR_SCENES]
	var savanna_pools := [SEMAK_SCENES, SPORA_SCENES, KIPAS_SCENES]
	var plains_pools := [SEMAK_SCENES, SPORA_SCENES]
	var grove_specs := [
		{"biome": BiomeType.OASIS, "groves": 14, "min_c": 7, "max_c": 10, "pools": oasis_pools, "radius": 18.0},
		{"biome": BiomeType.SAVANNA, "groves": 14, "min_c": 4, "max_c": 5, "pools": savanna_pools, "radius": 14.0},
		{"biome": BiomeType.PLAINS, "groves": 5, "min_c": 2, "max_c": 3, "pools": plains_pools, "radius": 9.0},
	]
	var flora_idx := 0
	var spawn_flora_prop := func(fp: Vector2, pools: Array, f_idx: int, allow_lights: bool) -> void:
		var pool_idx := rng.randi_range(0, pools.size() - 1)
		var pool: Array = pools[pool_idx]
		var scene: PackedScene = pool[rng.randi() % pool.size()]
		var node := scene.instantiate() as Node3D
		node.name = "ProcFlora_%d" % f_idx
		var sc := rng.randf_range(0.80, 1.40)
		node.position = Vector3(fp.x, _sample_grounded_y(fp, 0.65 * sc, 0.12 * sc), fp.y)
		node.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
		node.scale = Vector3(sc, sc, sc)
		if allow_lights:
			if pool == FLUOR_SCENES and (f_idx % 8 == 0):
				var bio := OmniLight3D.new()
				bio.position = Vector3(0.0, 1.3, 0.0)
				bio.light_color = Color(0.10, 0.88, 0.80)
				bio.light_energy = 0.45
				bio.omni_range = 6.5
				bio.add_to_group("bio_lights")
				node.add_child(bio)
			elif pool == SPORA_SCENES and (f_idx % 10 == 0):
				var spore := OmniLight3D.new()
				spore.position = Vector3(0.0, 0.85, 0.0)
				spore.light_color = Color(1.0, 0.50, 0.12)
				spore.light_energy = 0.65
				spore.omni_range = 4.2
				node.add_child(spore)
		props_node.add_child(node)

	var fl_step := 46.0
	var fl_z := -960.0
	while fl_z <= 960.0:
		var fl_x := -960.0
		while fl_x <= 960.0:
			var fp := Vector2(fl_x + rng.randf_range(-16.0, 16.0), fl_z + rng.randf_range(-16.0, 16.0))
			if _is_valid_forest_spot(fp, 22.0, 12.0, 1.6, 23.0, 2.1):
				spawn_flora_prop.call(fp, forest_pools, flora_idx, true)
				flora_idx += 1
			fl_x += fl_step
		fl_z += fl_step

	for spec in grove_specs:
		var target_biome: int = int(spec["biome"])
		var grove_count: int = int(spec["groves"])
		var pools: Array = spec["pools"]
		var spread_r: float = float(spec["radius"])
		for g_idx in range(grove_count):
			var anchor := Vector2.ZERO
			if target_biome == BiomeType.OASIS:
				var o_ang := (float(g_idx) / float(grove_count)) * TAU + rng.randf_range(-0.22, 0.22)
				var o_dist := _oasis_lake_radius + rng.randf_range(6.0, 62.0)
				anchor = _oasis_pos + Vector2(cos(o_ang), sin(o_ang)) * o_dist
			else:
				var min_r := 32.0 if g_idx < 3 else 65.0
				anchor = _pick_clear_biome_point(rng, target_biome, min_r, 850.0, 15.0, 3.0)
			var count_in_grove := rng.randi_range(int(spec["min_c"]), int(spec["max_c"]))
			for _m in range(count_in_grove):
				var off_ang := rng.randf_range(0.0, TAU)
				var off_dist := rng.randf_range(1.5, spread_r)
				var fp := anchor + Vector2(cos(off_ang), sin(off_ang)) * off_dist
				if fp.distance_to(DROPSHIP_POS) < 22.0 or _is_near_any_structure(fp, 12.0) or is_point_in_pond(fp.x, fp.y, 1.6):
					continue
				if sample_height(fp.x, fp.y) > 12.0:
					continue
				spawn_flora_prop.call(fp, pools, flora_idx, true)
				flora_idx += 1

	# 3b. Extra Procedural Lying Survivors around 2km Valley
	for s_idx in range(5):
		var lpos2 := _pick_clear_ring_point(rng, 100.0, 790.0, 16.0, 2.5, 40.0)
		var lying_extra := SURVIVOR_LYING_2_SCENE.instantiate() as Node3D
		lying_extra.name = "ProcSurvivorLying_%d" % s_idx
		lying_extra.add_to_group("radar_astronauts")
		lying_extra.set_script(SURVIVOR_LOOT_SCRIPT)
		lying_extra.set("loot_seed_salt", 4 + s_idx)
		_orient_node_to_ground(lying_extra, lpos2, rng.randf_range(0.0, TAU), 0.01)
		var extra_sos := OmniLight3D.new()
		extra_sos.position = Vector3(0.0, 0.55, 0.0)
		extra_sos.light_color = Color(1.0, 0.28, 0.10)
		extra_sos.light_energy = 0.65
		extra_sos.omni_range = 3.8
		lying_extra.add_child(extra_sos)
		props_node.add_child(lying_extra)
		_survivor_avoid_points.append(lpos2)

	# 3c. Explosive Ticking Flora Bomb Pods (volatile spore pods triggered on touch)
	for bi in range(52):
		var bp := _pick_clear_ring_point(rng, 28.0, 295.0, 12.0, 4.5, 4.0)
		if bp == Vector2.INF:
			continue
		if _is_near_any_structure(bp, 14.0):
			continue
		if is_point_in_quicksand(bp.x, bp.y, 2.5):
			continue
		var bomb_mesh_y := sample_mesh_height(bp.x, bp.y)
		if bomb_mesh_y > 21.0:
			continue
		var sc := rng.randf_range(0.9, 1.32)
		var bomb_y := _sample_grounded_y(bp, 0.45 * sc, 0.08 * sc)
		var pod := FLORA_BOMB_POD_SCENE.instantiate() as Node3D
		if pod != null:
			pod.name = "FloraBombPod_%d" % bi
			pod.position = Vector3(bp.x, bomb_y, bp.y)
			pod.rotation.y = rng.randf_range(0.0, TAU)
			pod.scale = Vector3.ONE * sc
			props_node.add_child(pod)

	# 3e. Interactive Two-State Spora Getar Pods across drivable valley & forest margins
	for si in range(64):
		var sp := _pick_clear_ring_point(rng, 24.0, 340.0, 12.0, 3.8, 4.0)
		if sp == Vector2.INF:
			continue
		if _is_near_any_structure(sp, 13.0) or is_point_in_quicksand(sp.x, sp.y, 2.2):
			continue
		if sample_mesh_height(sp.x, sp.y) > 21.5:
			continue
		var s_sc := rng.randf_range(0.86, 1.36)
		var spora_scene: PackedScene = SPORA_SCENES[si % SPORA_SCENES.size()]
		var spora_node := spora_scene.instantiate() as Node3D
		if spora_node != null:
			spora_node.name = "ProcSporaGetar_%d" % si
			spora_node.position = Vector3(sp.x, _sample_grounded_y(sp, 0.65 * s_sc, 0.12 * s_sc), sp.y)
			spora_node.rotation.y = rng.randf_range(0.0, TAU)
			spora_node.scale = Vector3.ONE * s_sc
			if si % 5 == 0:
				var sp_light := OmniLight3D.new()
				sp_light.position = Vector3(0.0, 0.85, 0.0)
				sp_light.light_color = Color(1.0, 0.50, 0.12)
				sp_light.light_energy = 0.65
				sp_light.omni_range = 4.2
				spora_node.add_child(sp_light)
			props_node.add_child(spora_node)

	# 4. Biome-Shaped Boulder Cover & Mountain Ridge Outcrops
	for i in range(195):
		var rp := Vector2.ZERO
		if i < 25:
			rp = _pick_clear_ring_point(rng, 26.0, 180.0, 12.5, 2.2, 5.2)
		elif i < 100:
			rp = _pick_clear_biome_point(rng, BiomeType.PLAINS, 65.0, 955.0, 12.5, 2.2, 5.2)
		elif i < 155:
			# Craggy boulders perched along elevated mountain ridges & slopes
			var picked_mtn := false
			for _mt in range(36):
				var cand := _pick_clear_ring_point(rng, 75.0, 975.0, 14.0, 2.2, 5.2)
				if sample_height(cand.x, cand.y) >= 6.0:
					rp = cand
					picked_mtn = true
					break
			if not picked_mtn:
				rp = _pick_clear_ring_point(rng, 80.0, 955.0, 12.5, 2.2, 5.2)
		else:
			rp = _pick_clear_ring_point(rng, 80.0, 955.0, 12.5, 2.2, 5.2)
		var rock := (ROCK_SCENES[rng.randi() % ROCK_SCENES.size()] as PackedScene).instantiate() as Node3D
		rock.name = "ProcRock_%d" % i
		var sc := rng.randf_range(1.15, 2.45) if (i >= 100 and i < 155) else rng.randf_range(0.85, 1.85)
		rock.position = Vector3(rp.x, sample_height(rp.x, rp.y) - 0.22, rp.y)
		rock.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
		rock.scale = Vector3(sc, sc, sc)
		props_node.add_child(rock)

	# 5. Procedural Salvage Field Supply Markers across 2km (spawned by Main._spawn_initial_rack_items)
	for f_idx in range(6):
		var bat_pt := _pick_clear_ring_point(rng, 100.0, 760.0, 15.0, 2.0)
		var bat_marker := Marker3D.new()
		bat_marker.name = "ProcFieldBattery_%d" % f_idx
		bat_marker.position = Vector3(bat_pt.x, sample_height(bat_pt.x, bat_pt.y) + 0.25, bat_pt.y)
		bat_marker.add_to_group("battery_slots")
		props_node.add_child(bat_marker)

		var o2_pt := _pick_clear_ring_point(rng, 100.0, 760.0, 15.0, 2.0)
		var o2_marker := Marker3D.new()
		o2_marker.name = "ProcFieldO2_%d" % f_idx
		o2_marker.position = Vector3(o2_pt.x, sample_height(o2_pt.x, o2_pt.y) + 0.32, o2_pt.y)
		o2_marker.add_to_group("oxygen_canister_slots")
		props_node.add_child(o2_marker)


func _spawn_corong_pendar(seed_value: int) -> void:
	# Independent deterministic stream: adding this species must not reshuffle
	# the existing terrain, hazards, outposts, flora, or supply locations.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x43F0A7D
	var occupied: Array[Vector3] = []
	# Occupied entries store world-local X/Z and a horizontal clearance in Y.
	# Include already placed trees, rocks, supplies and dense undergrowth.
	for holder in [_procedural_props, flora_root, rocks_root]:
		if holder == null:
			continue
		for child in holder.get_children():
			if not child is Node3D:
				continue
			var local_pos := to_local((child as Node3D).global_position)
			var child_name := str(child.name)
			var clearance := 2.3
			if child_name.contains("GiantTree"):
				clearance = 4.0
			elif child_name.contains("Rock"):
				clearance = 2.8
			occupied.append(Vector3(local_pos.x, clearance, local_pos.z))
	if _procedural_forest_mm != null:
		for child in _procedural_forest_mm.get_children():
			if child is MultiMeshInstance3D and (child as MultiMeshInstance3D).multimesh != null:
				var mmi := child as MultiMeshInstance3D
				for i in range(mmi.multimesh.instance_count):
					var local_pos := to_local(mmi.to_global(mmi.multimesh.get_instance_transform(i).origin))
					occupied.append(Vector3(local_pos.x, 2.1, local_pos.z))

	# A few specimens near the landing area, even in otherwise arid seeds.
	var near_count := 4 if spawn_lushness == 0 else (6 if spawn_lushness == 1 else 8)
	for i in range(near_count):
		for _attempt in range(36):
			var angle := (float(i) / float(near_count)) * TAU + rng.randf_range(-0.45, 0.45)
			var point := DROPSHIP_POS + Vector2(cos(angle), sin(angle)) * rng.randf_range(24.0, 45.0)
			if _try_spawn_corong_pendar(point, "NearShip", rng, occupied, i < 2):
				break

	# Pitcher plants prefer moist soil: abundant around the central oasis,
	# and smaller colonies on the outer banks of ordinary ponds.
	for pond in ponds:
		var center: Vector2 = pond["pos"]
		var radius := float(pond["radius"])
		var is_oasis := bool(pond.get("is_oasis", false))
		var count := rng.randi_range(12, 16) if is_oasis else rng.randi_range(3, 5)
		for i in range(count):
			for _attempt in range(28):
				var angle := (float(i) / float(count)) * TAU + rng.randf_range(-0.35, 0.35)
				var dist := radius + rng.randf_range(3.0, 10.0 if is_oasis else 7.0)
				var point := center + Vector2(cos(angle), sin(angle)) * dist
				if sample_height(point.x, point.y) < float(pond["water_y"]) + 0.20:
					continue
				if _try_spawn_corong_pendar(point, "Oasis" if is_oasis else "Shore", rng, occupied, is_oasis and i < 2):
					break

	# Smaller forest groves, restricted to the actual forest biome rather
	# than accidentally spilling into dry plains via the fallback picker.
	for _grove in range(18):
		var anchor := _pick_clear_biome_point(rng, BiomeType.FOREST, 42.0, 800.0, 16.0, 2.5, 4.5)
		for _i in range(rng.randi_range(3, 5)):
			for _attempt in range(24):
				var angle := rng.randf_range(0.0, TAU)
				var point := anchor + Vector2(cos(angle), sin(angle)) * rng.randf_range(2.5, 13.0)
				if get_biome_at(point.x, point.y) != BiomeType.FOREST:
					continue
				if _try_spawn_corong_pendar(point, "Forest", rng, occupied, false):
					break


func _try_spawn_corong_pendar(pos2: Vector2, habitat: String, rng: RandomNumberGenerator, occupied: Array[Vector3], add_light: bool) -> bool:
	var distance := pos2.distance_to(DROPSHIP_POS)
	if distance < 22.0 or distance > VALLEY_PLAYABLE_RADIUS - 12.0 or _is_near_any_structure(pos2, 15.5):
		return false
	if is_point_in_pond(pos2.x, pos2.y, 2.5) or is_point_in_quicksand(pos2.x, pos2.y, 3.0):
		return false
	for survivor_pos in _survivor_avoid_points:
		if pos2.distance_squared_to(survivor_pos) < 25.0:
			return false
	for entry in occupied:
		if pos2.distance_squared_to(Vector2(entry.x, entry.z)) < entry.y * entry.y:
			return false
	var height := sample_height(pos2.x, pos2.y)
	if height > 12.0:
		return false
	# Prevent the root from floating or cutting across steep terrain.
	for offset in [Vector2(0.8, 0.0), Vector2(-0.8, 0.0), Vector2(0.0, 0.8), Vector2(0.0, -0.8)]:
		if absf(sample_height(pos2.x + offset.x, pos2.y + offset.y) - height) > 0.65:
			return false
	var plant := CORONG_PENDAR_SCENE.instantiate() as Node3D
	plant.name = "ProcCorongPendar_%s_%d" % [habitat, _procedural_props.get_child_count()]
	plant.add_to_group("flora_corong_pendar")
	plant.set_meta("habitat", habitat)
	var sc := rng.randf_range(0.82, 1.32)
	plant.position = Vector3(pos2.x, _sample_grounded_y(pos2, 0.55 * sc, 0.10 * sc), pos2.y)
	plant.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
	plant.scale = Vector3.ONE * sc
	# All plants emit from the material; at most four have a real light,
	# using the existing day/night bio-light system rather than new logic.
	if add_light:
		var glow := OmniLight3D.new()
		glow.name = "CorongBioLight"
		glow.position = Vector3(0.0, 1.35, 0.0)
		glow.light_color = Color(0.12, 0.88, 0.78)
		glow.light_energy = 0.45
		glow.omni_range = 4.0
		glow.shadow_enabled = false
		glow.add_to_group("bio_lights")
		plant.add_child(glow)
	_procedural_props.add_child(plant)
	occupied.append(Vector3(pos2.x, 2.6, pos2.y))
	return true


func _extract_mesh_from_scene(ps: PackedScene) -> Mesh:
	var inst := ps.instantiate()
	var found_mesh: Mesh = null
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			found_mesh = (n as MeshInstance3D).mesh
			break
		for c in n.get_children():
			stack.append(c)
	inst.free()
	return found_mesh


func _extract_flora_data(ps: PackedScene) -> Dictionary:
	var inst := ps.instantiate()
	var found_mesh: Mesh = null
	var found_shape: Shape3D = null
	var found_xform := Transform3D.IDENTITY
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if found_mesh == null and n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			found_mesh = (n as MeshInstance3D).mesh
		if found_shape == null and n is CollisionShape3D and (n as CollisionShape3D).shape != null:
			found_shape = (n as CollisionShape3D).shape
			var cur := n as Node3D
			var acc := Transform3D.IDENTITY
			while cur != null and cur != inst:
				acc = cur.transform * acc
				cur = cur.get_parent() as Node3D
			found_xform = acc
		for c in n.get_children():
			stack.append(c)
	inst.free()
	if found_shape == null:
		var fb := CylinderShape3D.new()
		fb.radius = 0.50
		fb.height = 1.80
		found_shape = fb
		found_xform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.90, 0.0))
	return {"mesh": found_mesh, "shape": found_shape, "xform": found_xform}


func _ensure_grass_meshes() -> void:
	if _grass_meshes.size() == GRASS_SCENES.size():
		return
	_grass_meshes.clear()
	for ps in GRASS_SCENES:
		_grass_meshes.append(_extract_mesh_from_scene(ps))


func _ensure_forest_flora_meshes() -> void:
	var pool: Array[PackedScene] = []
	for ps in KIPAS_SCENES:
		pool.append(ps)
	for ps in SPIRAL_SCENES:
		pool.append(ps)
	for ps in FLUOR_SCENES:
		pool.append(ps)
	for ps in SEMAK_SCENES:
		pool.append(ps)
	if _forest_flora_meshes.size() == pool.size() and _forest_flora_colliders.size() == pool.size():
		return
	_forest_flora_meshes.clear()
	_forest_flora_colliders.clear()
	for ps in pool:
		var data := _extract_flora_data(ps)
		_forest_flora_meshes.append(data["mesh"] as Mesh)
		_forest_flora_colliders.append({"shape": data["shape"], "xform": data["xform"]})


func _build_chunked_multimeshes(
	parent_node: Node3D,
	prefix: String,
	buckets: Array,
	meshes: Array[Mesh],
	num_variants: int,
	vis_end: float,
	colliders: Array[Dictionary] = []
) -> void:
	var use_cols := not colliders.is_empty()
	for cz in range(CHUNK_COUNT):
		for cx in range(CHUNK_COUNT):
			var chunk_col_body: StaticBody3D = null
			if use_cols:
				chunk_col_body = StaticBody3D.new()
				chunk_col_body.name = "%sCol_%d_%d" % [prefix, cx, cz]
				chunk_col_body.collision_layer = 1
				chunk_col_body.collision_mask = 0
			for v_idx in range(num_variants):
				var list: Array = buckets[(cz * CHUNK_COUNT + cx) * num_variants + v_idx]
				if list.is_empty() or meshes[v_idx] == null:
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[v_idx]
				mm.instance_count = list.size()
				var first_xf: Transform3D = list[0]
				var min_p: Vector3 = first_xf.origin
				var max_p: Vector3 = min_p
				var cinfo: Dictionary = colliders[v_idx] if (use_cols and v_idx < colliders.size()) else {}
				var col_shape: Shape3D = cinfo.get("shape", null) as Shape3D
				var col_local_xf: Transform3D = cinfo.get("xform", Transform3D.IDENTITY)
				for k in range(list.size()):
					var xf: Transform3D = list[k]
					mm.set_instance_transform(k, xf)
					min_p = min_p.min(xf.origin)
					max_p = max_p.max(xf.origin)
					if chunk_col_body != null and col_shape != null:
						var cs := CollisionShape3D.new()
						cs.shape = col_shape
						cs.transform = xf * col_local_xf
						chunk_col_body.add_child(cs)
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "%s_%d_%d_v%d" % [prefix, cx, cz, v_idx]
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = vis_end
				mmi.custom_aabb = AABB(min_p - Vector3(2.5, 1.5, 2.5), (max_p - min_p) + Vector3(5.0, 5.0, 5.0))
				parent_node.add_child(mmi)
			if chunk_col_body != null:
				if chunk_col_body.get_child_count() > 0:
					parent_node.add_child(chunk_col_body)
				else:
					chunk_col_body.free()


func _make_grass_transform(pos2: Vector2, yaw: float, xz_scale: float, y_scale: float, slope_blend: float = 0.55, footprint_r: float = 0.35, embed_depth: float = 0.07) -> Transform3D:
	var h_c := _sample_grounded_y(pos2, footprint_r * xz_scale, embed_depth * y_scale)
	var h_rx := sample_mesh_height(pos2.x + 1.0, pos2.y)
	var h_lx := sample_mesh_height(pos2.x - 1.0, pos2.y)
	var h_fz := sample_mesh_height(pos2.x, pos2.y + 1.0)
	var h_bz := sample_mesh_height(pos2.x, pos2.y - 1.0)
	var slope_up := Vector3(h_lx - h_rx, 2.0, h_bz - h_fz).normalized()
	var up := slope_up.lerp(Vector3.UP, slope_blend).normalized()
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := fwd.cross(up).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	fwd = up.cross(right).normalized()
	var basis := Basis(right * xz_scale, up * y_scale, -fwd * xz_scale)
	return Transform3D(basis, Vector3(pos2.x, h_c, pos2.y))


func _rebuild_grass_field(rng: RandomNumberGenerator) -> void:
	if _procedural_grass != null:
		remove_child(_procedural_grass)
		_procedural_grass.queue_free()
		_procedural_grass = null

	_ensure_grass_meshes()
	var num_grass_variants := GRASS_SCENES.size()
	if _grass_meshes.size() < num_grass_variants or _grass_meshes[0] == null:
		return

	var grass_root := Node3D.new()
	grass_root.name = "ProceduralGrassField"
	add_child(grass_root)
	_procedural_grass = grass_root
	_grass_biome_counts = [0, 0, 0, 0]

	var num_chunks := CHUNK_COUNT * CHUNK_COUNT
	var chunk_span := float(CHUNK_CELLS) * TERRAIN_STEP
	var buckets: Array = []
	buckets.resize(num_chunks * num_grass_variants)
	for idx in range(buckets.size()):
		buckets[idx] = [] as Array[Transform3D]

	var push_grass := func(pos2: Vector2, variant: int, s_min: float, s_max: float, y_mult: float = 1.0) -> void:
		if pos2.distance_to(DROPSHIP_POS) < 13.5 or _is_near_any_structure(pos2, 10.5):
			return
		if is_point_in_pond(pos2.x, pos2.y, 0.35) or is_point_in_quicksand(pos2.x, pos2.y, 0.55):
			return
		var biome_here := get_biome_at(pos2.x, pos2.y)
		if variant == GRASS_VARIANT_SAVANNA_TALL and biome_here != BiomeType.SAVANNA:
			return
		var max_h := 23.0 if biome_here == BiomeType.FOREST else (19.0 if biome_here == BiomeType.SAVANNA else 13.5)
		if sample_mesh_height(pos2.x, pos2.y) > max_h:
			return
		var cx := int(floor((pos2.x - TERRAIN_MIN_X) / chunk_span))
		var cz := int(floor((pos2.y - TERRAIN_MIN_Z) / chunk_span))
		if cx < 0 or cx >= CHUNK_COUNT or cz < 0 or cz >= CHUNK_COUNT:
			return
		var sx := rng.randf_range(s_min, s_max)
		var sy := sx * y_mult * rng.randf_range(0.85, 1.22)
		var xform := _make_grass_transform(pos2, rng.randf_range(0.0, TAU), sx, sy)
		var bucket_idx := (cz * CHUNK_COUNT + cx) * num_grass_variants + variant
		(buckets[bucket_idx] as Array).append(xform)
		_grass_biome_counts[biome_here] += 1

	# 1. Lush Wetland Reed Rings around every Pond (thick shore belt around Oasis Lake)
	for p in ponds:
		var center: Vector2 = p["pos"]
		var rad: float = float(p["radius"])
		var is_oasis := bool(p.get("is_oasis", false))
		var ring_count := 160 if is_oasis else 48
		var reach := 16.0 if is_oasis else 8.0
		for _i in range(ring_count):
			var ang := rng.randf_range(0.0, TAU)
			var dist := rad + rng.randf_range(0.65, reach)
			var pos2 := center + Vector2(cos(ang), sin(ang)) * dist
			var variant := 1 if rng.randf() < 0.68 else 0
			push_grass.call(pos2, variant, 0.90 if is_oasis else 0.85, 1.48 if is_oasis else 1.40)

	# 1b. Dense Oasis Meadow Grass encircling Oasis Lake & Oasis Outpost (~600 tufts)
	for _o_idx in range(38):
		var o_ang := rng.randf_range(0.0, TAU)
		var o_dist := _oasis_lake_radius + rng.randf_range(5.0, 56.0)
		var o_anchor := _oasis_pos + Vector2(cos(o_ang), sin(o_ang)) * o_dist
		for _j in range(16):
			var off_ang := rng.randf_range(0.0, TAU)
			var off_d := sqrt(rng.randf()) * 16.0
			var gp := o_anchor + Vector2(cos(off_ang), sin(off_ang)) * off_d
			var roll := rng.randf()
			var variant := 2 if roll < 0.34 else (GRASS_VARIANT_MEDIUM if roll < 0.60 else (1 if roll < 0.82 else 0))
			push_grass.call(gp, variant, 0.85, 1.42)

	# 2. Dense Stratified Savanna Grasslands (2.8m anti-overlap sub-grid across all Savanna)
	var sav_outer := 14.0
	var sav_sub := 2.8
	var sav_z := -960.0
	while sav_z < 960.0:
		var sav_x := -960.0
		while sav_x < 960.0:
			var block_c := Vector2(sav_x + sav_outer * 0.5, sav_z + sav_outer * 0.5)
			if block_c.distance_to(DROPSHIP_POS) <= VALLEY_PLAYABLE_RADIUS - 12.0:
				var has_sav := (
					get_biome_at(block_c.x, block_c.y) == BiomeType.SAVANNA
					or get_biome_at(sav_x, sav_z) == BiomeType.SAVANNA
					or get_biome_at(sav_x + sav_outer, sav_z) == BiomeType.SAVANNA
					or get_biome_at(sav_x, sav_z + sav_outer) == BiomeType.SAVANNA
					or get_biome_at(sav_x + sav_outer, sav_z + sav_outer) == BiomeType.SAVANNA
				)
				if has_sav:
					var ch_sav := sample_mesh_height(block_c.x, block_c.y)
					if ch_sav <= 20.5 and absf(sample_mesh_height(block_c.x + 2.0, block_c.y) - ch_sav) <= 2.4 and absf(sample_mesh_height(block_c.x, block_c.y + 2.0) - ch_sav) <= 2.4:
						for sz_i in range(5):
							for sx_i in range(5):
								var gp := Vector2(
									sav_x + (float(sx_i) + 0.5) * sav_sub + rng.randf_range(-0.52, 0.52),
									sav_z + (float(sz_i) + 0.5) * sav_sub + rng.randf_range(-0.52, 0.52)
								)
								if get_biome_at(gp.x, gp.y) != BiomeType.SAVANNA:
									continue
								var roll_s := rng.randf()
								if roll_s < 0.34:
									push_grass.call(gp, GRASS_VARIANT_SAVANNA_TALL, 0.90, 1.34)
								elif roll_s < 0.64:
									push_grass.call(gp, GRASS_VARIANT_MEDIUM, 0.88, 1.28)
								elif roll_s < 0.86:
									push_grass.call(gp, 2, 0.86, 1.26)
								else:
									push_grass.call(gp, 0, 0.84, 1.22)
			sav_x += sav_outer
		sav_z += sav_outer

	# 3. Full-Coverage Forest Floor Undergrowth Grass across every Forest slope & clearing
	var fg_step := 22.0
	var fg_z := -960.0
	while fg_z <= 960.0:
		var fg_x := -960.0
		while fg_x <= 960.0:
			var cell_pt := Vector2(fg_x, fg_z)
			if _is_valid_forest_spot(cell_pt, 14.0, 10.5, 0.4, 23.0, 2.2):
				for _j in range(6):
					var gp := cell_pt + Vector2(rng.randf_range(-10.5, 10.5), rng.randf_range(-10.5, 10.5))
					if get_biome_at(gp.x, gp.y) != BiomeType.FOREST:
						continue
					var roll_fg := rng.randf()
					var variant := 2 if roll_fg < 0.28 else (GRASS_VARIANT_MEDIUM if roll_fg < 0.52 else (1 if roll_fg < 0.78 else 0))
					push_grass.call(gp, variant, 0.85, 1.44)
			fg_x += fg_step
		fg_z += fg_step

	# 4. Plains Sparse Hardy Scrub Tufts (~180 scattered tufts)
	for _p_idx in range(180):
		var gp := _pick_clear_biome_point(rng, BiomeType.PLAINS, 35.0, 850.0, 13.0, 2.0, 2.0)
		push_grass.call(gp, 0, 0.65, 1.05, 0.85)

	# 4b. Near-Spawn Living Grass & Reed Clearing (ranges from patchy arid scrub to lush swaying meadow!)
	var spawn_grass_n := 85 if spawn_lushness == 0 else (280 if spawn_lushness == 1 else 560)
	for _sg_i in range(spawn_grass_n):
		var s_ang := rng.randf_range(0.0, TAU)
		var s_dist := lerpf(13.8, 52.0, sqrt(rng.randf()))
		var sgp := DROPSHIP_POS + Vector2(cos(s_ang), sin(s_ang)) * s_dist
		if spawn_lushness == 0:
			push_grass.call(sgp, 0, 0.62, 0.96, 0.82)
		else:
			var r_v := rng.randf()
			var var_g := 2 if r_v < 0.34 else (GRASS_VARIANT_MEDIUM if r_v < 0.58 else (1 if r_v < 0.80 else 0))
			push_grass.call(sgp, var_g, 0.86, 1.44)

	# 5. Materialize MultiMeshInstance3D per non-empty (chunk, variant)
	_build_chunked_multimeshes(grass_root, "GrassChunk", buckets, _grass_meshes, num_grass_variants, 220.0)


func _rebuild_forest_undergrowth_multimesh(rng: RandomNumberGenerator) -> void:
	if _procedural_forest_mm != null:
		remove_child(_procedural_forest_mm)
		_procedural_forest_mm.queue_free()
		_procedural_forest_mm = null

	_ensure_forest_flora_meshes()
	var num_variants := _forest_flora_meshes.size()
	if num_variants == 0:
		return

	var forest_mm_root := Node3D.new()
	forest_mm_root.name = "ProceduralForestUndergrowth"
	add_child(forest_mm_root)
	_procedural_forest_mm = forest_mm_root
	_forest_mm_count = 0

	var num_chunks := CHUNK_COUNT * CHUNK_COUNT
	var chunk_span := float(CHUNK_CELLS) * TERRAIN_STEP
	var buckets: Array = []
	buckets.resize(num_chunks * num_variants)
	for idx in range(buckets.size()):
		buckets[idx] = [] as Array[Transform3D]

	# Populate full-coverage multi-layered alien jungle floor across all Forest terrain + thick Oasis ring
	var ug_step := 24.0
	var ug_z := -960.0
	while ug_z <= 960.0:
		var ug_x := -960.0
		while ug_x <= 960.0:
			var cell_pt := Vector2(ug_x, ug_z)
			if _is_valid_forest_spot(cell_pt, 22.0, 12.5, 1.5, 23.0, 2.0):
				for _k in range(5):
					var fp := cell_pt + Vector2(rng.randf_range(-11.5, 11.5), rng.randf_range(-11.5, 11.5))
					if not _is_valid_forest_spot(fp, 22.0, 12.5, 1.5, 23.0, 2.0):
						continue
					var cx := int(floor((fp.x - TERRAIN_MIN_X) / chunk_span))
					var cz := int(floor((fp.y - TERRAIN_MIN_Z) / chunk_span))
					if cx < 0 or cx >= CHUNK_COUNT or cz < 0 or cz >= CHUNK_COUNT:
						continue
					var v_idx := rng.randi() % num_variants
					var sc := rng.randf_range(0.76, 1.42)
					var xform := _make_grass_transform(fp, rng.randf_range(0.0, TAU), sc, sc, 0.85, 0.70, 0.13)
					var bucket_idx := (cz * CHUNK_COUNT + cx) * num_variants + v_idx
					(buckets[bucket_idx] as Array).append(xform)
					_forest_mm_count += 1
			ug_x += ug_step
		ug_z += ug_step

	for _og in range(45):
		var o_ang := rng.randf_range(0.0, TAU)
		var o_dist := _oasis_lake_radius + rng.randf_range(3.5, 58.0)
		var anchor := _oasis_pos + Vector2(cos(o_ang), sin(o_ang)) * o_dist
		var count_here := rng.randi_range(14, 20)
		for _k in range(count_here):
			var off_ang := rng.randf_range(0.0, TAU)
			var off_d := sqrt(rng.randf()) * rng.randf_range(6.0, 18.0)
			var fp := anchor + Vector2(cos(off_ang), sin(off_ang)) * off_d
			if fp.distance_to(DROPSHIP_POS) < 22.0 or _is_near_any_structure(fp, 12.5):
				continue
			if is_point_in_pond(fp.x, fp.y, 1.5) or is_point_in_quicksand(fp.x, fp.y, 1.0) or sample_height(fp.x, fp.y) > 12.2:
				continue
			var cx := int(floor((fp.x - TERRAIN_MIN_X) / chunk_span))
			var cz := int(floor((fp.y - TERRAIN_MIN_Z) / chunk_span))
			if cx < 0 or cx >= CHUNK_COUNT or cz < 0 or cz >= CHUNK_COUNT:
				continue
			var v_idx := rng.randi() % num_variants
			var sc := rng.randf_range(0.76, 1.42)
			var xform := _make_grass_transform(fp, rng.randf_range(0.0, TAU), sc, sc, 0.85, 0.70, 0.13)
			var bucket_idx := (cz * CHUNK_COUNT + cx) * num_variants + v_idx
			(buckets[bucket_idx] as Array).append(xform)
			_forest_mm_count += 1

	# Also enrich near-spawn floor undergrowth on Moderate/Lush seeds so ship surroundings feel alive!
	var spawn_ug := 0 if spawn_lushness == 0 else (75 if spawn_lushness == 1 else 190)
	for _su in range(spawn_ug):
		var ang := rng.randf_range(0.0, TAU)
		var dist := lerpf(15.0, 52.0, sqrt(rng.randf()))
		var fp := DROPSHIP_POS + Vector2(cos(ang), sin(ang)) * dist
		if _is_near_any_structure(fp, 11.0) or is_point_in_pond(fp.x, fp.y, 1.4) or is_point_in_quicksand(fp.x, fp.y, 1.2) or sample_height(fp.x, fp.y) > 12.2:
			continue
		var cx := int(floor((fp.x - TERRAIN_MIN_X) / chunk_span))
		var cz := int(floor((fp.y - TERRAIN_MIN_Z) / chunk_span))
		if cx < 0 or cx >= CHUNK_COUNT or cz < 0 or cz >= CHUNK_COUNT:
			continue
		var v_idx := rng.randi() % num_variants
		var sc := rng.randf_range(0.76, 1.38)
		var xform := _make_grass_transform(fp, rng.randf_range(0.0, TAU), sc, sc, 0.85, 0.70, 0.13)
		var bucket_idx := (cz * CHUNK_COUNT + cx) * num_variants + v_idx
		(buckets[bucket_idx] as Array).append(xform)
		_forest_mm_count += 1

	_build_chunked_multimeshes(forest_mm_root, "ForestFloraChunk", buckets, _forest_flora_meshes, num_variants, 250.0, _forest_flora_colliders)


func get_firefly_count() -> int:
	return _firefly_count


func get_firefly_biome_counts() -> Array[int]:
	return _firefly_biome_counts.duplicate()


func get_firefly_activity() -> float:
	return _firefly_activity


func is_fireflies_active() -> bool:
	return _firefly_activity > 0.005


func _ensure_firefly_visual() -> void:
	if _firefly_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform float firefly_activity : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float t = TIME * (0.72 + v_custom.w * 0.48) + v_custom.x * 6.283185;
	float blink = pow(max(0.0, sin(TIME * (1.25 + v_custom.w * 0.95) + v_custom.y * 6.283185) * 0.5 + 0.5), 2.4);
	float pulse = mix(0.22, 1.45, blink) * firefly_activity;
	VERTEX = VERTEX * pulse + vec3(
		sin(t) * 0.95,
		sin(t * 1.41 + 1.1) * 0.48,
		cos(t * 0.87 + 2.3) * 0.95
	);
}

void fragment() {
	vec3 col_savanna = vec3(1.0, 0.84, 0.24);
	vec3 col_forest = vec3(0.56, 1.0, 0.30);
	vec3 glow_col = mix(col_savanna, col_forest, v_custom.z);
	float blink = pow(max(0.0, sin(TIME * (1.25 + v_custom.w * 0.95) + v_custom.y * 6.283185) * 0.5 + 0.5), 2.4);
	float lum = (0.28 + 1.85 * blink) * firefly_activity;
	ALBEDO = glow_col * lum;
	ALPHA = clamp(lum, 0.0, 1.0);
}
"""
		_firefly_mat = ShaderMaterial.new()
		_firefly_mat.shader = sh
	if _firefly_mesh == null:
		_firefly_mesh = SphereMesh.new()
		_firefly_mesh.radius = 0.048
		_firefly_mesh.height = 0.096
		_firefly_mesh.radial_segments = 6
		_firefly_mesh.rings = 3
		_firefly_mesh.material = _firefly_mat


func _rebuild_fireflies(rng: RandomNumberGenerator) -> void:
	if _procedural_fireflies != null:
		remove_child(_procedural_fireflies)
		_procedural_fireflies.queue_free()
		_procedural_fireflies = null

	_ensure_firefly_visual()
	var ff_root := Node3D.new()
	ff_root.name = "ProceduralFireflies"
	add_child(ff_root)
	_procedural_fireflies = ff_root
	_firefly_count = 0
	_firefly_biome_counts = [0, 0, 0, 0]

	var num_chunks := CHUNK_COUNT * CHUNK_COUNT
	var chunk_span := float(CHUNK_CELLS) * TERRAIN_STEP
	var xf_buckets: Array = []
	var data_buckets: Array = []
	xf_buckets.resize(num_chunks)
	data_buckets.resize(num_chunks)
	for idx in range(num_chunks):
		xf_buckets[idx] = [] as Array[Transform3D]
		data_buckets[idx] = [] as Array[Color]

	var ff_step := 20.0
	var ff_z := -960.0
	while ff_z <= 960.0:
		var ff_x := -960.0
		while ff_x <= 960.0:
			var cell_c := Vector2(ff_x, ff_z)
			if cell_c.distance_to(DROPSHIP_POS) <= VALLEY_PLAYABLE_RADIUS - 18.0:
				var c_biome := get_biome_at(cell_c.x, cell_c.y)
				if c_biome == BiomeType.SAVANNA or c_biome == BiomeType.FOREST:
					for _k in range(3):
						var fp := cell_c + Vector2(rng.randf_range(-9.5, 9.5), rng.randf_range(-9.5, 9.5))
						var b_here := get_biome_at(fp.x, fp.y)
						if b_here != BiomeType.SAVANNA and b_here != BiomeType.FOREST:
							continue
						if fp.distance_to(DROPSHIP_POS) < 15.0 or _is_near_any_structure(fp, 10.5):
							continue
						if is_point_in_pond(fp.x, fp.y, 1.0) or is_point_in_quicksand(fp.x, fp.y, 0.8):
							continue
						var h := sample_mesh_height(fp.x, fp.y)
						if h > 23.0:
							continue
						var cx := int(floor((fp.x - TERRAIN_MIN_X) / chunk_span))
						var cz := int(floor((fp.y - TERRAIN_MIN_Z) / chunk_span))
						if cx < 0 or cx >= CHUNK_COUNT or cz < 0 or cz >= CHUNK_COUNT:
							continue
						var b_idx := cz * CHUNK_COUNT + cx
						var hover_y := h + rng.randf_range(0.65, 3.45)
						(xf_buckets[b_idx] as Array).append(Transform3D(Basis.IDENTITY, Vector3(fp.x, hover_y, fp.y)))
						var tint_w := 0.0 if b_here == BiomeType.SAVANNA else 1.0
						(data_buckets[b_idx] as Array).append(Color(rng.randf(), rng.randf(), tint_w, rng.randf()))
						_firefly_biome_counts[b_here] += 1
						_firefly_count += 1
			ff_x += ff_step
		ff_z += ff_step

	for cz in range(CHUNK_COUNT):
		for cx in range(CHUNK_COUNT):
			var b_idx := cz * CHUNK_COUNT + cx
			var xfs: Array = xf_buckets[b_idx]
			var dts: Array = data_buckets[b_idx]
			if xfs.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = _firefly_mesh
			mm.instance_count = xfs.size()
			var min_p: Vector3 = (xfs[0] as Transform3D).origin
			var max_p: Vector3 = min_p
			for i in range(xfs.size()):
				var xf: Transform3D = xfs[i]
				mm.set_instance_transform(i, xf)
				mm.set_instance_custom_data(i, dts[i] as Color)
				min_p = min_p.min(xf.origin)
				max_p = max_p.max(xf.origin)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "FireflyChunk_%d_%d" % [cx, cz]
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 115.0
			mmi.custom_aabb = AABB(min_p - Vector3(2.0, 2.0, 2.0), (max_p - min_p) + Vector3(4.0, 4.0, 4.0))
			ff_root.add_child(mmi)

	_update_fireflies_for_hour(get_time_hours())


func _update_fireflies_for_hour(hour: float) -> void:
	var h := fposmod(hour, 24.0)
	_firefly_activity = maxf(smoothstep(17.8, 19.0, h), 1.0 - smoothstep(4.6, 5.8, h))
	if _firefly_mat != null:
		_firefly_mat.set_shader_parameter("firefly_activity", _firefly_activity)
	if _procedural_fireflies != null:
		_procedural_fireflies.visible = _firefly_activity > 0.005


func _refresh_bio_lights() -> void:
	_bio_lights.clear()
	if not is_inside_tree() or get_tree() == null:
		return
	for node in get_tree().get_nodes_in_group("bio_lights"):
		if node is OmniLight3D and is_ancestor_of(node):
			_bio_lights.append(node)


func get_sun_direction(hour: float = -1.0) -> Vector3:
	var h := hour if hour >= 0.0 else get_time_hours()
	var day_t := clampf((h - 6.0) / 12.5, 0.0, 1.0)
	var sun_x := lerpf(165.0, -165.0, day_t)
	var sun_y := maxf(12.0, sin(day_t * PI) * 165.0 + 12.0)
	var sun_z := lerpf(-60.0, -140.0, 0.5 + 0.5 * cos(day_t * PI))
	return Vector3(sun_x, sun_y, sun_z).normalized()


func _apply_atmosphere(_t: float) -> void:
	if world_env == null:
		return
	var env := world_env.environment
	if env == null:
		return

	var hour := get_time_hours()
	var s0: Dictionary = ATMO_STOPS[0]
	var s1: Dictionary = ATMO_STOPS[ATMO_STOPS.size() - 1]
	for idx in range(ATMO_STOPS.size() - 1):
		var a: Dictionary = ATMO_STOPS[idx]
		var b: Dictionary = ATMO_STOPS[idx + 1]
		if hour <= float(b["hour"]) or idx == ATMO_STOPS.size() - 2:
			s0 = a
			s1 = b
			break

	var h0 := float(s0["hour"])
	var h1 := float(s1["hour"])
	var k := clampf((hour - h0) / maxf(0.01, h1 - h0), 0.0, 1.0)

	var sky_top := (s0["sky_top"] as Color).lerp(s1["sky_top"], k)
	var sky_horizon := (s0["sky_horizon"] as Color).lerp(s1["sky_horizon"], k)
	var ground_horizon := (s0["ground_horizon"] as Color).lerp(s1["ground_horizon"], k)
	var amb_col := (s0["ambient"] as Color).lerp(s1["ambient"], k)
	var amb_e := lerpf(float(s0["ambient_energy"]), float(s1["ambient_energy"]), k)
	var fog_col := (s0["fog"] as Color).lerp(s1["fog"], k)
	var fog_d := lerpf(float(s0["fog_density"]), float(s1["fog_density"]), k)
	var sun_col := (s0["sun"] as Color).lerp(s1["sun"], k)
	var sun_e := lerpf(float(s0["sun_energy"]), float(s1["sun_energy"]), k)

	var base := {"sky_top": sky_top, "sky_horizon": sky_horizon, "ground_horizon": ground_horizon, "amb_col": amb_col, "amb_e": amb_e, "fog_col": fog_col, "fog_d": fog_d, "sun_col": sun_col, "sun_e": sun_e}
	var weather_profile := _mixed_weather_atmosphere(base, get_weather_weights())
	sky_top = weather_profile["sky_top"]
	sky_horizon = weather_profile["sky_horizon"]
	ground_horizon = weather_profile["ground_horizon"]
	amb_col = weather_profile["amb_col"]
	amb_e = weather_profile["amb_e"]
	fog_col = weather_profile["fog_col"]
	fog_d = weather_profile["fog_d"]
	sun_col = weather_profile["sun_col"]
	sun_e = weather_profile["sun_e"]
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
	if sky_mat != null:
		sky_mat.sky_top_color = sky_top
		sky_mat.sky_horizon_color = sky_horizon
		sky_mat.ground_horizon_color = ground_horizon

	var cam := get_viewport().get_camera_3d() if is_inside_tree() and get_viewport() != null else null
	var viewer_pos := cam.global_position if cam != null else (dropship_sar.global_position + Vector3(0.0, 2.0, 0.0) if dropship_sar != null else Vector3.ZERO)
	var viewer_y := viewer_pos.y
	var high_alt_fog := smoothstep(18.0, 92.0, viewer_y)
	if high_alt_fog > 0.0:
		var cloud_mist := sky_horizon.lerp(Color(0.86, 0.88, 0.92), 0.48)
		fog_col = fog_col.lerp(cloud_mist, high_alt_fog * 0.82)
		fog_d = maxf(fog_d, lerpf(fog_d, 0.058, high_alt_fog))

	var radial_cam := get_perimeter_radial_dist(viewer_pos)
	var toxic_warn_fog := smoothstep(VALLEY_PLAYABLE_RADIUS - 18.0, TOXIC_WARNING_OUTER_RADIUS, radial_cam)
	var toxic_fatal_fog := smoothstep(TOXIC_WARNING_OUTER_RADIUS, TOXIC_FATAL_OUTER_RADIUS, radial_cam)
	if toxic_warn_fog > 0.0:
		var warn_col := Color(0.36, 0.34, 0.14)
		var fatal_col := Color(0.18, 0.28, 0.09)
		fog_col = fog_col.lerp(warn_col, toxic_warn_fog * 0.86).lerp(fatal_col, toxic_fatal_fog * 0.82)
		sky_horizon = sky_horizon.lerp(warn_col, toxic_warn_fog * 0.72).lerp(fatal_col, toxic_fatal_fog * 0.78)
		ground_horizon = ground_horizon.lerp(warn_col, toxic_warn_fog * 0.72).lerp(fatal_col, toxic_fatal_fog * 0.78)
		amb_col = amb_col.lerp(Color(0.42, 0.46, 0.18), toxic_warn_fog * 0.65).lerp(Color(0.24, 0.34, 0.12), toxic_fatal_fog * 0.70)
		fog_d = maxf(fog_d, lerpf(0.012, 0.042, toxic_warn_fog) + toxic_fatal_fog * 0.062)
		if sky_mat != null:
			sky_mat.sky_horizon_color = sky_horizon
			sky_mat.ground_horizon_color = ground_horizon

	env.ambient_light_color = amb_col
	env.ambient_light_energy = amb_e
	env.fog_light_color = fog_col
	env.fog_density = fog_d
	env.fog_sky_affect = lerpf(lerpf(0.25, 0.92, high_alt_fog), 0.94, maxf(toxic_warn_fog * 0.8, toxic_fatal_fog))

	sun_light.light_color = sun_col
	sun_light.light_energy = sun_e

	var sun_dir := get_sun_direction(hour)
	var light_origin := sun_dir * 220.0

	if exit_supernova_blast > 0.0:
		var bu := clampf(exit_supernova_blast, 0.0, 1.0)
		var blaze_col := Color(1.0, 0.60, 0.24).lerp(Color(0.95, 0.99, 1.0), smoothstep(0.18, 0.88, bu))
		sky_top = sky_top.lerp(blaze_col, bu * 0.94)
		sky_horizon = sky_horizon.lerp(blaze_col, minf(1.0, bu * 1.15))
		ground_horizon = ground_horizon.lerp(blaze_col, minf(1.0, bu * 1.10))
		if sky_mat != null:
			sky_mat.sky_top_color = sky_top
			sky_mat.sky_horizon_color = sky_horizon
			sky_mat.ground_horizon_color = ground_horizon
		env.ambient_light_color = amb_col.lerp(blaze_col, bu * 0.92)
		env.ambient_light_energy = lerpf(amb_e, 4.8, bu)
		env.fog_light_color = fog_col.lerp(blaze_col, bu * 0.95)
		env.fog_density = lerpf(fog_d, 0.015, bu)
		env.glow_intensity = lerpf(0.7, 1.85, bu)
		env.glow_bloom = lerpf(0.0, 0.56, bu)
		sun_col = sun_col.lerp(Color(0.92, 0.97, 1.0), bu * 0.95)
		sun_e = lerpf(sun_e, 9.5, bu)
		sun_light.light_color = sun_col
		sun_light.light_energy = sun_e
		light_origin = exit_supernova_origin
	elif exit_supernova_collapse > 0.0:
		var cu := clampf(exit_supernova_collapse, 0.0, 1.0)
		sky_top = sky_top.lerp(Color(0.04, 0.03, 0.08), cu * 0.68)
		sky_horizon = sky_horizon.lerp(Color(0.28, 0.07, 0.08), cu * 0.55)
		ground_horizon = ground_horizon.lerp(Color(0.14, 0.04, 0.05), cu * 0.55)
		if sky_mat != null:
			sky_mat.sky_top_color = sky_top
			sky_mat.sky_horizon_color = sky_horizon
			sky_mat.ground_horizon_color = ground_horizon
		env.ambient_light_color = amb_col.lerp(Color(0.32, 0.22, 0.28), cu * 0.45)
		env.ambient_light_energy = lerpf(amb_e, amb_e * 0.62, cu)
		env.fog_light_color = fog_col.lerp(Color(0.18, 0.08, 0.10), cu * 0.50)
		sun_e = lerpf(sun_e, sun_e * 0.55, cu)
		sun_light.light_energy = sun_e
		env.glow_intensity = 0.7
		env.glow_bloom = 0.0
	else:
		env.glow_intensity = 0.7
		env.glow_bloom = 0.0

	sun_light.look_at_from_position(light_origin, Vector3.ZERO, Vector3.UP)

	var bio_energy := lerpf(float(s0["bio_energy"]), float(s1["bio_energy"]), k)
	for light in _bio_lights:
		if is_instance_valid(light):
			light.light_energy = bio_energy
	_update_fireflies_for_hour(hour)

	if _cloud_mat != null:
		var cloud_day := sky_horizon.lerp(sun_col, clampf(sun_e * 0.35, 0.10, 0.55))
		var storm_flash := lightning_flash * get_weather_weight(WeatherType.THUNDERSTORM)
		var cloud_flash := cloud_day.lerp(Color(0.86, 0.94, 1.0), clampf(storm_flash * 0.85, 0.0, 1.0))
		_cloud_mat.albedo_color = Color(cloud_flash.r, cloud_flash.g, cloud_flash.b, 0.90)
		_cloud_mat.emission = cloud_flash * (0.42 + storm_flash * 1.35)
		_cloud_mat.emission_energy_multiplier = 0.25 + clampf(sun_e * 0.18, 0.0, 0.25) + storm_flash * 2.35


func _mixed_weather_atmosphere(base: Dictionary, weights: PackedFloat32Array) -> Dictionary:
	var result: Dictionary = {}
	var accumulated := 0.0
	for i in range(WEATHER_KIND_COUNT):
		var weight := weights[i]
		if weight <= 0.000001:
			continue
		var profile := _weather_atmosphere_profile(base, i)
		if accumulated <= 0.000001:
			result = profile
		else:
			var part := weight / (accumulated + weight)
			for key in result:
				if result[key] is Color:
					result[key] = (result[key] as Color).lerp(profile[key], part)
				else:
					result[key] = lerpf(float(result[key]), float(profile[key]), part)
		accumulated += weight
	return result if not result.is_empty() else base


func _weather_atmosphere_profile(base: Dictionary, weather_type: int) -> Dictionary:
	var sky_top: Color = base["sky_top"]
	var sky_horizon: Color = base["sky_horizon"]
	var ground_horizon: Color = base["ground_horizon"]
	var amb_col: Color = base["amb_col"]
	var amb_e: float = base["amb_e"]
	var fog_col: Color = base["fog_col"]
	var fog_d: float = base["fog_d"]
	var sun_col: Color = base["sun_col"]
	var sun_e: float = base["sun_e"]
	var night_tint := clampf(amb_e / 0.55, 0.025, 1.0)
	match weather_type:
		WeatherType.HOT:
			sky_top = sky_top.lerp(Color(0.54, 0.34, 0.16) * night_tint, 0.55)
			sky_horizon = sky_horizon.lerp(Color(0.98, 0.64, 0.28) * night_tint, 0.72)
			ground_horizon = ground_horizon.lerp(Color(0.68, 0.38, 0.18) * night_tint, 0.68)
			amb_col = amb_col.lerp(Color(0.84, 0.56, 0.32) * night_tint, 0.55)
			fog_col = fog_col.lerp(Color(0.86, 0.54, 0.26) * night_tint, 0.75)
			fog_d = maxf(fog_d, 0.0058)
			sun_col = sun_col.lerp(Color(1.0, 0.80, 0.44), 0.70)
			sun_e *= 1.38
		WeatherType.RAIN:
			sky_top = sky_top.lerp(Color(0.11, 0.15, 0.22) * night_tint, 0.74)
			sky_horizon = sky_horizon.lerp(Color(0.24, 0.30, 0.38) * night_tint, 0.76)
			ground_horizon = ground_horizon.lerp(Color(0.14, 0.18, 0.24) * night_tint, 0.74)
			amb_col = amb_col.lerp(Color(0.32, 0.40, 0.50) * night_tint, 0.66)
			amb_e *= 0.82
			fog_col = fog_col.lerp(Color(0.22, 0.28, 0.35) * night_tint, 0.78)
			fog_d = maxf(fog_d, 0.0105)
			sun_col = sun_col.lerp(Color(0.60, 0.70, 0.82), 0.65)
			sun_e *= 0.42
		WeatherType.THUNDERSTORM:
			sky_top = sky_top.lerp(Color(0.05, 0.07, 0.12) * night_tint, 0.85).lerp(Color(0.72, 0.84, 1.0), lightning_flash * 0.72)
			sky_horizon = sky_horizon.lerp(Color(0.14, 0.18, 0.26) * night_tint, 0.84).lerp(Color(0.84, 0.92, 1.0), lightning_flash * 0.76)
			ground_horizon = ground_horizon.lerp(Color(0.08, 0.10, 0.15) * night_tint, 0.82).lerp(Color(0.48, 0.58, 0.72), lightning_flash * 0.55)
			amb_col = amb_col.lerp(Color(0.22, 0.28, 0.40) * night_tint, 0.74).lerp(Color(0.78, 0.88, 1.0), lightning_flash * 0.65)
			amb_e = amb_e * 0.64 + lightning_flash * 2.15
			fog_col = fog_col.lerp(Color(0.13, 0.17, 0.24) * night_tint, 0.84).lerp(Color(0.68, 0.80, 0.96), lightning_flash * 0.65)
			fog_d = maxf(fog_d, 0.0135)
			sun_col = sun_col.lerp(Color(0.72, 0.84, 1.0), 0.80)
			sun_e = sun_e * 0.26 + lightning_flash * 5.6
		WeatherType.SNOW:
			sky_top = sky_top.lerp(Color(0.42, 0.50, 0.62) * night_tint, 0.70)
			sky_horizon = sky_horizon.lerp(Color(0.74, 0.80, 0.88) * night_tint, 0.78)
			ground_horizon = ground_horizon.lerp(Color(0.56, 0.64, 0.74) * night_tint, 0.74)
			amb_col = amb_col.lerp(Color(0.68, 0.76, 0.86) * night_tint, 0.72)
			amb_e = amb_e * 1.12
			fog_col = fog_col.lerp(Color(0.70, 0.78, 0.86) * night_tint, 0.80)
			fog_d = maxf(fog_d, 0.0130)
			sun_col = sun_col.lerp(Color(0.84, 0.90, 0.98), 0.70)
			sun_e *= 0.68
		WeatherType.FOGGY:
			sky_top = sky_top.lerp(Color(0.03, 0.04, 0.05) * night_tint, 0.92)
			sky_horizon = sky_horizon.lerp(Color(0.06, 0.075, 0.09) * night_tint, 0.92)
			ground_horizon = ground_horizon.lerp(Color(0.035, 0.045, 0.055) * night_tint, 0.92)
			amb_col = amb_col.lerp(Color(0.07, 0.085, 0.10) * night_tint, 0.90)
			amb_e *= 0.10
			fog_col = fog_col.lerp(Color(0.055, 0.07, 0.085) * night_tint, 0.92)
			fog_d = maxf(fog_d, 0.0380)
			sun_col = sun_col.lerp(Color(0.28, 0.34, 0.38), 0.80)
			sun_e *= 0.06

	return {"sky_top": sky_top, "sky_horizon": sky_horizon, "ground_horizon": ground_horizon, "amb_col": amb_col, "amb_e": amb_e, "fog_col": fog_col, "fog_d": fog_d, "sun_col": sun_col, "sun_e": sun_e}


func _ensure_weather_fx() -> void:
	if _weather_fx_root != null and is_instance_valid(_weather_fx_root):
		return
	var root_fx := Node3D.new()
	root_fx.name = "ProceduralWeatherFX"
	add_child(root_fx)
	_weather_fx_root = root_fx

	# 0. GPU Heightfield Roof & Canopy Collider so rain/snow stop cleanly on wide roofs & terrain
	var hf := GPUParticlesCollisionHeightField3D.new()
	hf.name = "WeatherRoofCollider"
	hf.size = Vector3(96.0, 44.0, 96.0)
	hf.position = Vector3(0.0, -9.0, 0.0)
	hf.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
	hf.follow_camera_enabled = false
	hf.heightfield_mask = 1
	root_fx.add_child(hf)
	_weather_heightfield = hf

	# 1. Falling Rain Streaks (wide near/mid area + far valley curtain)
	_rain_particles = _make_weather_particles(
		"RainParticles",
		1600,
		Vector3(88.0, 1.2, 88.0),
		Vector3(0.9, -24.0, 0.4),
		1.55,
		Vector3(0.036, 0.48, 0.036),
		Color(0.68, 0.82, 0.98, 0.72),
		false,
		0.28,
		true,
	)
	root_fx.add_child(_rain_particles)

	_rain_far_particles = _make_weather_particles(
		"RainFarCurtain",
		1100,
		Vector3(192.0, 2.5, 192.0),
		Vector3(1.2, -26.0, 0.6),
		1.95,
		Vector3(0.070, 0.90, 0.070),
		Color(0.62, 0.76, 0.92, 0.36),
		false,
		0.0,
		false,
		40.0,
	)
	root_fx.add_child(_rain_far_particles)

	# 2. Steady Downward Falling Snowflakes (wide local field + distant horizon flurries, no swirling)
	_snow_particles = _make_weather_particles(
		"SnowParticles",
		1450,
		Vector3(86.0, 2.0, 86.0),
		Vector3(0.45, -5.2, 0.25),
		6.2,
		Vector3(0.095, 0.095, 0.095),
		Color(0.92, 0.96, 1.0, 0.88),
		false,
		0.18,
		true,
		0.0,
		-0.75,
	)
	root_fx.add_child(_snow_particles)

	_snow_far_particles = _make_weather_particles(
		"SnowFarParticles",
		700,
		Vector3(184.0, 3.5, 184.0),
		Vector3(0.6, -5.6, 0.35),
		6.8,
		Vector3(0.16, 0.16, 0.16),
		Color(0.90, 0.95, 1.0, 0.44),
		false,
		0.0,
		false,
		38.0,
		-0.75,
	)
	root_fx.add_child(_snow_far_particles)

	# 3. Desert Heatwave Blowing Dust Motes (wide horizon coverage)
	_heat_dust_particles = _make_weather_particles(
		"HeatDustParticles",
		520,
		Vector3(82.0, 12.0, 82.0),
		Vector3(7.5, -0.35, 2.6),
		3.4,
		Vector3(0.08, 0.055, 0.08),
		Color(0.96, 0.70, 0.36, 0.56),
		false,
		0.14,
		true,
	)
	root_fx.add_child(_heat_dust_particles)

	# 4. Jagged Lightning Bolt Mesh
	var bolt := MeshInstance3D.new()
	bolt.name = "LightningBoltFX"
	bolt.visible = false
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b_mat := StandardMaterial3D.new()
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b_mat.albedo_color = Color(0.84, 0.94, 1.0, 1.0)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.75, 0.90, 1.0)
	b_mat.emission_energy_multiplier = 4.5
	bolt.material_override = b_mat
	add_child(bolt)
	_lightning_bolt = bolt
	_sync_weather_emitters()


func _make_weather_particles(
	p_name: String,
	p_amount: int,
	box_ext: Vector3,
	vel_dir: Vector3,
	p_lifetime: float,
	drop_size: Vector3,
	col: Color,
	turbulent: bool,
	col_size: float = 0.22,
	enable_collision: bool = true,
	ring_inner_radius: float = 0.0,
	gravity_y: float = 0.0
) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = p_name
	gp.amount = p_amount
	gp.lifetime = p_lifetime
	gp.preprocess = 0.0
	gp.local_coords = false
	gp.collision_base_size = col_size
	var travel := vel_dir * p_lifetime + Vector3(0.0, 0.5 * absf(gravity_y) * p_lifetime * p_lifetime, 0.0)
	var aabb_half := box_ext * 0.5 + travel.abs() + Vector3(8.0, 8.0, 8.0)
	gp.visibility_aabb = AABB(-aabb_half, aabb_half * 2.0)
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.emitting = false

	var pm := ParticleProcessMaterial.new()
	if ring_inner_radius > 0.0:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_height = box_ext.y
		pm.emission_ring_radius = box_ext.x * 0.5
		pm.emission_ring_inner_radius = ring_inner_radius
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = box_ext * 0.5
	pm.direction = vel_dir.normalized()
	pm.initial_velocity_min = vel_dir.length() * 0.85
	pm.initial_velocity_max = vel_dir.length() * 1.15
	pm.gravity = Vector3(0.0, gravity_y, 0.0)
	pm.spread = 5.5 if turbulent else 4.0
	pm.turbulence_enabled = turbulent
	if turbulent:
		pm.turbulence_noise_strength = 0.25
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT if enable_collision else ParticleProcessMaterial.COLLISION_DISABLED
	pm.collision_use_scale = enable_collision
	gp.process_material = pm

	var box := BoxMesh.new()
	box.size = drop_size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	box.material = mat
	gp.draw_pass_1 = box
	return gp


func _sync_weather_emitters() -> void:
	_sync_cloud_density()
	var rain_strength := get_weather_weight(WeatherType.RAIN) * 0.65 + get_weather_weight(WeatherType.THUNDERSTORM)
	var snow_strength := get_weather_weight(WeatherType.SNOW)
	var heat_strength := get_weather_weight(WeatherType.HOT)
	_set_weather_particles(_rain_particles, rain_strength)
	_set_weather_particles(_rain_far_particles, rain_strength)
	_set_weather_particles(_snow_particles, snow_strength)
	_set_weather_particles(_snow_far_particles, snow_strength)
	_set_weather_particles(_heat_dust_particles, 0.0 if _is_local_player_in_cabin() else heat_strength)


func _set_weather_particles(particles: GPUParticles3D, intensity: float) -> void:
	if not is_instance_valid(particles):
		return
	var ratio := clampf(intensity, 0.0, 1.0)
	var active := ratio > 0.001
	if not is_equal_approx(particles.amount_ratio, ratio):
		particles.amount_ratio = ratio
	if particles.emitting != active:
		particles.emitting = active

func _update_weather_fx(_delta: float) -> void:
	if _weather_fx_root == null or not is_instance_valid(_weather_fx_root):
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null:
		var base := cam.global_position
		_weather_fx_root.global_position = Vector3(base.x, base.y + 18.0, base.z)
		_heat_dust_particles.position = Vector3(0.0, -14.0, 0.0)
	_sync_weather_emitters()

func _process_thunderstorm(delta: float) -> void:
	lightning_flash = maxf(0.0, lightning_flash - delta * 3.6)
	if _lightning_afterflash_timer > 0.0:
		_lightning_afterflash_timer -= delta
		if _lightning_afterflash_timer <= 0.0:
			lightning_flash = maxf(lightning_flash, _lightning_afterflash_strength)
			_lightning_afterflash_strength = 0.0
	if _lightning_bolt_timer > 0.0:
		_lightning_bolt_timer -= delta
		if _lightning_bolt_timer <= 0.0 and _lightning_bolt != null:
			_lightning_bolt.visible = false

	var storm_strength := get_weather_weight(WeatherType.THUNDERSTORM)
	if storm_strength <= 0.001:
		return

	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return

	# Thunder risk builds and recedes with storm intensity.
	_lightning_timer -= delta * storm_strength
	if _lightning_timer > 0.0:
		return
	_lightning_timer = _weather_rng.randf_range(LIGHTNING_MIN_INTERVAL, LIGHTNING_MAX_INTERVAL)

	var strike := get_lightning_strike_interval_triggered(false)
	if bool(strike["hit"]) and strike["player"] is Node3D:
		var target_p := strike["player"] as Node3D
		if multiplayer != null and multiplayer.has_multiplayer_peer():
			if target_p.has_method("_rpc_apply_blast_hit"):
				target_p._rpc_apply_blast_hit.rpc_id(target_p.get_multiplayer_authority(), 28.0, Vector3.ZERO)
			elif target_p.has_method("on_lightning_struck"):
				target_p.call("on_lightning_struck", 28.0)
			_rpc_trigger_lightning_fx.rpc(true, target_p.global_position, 1.0, 0.14, 0.72)
		else:
			if target_p.has_method("on_lightning_struck"):
				target_p.call("on_lightning_struck", 28.0)
			_apply_lightning_fx(true, target_p.global_position, 1.0, 0.14, 0.72)
		return

	# Mix cloud-to-cloud sheet lightning (sky flash + deep rumble only) and ground strikes
	var is_ground_bolt := _weather_rng.randf() < LIGHTNING_GROUND_STRIKE_CHANCE
	if is_ground_bolt:
		var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
		var ref_p := cam.global_position if cam != null else Vector3(DROPSHIP_POS.x, 4.0, DROPSHIP_POS.y)
		var ang := _weather_rng.randf_range(0.0, TAU)
		var dist := _weather_rng.randf_range(42.0, 145.0)
		var sx := ref_p.x + cos(ang) * dist
		var sz := ref_p.z + sin(ang) * dist
		var bolt_pos := Vector3(sx, sample_height(sx, sz), sz)
		if multiplayer != null and multiplayer.has_multiplayer_peer():
			_rpc_trigger_lightning_fx.rpc(true, bolt_pos, 1.0, 0.13, 0.68)
		else:
			_apply_lightning_fx(true, bolt_pos, 1.0, 0.13, 0.68)
	else:
		# Petir antar awan: kilatan cahaya di langit/awan + suara gemuruh menggelegar tanpa sambaran ke tanah
		var flash_s := _weather_rng.randf_range(0.72, 0.95)
		var after_t := _weather_rng.randf_range(0.11, 0.19)
		var after_s := _weather_rng.randf_range(0.55, 0.85)
		if multiplayer != null and multiplayer.has_multiplayer_peer():
			_rpc_trigger_lightning_fx.rpc(false, Vector3.ZERO, flash_s, after_t, after_s)
		else:
			_apply_lightning_fx(false, Vector3.ZERO, flash_s, after_t, after_s)


@rpc("authority", "call_local", "reliable")
func _rpc_trigger_lightning_fx(is_ground_bolt: bool, target_world: Vector3, flash_strength: float, after_delay: float, after_strength: float) -> void:
	_apply_lightning_fx(is_ground_bolt, target_world, flash_strength, after_delay, after_strength)


func _apply_lightning_fx(is_ground_bolt: bool, target_world: Vector3, flash_strength: float, after_delay: float, after_strength: float) -> void:
	lightning_flash = flash_strength
	_lightning_afterflash_timer = after_delay
	_lightning_afterflash_strength = after_strength
	_last_lightning_was_ground = is_ground_bolt
	if is_ground_bolt:
		_spawn_lightning_bolt(target_world)
	else:
		if _lightning_bolt != null:
			_lightning_bolt.visible = false
		_play_thunder_sound(false)


func _spawn_lightning_bolt(target_world: Vector3) -> void:
	if _lightning_bolt == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var prev := target_world + Vector3(_weather_rng.randf_range(-5.0, 5.0), 78.0, _weather_rng.randf_range(-5.0, 5.0))
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var nxt := prev.lerp(target_world, t) if i == segs else Vector3(
			lerpf(prev.x, target_world.x, 1.0 / float(segs - i + 1)) + _weather_rng.randf_range(-2.6, 2.6),
			lerpf(prev.y, target_world.y, 1.0 / float(segs - i + 1)),
			lerpf(prev.z, target_world.z, 1.0 / float(segs - i + 1)) + _weather_rng.randf_range(-2.6, 2.6)
		)
		if i == segs:
			nxt = target_world
		var w := 0.24
		var s := Vector3(w, 0.0, 0.0)
		var d := Vector3(0.0, 0.0, w)
		st.add_vertex(prev - s); st.add_vertex(prev + s); st.add_vertex(nxt + s)
		st.add_vertex(prev - s); st.add_vertex(nxt + s); st.add_vertex(nxt - s)
		st.add_vertex(prev - d); st.add_vertex(prev + d); st.add_vertex(nxt + d)
		st.add_vertex(prev - d); st.add_vertex(nxt + d); st.add_vertex(nxt - d)
		prev = nxt
	_lightning_bolt.mesh = st.commit()
	_lightning_bolt.visible = true
	_lightning_bolt_timer = 0.18
	_last_lightning_was_ground = true
	_play_thunder_sound(true)


func _ensure_weather_audio() -> void:
	if _ambient_wind_audio != null and is_instance_valid(_ambient_wind_audio):
		return
	_ambient_wind_audio = AudioStreamPlayer.new()
	_ambient_wind_audio.name = "AmbientWindAudio"
	_ambient_wind_audio.stream = _make_loop_ambient_wav(0)
	_ambient_wind_audio.volume_db = -14.5
	add_child(_ambient_wind_audio)

	_ambient_strong_wind_audio = AudioStreamPlayer.new()
	_ambient_strong_wind_audio.name = "AmbientStrongWindAudio"
	_ambient_strong_wind_audio.stream = _make_loop_ambient_wav(1)
	_ambient_strong_wind_audio.volume_db = -80.0
	add_child(_ambient_strong_wind_audio)

	_ambient_rain_audio = AudioStreamPlayer.new()
	_ambient_rain_audio.name = "AmbientRainAudio"
	_ambient_rain_audio.stream = _make_loop_ambient_wav(2)
	_ambient_rain_audio.volume_db = -80.0
	add_child(_ambient_rain_audio)

	_thunder_strike_stream = _make_thunder_wav(true)
	_thunder_rumble_stream = _make_thunder_wav(false)
	_ambient_thunder_audio = AudioStreamPlayer.new()
	_ambient_thunder_audio.name = "AmbientThunderAudio"
	_ambient_thunder_audio.stream = _thunder_strike_stream
	_ambient_thunder_audio.volume_db = 4.5
	add_child(_ambient_thunder_audio)

	_update_weather_audio(1.0, true)


func _make_loop_ambient_wav(kind: int) -> AudioStreamWAV:
	# kind: 0 = gentle breeze, 1 = strong wind howl, 2 = rain patter
	var rate := 22050
	var dur := 3.0 if kind < 2 else 2.4
	var count := maxi(2048, int(rate * dur))
	var overlap := rate / 4
	var raw_buf: Array[float] = []
	raw_buf.resize(count + overlap)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9101 + kind * 173
	var lp := 0.0
	var lp2 := 0.0
	var hp_prev := 0.0
	for i in range(count + overlap):
		var t := float(i) / float(rate)
		var n := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if kind == 0:
			# Soft gentle breeze (angin sepoy-sepoy)
			lp = lerpf(lp, n, 0.035)
			lp2 = lerpf(lp2, lp, 0.08)
			var swell := 0.72 + 0.28 * sin(TAU * (1.0 / dur) * t)
			s = lp2 * swell * 1.45
		elif kind == 1:
			# Strong rushing/howling wind (angin kencang)
			lp = lerpf(lp, n, 0.09)
			lp2 = lerpf(lp2, lp, 0.16)
			var howl := sin(TAU * (165.0 + 38.0 * sin(TAU * (2.0 / dur) * t)) * t) * 0.16
			var gust := 0.68 + 0.32 * sin(TAU * (2.0 / dur) * t + 0.6)
			s = (lp2 * 1.35 + howl) * gust
		else:
			# Rain pattering + light droplet hiss
			lp = lerpf(lp, n, 0.24)
			var drop := n - hp_prev
			hp_prev = lerpf(hp_prev, n, 0.55)
			var spatter := absf(drop) * (1.0 if absf(n) > 0.88 else 0.18)
			s = lp * 0.65 + drop * 0.28 + spatter * 0.22
		raw_buf[i] = clampf(s, -1.0, 1.0)

	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var val := raw_buf[i]
		if i < overlap:
			var w := float(i) / float(overlap)
			val = raw_buf[count + i] * (1.0 - w) + val * w
		pcm.encode_s16(i * 2, clampi(int(clampf(val, -1.0, 1.0) * 28000.0), -32767, 32767))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = pcm
	return wav


func _make_thunder_wav(is_ground: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 4.4 if is_ground else 4.8
	var count := maxi(2048, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731 if is_ground else 8849
	var lp := 0.0
	var lp2 := 0.0
	var lp_sub := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.065)
		lp2 = lerpf(lp2, lp, 0.055)
		lp_sub = lerpf(lp_sub, lp2, 0.035)
		# Multi-stage deep echo swells so thunder roars and rolls across the sky
		var roll_mod := 0.62 + 0.38 * sin(TAU * 1.15 * t + 0.4) + 0.24 * exp(-pow((t - 1.15) / 0.32, 2.0)) + 0.20 * exp(-pow((t - 2.35) / 0.45, 2.0))
		var sub_wave := (
			sin(TAU * lerpf(56.0, 24.0, minf(1.0, t * 0.45)) * t) * 0.45
			+ sin(TAU * lerpf(84.0, 34.0, minf(1.0, t * 0.55)) * t) * 0.30
			+ sin(TAU * 29.0 * t) * 0.35
		)
		var raw := 0.0
		if is_ground:
			# Close cloud-to-ground strike: sharp lightning snap + massive booming bass & long rolling echoes
			var crack_env := exp(-t * 7.5) * minf(1.0, t / 0.008)
			var boom_env := exp(-maxf(0.0, t - 0.08) * 0.82) * minf(1.0, t / 0.04)
			var crack := (noise * 0.95 + lp * 0.70) * crack_env
			var boom := (lp_sub * 3.6 + lp2 * 1.85 + sub_wave) * boom_env * roll_mod
			raw = crack + boom
		else:
			# Cloud-to-cloud sheet thunder: smooth sky swell & deep echoing overhead rumble (no ground crack)
			var swell_in := minf(1.0, t / 0.32)
			var cloud_env := exp(-maxf(0.0, t - 0.28) * 0.74) * swell_in
			var rumble_wave := (
				sin(TAU * lerpf(46.0, 22.0, minf(1.0, t * 0.38)) * t) * 0.42
				+ sin(TAU * 32.0 * t) * 0.34
			)
			raw = (lp_sub * 3.8 + lp * 1.45 + rumble_wave) * cloud_env * roll_mod
		# Soft-clip saturation maximizes booming RMS impact without digital harshness
		var saturated := tanh(raw * 1.85)
		pcm.encode_s16(i * 2, clampi(int(saturated * 32200.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _play_thunder_sound(is_ground: bool = true) -> void:
	if _ambient_thunder_audio == null or not is_inside_tree():
		return
	var inside_cabin := _is_local_player_in_cabin()
	_ambient_thunder_audio.stream = _thunder_strike_stream if is_ground else _thunder_rumble_stream
	if is_ground:
		_ambient_thunder_audio.volume_db = -3.0 if inside_cabin else 4.5
		_ambient_thunder_audio.pitch_scale = _weather_rng.randf_range(0.84, 1.00)
	else:
		_ambient_thunder_audio.volume_db = -4.5 if inside_cabin else 2.5
		_ambient_thunder_audio.pitch_scale = _weather_rng.randf_range(0.76, 0.94)
	_ambient_thunder_audio.play()


func _is_local_player_in_cabin() -> bool:
	if not is_inside_tree() or multiplayer == null or not multiplayer.has_multiplayer_peer():
		return false
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p.has_method("is_multiplayer_authority") and bool(p.call("is_multiplayer_authority")):
			return p.has_method("is_in_cabin") and bool(p.call("is_in_cabin"))
	return false


func _update_weather_audio(delta: float, snap: bool = false) -> void:
	if _ambient_wind_audio == null or not is_inside_tree():
		return
	var weights := get_weather_weights()
	var wind_db := _mixed_weather_audio(weights, 0, true)
	var wind_pitch := _mixed_weather_audio(weights, 1, false)
	var strong_db := _mixed_weather_audio(weights, 2, true)
	var strong_pitch := _mixed_weather_audio(weights, 3, false)
	var rain_db := _mixed_weather_audio(weights, 4, true)
	var rain_pitch := _mixed_weather_audio(weights, 5, false)
	if _is_local_player_in_cabin():
		wind_db -= 6.5
		if strong_db > -60.0:
			strong_db -= 7.0
		if rain_db > -60.0:
			rain_db -= 7.5

	_apply_ambient_channel(_ambient_wind_audio, wind_db, wind_pitch, delta, snap)
	_apply_ambient_channel(_ambient_strong_wind_audio, strong_db, strong_pitch, delta, snap)
	_apply_ambient_channel(_ambient_rain_audio, rain_db, rain_pitch, delta, snap)


func _mixed_weather_audio(weights: PackedFloat32Array, channel: int, is_volume: bool) -> float:
	var result := 0.0
	for i in range(WEATHER_KIND_COUNT):
		var value := float(WEATHER_AUDIO_PROFILES[i][channel])
		result += weights[i] * (db_to_linear(value) if is_volume else value)
	return maxf(-80.0, linear_to_db(maxf(0.0001, result))) if is_volume else result


func _apply_ambient_channel(player: AudioStreamPlayer, target_db: float, target_pitch: float, delta: float, snap: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	var k := 1.0 if snap else minf(1.0, delta * 3.5)
	player.volume_db = target_db if snap else lerpf(player.volume_db, target_db, k)
	player.pitch_scale = target_pitch if snap else lerpf(player.pitch_scale, target_pitch, k)
	var should_play := target_db > -55.0
	if should_play:
		if not player.playing:
			player.play()
	else:
		if player.playing and (snap or player.volume_db < -52.0):
			player.stop()


func begin_dropship_descent() -> void:
	is_dropship_descending = true
	descent_progress = 0.0
	_visual_descent_progress = 0.0
	descent_paused = false
	dropship_velocity = Vector3.ZERO
	_cabin_ride_items.clear()
	if dropship_sar != null:
		var pose := _sample_dropship_pose(0.0)
		dropship_sar.position = pose["pos"]
		dropship_sar.rotation = pose["rot"]
	if dropship_doors != null:
		dropship_doors.set("is_door_open", false)
		var dl := dropship_doors.get_node_or_null("DoorLeft") as Node3D
		var dr := dropship_doors.get_node_or_null("DoorRight") as Node3D
		if dl != null:
			dl.position = Vector3(-0.705, 0.725, 7.08)
		if dr != null:
			dr.position = Vector3(0.705, 0.725, 7.08)


func set_descent_paused(paused: bool) -> void:
	descent_paused = paused


func finish_dropship_descent_immediately() -> void:
	is_dropship_descending = false
	descent_progress = 1.0
	_visual_descent_progress = 1.0
	descent_paused = false
	dropship_velocity = Vector3.ZERO
	var authoritative := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	var prev_xf := dropship_sar.global_transform if dropship_sar != null else Transform3D.IDENTITY
	if dropship_sar != null:
		dropship_sar.position = DROPSHIP_LANDED_POS
		dropship_sar.rotation = Vector3(0.0, DROPSHIP_LANDED_YAW, 0.0)
	var cur_xf := dropship_sar.global_transform if dropship_sar != null else Transform3D.IDENTITY
	var xf_step := (cur_xf * prev_xf.affine_inverse()) if dropship_sar != null else Transform3D.IDENTITY
	for rb in _cabin_ride_items:
		if is_instance_valid(rb):
			if dropship_sar != null and not bool(rb.get("_picked_up")):
				if rb.has_meta("_cabin_local_xf"):
					var local_xf: Transform3D = rb.get_meta("_cabin_local_xf") as Transform3D
					rb.global_transform = cur_xf * local_xf
				else:
					rb.global_transform = xf_step * rb.global_transform
			if rb.has_meta("_cabin_local_xf"):
				rb.remove_meta("_cabin_local_xf")
			rb.freeze = not authoritative
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	_cabin_ride_items.clear()
	if dropship_doors != null:
		dropship_doors.set("is_door_open", true)
	for thr in _descent_thrusters:
		if is_instance_valid(thr):
			thr.visible = false
	if _descent_audio != null and is_instance_valid(_descent_audio) and _descent_audio.playing:
		_descent_audio.stop()


func register_cabin_ride_item(item: Node, local_xf_override: Transform3D = Transform3D.IDENTITY, use_override: bool = false) -> void:
	if (not is_dropship_descending and not is_dropship_ascending) or not (item is RigidBody3D) or dropship_sar == null:
		return
	var rb := item as RigidBody3D
	rb.freeze = true
	rb.linear_velocity = Vector3.ZERO
	rb.angular_velocity = Vector3.ZERO
	var local_xf: Transform3D = local_xf_override if use_override else (dropship_sar.global_transform.affine_inverse() * rb.global_transform)
	rb.set_meta("_cabin_local_xf", local_xf)
	rb.global_transform = dropship_sar.global_transform * local_xf
	if not _cabin_ride_items.has(rb):
		_cabin_ride_items.append(rb)


func get_cabin_ride_local_map() -> Dictionary:
	var out := {}
	for rb in _cabin_ride_items:
		if not is_instance_valid(rb) or bool(rb.get("_picked_up")):
			continue
		if rb.has_meta("_cabin_local_xf"):
			out[str(rb.name)] = rb.get_meta("_cabin_local_xf")
	return out


func is_point_aboard_dropship(world_pos: Vector3) -> bool:
	if dropship_sar == null:
		return false
	return _is_local_pos_aboard_dropship(dropship_sar.global_transform.affine_inverse() * world_pos)


func _sync_cabin_items_to_dropship() -> void:
	if (not is_dropship_descending and not is_dropship_ascending) or dropship_sar == null:
		return
	var cur_xf := dropship_sar.global_transform
	for idx in range(_cabin_ride_items.size() - 1, -1, -1):
		var rb := _cabin_ride_items[idx]
		if not is_instance_valid(rb) or not rb.is_inside_tree() or bool(rb.get("_picked_up")):
			if is_instance_valid(rb) and rb.has_meta("_cabin_local_xf"):
				rb.remove_meta("_cabin_local_xf")
			_cabin_ride_items.remove_at(idx)
			continue
		rb.freeze = true
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		if rb.has_meta("_cabin_local_xf"):
			rb.global_transform = cur_xf * (rb.get_meta("_cabin_local_xf") as Transform3D)


func get_dropship_spawn_xform(landed_marker_pos: Vector3) -> Transform3D:
	if dropship_sar == null:
		return Transform3D(Basis.IDENTITY, landed_marker_pos)
	var landed_basis := Basis.from_euler(Vector3(0.0, DROPSHIP_LANDED_YAW, 0.0))
	var local_pt := landed_basis.inverse() * (landed_marker_pos - DROPSHIP_LANDED_POS)
	return dropship_sar.global_transform * Transform3D(Basis.IDENTITY, local_pt)


func get_dropship_altitude() -> float:
	if dropship_sar == null:
		return 0.0
	return maxf(0.0, dropship_sar.global_position.y)


func _is_local_pos_aboard_dropship(local_p: Vector3) -> bool:
	var in_cabin := absf(local_p.x) <= 2.25 and local_p.z >= -4.85 and local_p.z <= 7.02 and local_p.y >= 0.20 and local_p.y <= 3.6
	var on_door_sill := absf(local_p.x) <= 1.65 and local_p.z > 7.02 and local_p.z <= 7.54 and local_p.y >= 0.45 and local_p.y <= 3.6
	return in_cabin or on_door_sill


func is_player_aboard_dropship(player_node: Node3D) -> bool:
	if dropship_sar == null or player_node == null:
		return false
	return _is_local_pos_aboard_dropship(dropship_sar.global_transform.affine_inverse() * player_node.global_position)


func get_current_fog_density() -> float:
	if world_env != null and world_env.environment != null:
		return world_env.environment.fog_density
	return 0.0


func _sample_dropship_pose(t: float) -> Dictionary:
	var u := clampf(t, 0.0, 1.0)
	var s := smoothstep(0.0, 1.0, u)
	var h_e := 0.25 * u + 0.75 * s
	var y_e := 0.22 * u + 0.78 * s
	var pos := Vector3(
		lerpf(DROPSHIP_DESCENT_START_POS.x, DROPSHIP_LANDED_POS.x, h_e),
		lerpf(DROPSHIP_DESCENT_START_POS.y, DROPSHIP_LANDED_POS.y, y_e),
		lerpf(DROPSHIP_DESCENT_START_POS.z, DROPSHIP_LANDED_POS.z, h_e),
	)
	var flare := smoothstep(0.68, 1.0, u)
	var pitch := 0.042 * (1.0 - flare)
	var roll := -0.052 * sin(u * PI) * (1.0 - flare)
	var yaw := DROPSHIP_LANDED_YAW - 0.16 * (1.0 - smoothstep(0.0, 0.85, u))
	return {"pos": pos, "rot": Vector3(pitch, yaw, roll)}


func begin_dropship_ascent() -> void:
	if is_dropship_ascending or is_dropship_descending:
		return
	is_dropship_ascending = true
	ascent_progress = 0.0
	_visual_ascent_progress = 0.0
	_ascent_hold_in_clouds = false
	descent_paused = false
	dropship_velocity = Vector3.ZERO
	_capture_cabin_ride_items()


func finish_dropship_ascent_immediately() -> void:
	is_dropship_ascending = false
	ascent_progress = 0.0
	_visual_ascent_progress = 0.0
	_ascent_hold_in_clouds = false
	dropship_velocity = Vector3.ZERO
	for rb in _cabin_ride_items:
		if is_instance_valid(rb):
			if rb.has_meta("_cabin_local_xf"):
				rb.remove_meta("_cabin_local_xf")
			var authoritative := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
			rb.freeze = not authoritative
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
	_cabin_ride_items.clear()
	for thr in _descent_thrusters:
		if is_instance_valid(thr):
			thr.visible = false
	if _descent_audio != null and is_instance_valid(_descent_audio) and _descent_audio.playing:
		_descent_audio.stop()


func _capture_cabin_ride_items() -> void:
	_cabin_ride_items.clear()
	if dropship_sar == null or not is_inside_tree():
		return
	var inv_ds := dropship_sar.global_transform.affine_inverse()
	var candidates: Array[Node] = []
	var mgr := get_tree().get_first_node_in_group("world_item_manager")
	if mgr != null and mgr.get("world_items_root") is Node:
		for ch in (mgr.get("world_items_root") as Node).get_children():
			candidates.append(ch)
	for gnode in get_tree().get_nodes_in_group("world_items"):
		if not candidates.has(gnode):
			candidates.append(gnode)
	for node in candidates:
		if not (node is RigidBody3D) or not is_instance_valid(node):
			continue
		if node.get("_picked_up") == true:
			continue
		var rb := node as RigidBody3D
		var local_p := inv_ds * rb.global_position
		if absf(local_p.x) <= 2.75 and local_p.z >= -6.2 and local_p.z <= 7.6 and local_p.y >= 0.0 and local_p.y <= 3.8:
			register_cabin_ride_item(rb)


func _sample_dropship_ascent_pose(t: float) -> Dictionary:
	var u := clampf(t, 0.0, 1.0)
	var hover_u := smoothstep(0.0, 0.16, u)
	var climb_u := clampf((u - 0.14) / 0.86, 0.0, 1.0)
	var y_e := pow(climb_u, 1.92)
	var h_e := pow(climb_u, 2.15)
	var pos := Vector3(
		lerpf(DROPSHIP_LANDED_POS.x, DROPSHIP_ASCENT_END_POS.x, h_e),
		lerpf(DROPSHIP_LANDED_POS.y, DROPSHIP_LANDED_POS.y + 3.2, hover_u) + lerpf(0.0, DROPSHIP_ASCENT_END_POS.y - 3.2, y_e),
		lerpf(DROPSHIP_LANDED_POS.z, DROPSHIP_ASCENT_END_POS.z, h_e),
	)
	var pitch := 0.16 * smoothstep(0.12, 0.62, u)
	var roll := 0.042 * sin(climb_u * PI)
	var yaw := DROPSHIP_LANDED_YAW + 0.14 * smoothstep(0.22, 1.0, climb_u)
	return {"pos": pos, "rot": Vector3(pitch, yaw, roll)}


func _sync_aboard_players(prev_xf: Transform3D, cur_xf: Transform3D) -> void:
	if not is_inside_tree():
		return
	var xf_step := cur_xf * prev_xf.affine_inverse()
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is CharacterBody3D) or p.get("is_dead") == true:
			continue
		var player_body := p as CharacterBody3D
		if not player_body.is_multiplayer_authority():
			if player_body.get("dropship_aboard") == true:
				var r_local: Variant = player_body.get("dropship_local_pos")
				if r_local is Vector3:
					player_body.global_position = cur_xf * (r_local as Vector3)
			continue
		var pre_local := prev_xf.affine_inverse() * player_body.global_position
		var exit_grace: float = float(player_body.get("_dropship_exit_grace"))
		var aboard := exit_grace <= 0.0 and _is_local_pos_aboard_dropship(pre_local)
		if aboard:
			player_body.global_position = xf_step * player_body.global_position
			var local_p := cur_xf.affine_inverse() * player_body.global_position
			if absf(local_p.x) <= 2.25 and local_p.z >= -4.85 and local_p.z <= 6.85 and local_p.y < 0.72:
				local_p.y = 0.74
				player_body.global_position = cur_xf * local_p


func _step_dropship_descent(delta: float) -> void:
	if dropship_sar == null:
		return
	if is_dropship_ascending:
		_step_dropship_ascent(delta)
		return
	if _ascent_hold_in_clouds:
		dropship_velocity = Vector3.ZERO
		return
	if not is_dropship_descending:
		dropship_velocity = Vector3.ZERO
		if dropship_sar.position != DROPSHIP_LANDED_POS:
			finish_dropship_descent_immediately()
		return

	var prev_xf := dropship_sar.global_transform
	var authoritative := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	if authoritative:
		if not descent_paused:
			descent_progress = minf(1.0, descent_progress + delta / DROPSHIP_DESCENT_DURATION)
		_visual_descent_progress = descent_progress
	else:
		if not descent_paused:
			_visual_descent_progress = clampf(_visual_descent_progress + delta / DROPSHIP_DESCENT_DURATION, 0.0, 1.0)
		if absf(descent_progress - _visual_descent_progress) > 0.04:
			_visual_descent_progress = descent_progress
		else:
			_visual_descent_progress = lerpf(_visual_descent_progress, descent_progress, minf(1.0, delta * 10.0))

	var pose := _sample_dropship_pose(_visual_descent_progress)
	dropship_sar.position = pose["pos"]
	dropship_sar.rotation = pose["rot"]
	var cur_xf := dropship_sar.global_transform
	var delta_pos := cur_xf.origin - prev_xf.origin
	dropship_velocity = delta_pos / maxf(0.0001, delta)

	if not descent_paused and delta_pos.length_squared() > 0.0:
		_sync_aboard_players(prev_xf, cur_xf)
		_sync_cabin_items_to_dropship()

	if authoritative and descent_progress >= 1.0:
		finish_dropship_descent_immediately()


func _step_dropship_ascent(delta: float) -> void:
	var prev_xf := dropship_sar.global_transform
	var authoritative := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
	if authoritative:
		ascent_progress = minf(1.0, ascent_progress + delta / DROPSHIP_ASCENT_DURATION)
		_visual_ascent_progress = ascent_progress
	else:
		_visual_ascent_progress = clampf(_visual_ascent_progress + delta / DROPSHIP_ASCENT_DURATION, 0.0, 1.0)
		if absf(ascent_progress - _visual_ascent_progress) > 0.04:
			_visual_ascent_progress = ascent_progress
		else:
			_visual_ascent_progress = lerpf(_visual_ascent_progress, ascent_progress, minf(1.0, delta * 10.0))

	var pose := _sample_dropship_ascent_pose(_visual_ascent_progress)
	dropship_sar.position = pose["pos"]
	dropship_sar.rotation = pose["rot"]
	var cur_xf := dropship_sar.global_transform
	var delta_pos := cur_xf.origin - prev_xf.origin
	dropship_velocity = delta_pos / maxf(0.0001, delta)

	if delta_pos.length_squared() > 0.0:
		_sync_aboard_players(prev_xf, cur_xf)
		_sync_cabin_items_to_dropship()

	if authoritative and ascent_progress >= 1.0:
		is_dropship_ascending = false
		_ascent_hold_in_clouds = true
		dropship_ascent_finished.emit()


func _ensure_descent_fx() -> void:
	if dropship_sar == null or not _descent_thrusters.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.42, 0.86, 1.0, 0.82)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.42
	cone.bottom_radius = 0.12
	cone.height = 2.6
	cone.radial_segments = 10
	for px in [-4.79, 4.79]:
		var mi := MeshInstance3D.new()
		mi.name = "DescentThruster_%s" % ("L" if px < 0.0 else "R")
		mi.position = Vector3(px, -0.15, -0.62)
		mi.mesh = cone
		mi.material_override = mat
		mi.visible = false
		dropship_sar.add_child(mi)
		_descent_thrusters.append(mi)
	if DisplayServer.get_name() != "headless":
		_descent_audio = AudioStreamPlayer3D.new()
		_descent_audio.name = "DescentThrusterAudio"
		_descent_audio.max_distance = 50.0
		_descent_audio.volume_db = -7.0
		var rate := 22050
		var count := rate * 2
		var pcm := PackedByteArray()
		pcm.resize(count * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7731
		var lp := 0.0
		for i in range(count):
			var t := float(i) / float(rate)
			var low := sin(TAU * 52.0 * t) * 0.36 + sin(TAU * 104.0 * t) * 0.18
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0) * 0.35, 0.10)
			pcm.encode_s16(i * 2, clampi(int(clampf(low + lp, -1.0, 1.0) * 24000.0), -32767, 32767))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
		wav.data = pcm
		_descent_audio.stream = wav
		dropship_sar.add_child(_descent_audio)


func _update_descent_fx(_delta: float) -> void:
	var thrust_active := (is_dropship_descending and not descent_paused) or is_dropship_ascending
	if not thrust_active:
		for thr in _descent_thrusters:
			if is_instance_valid(thr):
				thr.visible = false
		if _descent_audio != null and is_instance_valid(_descent_audio) and _descent_audio.playing:
			_descent_audio.stop()
		return
	_ensure_descent_fx()
	var pulse := 0.85 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.032)
	var thrust_scale := 1.45 if is_dropship_ascending else 1.0
	for thr in _descent_thrusters:
		if is_instance_valid(thr):
			thr.visible = true
			thr.scale = Vector3(1.15 if is_dropship_ascending else 1.0, pulse * thrust_scale, 1.15 if is_dropship_ascending else 1.0)
	if _descent_audio != null and is_instance_valid(_descent_audio) and not _descent_audio.playing:
		_descent_audio.play()
