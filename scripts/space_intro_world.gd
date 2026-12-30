extends Node3D

## Orbital space world & opening cutscene: Red Dwarf star, main planet Sector 01,
## and the SAR Dropship flying from deep space into the planet's upper cloud deck.

signal cutscene_finished(skipped: bool)

const CUTSCENE_DURATION: float = 14.5
const DIALOGUE_LINES: Array[Dictionary] = [
	{
		"start": 0.6,
		"end": 4.2,
		"speaker": "[RADIO // ORBITAL CONTROL]",
		"is_pilot": false,
		"text": "SAR-01, Sector 01 contact was lost during the solar radiation storm. No active crew transponders remain."
	},
	{
		"start": 4.2,
		"end": 7.8,
		"speaker": "[CAPTAIN SAR-01]",
		"is_pilot": true,
		"text": "Copy, Control. Entering planetary orbit now. Outposts are dark and surface relays are running on faint reserve power."
	},
	{
		"start": 7.8,
		"end": 11.2,
		"speaker": "[RADIO // ORBITAL CONTROL]",
		"is_pilot": false,
		"text": "Mission priority: recover the expedition black box. Repair BTS relays for brief radar sweeps before weather closes in."
	},
	{
		"start": 11.2,
		"end": 14.2,
		"speaker": "[CAPTAIN SAR-01]",
		"is_pilot": true,
		"text": "Understood. Entering Sector 01 upper cloud layer now. Recovery team, brace for atmospheric descent!"
	},
]

const SHIP_START_POS := Vector3(-95.0, 42.0, 210.0)
const SHIP_MID_POS := Vector3(-32.0, 10.0, 40.0)
const SHIP_END_POS := Vector3(14.0, -34.0, -104.0)
const CAMERA_HOLD_T: float = 0.52

var _elapsed: float = 0.0
var _finished: bool = false
var _cutscene_paused: bool = false
var _space_audio: AudioStreamPlayer = null

@onready var cutscene_camera: Camera3D = $CutsceneCamera
@onready var planet_mesh: Node3D = $ExoPlanet
@onready var planet_clouds: MeshInstance3D = $ExoPlanet/CloudShell
@onready var ship: Node3D = $DropshipCutscene
@onready var thruster_left: Node3D = $DropshipCutscene/ThrusterLeft
@onready var thruster_right: Node3D = $DropshipCutscene/ThrusterRight
@onready var starfield_mm: MultiMeshInstance3D = $Starfield
@onready var fade_rect: ColorRect = $IntroOverlay/CloudFadeRect
@onready var skip_label: Label = $IntroOverlay/SkipLabel
@onready var caption_label: Label = $IntroOverlay/CaptionLabel
@onready var dialogue_panel: PanelContainer = $IntroOverlay/DialoguePanel
@onready var speaker_label: Label = $IntroOverlay/DialoguePanel/Margin/VBox/SpeakerLabel
@onready var dialogue_label: Label = $IntroOverlay/DialoguePanel/Margin/VBox/DialogueLabel

var _last_dialogue_idx: int = -1
var _radio_player: AudioStreamPlayer = null


func _ready() -> void:
	add_to_group("intro_cutscene")
	if cutscene_camera != null:
		cutscene_camera.current = true
	_populate_starfield()
	_init_space_audio()
	_style_dialogue_panel()
	_update_cutscene_pose(0.0)


func set_cutscene_paused(paused: bool) -> void:
	_cutscene_paused = paused
	if _space_audio != null and is_instance_valid(_space_audio):
		_space_audio.stream_paused = paused


func _unhandled_input(event: InputEvent) -> void:
	if _finished or _cutscene_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			var root_scene := get_tree().get_first_node_in_group("world_item_manager") if is_inside_tree() else null
			if root_scene != null and root_scene.has_method("skip_intro_cutscene"):
				root_scene.call("skip_intro_cutscene")
			else:
				skip_cutscene()
			get_viewport().set_input_as_handled()


func skip_cutscene() -> void:
	if _finished:
		return
	_finish(true)


func get_fade_alpha() -> float:
	return fade_rect.color.a if fade_rect != null else 0.0


func _process(delta: float) -> void:
	if _finished or _cutscene_paused:
		return
	_elapsed += delta
	var t := clampf(_elapsed / CUTSCENE_DURATION, 0.0, 1.0)
	_update_cutscene_pose(t)
	if planet_clouds != null:
		planet_clouds.rotate_y(delta * 0.022)
	if _elapsed >= CUTSCENE_DURATION:
		_finish(false)


func _sample_ship_pos(t: float) -> Vector3:
	var u := clampf(t, 0.0, 1.0)
	var omt := 1.0 - u
	return (omt * omt) * SHIP_START_POS + (2.0 * omt * u) * SHIP_MID_POS + (u * u) * SHIP_END_POS


func _update_cutscene_pose(t: float) -> void:
	# Quadratic Bezier curve sweeping into low orbit above Sector 01
	var pos := _sample_ship_pos(t)
	var t_ahead := minf(1.0, t + 0.03)
	var pos_ahead := _sample_ship_pos(t_ahead)

	if ship != null:
		ship.position = pos
		var dir := (pos_ahead - pos).normalized()
		if dir.length_squared() > 0.001:
			# prop_dropship_sar nose points along local -Z; look_at aligns -Z toward planet approach vector
			ship.look_at(pos + dir, Vector3.UP)
			ship.rotate_object_local(Vector3.FORWARD, lerpf(-0.22, 0.14, t))
			ship.rotate_object_local(Vector3.RIGHT, lerpf(0.02, -0.14, smoothstep(0.55, 1.0, t)))

	var flicker := 0.88 + 0.24 * sin(_elapsed * 42.0)
	for thr in [thruster_left, thruster_right]:
		if thr != null:
			thr.scale = Vector3(1.0, 1.0, lerpf(0.95, 1.45, t) * flicker)

	# Two-phase camera:
	# Phase 1 (0..CAMERA_HOLD_T): chases behind ship as both approach the giant planet.
	# Phase 2 (CAMERA_HOLD_T..1): camera stays fixed in orbit while ship shrinks into the planet.
	if cutscene_camera != null and ship != null:
		var hold_ship_pos := _sample_ship_pos(CAMERA_HOLD_T)
		var cam_hold_pos := hold_ship_pos + Vector3(-9.5, 3.6, 11.5)
		var cam_pos: Vector3
		if t <= CAMERA_HOLD_T:
			var chase_k := smoothstep(0.0, 1.0, t / CAMERA_HOLD_T)
			var cam_offset := Vector3(-11.0, 4.0, 14.0).lerp(Vector3(-9.5, 3.6, 11.5), chase_k)
			cam_pos = pos + cam_offset
		else:
			cam_pos = cam_hold_pos
		var approach_aim := pos + Vector3(8.0, -4.0, -24.0)
		var entry_aim := pos.lerp(SHIP_END_POS + Vector3(2.0, -4.0, -10.0), smoothstep(CAMERA_HOLD_T, 0.92, t))
		var look_target := approach_aim if t <= CAMERA_HOLD_T else entry_aim
		cutscene_camera.position = cam_pos
		cutscene_camera.look_at(look_target, Vector3.UP)
		cutscene_camera.fov = lerpf(58.0, 63.0, minf(1.0, t / CAMERA_HOLD_T))

	if caption_label != null:
		if t < 0.38:
			caption_label.text = "SECTOR 01 // ORBITAL APPROACH"
		elif t < 0.76:
			caption_label.text = "DROPSHIP SAR-01 // TARGETING PLANET SECTOR 01"
		else:
			caption_label.text = "ENTERING UPPER CLOUD LAYER. BRACE FOR ATMOSPHERIC DESCENT!"

	_update_dialogue_ui()

	if fade_rect != null:
		var fade_a := smoothstep(0.88, 0.99, t)
		fade_rect.color = Color(0.84, 0.78, 0.76, fade_a)


func _style_dialogue_panel() -> void:
	if dialogue_panel != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.09, 0.80)
		sb.border_color = Color(0.28, 0.34, 0.42, 0.65)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		dialogue_panel.add_theme_stylebox_override("panel", sb)
	if caption_label != null:
		caption_label.add_theme_font_size_override("font_size", 15)
		caption_label.add_theme_color_override("font_color", Color(0.94, 0.95, 0.97, 1.0))
	if skip_label != null:
		skip_label.add_theme_font_size_override("font_size", 14)
		skip_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95, 0.95))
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
		return

	dialogue_panel.visible = true
	var entry: Dictionary = DIALOGUE_LINES[active_idx]
	var is_pilot: bool = bool(entry.get("is_pilot", false))
	var start_t: float = float(entry.get("start", 0.0))
	var full_text: String = String(entry.get("text", ""))
	if speaker_label != null:
		speaker_label.text = String(entry.get("speaker", ""))
		var sp_col := Color(1.0, 0.68, 0.34, 1.0) if is_pilot else Color(0.45, 0.88, 1.0, 1.0)
		speaker_label.add_theme_color_override("font_color", sp_col)
	if dialogue_label != null:
		var line_elapsed: float = maxf(0.0, _elapsed - start_t)
		var char_count: int = mini(full_text.length(), int(floor(line_elapsed * 48.0)) + 4)
		dialogue_label.text = full_text.substr(0, char_count)

	if active_idx != _last_dialogue_idx:
		_last_dialogue_idx = active_idx
		_play_radio_chirp(is_pilot)


func _play_radio_chirp(is_pilot: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _radio_player == null:
		_radio_player = AudioStreamPlayer.new()
		_radio_player.name = "RadioChirpAudio"
		_radio_player.volume_db = -11.0
		add_child(_radio_player)
	var sample_rate: int = 22050
	var dur: float = 0.14
	var count: int = int(float(sample_rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var f0: float = 1120.0 if is_pilot else 1480.0
	var f1: float = 860.0 if is_pilot else 1180.0
	for i: int in range(count):
		var u: float = float(i) / float(sample_rate)
		var env: float = (1.0 - float(i) / float(count)) * minf(1.0, float(i) / 140.0)
		var freq: float = f0 if u < 0.06 else f1
		var sample_f: float = sin(TAU * freq * u) * 0.42 * env
		var s16: int = clampi(int(sample_f * 32767.0), -32767, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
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
	return "%s: %s" % [sp, tx]


func _populate_starfield() -> void:
	if starfield_mm == null:
		return
	var count := 520
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sphere := BoxMesh.new()
	sphere.size = Vector3(3.2, 3.2, 3.2)
	mm.mesh = sphere
	mm.instance_count = count

	var rng := RandomNumberGenerator.new()
	rng.seed = 84211
	for i in range(count):
		var theta := rng.randf_range(0.0, TAU)
		var phi := acos(rng.randf_range(-1.0, 1.0))
		var rad := rng.randf_range(1250.0, 1850.0)
		var p := Vector3(
			rad * sin(phi) * cos(theta),
			rad * cos(phi),
			rad * sin(phi) * sin(theta),
		)
		var s := rng.randf_range(0.45, 2.2)
		var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p)
		mm.set_instance_transform(i, xf)
		var tint_roll := rng.randf()
		var col := Color(0.95, 0.96, 1.0)
		if tint_roll < 0.25:
			col = Color(1.0, 0.74, 0.56)
		elif tint_roll < 0.45:
			col = Color(0.72, 0.84, 1.0)
		mm.set_instance_color(i, col)
	starfield_mm.multimesh = mm


func _init_space_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_space_audio = AudioStreamPlayer.new()
	_space_audio.name = "SpaceEngineAudio"
	_space_audio.volume_db = -9.0
	var rate := 22050
	var dur := 2.0
	var count := int(float(rate) * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5519
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var rumble := sin(TAU * 46.0 * t) * 0.34 + sin(TAU * 92.0 * t) * 0.16
		var hiss := rng.randf_range(-1.0, 1.0) * 0.24
		lp = lerpf(lp, hiss, 0.08)
		var sample := clampf(rumble + lp, -1.0, 1.0)
		pcm.encode_s16(i * 2, clampi(int(sample * 24000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	wav.data = pcm
	_space_audio.stream = wav
	_space_audio.stream_paused = _cutscene_paused
	add_child(_space_audio)
	_space_audio.play()


func _finish(skipped: bool) -> void:
	_finished = true
	if fade_rect != null and not skipped:
		fade_rect.color = Color(0.84, 0.78, 0.76, 1.0)
	cutscene_finished.emit(skipped)
