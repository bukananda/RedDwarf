extends Node3D

## Ending & Credits cutscene:
## Fixed camera watches Dropship SAR-01 climb out of Planet Sector 01,
## pans in place as the ship roars past, aims upward above the Red Dwarf star,
## and transitions to a white supernova background for rolling credits.

signal credits_closed

const PHASE_END_APPROACH: float = 5.2
const PHASE_END_PASS: float = 6.6
const PHASE_END_DEPART: float = 10.6
const PHASE_END_INSTABILITY: float = 11.65
const PHASE_END_EXPLODE: float = 13.65
const PHASE_CREDITS_START: float = 22.60

const CAM_POS := Vector3.ZERO
const STAR_POS := Vector3(26.0, 12.0, 1650.0)
const STAR_BASE_RADIUS: float = 28.0
const PLANET_LOOK := Vector3(-16.0, -30.0, -560.0)
const FINAL_LOOK := Vector3(38.0, 95.0, 1400.0)

const SHIP_START_POS := Vector3(-12.0, -18.0, -260.0)
const SHIP_PASS_POS := Vector3(14.5, 3.0, 2.0)
const SHIP_END_POS := Vector3(76.0, 230.0, 880.0)

const CREDITS_SCROLL_SPEED: float = 62.0
const CREDITS_END_HOLD_SEC: float = 4.0
const RED_DWARF_GLOW_SHADER := preload("res://assets/shaders/red_dwarf_glow.gdshader")

const DIALOGUE_LINES: Array[Dictionary] = [
	{
		"start": 0.5,
		"end": 4.4,
		"speaker": "[CAPTAIN SAR-01]",
		"is_pilot": true,
		"is_static": false,
		"text": "Orbital Control, this is SAR-01. All six black boxes are secured aboard. Breaking orbit now."
	},
	{
		"start": 4.5,
		"end": 8.0,
		"speaker": "[RADIO // ORBITAL CONTROL]",
		"is_pilot": false,
		"is_static": false,
		"text": "Copy, SAR-01. Telemetry confirms full payload. Set course clear of the Red Dwarf and head home."
	},
	{
		"start": 8.1,
		"end": 10.55,
		"speaker": "[CAPTAIN SAR-01]",
		"is_pilot": true,
		"is_static": false,
		"text": "Roger, Control. Full burn, climbing clear of Sector 01!"
	},
	{
		"start": 10.60,
		"end": 12.35,
		"speaker": "[CAPTAIN SAR-01]",
		"is_pilot": true,
		"is_static": true,
		"text": "Wait... gravity spike! The Red Dwarf is collapsing! Brace!"
	},
	{
		"start": 14.15,
		"end": 16.90,
		"speaker": "[RADIO // ORBITAL CONTROL]",
		"is_pilot": false,
		"is_static": true,
		"text": "SAR-01, we just lost your transponder in the flare wave. Come in, SAR-01. Do you read?"
	},
	{
		"start": 17.45,
		"end": 19.90,
		"speaker": "[RADIO // ORBITAL CONTROL]",
		"is_pilot": false,
		"is_static": true,
		"text": "...Hello?"
	},
]

const CREDITS_SECTIONS: Array[Dictionary] = [
	{
		"head": "TRANSMISSION LOST // SECTOR 01",
		"body": "All 6 Flight Data Black Boxes recovered aboard Dropship SAR-01. Contact lost at supernova ignition.",
		"accent": true,
	},
	{
		"head": "RED DWARF EXPEDITION",
		"body": "Prototype Build // Sector 01: Twilight Valley",
		"accent": false,
	},
	{
		"head": "DIRECTION, SYSTEMS & GAMEPLAY",
		"body": "World Generation & Biomes\nMultiplayer Survival & Vitals\nDropship Descent, Vehicles & AI Threats",
		"accent": false,
	},
	{
		"head": "PROCEDURAL 3D ART & ATMOSPHERE",
		"body": "Exoplanet Terrain, Flora & Weather\nCharacter, Rover, Gear & Alien Creatures\nPost-Process & Orbital Cutscenes",
		"accent": false,
	},
	{
		"head": "AUDIO & TELEMETRY UI",
		"body": "Procedural Ambient, Radio & Hazard Audio\nTactical Minimap, Bio-Radar & Field Guide",
		"accent": false,
	},
	{
		"head": "TECHNOLOGY",
		"body": "Built with Godot Engine 4 & Blender",
		"accent": false,
	},
	{
		"head": "THANK YOU FOR PLAYING",
		"body": "Six black boxes recovered. Silence beyond the flare.",
		"accent": true,
	},
]

var _elapsed: float = 0.0
var _closed: bool = false
var _explosion_triggered: bool = false
var _warn_triggered: bool = false
var _scroll_y: float = 0.0
var _credits_started: bool = false
var _credits_total_h: float = 800.0
var _thank_you_box: Control = null
var _pre_thanks_spacer: Control = null
var _thanks_holding: bool = false
var _thanks_hold_elapsed: float = 0.0
var _completed_naturally: bool = false
var _space_audio: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _flare_root: Node3D = null
var _flare_beams: Array[MeshInstance3D] = []
var _flare_mats: Array[ShaderMaterial] = []
var _inner_ring: MeshInstance3D = null
var _inner_ring_mat: ShaderMaterial = null
var _debris_mm: MultiMeshInstance3D = null
var _debris_dirs: Array[Vector3] = []
var _debris_speeds: PackedFloat32Array = PackedFloat32Array()
var _debris_scales: PackedFloat32Array = PackedFloat32Array()
var _base_star_light_energy: float = 1.65
var _last_dialogue_idx: int = -1
var _radio_player: AudioStreamPlayer = null

@onready var cutscene_camera: Camera3D = $CutsceneCamera
@onready var planet_mesh: Node3D = $ExoPlanet
@onready var planet_clouds: MeshInstance3D = $ExoPlanet/CloudShell
@onready var star_core: MeshInstance3D = $RedDwarfStar
@onready var star_halo: MeshInstance3D = $RedDwarfStar/StarHalo
@onready var blast_sphere: MeshInstance3D = $RedDwarfStar/SupernovaBlast
@onready var shock_ring: MeshInstance3D = $RedDwarfStar/ShockRing
@onready var star_light: DirectionalLight3D = $StarLight
@onready var ship: Node3D = $DropshipCutscene
@onready var thruster_left: Node3D = $DropshipCutscene/ThrusterLeft
@onready var thruster_right: Node3D = $DropshipCutscene/ThrusterRight
@onready var starfield_mm: MultiMeshInstance3D = $Starfield
@onready var caption_label: Label = $CreditsOverlay/CaptionLabel
@onready var skip_button: Button = $CreditsOverlay/BackButton
@onready var white_flash_rect: ColorRect = $CreditsOverlay/WhiteFlashRect
@onready var credits_scroll_root: Control = $CreditsOverlay/CreditsScroll
@onready var credits_vbox: VBoxContainer = $CreditsOverlay/CreditsScroll/CreditsVBox
@onready var dialogue_panel: PanelContainer = $CreditsOverlay/DialoguePanel
@onready var speaker_label: Label = $CreditsOverlay/DialoguePanel/Margin/VBox/SpeakerLabel
@onready var dialogue_label: Label = $CreditsOverlay/DialoguePanel/Margin/VBox/DialogueLabel


func _ready() -> void:
	add_to_group("credits_cutscene")
	if cutscene_camera != null:
		cutscene_camera.position = CAM_POS
		cutscene_camera.current = true
	if star_core != null:
		star_core.position = STAR_POS
	if blast_sphere != null:
		blast_sphere.visible = false
		blast_sphere.scale = Vector3.ONE * 0.1
	if shock_ring != null:
		shock_ring.visible = false
		shock_ring.scale = Vector3.ONE * 0.1
	if white_flash_rect != null:
		white_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	if credits_scroll_root != null:
		credits_scroll_root.visible = false
	if skip_button != null:
		skip_button.pressed.connect(close_credits)
	_populate_starfield()
	_init_supernova_fx()
	_build_credits_entries()
	_init_audio()
	_style_dialogue_panel()
	_update_scene(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			close_credits()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and _credits_started:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_y -= 44.0
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_y += 44.0
			_thanks_holding = false
			_thanks_hold_elapsed = 0.0
			if credits_vbox != null:
				credits_vbox.modulate.a = 1.0
			get_viewport().set_input_as_handled()


func is_credits_completed() -> bool:
	return _completed_naturally


func close_credits() -> void:
	if _closed:
		return
	_closed = true
	credits_closed.emit()


func _process(delta: float) -> void:
	if _closed:
		return
	var dt := minf(delta, 0.05)
	_elapsed += dt
	if planet_clouds != null:
		planet_clouds.rotate_y(dt * 0.025)
	_update_scene(dt)


func _sample_ship_pos(t: float) -> Vector3:
	if t <= PHASE_END_PASS:
		var u := clampf(t / PHASE_END_PASS, 0.0, 1.0)
		var ease_u := pow(u, 1.15)
		return SHIP_START_POS.lerp(SHIP_PASS_POS, ease_u)
	var u2 := clampf((t - PHASE_END_PASS) / maxf(0.1, PHASE_END_DEPART - PHASE_END_PASS + 1.2), 0.0, 1.0)
	var mid := SHIP_PASS_POS.lerp(SHIP_END_POS, 0.35) + Vector3(12.0, 14.0, -40.0)
	var omt := 1.0 - u2
	return (omt * omt) * SHIP_PASS_POS + (2.0 * omt * u2) * mid + (u2 * u2) * SHIP_END_POS


func _update_scene(dt: float) -> void:
	var ship_pos := _sample_ship_pos(_elapsed)
	var ahead_pos := _sample_ship_pos(_elapsed + 0.08)

	if ship != null:
		ship.position = ship_pos
		var vel_dir := (ahead_pos - ship_pos).normalized()
		if vel_dir.length_squared() > 0.001:
			# prop_dropship_sar nose points along local -Z
			ship.look_at(ship_pos + vel_dir, Vector3.UP)
			var roll_bank := lerpf(-0.18, 0.10, clampf(_elapsed / PHASE_END_PASS, 0.0, 1.0))
			if _elapsed > PHASE_END_PASS:
				roll_bank = lerpf(0.10, -0.04, clampf((_elapsed - PHASE_END_PASS) / 2.5, 0.0, 1.0))
			ship.rotate_object_local(Vector3.FORWARD, roll_bank)

	var flicker := 0.88 + 0.24 * sin(_elapsed * 46.0)
	for thr in [thruster_left, thruster_right]:
		if thr != null:
			thr.scale = Vector3(1.0, 1.0, lerpf(1.0, 1.42, clampf(_elapsed / PHASE_END_DEPART, 0.0, 1.0)) * flicker)

	# Fixed camera position at CAM_POS; camera stays completely still until the ship passes POV,
	# then rotates in place keeping the ship centered before settling on the distant Red Dwarf & ascent.
	if cutscene_camera != null:
		cutscene_camera.position = CAM_POS
		var hold_dir := (PLANET_LOOK - CAM_POS).normalized()
		var ship_track := (ship_pos - CAM_POS).normalized()
		var end_dir := (FINAL_LOOK - CAM_POS).normalized()
		var look_dir: Vector3
		if _elapsed < PHASE_END_APPROACH:
			look_dir = hold_dir
		elif _elapsed < PHASE_END_PASS + 1.2:
			var track_u := smoothstep(PHASE_END_APPROACH, PHASE_END_APPROACH + 0.55, _elapsed)
			look_dir = hold_dir.slerp(ship_track, track_u).normalized()
		else:
			var settle_u := smoothstep(PHASE_END_PASS + 1.2, PHASE_END_PASS + 2.6, _elapsed)
			look_dir = ship_track.slerp(end_dir, settle_u).normalized()

		var shake := Vector3.ZERO
		if _elapsed >= PHASE_END_DEPART and _elapsed < PHASE_END_INSTABILITY:
			var iu_s := clampf((_elapsed - PHASE_END_DEPART) / (PHASE_END_INSTABILITY - PHASE_END_DEPART), 0.0, 1.0)
			var amp_pre := 0.008 * pow(iu_s, 2.0)
			shake = Vector3(sin(_elapsed * 71.0) * amp_pre, cos(_elapsed * 63.0) * amp_pre, sin(_elapsed * 53.0) * amp_pre)
		elif _elapsed >= PHASE_END_INSTABILITY and _elapsed < PHASE_END_EXPLODE:
			var dt_boom := _elapsed - PHASE_END_INSTABILITY
			var amp_boom := 0.032 * exp(-dt_boom * 2.8)
			shake = Vector3(sin(_elapsed * 89.0) * amp_boom, cos(_elapsed * 79.0) * amp_boom, sin(_elapsed * 67.0) * amp_boom)

		cutscene_camera.look_at(CAM_POS + (look_dir + shake).normalized() * 100.0, Vector3.UP)
		cutscene_camera.fov = 60.0

	# Star instability & supernova twist -> pure white background
	if _elapsed >= PHASE_END_DEPART and not _warn_triggered:
		_warn_triggered = true
		_play_supernova_cue(false)
	if _elapsed >= PHASE_END_INSTABILITY and not _explosion_triggered:
		_explosion_triggered = true
		_play_supernova_cue(true)

	_update_supernova_fx()
	_update_dialogue_ui()

	if caption_label != null:
		if _elapsed < PHASE_END_PASS:
			caption_label.visible = true
			caption_label.text = "DROPSHIP SAR-01 // ESCAPING SECTOR 01 ORBIT (6/6 BLACK BOXES)"
		elif _elapsed < PHASE_END_DEPART:
			caption_label.visible = true
			caption_label.text = "HEADING CLEAR OF THE RED DWARF INTO DEEP SPACE..."
		elif _elapsed < PHASE_END_INSTABILITY:
			caption_label.visible = true
			caption_label.text = "WARNING: CRITICAL STELLAR INSTABILITY DETECTED"
		else:
			caption_label.visible = false

	if _elapsed >= PHASE_CREDITS_START:
		var vh: float = 720.0
		if credits_scroll_root != null and credits_scroll_root.size.y >= 100.0:
			vh = credits_scroll_root.size.y
		if not _credits_started:
			_credits_started = true
			if _pre_thanks_spacer != null and is_instance_valid(_pre_thanks_spacer):
				_pre_thanks_spacer.custom_minimum_size = Vector2(0.0, maxf(440.0, vh * 0.60))
			if credits_scroll_root != null:
				credits_scroll_root.visible = true
				_scroll_y = vh * 1.02
			if credits_vbox != null:
				credits_vbox.modulate.a = 1.0
		if credits_vbox != null:
			var target_y: float = -_credits_total_h + vh * 0.5
			if _thank_you_box != null and is_instance_valid(_thank_you_box) and _thank_you_box.position.y > 1.0:
				var box_h: float = maxf(_thank_you_box.size.y, _thank_you_box.get_combined_minimum_size().y)
				target_y = vh * 0.5 - (_thank_you_box.position.y + box_h * 0.5)
			if not _thanks_holding:
				_scroll_y -= CREDITS_SCROLL_SPEED * dt
				if _scroll_y <= target_y:
					_scroll_y = target_y
					_thanks_holding = true
					_thanks_hold_elapsed = 0.0
			else:
				_scroll_y = target_y
				_thanks_hold_elapsed += dt
				var fade_start: float = maxf(CREDITS_END_HOLD_SEC - 0.85, 0.5)
				credits_vbox.modulate.a = clampf(1.0 - maxf(0.0, _thanks_hold_elapsed - fade_start) / 0.85, 0.0, 1.0)
				if _thanks_hold_elapsed >= CREDITS_END_HOLD_SEC:
					credits_vbox.position.y = _scroll_y
					_completed_naturally = true
					close_credits()
					return
			credits_vbox.position.y = _scroll_y


func _init_supernova_fx() -> void:
	if star_light != null:
		_base_star_light_energy = star_light.light_energy
	if star_core == null:
		return

	var glow_shader := RED_DWARF_GLOW_SHADER

	# 4 crossing anamorphic lens-flare beams in world space centered at STAR_POS
	_flare_root = Node3D.new()
	_flare_root.name = "FlareRays"
	_flare_root.position = STAR_POS
	_flare_root.visible = false
	add_child(_flare_root)
	_flare_beams.clear()
	_flare_mats.clear()

	var ray_mesh := SphereMesh.new()
	ray_mesh.radius = 1.0
	ray_mesh.height = 2.0
	ray_mesh.radial_segments = 18
	ray_mesh.rings = 10

	var ray_angles: Array[float] = [0.0, PI * 0.5, PI * 0.25, -PI * 0.25]
	for idx in ray_angles.size():
		var beam := MeshInstance3D.new()
		beam.mesh = ray_mesh
		beam.rotation.z = ray_angles[idx]
		if glow_shader != null:
			var fmat := ShaderMaterial.new()
			fmat.shader = glow_shader
			if idx == 0:
				fmat.set_shader_parameter("core_color", Color(0.96, 0.99, 1.0, 1.0))
				fmat.set_shader_parameter("outer_color", Color(0.45, 0.82, 1.0, 1.0))
				fmat.set_shader_parameter("falloff_power", 2.8)
				fmat.set_shader_parameter("intensity", 4.5)
			elif idx == 1:
				fmat.set_shader_parameter("core_color", Color(1.0, 0.97, 0.92, 1.0))
				fmat.set_shader_parameter("outer_color", Color(0.75, 0.90, 1.0, 1.0))
				fmat.set_shader_parameter("falloff_power", 3.1)
				fmat.set_shader_parameter("intensity", 3.8)
			else:
				fmat.set_shader_parameter("core_color", Color(1.0, 0.88, 0.65, 1.0))
				fmat.set_shader_parameter("outer_color", Color(1.0, 0.42, 0.14, 1.0))
				fmat.set_shader_parameter("falloff_power", 3.4)
				fmat.set_shader_parameter("intensity", 3.0)
			beam.material_override = fmat
			_flare_mats.append(fmat)
		_flare_root.add_child(beam)
		_flare_beams.append(beam)

	# Secondary oblique golden shockwave ring in world space centered at STAR_POS
	if shock_ring != null and shock_ring.mesh != null:
		_inner_ring = MeshInstance3D.new()
		_inner_ring.name = "InnerShockRing"
		_inner_ring.mesh = shock_ring.mesh
		_inner_ring.position = STAR_POS
		_inner_ring.visible = false
		if glow_shader != null:
			_inner_ring_mat = ShaderMaterial.new()
			_inner_ring_mat.shader = glow_shader
			_inner_ring_mat.set_shader_parameter("core_color", Color(1.0, 0.92, 0.72, 1.0))
			_inner_ring_mat.set_shader_parameter("outer_color", Color(1.0, 0.36, 0.08, 1.0))
			_inner_ring_mat.set_shader_parameter("falloff_power", 2.0)
			_inner_ring_mat.set_shader_parameter("intensity", 3.6)
			_inner_ring.material_override = _inner_ring_mat
		add_child(_inner_ring)

	# 180 radial glowing plasma debris streaks using additive vertex-colored MultiMesh
	var count := 180
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count

	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(2.4, 2.4, 16.0)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dmat.vertex_color_use_as_albedo = true
	dmat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	streak_mesh.material = dmat
	mm.mesh = streak_mesh

	_debris_dirs.clear()
	_debris_speeds.clear()
	_debris_scales.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77321
	for i in count:
		var theta := rng.randf_range(0.0, TAU)
		var phi := acos(rng.randf_range(-0.92, 0.92))
		var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)).normalized()
		_debris_dirs.append(dir)
		_debris_speeds.append(rng.randf_range(260.0, 1320.0))
		_debris_scales.append(rng.randf_range(0.85, 2.4))
		var pick := rng.randf()
		var col: Color
		if pick < 0.38:
			col = Color(0.88, 0.96, 1.0, 1.0) * rng.randf_range(1.6, 2.4)
		elif pick < 0.72:
			col = Color(1.0, 0.74, 0.32, 1.0) * rng.randf_range(1.5, 2.2)
		else:
			col = Color(1.0, 0.32, 0.12, 1.0) * rng.randf_range(1.4, 2.1)
		mm.set_instance_color(i, col)
		mm.set_instance_transform(i, Transform3D.IDENTITY)

	_debris_mm = MultiMeshInstance3D.new()
	_debris_mm.name = "SupernovaDebris"
	_debris_mm.multimesh = mm
	_debris_mm.position = STAR_POS
	_debris_mm.visible = false
	add_child(_debris_mm)


func _update_supernova_fx() -> void:
	var rest_core_col := Color(1.0, 0.62, 0.32, 1.0)
	var rest_outer_col := Color(0.95, 0.14, 0.04, 1.0)
	var rest_halo_core := Color(1.0, 0.22, 0.06, 1.0)
	var rest_halo_outer := Color(0.75, 0.02, 0.01, 1.0)

	var core_mat := star_core.material_override as ShaderMaterial if star_core != null else null
	var halo_mat := star_halo.material_override as ShaderMaterial if star_halo != null else null
	var blast_mat := blast_sphere.material_override as ShaderMaterial if blast_sphere != null else null
	var ring_mat := shock_ring.material_override as ShaderMaterial if shock_ring != null else null

	# Phase A: Idle star prior to collapse
	if _elapsed < PHASE_END_DEPART:
		if star_core != null:
			star_core.scale = Vector3.ONE
			if core_mat != null:
				core_mat.set_shader_parameter("core_color", rest_core_col)
				core_mat.set_shader_parameter("outer_color", rest_outer_col)
				core_mat.set_shader_parameter("intensity", 2.8)
		if star_halo != null:
			star_halo.scale = Vector3.ONE
			if halo_mat != null:
				halo_mat.set_shader_parameter("core_color", rest_halo_core)
				halo_mat.set_shader_parameter("outer_color", rest_halo_outer)
				halo_mat.set_shader_parameter("intensity", 1.35)
		if star_light != null:
			star_light.light_energy = _base_star_light_energy
			star_light.light_color = Color(1.0, 0.86, 0.72, 1.0)
		if blast_sphere != null:
			blast_sphere.visible = false
		if shock_ring != null:
			shock_ring.visible = false
		if _inner_ring != null:
			_inner_ring.visible = false
		if _flare_root != null:
			_flare_root.visible = false
		if _debris_mm != null:
			_debris_mm.visible = false
		if white_flash_rect != null:
			white_flash_rect.color = Color(0.98, 0.99, 1.0, 0.0)
		return

	# Phase B: Gravitational core collapse / implosion -> ultra-hot compressed core
	if _elapsed < PHASE_END_INSTABILITY:
		var iu := clampf((_elapsed - PHASE_END_DEPART) / (PHASE_END_INSTABILITY - PHASE_END_DEPART), 0.0, 1.0)
		var collapse_e := pow(iu, 1.7)
		var tremor := sin(iu * iu * 44.0) * 0.05 * (1.0 - iu * 0.5)
		var c_scale := lerpf(1.0, 0.30, collapse_e) + tremor
		if star_core != null:
			star_core.scale = Vector3.ONE * maxf(c_scale, 0.22)
			if core_mat != null:
				core_mat.set_shader_parameter("core_color", rest_core_col.lerp(Color(0.95, 0.99, 1.0, 1.0), collapse_e))
				core_mat.set_shader_parameter("outer_color", rest_outer_col.lerp(Color(0.50, 0.84, 1.0, 1.0), collapse_e))
				core_mat.set_shader_parameter("intensity", lerpf(2.8, 9.2, collapse_e))
		if star_halo != null:
			star_halo.scale = Vector3.ONE * maxf(lerpf(1.0, 0.36, collapse_e) - tremor * 0.5, 0.28)
			if halo_mat != null:
				halo_mat.set_shader_parameter("core_color", rest_halo_core.lerp(Color(0.75, 0.92, 1.0, 1.0), collapse_e))
				halo_mat.set_shader_parameter("outer_color", rest_halo_outer.lerp(Color(0.35, 0.65, 1.0, 1.0), collapse_e))
				halo_mat.set_shader_parameter("intensity", lerpf(1.35, 2.8, collapse_e))
		if star_light != null:
			star_light.light_energy = lerpf(_base_star_light_energy, 0.95, collapse_e)
			star_light.light_color = Color(1.0, 0.86, 0.72, 1.0).lerp(Color(0.78, 0.90, 1.0, 1.0), collapse_e)
		if blast_sphere != null:
			blast_sphere.visible = false
		if shock_ring != null:
			shock_ring.visible = false
		if _inner_ring != null:
			_inner_ring.visible = false
		if _debris_mm != null:
			_debris_mm.visible = false
		if _flare_root != null:
			if iu > 0.65:
				var pre_f := clampf((iu - 0.65) / 0.35, 0.0, 1.0)
				_flare_root.visible = true
				_flare_root.look_at(CAM_POS, Vector3.UP)
				for idx in _flare_beams.size():
					var beam := _flare_beams[idx]
					if idx == 0:
						beam.scale = Vector3(pre_f * 260.0, 3.0, 3.0)
					elif idx == 1:
						beam.scale = Vector3(pre_f * 150.0, 2.5, 2.5)
					else:
						beam.scale = Vector3(0.1, 0.1, 0.1)
			else:
				_flare_root.visible = false
		if white_flash_rect != null:
			white_flash_rect.color = Color(0.98, 0.99, 1.0, 0.0)
		return

	# Phase C: Core-bounce detonation -> flare beams + radial plasma ejecta + double shockwaves -> whiteout
	var dt_boom := _elapsed - PHASE_END_INSTABILITY
	var eu := clampf(dt_boom / (PHASE_END_EXPLODE - PHASE_END_INSTABILITY), 0.0, 1.0)
	var surge := 1.0 - pow(1.0 - eu, 2.4)

	var core_world_scale := 0.30 + pow(eu, 1.95) * 14.7
	if star_core != null:
		star_core.scale = Vector3.ONE * core_world_scale
		if core_mat != null:
			core_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
			core_mat.set_shader_parameter("outer_color", Color(0.70, 0.90, 1.0, 1.0).lerp(Color(1.0, 0.95, 0.85, 1.0), eu))
			core_mat.set_shader_parameter("intensity", lerpf(13.5, 8.0, eu))

	var inv_core := 1.0 / maxf(core_world_scale, 0.05)

	if star_halo != null:
		var halo_world_scale := 0.38 + pow(eu, 1.6) * 11.5
		star_halo.scale = Vector3.ONE * (halo_world_scale * inv_core)
		if halo_mat != null:
			halo_mat.set_shader_parameter("core_color", Color(0.82, 0.92, 1.0, 1.0).lerp(Color(1.0, 0.72, 0.45, 1.0), eu))
			halo_mat.set_shader_parameter("outer_color", Color(1.0, 0.40, 0.10, 1.0))
			halo_mat.set_shader_parameter("intensity", lerpf(4.8, 2.4, eu))

	if star_light != null:
		star_light.light_energy = _base_star_light_energy + 5.5 * (1.0 - eu * 0.5)
		star_light.light_color = Color(0.88, 0.95, 1.0, 1.0)

	if _flare_root != null:
		_flare_root.visible = true
		_flare_root.look_at(CAM_POS, Vector3.UP)
		var flare_len := clampf(pow(eu / 0.38, 0.45), 0.0, 1.35)
		var flare_widen := lerpf(1.0, 3.6, smoothstep(0.25, 1.0, eu))
		var h_len := 1750.0 * flare_len
		var v_len := 1100.0 * flare_len
		var d_len := 740.0 * flare_len
		for idx in _flare_beams.size():
			var beam := _flare_beams[idx]
			if idx == 0:
				beam.scale = Vector3(maxf(h_len, 16.0), 10.0 * flare_widen, 10.0 * flare_widen)
			elif idx == 1:
				beam.scale = Vector3(maxf(v_len, 14.0), 8.0 * flare_widen, 8.0 * flare_widen)
			else:
				beam.scale = Vector3(maxf(d_len, 10.0), 6.0 * flare_widen, 6.0 * flare_widen)
			if idx < _flare_mats.size():
				var f_int := lerpf(5.8, 1.5, smoothstep(0.28, 0.95, eu))
				_flare_mats[idx].set_shader_parameter("intensity", f_int)

	if blast_sphere != null:
		blast_sphere.visible = true
		var blast_world_scale := 0.28 + pow(eu, 2.05) * 28.0
		blast_sphere.scale = Vector3.ONE * (blast_world_scale * inv_core)
		if blast_mat != null:
			blast_mat.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0, 1.0))
			blast_mat.set_shader_parameter("outer_color", Color(0.75, 0.92, 1.0, 1.0).lerp(Color(1.0, 0.62, 0.24, 1.0), minf(eu * 1.4, 1.0)))
			blast_mat.set_shader_parameter("intensity", lerpf(8.5, 5.2, eu))

	if shock_ring != null:
		shock_ring.visible = true
		var ring_world_scale := 0.35 + surge * 28.0
		shock_ring.scale = Vector3.ONE * (ring_world_scale * inv_core)
		shock_ring.look_at(CAM_POS, Vector3.UP)
		shock_ring.rotate_object_local(Vector3.RIGHT, deg_to_rad(32.0))
		shock_ring.rotate_object_local(Vector3.UP, deg_to_rad(-16.0))
		shock_ring.rotate_object_local(Vector3.FORWARD, dt_boom * 0.45)
		if ring_mat != null:
			ring_mat.set_shader_parameter("intensity", lerpf(5.8, 1.6, eu))

	if _inner_ring != null:
		_inner_ring.visible = true
		_inner_ring.scale = Vector3.ONE * (0.25 + pow(eu, 0.85) * 19.0)
		_inner_ring.look_at(CAM_POS, Vector3.UP)
		_inner_ring.rotate_object_local(Vector3.RIGHT, deg_to_rad(-28.0))
		_inner_ring.rotate_object_local(Vector3.UP, deg_to_rad(34.0))
		_inner_ring.rotate_object_local(Vector3.FORWARD, -dt_boom * 0.6)
		if _inner_ring_mat != null:
			_inner_ring_mat.set_shader_parameter("intensity", lerpf(4.4, 1.2, eu))

	if _debris_mm != null and _debris_mm.multimesh != null:
		_debris_mm.visible = true
		var mm := _debris_mm.multimesh
		var stretch := lerpf(1.0, 6.2, minf(eu * 1.8, 1.0))
		for i in _debris_dirs.size():
			var dir := _debris_dirs[i]
			var dist := _debris_speeds[i] * dt_boom * (0.65 + 0.55 * surge)
			var up_vec := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
			var basis := Basis.looking_at(dir, up_vec)
			var sc := _debris_scales[i]
			basis = basis.scaled(Vector3(sc * 0.85, sc * 0.85, sc * stretch))
			mm.set_instance_transform(i, Transform3D(basis, dir * dist))

	# Brief blinding ignition micro-flash fading slightly so rings & debris read clearly, then full whiteout
	var micro_flash := 0.34 * exp(-dt_boom * 8.0) if dt_boom < 0.38 else 0.0
	var white_wash := smoothstep(PHASE_END_INSTABILITY + 0.68, PHASE_END_EXPLODE, _elapsed)
	var white_a := clampf(maxf(micro_flash, white_wash), 0.0, 1.0)
	if white_flash_rect != null:
		white_flash_rect.color = Color(0.98, 0.99, 1.0, white_a)


func _build_credits_entries() -> void:
	if credits_vbox == null:
		return
	_thank_you_box = null
	_pre_thanks_spacer = null
	for ch in credits_vbox.get_children():
		credits_vbox.remove_child(ch)
		ch.queue_free()

	for idx in range(CREDITS_SECTIONS.size()):
		var sec := CREDITS_SECTIONS[idx]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		var head_lbl := Label.new()
		head_lbl.text = String(sec.get("head", ""))
		head_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var is_acc := bool(sec.get("accent", false))
		head_lbl.add_theme_font_size_override("font_size", 24 if idx == CREDITS_SECTIONS.size() - 1 else (22 if is_acc else 16))
		head_lbl.add_theme_color_override("font_color", Color(0.68, 0.20, 0.08, 1.0) if is_acc else Color(0.10, 0.36, 0.50, 1.0))
		box.add_child(head_lbl)

		var body_lbl := Label.new()
		body_lbl.text = String(sec.get("body", ""))
		body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.custom_minimum_size = Vector2(680.0, 0.0)
		body_lbl.add_theme_font_size_override("font_size", 17 if idx == CREDITS_SECTIONS.size() - 1 else (16 if is_acc else 15))
		body_lbl.add_theme_color_override("font_color", Color(0.12, 0.14, 0.18, 0.96))
		box.add_child(body_lbl)

		if idx < CREDITS_SECTIONS.size() - 1:
			var spacer := Control.new()
			var gap_h: float = 440.0 if idx == CREDITS_SECTIONS.size() - 2 else 26.0
			spacer.custom_minimum_size = Vector2(0.0, gap_h)
			if idx == CREDITS_SECTIONS.size() - 2:
				_pre_thanks_spacer = spacer
			box.add_child(spacer)
		else:
			_thank_you_box = box
		credits_vbox.add_child(box)

	_credits_total_h = float(CREDITS_SECTIONS.size()) * 112.0 + 520.0


func _populate_starfield() -> void:
	if starfield_mm == null:
		return
	var count := 560
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sphere := BoxMesh.new()
	sphere.size = Vector3(2.1, 2.1, 2.1)
	mm.mesh = sphere
	mm.instance_count = count

	var rng := RandomNumberGenerator.new()
	rng.seed = 94721
	for i in range(count):
		var theta := rng.randf_range(0.0, TAU)
		var phi := acos(rng.randf_range(-1.0, 1.0))
		var rad := rng.randf_range(1450.0, 2100.0)
		var p := Vector3(
			rad * sin(phi) * cos(theta),
			rad * cos(phi),
			rad * sin(phi) * sin(theta),
		)
		var s := rng.randf_range(0.32, 1.45)
		var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p)
		mm.set_instance_transform(i, xf)
		var tint_roll := rng.randf()
		var col := Color(0.72, 0.76, 0.85)
		if tint_roll < 0.25:
			col = Color(0.82, 0.54, 0.40)
		elif tint_roll < 0.45:
			col = Color(0.54, 0.66, 0.85)
		mm.set_instance_color(i, col)
	starfield_mm.multimesh = mm


func _init_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_space_audio = AudioStreamPlayer.new()
	_space_audio.name = "SpaceCreditsEngineAudio"
	_space_audio.volume_db = -10.0
	var rate := 22050
	var dur := 2.0
	var count := int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7713
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var rumble := sin(TAU * 48.0 * t) * 0.32 + sin(TAU * 96.0 * t) * 0.14
		var hiss := rng.randf_range(-1.0, 1.0) * 0.20
		lp = lerpf(lp, hiss, 0.08)
		pcm.encode_s16(i * 2, clampi(int(clampf(rumble + lp, -1.0, 1.0) * 24000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	wav.data = pcm
	_space_audio.stream = wav
	add_child(_space_audio)
	_space_audio.play()


func _play_supernova_cue(is_blast: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _sfx_player == null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "SupernovaAudio"
		add_child(_sfx_player)
	var rate := 22050
	var dur := 1.6 if is_blast else 0.75
	var count := int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313 if is_blast else 191
	var lp := 0.0
	for i in range(count):
		var u := float(i) / float(rate)
		var env := pow(1.0 - float(i) / float(count), 1.35) * minf(1.0, float(i) / 180.0)
		var sample := 0.0
		if is_blast:
			var sub := sin(TAU * lerpf(92.0, 28.0, minf(1.0, u / 0.8)) * u) * 0.65
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
			sample = clampf((sub + lp * 0.75) * env, -1.0, 1.0)
			_sfx_player.volume_db = -4.0
		else:
			sample = sin(TAU * lerpf(540.0, 880.0, u / dur) * u) * 0.35 * env
			_sfx_player.volume_db = -8.0
		pcm.encode_s16(i * 2, clampi(int(sample * 28000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_sfx_player.stream = wav
	_sfx_player.play()


func _style_dialogue_panel() -> void:
	if dialogue_panel != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.09, 0.84)
		sb.border_color = Color(0.28, 0.34, 0.42, 0.72)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		dialogue_panel.add_theme_stylebox_override("panel", sb)
	if caption_label != null:
		caption_label.add_theme_font_size_override("font_size", 15)
		caption_label.add_theme_color_override("font_color", Color(0.94, 0.95, 0.97, 1.0))
	if dialogue_label != null:
		dialogue_label.add_theme_font_size_override("font_size", 16)
		dialogue_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))


func _update_dialogue_ui() -> void:
	if dialogue_panel == null:
		return
	var active_idx: int = -1
	for i: int in range(DIALOGUE_LINES.size()):
		var entry: Dictionary = DIALOGUE_LINES[i]
		var start_t: float = float(entry.get("start", 0.0))
		var end_t: float = float(entry.get("end", 0.0))
		if _elapsed >= start_t and _elapsed < end_t:
			active_idx = i
			break

	if active_idx == -1:
		dialogue_panel.visible = false
		dialogue_panel.modulate.a = 1.0
		return

	dialogue_panel.visible = true
	var entry: Dictionary = DIALOGUE_LINES[active_idx]
	var is_pilot: bool = bool(entry.get("is_pilot", false))
	var with_static: bool = bool(entry.get("is_static", false))
	var start_t: float = float(entry.get("start", 0.0))
	var end_t: float = float(entry.get("end", 0.0))
	var full_text: String = String(entry.get("text", ""))
	if speaker_label != null:
		speaker_label.text = String(entry.get("speaker", ""))
		var sp_col := Color(1.0, 0.68, 0.34, 1.0) if is_pilot else Color(0.45, 0.88, 1.0, 1.0)
		speaker_label.add_theme_color_override("font_color", sp_col)
	if dialogue_label != null:
		var line_elapsed: float = maxf(0.0, _elapsed - start_t)
		var rate: float = 14.0 if full_text.length() <= 16 else 60.0
		var base_chars: int = 0 if full_text.length() <= 16 else 4
		var char_count: int = mini(full_text.length(), int(floor(line_elapsed * rate)) + base_chars)
		dialogue_label.text = full_text.substr(0, char_count)

	if active_idx == DIALOGUE_LINES.size() - 1:
		var fade_u: float = clampf((end_t - _elapsed) / 0.45, 0.0, 1.0)
		dialogue_panel.modulate.a = fade_u
	else:
		dialogue_panel.modulate.a = 1.0

	if active_idx != _last_dialogue_idx:
		_last_dialogue_idx = active_idx
		_play_radio_chirp(is_pilot, with_static)


func _play_radio_chirp(is_pilot: bool, with_static: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _radio_player == null:
		_radio_player = AudioStreamPlayer.new()
		_radio_player.name = "RadioChirpAudio"
		_radio_player.volume_db = -10.5
		add_child(_radio_player)
	var sample_rate: int = 22050
	var dur: float = 0.24 if with_static else 0.14
	var count: int = int(float(sample_rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var f0: float = 1120.0 if is_pilot else 1480.0
	var f1: float = 860.0 if is_pilot else 1180.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4091 + _last_dialogue_idx * 97
	for i: int in range(count):
		var u: float = float(i) / float(sample_rate)
		var env: float = (1.0 - float(i) / float(count)) * minf(1.0, float(i) / 140.0)
		var freq: float = f0 if u < 0.06 else f1
		var tone_f: float = sin(TAU * freq * u) * (0.28 if with_static else 0.42)
		var noise_f: float = rng.randf_range(-1.0, 1.0) * 0.22 if with_static else 0.0
		var sample_f: float = clampf((tone_f + noise_f) * env, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(sample_f * 32767.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	_radio_player.stream = wav
	_radio_player.play()


func get_current_dialogue_text() -> String:
	if dialogue_panel == null or not dialogue_panel.visible:
		return ""
	var sp: String = speaker_label.text if speaker_label != null else ""
	var tx: String = dialogue_label.text if dialogue_label != null else ""
	return "%s %s" % [sp, tx]
