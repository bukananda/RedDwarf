extends Node3D

## Root coordinator for Lobby UI, world background, and authoritative player spawning.

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const SPACE_INTRO_SCENE: PackedScene = preload("res://scenes/space_intro_world.tscn")
const SPACE_CREDITS_SCENE: PackedScene = preload("res://scenes/space_credits_world.tscn")
const LOBBY_SUPERNOVA_FX_SCRIPT := preload("res://scripts/lobby_supernova_fx.gd")
const PHANTOM_ASTRONAUT_FX_SCRIPT := preload("res://scripts/phantom_astronaut_fx.gd")
const DROPPED_FLASHLIGHT_SCENE: PackedScene = preload("res://scenes/dropped_flashlight.tscn")
const OXYGEN_CANISTER_SCENE: PackedScene = preload("res://scenes/oxygen_canister.tscn")
const DROPPED_RADAR_SCENE: PackedScene = preload("res://scenes/dropped_radar.tscn")
const BACKPACK_ITEM_SCENE: PackedScene = preload("res://scenes/backpack_item.tscn")
const BATTERY_ITEM_SCENE: PackedScene = preload("res://scenes/battery_item.tscn")
const BLACK_BOX_ITEM_SCENE: PackedScene = preload("res://scenes/black_box_item.tscn")
const WATER_BOTTLE_ITEM_SCENE: PackedScene = preload("res://scenes/water_bottle.tscn")
const MEDKIT_ITEM_SCENE: PackedScene = preload("res://scenes/medkit_item.tscn")
const ANTIDOTE_ITEM_SCENE: PackedScene = preload("res://scenes/antidote_item.tscn")
const ROVER_CASE_ITEM_SCENE: PackedScene = preload("res://scenes/rover_case_item.tscn")
const ROVER_VEHICLE_SCENE: PackedScene = preload("res://scenes/rover_vehicle.tscn")
const ROVER_AKI_ITEM_SCENE: PackedScene = preload("res://scenes/rover_aki_item.tscn")
const FUEL_CAN_ITEM_SCENE: PackedScene = preload("res://scenes/fuel_can_item.tscn")
const FLARE_ITEM_SCENE: PackedScene = preload("res://scenes/flare_item.tscn")
const LOOT_DROP_CRATE_SCENE: PackedScene = preload("res://scenes/loot_drop_crate.tscn")
const WARMER_ITEM_SCENE: PackedScene = preload("res://scenes/warmer_item.tscn")
const TOOLBOX_ITEM_SCENE: PackedScene = preload("res://scenes/toolbox_item.tscn")
const DROPPED_TUTORIAL_BOOK_SCENE: PackedScene = preload("res://scenes/dropped_tutorial_book.tscn")
const REVIVAL_ITEM_SCENE: PackedScene = preload("res://scenes/revival_item.tscn")
const DRIFT_STALKER_SCENE: PackedScene = preload("res://scenes/drift_stalker.tscn")
const SANDWORM_SCENE: PackedScene = preload("res://scenes/sandworm.tscn")
const ITEM_SCENES := {
	"flashlight": DROPPED_FLASHLIGHT_SCENE,
	"oxygen": OXYGEN_CANISTER_SCENE,
	"radar": DROPPED_RADAR_SCENE,
	"backpack": BACKPACK_ITEM_SCENE,
	"battery": BATTERY_ITEM_SCENE,
	"black_box": BLACK_BOX_ITEM_SCENE,
	"water_bottle": WATER_BOTTLE_ITEM_SCENE,
	"medkit": MEDKIT_ITEM_SCENE,
	"antidote": ANTIDOTE_ITEM_SCENE,
	"rover_case": ROVER_CASE_ITEM_SCENE,
	"rover_vehicle": ROVER_VEHICLE_SCENE,
	"rover_aki": ROVER_AKI_ITEM_SCENE,
	"fuel_can": FUEL_CAN_ITEM_SCENE,
	"flare_gun": FLARE_ITEM_SCENE,
	"loot_drop_crate": LOOT_DROP_CRATE_SCENE,
	"warmer": WARMER_ITEM_SCENE,
	"toolbox": TOOLBOX_ITEM_SCENE,
	"tutorial_book": DROPPED_TUTORIAL_BOOK_SCENE,
	"revival": REVIVAL_ITEM_SCENE,
	"drift_stalker": DRIFT_STALKER_SCENE,
	"sandworm": SANDWORM_SCENE,
}

@onready var lobby_panel: PanelContainer = $CanvasLayer/LobbyPanel
@onready var hud_panel: PanelContainer = $CanvasLayer/HudPanel
@onready var crosshair: Label = $CanvasLayer/Crosshair
@onready var interact_prompt: Label = $CanvasLayer/InteractPrompt
@onready var solo_button: Button = $CanvasLayer/LobbyPanel/Margin/VBox/SoloButton
@onready var crew_count_row: HBoxContainer = $CanvasLayer/LobbyPanel/Margin/VBox/CrewCountRow
@onready var crew_count_select: OptionButton = $CanvasLayer/LobbyPanel/Margin/VBox/CrewCountRow/CrewCountSelect
@onready var host_button: Button = $CanvasLayer/LobbyPanel/Margin/VBox/HostButton
@onready var join_row: HBoxContainer = $CanvasLayer/LobbyPanel/Margin/VBox/JoinRow
@onready var ip_input: LineEdit = $CanvasLayer/LobbyPanel/Margin/VBox/JoinRow/IpInput
@onready var seed_row: HBoxContainer = $CanvasLayer/LobbyPanel/Margin/VBox/SeedRow
@onready var seed_input: LineEdit = $CanvasLayer/LobbyPanel/Margin/VBox/SeedRow/SeedInput
@onready var mode_row: HBoxContainer = $CanvasLayer/LobbyPanel/Margin/VBox/ModeRow
@onready var mode_select: OptionButton = $CanvasLayer/LobbyPanel/Margin/VBox/ModeRow/ModeSelect
@onready var custom_box: VBoxContainer = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox
@onready var custom_immortal_check: CheckBox = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/CustomImmortalCheck
@onready var custom_fly_check: CheckBox = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/CustomFlyCheck
@onready var custom_freeze_check: CheckBox = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/CustomFreezeCheck
@onready var custom_no_timer_check: CheckBox = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/CustomNoTimerCheck
@onready var custom_flat_world_check: CheckBox = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/CustomFlatWorldCheck
@onready var custom_early_monster_check: CheckBox = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/CustomEarlyMonsterCheck
@onready var time_slider: HSlider = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/TimeRow/TimeSlider
@onready var time_value_label: Label = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/TimeRow/TimeHeader/TimeValueLabel
@onready var weather_select: OptionButton = $CanvasLayer/LobbyPanel/Margin/VBox/CustomBox/WeatherRow/WeatherSelect
@onready var waiting_box: VBoxContainer = $CanvasLayer/LobbyPanel/Margin/VBox/WaitingBox
@onready var waiting_title_label: Label = $CanvasLayer/LobbyPanel/Margin/VBox/WaitingBox/WaitingTitleLabel
@onready var waiting_count_label: Label = $CanvasLayer/LobbyPanel/Margin/VBox/WaitingBox/WaitingCountLabel
@onready var waiting_roster_label: Label = $CanvasLayer/LobbyPanel/Margin/VBox/WaitingBox/WaitingRosterLabel
@onready var cancel_lobby_button: Button = $CanvasLayer/LobbyPanel/Margin/VBox/WaitingBox/CancelLobbyButton
@onready var credits_button: Button = $CanvasLayer/LobbyPanel/Margin/VBox/CreditsButton
@onready var lobby_exit_button: Button = $CanvasLayer/LobbyPanel/Margin/VBox/ExitGameButton
@onready var status_label: Label = $CanvasLayer/LobbyPanel/Margin/VBox/StatusLabel
@onready var lobby_camera: Camera3D = $LobbyCamera
@onready var players_root: Node3D = $Players
@onready var world_items_root: Node3D = $WorldItems
@onready var player_spawner: MultiplayerSpawner = $MultiplayerSpawner
@onready var item_spawner: MultiplayerSpawner = $ItemSpawner
@onready var world_sector: Node3D = $WorldSector01
@onready var spawn_points: Node3D = $WorldSector01/SpawnPoints
@onready var phase_label: Label = $CanvasLayer/HudPanel/Margin/VBox/PhaseLabel
@onready var controls_label: Label = $CanvasLayer/HudPanel/Margin/VBox/ControlsLabel
@onready var biometric_hud: Control = $CanvasLayer/BiometricHud
@onready var inventory_hud: Control = $CanvasLayer/InventoryHud
@onready var rover_telemetry_hud: Control = $CanvasLayer/RoverTelemetryHud
@onready var death_panel: PanelContainer = $CanvasLayer/DeathPanel
@onready var death_title_label: Label = $CanvasLayer/DeathPanel/Margin/VBox/Title
@onready var death_info_label: Label = $CanvasLayer/DeathPanel/Margin/VBox/DeathInfoLabel
@onready var spectate_button: Button = $CanvasLayer/DeathPanel/Margin/VBox/SpectateButton
@onready var retry_button: Button = $CanvasLayer/DeathPanel/Margin/VBox/RetryButton
@onready var pause_panel: PanelContainer = $CanvasLayer/PausePanel
@onready var pause_info_label: Label = $CanvasLayer/PausePanel/Margin/VBox/PauseInfoLabel
@onready var post_process_rect: ColorRect = $RetroPostLayer/PostProcessRect
@onready var telescope_overlay: Control = $CanvasLayer/TelescopeOverlay
@onready var quicksand_escape_hud: Control = $CanvasLayer/QuicksandEscapeHud
@onready var minimap_hud: Control = $CanvasLayer/MinimapHud

var _next_item_id: int = 0
var _space_intro_node: Node = null
var _space_intro_layer: Node = null
var _in_intro_cutscene: bool = false
var _space_credits_node: Node = null
var _space_credits_layer: Node = null
var _in_credits_cutscene: bool = false
var _credits_from_victory: bool = false
var _lobby_exit_active: bool = false
var _lobby_exit_elapsed: float = 0.0
var _lobby_exit_fx: Node = null
var _lobby_exit_whiteout: ColorRect = null
var _lobby_exit_quit_on_complete: bool = true
var _lobby_exit_completed: bool = false
var _cloud_entry_fade: ColorRect = null
var _toxic_warning_banner: PanelContainer = null
var _toxic_warning_title: Label = null
var _toxic_warning_sub: Label = null
var _toxic_warning_style: StyleBoxFlat = null
var _toxic_alarm_player: AudioStreamPlayer = null
var _toxic_warn_stream: AudioStreamWAV = null
var _toxic_fatal_stream: AudioStreamWAV = null
var _toxic_alarm_cooldown: float = 0.0
var _toxic_pulse_phase: float = 0.0
var _bts_ping_banner: PanelContainer = null
var _bts_ping_label: Label = null
var _bts_ping_style: StyleBoxFlat = null
var _bts_seen_active_sites: Dictionary = {}
var _bts_flash_timer: float = 0.0
var _bts_flash_text: String = ""
var _bts_flash_color: Color = Color(1.0, 0.72, 0.24)
var _bts_ping_stream: AudioStreamWAV = null
var _mission_won: bool = false
var _departure_launched: bool = false
var _all_boxes_notified: bool = false
var _timer_critical_notified: bool = false
var _timer_supernova_kill_delay: float = 0.0
var _phantom_fx: Node3D = null
var _rain_visor_wetness: float = 0.0
var _is_spectating: bool = false
var _spectate_index: int = 0
var _spectate_camera: Camera3D = null
var _spectate_hud: PanelContainer = null
var _spectate_label: Label = null
var _spectate_yaw: float = 0.0
var _spectate_pitch: float = 0.34
var _spectate_dist: float = 4.2
var _spectate_dragging: bool = false

const MIN_LOADING_DURATION_SEC: float = 3.2
const LOADING_TIPS: Array[String] = [
	"TIP: Fire a Signal Flare toward the open sky for an Orbital Supply Drop.",
	"TIP: Repair BTS Relays to reveal the nearest Black Box outpost for 45 seconds.",
	"TIP: Higher-tier Backpacks hold more gear, and Lv.3 lets you carry a Black Box hands-free.",
	"TIP: Close Dropship SAR blast doors when Drift Stalkers chase you back to base.",
	"TIP: Teammates carrying a Revival Kit can bring fallen crew back at 20% HP.",
	"TIP: Recover all 6 Black Boxes from Research Outposts and Lookout Towers to complete the mission.",
	"TIP: Watch out past 1,000 m, as the outer Toxic Perimeter quickly drains health and blocks Antidotes.",
	"TIP: Avoid wading into ponds with electronics; Flashlights, Radars, and Warmers short-circuit in water.",
	"TIP: Keep a Toolbox handy, since Rover hull integrity below 20% causes fuel leaks and faster Aki drain.",
	"TIP: Driving or riding inside a Rover reduces both Oxygen and Hydration drain while crossing the valley.",
	"TIP: Hit Space on the green zone three times to break free if you step into Quicksand.",
	"TIP: Watch for fast dust mounds and orange tremor rings on the Plains where Giant Sandworms strike from below.",
	"TIP: Carry an Antidote to cure spore nausea and poisoning before your health drains away.",
	"TIP: Right-Click while holding a Flashlight, Radar, or Warmer to recharge it using a spare Battery.",
	"TIP: Press M anytime to open the zoomable Sector Map, and Tab to unlock your cursor without pausing.",
	"TIP: Grab gear from the Dropship SAR rack while gliding down through the upper cloud deck.",
]
var _loading_tip_rng := RandomNumberGenerator.new()
var _last_loading_tip_idx: int = -1
var _loading_active: bool = false
var _loading_finishing: bool = false
var _loading_stage: int = 0
var _loading_warmup_frames: int = 0
var _loading_elapsed: float = 0.0
var _loading_visual_pct: float = 0.0
var _loading_target_pct: float = 0.0
var _loading_work_done: bool = false
var _loading_is_late_client: bool = false
var _loading_seed: int = 104729
var _loading_flat: bool = false
var _loading_cfg: Dictionary = {}
var _loading_pulse_t: float = 0.0
var _loading_layer: CanvasLayer = null
var _loading_root: Control = null
var _loading_stage_label: Label = null
var _loading_pct_label: Label = null
var _loading_bar_fill: ColorRect = null
var _loading_bar_track: ColorRect = null
var _loading_tip_label: Label = null
var _loading_ring_bar: ColorRect = null
var _loading_fade_tween: Tween = null
var _target_player_count: int = 2
var _lobby_waiting: bool = false
var _match_started: bool = false
var _loading_ready_peers: Dictionary = {}
var _loading_local_reported: bool = false
var _loading_barrier_wait: float = 0.0
var _cutscene_skip_broadcasted: bool = false
var _pending_cabin_local_xfs: Dictionary = {}


func _ready() -> void:
	NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.server_disconnected.connect(_on_server_disconnected)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	player_spawner.spawn_function = _custom_spawn_player
	item_spawner.spawn_function = _custom_spawn_item

	hud_panel.visible = false
	biometric_hud.visible = false
	inventory_hud.visible = false
	if rover_telemetry_hud != null:
		rover_telemetry_hud.visible = false
	if quicksand_escape_hud != null:
		quicksand_escape_hud.visible = false
	if minimap_hud != null:
		minimap_hud.visible = false
		minimap_hud.call("clear_map")
	_sync_cursor_hud_interaction()
	if minimap_hud != null:
		if minimap_hud.has_signal("expand_requested"):
			minimap_hud.connect("expand_requested", _on_minimap_expand_requested)
		if minimap_hud.has_signal("close_requested"):
			minimap_hud.connect("close_requested", _on_minimap_close_requested)
	if inventory_hud != null and inventory_hud.has_signal("slot_clicked"):
		inventory_hud.connect("slot_clicked", _on_inventory_slot_clicked)
	death_panel.visible = false
	if pause_panel != null:
		pause_panel.visible = false
	if telescope_overlay != null:
		telescope_overlay.visible = false
	_init_toxic_warning_hud()
	_init_toxic_warning_audio()
	_init_bts_ping_hud()
	_init_spectator_system()
	_init_loading_screen()
	lobby_camera.current = true
	_ensure_lobby_sky_star()
	if world_sector != null and world_sector.has_signal("dropship_ascent_finished"):
		if not world_sector.is_connected("dropship_ascent_finished", _on_dropship_ascent_finished):
			world_sector.connect("dropship_ascent_finished", _on_dropship_ascent_finished)
	_init_lobby_options()
	call_deferred("_center_lobby_panel")


func _init_lobby_options() -> void:
	if crew_count_select != null and crew_count_select.item_count == 0:
		crew_count_select.add_item("2 Players", 2)
		crew_count_select.add_item("3 Players", 3)
		crew_count_select.add_item("4 Players", 4)
		crew_count_select.select(0)
	if cancel_lobby_button != null and not cancel_lobby_button.pressed.is_connected(_on_cancel_lobby_button_pressed):
		cancel_lobby_button.pressed.connect(_on_cancel_lobby_button_pressed)
	if mode_select != null and mode_select.item_count == 0:
		mode_select.add_item("Normal Mode", 0)
		mode_select.add_item("Custom Mode", 1)
		mode_select.select(0)
		mode_select.item_selected.connect(_on_mode_selected)
	if weather_select != null and weather_select.item_count == 0:
		weather_select.add_item("Auto (Dynamic)", 0)
		weather_select.add_item("Clear", 1)
		weather_select.add_item("Heatwave (Desert)", 2)
		weather_select.add_item("Rain", 3)
		weather_select.add_item("Thunderstorm", 4)
		weather_select.add_item("Snow", 5)
		weather_select.add_item("Foggy", 6)
		weather_select.select(0)
		weather_select.item_selected.connect(_on_weather_selected)
	if time_slider != null:
		time_slider.value_changed.connect(_on_time_slider_changed)
		_on_time_slider_changed(time_slider.value)
	if custom_flat_world_check != null:
		custom_flat_world_check.toggled.connect(_on_flat_world_toggled)
	_on_mode_selected(mode_select.selected if mode_select != null else 0)


func _center_lobby_panel() -> void:
	if lobby_panel == null or not is_inside_tree():
		return
	lobby_panel.reset_size()
	var vp_size := get_viewport().get_visible_rect().size
	var min_sz := lobby_panel.get_combined_minimum_size()
	var target_sz := Vector2(maxf(420.0, min_sz.x), min_sz.y)
	lobby_panel.set_anchors_preset(Control.PRESET_CENTER)
	lobby_panel.offset_left = -target_sz.x * 0.5
	lobby_panel.offset_right = target_sz.x * 0.5
	lobby_panel.offset_top = -target_sz.y * 0.5
	lobby_panel.offset_bottom = target_sz.y * 0.5
	lobby_panel.size = target_sz
	lobby_panel.position = (vp_size - target_sz) * 0.5


func _on_mode_selected(idx: int) -> void:
	var is_custom := (idx == 1)
	if custom_box != null:
		custom_box.visible = is_custom
	_center_lobby_panel()
	call_deferred("_center_lobby_panel")
	if world_sector != null and lobby_panel.visible:
		if is_custom:
			world_sector.set("flat_world", custom_flat_world_check != null and custom_flat_world_check.button_pressed)
			if time_slider != null:
				_on_time_slider_changed(time_slider.value)
			if weather_select != null:
				_on_weather_selected(weather_select.selected)
		else:
			world_sector.set("flat_world", false)
			world_sector.call("set_time_hours", 6.0)
			world_sector.call("set_weather", 0, false, false, 1.8)
	_sync_lobby_sky_star(0.0)


func _on_flat_world_toggled(pressed: bool) -> void:
	if world_sector != null and lobby_panel.visible and mode_select != null and mode_select.selected == 1:
		world_sector.set("flat_world", pressed)


func _slider_minutes_to_hours(val: float) -> float:
	var mins := clampi(int(round(val)), 0, 1439)
	return float(mins) / 60.0


func _on_time_slider_changed(val: float) -> void:
	var mins := clampi(int(round(val)), 0, 1439)
	var hh := mins / 60
	var mm := mins % 60
	var hour_f := float(mins) / 60.0
	if time_value_label != null:
		var phase_lbl := ""
		if hour_f < 5.0:
			phase_lbl = "Midnight"
		elif hour_f < 7.5:
			phase_lbl = "Dawn"
		elif hour_f < 11.0:
			phase_lbl = "Morning"
		elif hour_f < 15.0:
			phase_lbl = "Noon"
		elif hour_f < 17.5:
			phase_lbl = "Afternoon"
		elif hour_f < 19.0:
			phase_lbl = "Dusk"
		else:
			phase_lbl = "Night"
		time_value_label.text = "%02d:%02d (%s)" % [hh, mm, phase_lbl]
	if world_sector != null and lobby_panel.visible and mode_select != null and mode_select.selected == 1:
		world_sector.call("set_time_hours", hour_f)
	_sync_lobby_sky_star(0.0)


func _on_weather_selected(idx: int) -> void:
	if world_sector == null or not lobby_panel.visible or mode_select == null or mode_select.selected != 1:
		return
	var w_choice := idx - 1
	if w_choice >= 0:
		world_sector.call("set_weather", w_choice, true, false, 1.8)
	else:
		world_sector.call("set_weather", 0, false, false, 1.8)


func _get_session_settings() -> Dictionary:
	var is_custom := mode_select != null and mode_select.selected == 1
	if not is_custom:
		return {
			"is_custom": false,
			"immortal": false,
			"allow_fly": false,
			"freeze_time": false,
			"without_timer": false,
			"flat_world": false,
			"early_monsters": false,
			"start_hour": 6.0,
			"weather_choice": -1,
		}
	var start_hour := _slider_minutes_to_hours(time_slider.value) if time_slider != null else 6.0
	var immortal_on := custom_immortal_check != null and custom_immortal_check.button_pressed
	var allow_fly := custom_fly_check != null and custom_fly_check.button_pressed
	var freeze_time := custom_freeze_check != null and custom_freeze_check.button_pressed
	var without_timer := custom_no_timer_check != null and custom_no_timer_check.button_pressed
	var flat_world := custom_flat_world_check != null and custom_flat_world_check.button_pressed
	var early_monsters := custom_early_monster_check != null and custom_early_monster_check.button_pressed
	var weather_choice := (weather_select.selected - 1) if weather_select != null else -1
	return {
		"is_custom": true,
		"immortal": immortal_on,
		"allow_fly": allow_fly,
		"freeze_time": freeze_time,
		"without_timer": without_timer,
		"flat_world": flat_world,
		"early_monsters": early_monsters,
		"start_hour": start_hour,
		"weather_choice": weather_choice,
	}


func _is_pause_menu_open() -> bool:
	return pause_panel != null and pause_panel.visible


func _is_wiring_menu_open() -> bool:
	var wiring := get_tree().get_first_node_in_group("bts_wiring_menu")
	return wiring != null and bool(wiring.get("visible"))


func _close_wiring_menu() -> void:
	var wiring := get_tree().get_first_node_in_group("bts_wiring_menu")
	if wiring != null:
		wiring.close_menu()


func _is_tutorial_book_open() -> bool:
	var book := get_tree().get_first_node_in_group("tutorial_book_menu")
	return book != null and bool(book.get("visible"))


func _close_tutorial_book() -> void:
	var book := get_tree().get_first_node_in_group("tutorial_book_menu")
	if book != null and book.has_method("close_menu"):
		book.close_menu()


func _set_pause_menu_open(open: bool) -> void:
	if pause_panel == null:
		return
	_free_cursor_unlocked = false
	if open:
		if lobby_panel.visible or not hud_panel.visible or death_panel.visible:
			return
		_set_map_expanded(false)
		_close_wiring_menu()
		_close_tutorial_book()
		var lm := get_tree().get_first_node_in_group("loot_menu")
		if lm != null and lm.visible and lm.has_method("close_menu"):
			lm.close_menu()
		pause_panel.visible = true
		if pause_info_label != null:
			pause_info_label.text = "Sector Seed: %d\nPress ESC to resume." % world_sector.world_seed
		crosshair.visible = false
		interact_prompt.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		pause_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_resume_button_pressed() -> void:
	_set_pause_menu_open(false)


func _on_pause_menu_button_pressed() -> void:
	if pause_panel != null:
		pause_panel.visible = false
	_on_back_lobby_button_pressed()


func _on_exit_button_pressed() -> void:
	get_tree().quit()


var _free_cursor_unlocked: bool = false


func _is_map_expanded() -> bool:
	return minimap_hud != null and bool(minimap_hud.get("is_expanded"))


func _set_map_expanded(open: bool) -> void:
	if minimap_hud == null:
		return
	minimap_hud.call("set_expanded", open)
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not _free_cursor_unlocked and _can_toggle_free_cursor():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_cursor_hud_interaction()


func _can_toggle_free_cursor() -> bool:
	var lm := get_tree().get_first_node_in_group("loot_menu")
	var loot_open := lm != null and bool(lm.get("visible"))
	return (
		not _in_intro_cutscene
		and not _in_credits_cutscene
		and not lobby_panel.visible
		and hud_panel.visible
		and not death_panel.visible
		and not _is_pause_menu_open()
		and not _is_wiring_menu_open()
		and not _is_tutorial_book_open()
		and not loot_open
	)


func _sync_cursor_hud_interaction() -> void:
	var allow_hud_clicks := _free_cursor_unlocked and _can_toggle_free_cursor()
	if inventory_hud != null and inventory_hud.has_method("set_cursor_unlocked"):
		inventory_hud.call("set_cursor_unlocked", allow_hud_clicks)
	if minimap_hud != null and minimap_hud.has_method("set_cursor_unlocked"):
		minimap_hud.call("set_cursor_unlocked", allow_hud_clicks)


func toggle_cursor_lock() -> void:
	if not _can_toggle_free_cursor():
		return
	_free_cursor_unlocked = not _free_cursor_unlocked
	if _free_cursor_unlocked or _is_map_expanded():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_cursor_hud_interaction()


func _on_minimap_expand_requested() -> void:
	if _free_cursor_unlocked and _can_toggle_free_cursor():
		_set_map_expanded(true)


func _on_minimap_close_requested() -> void:
	_set_map_expanded(false)


func _on_inventory_slot_clicked(slot_idx: int) -> void:
	if not _free_cursor_unlocked or not _can_toggle_free_cursor():
		return
	var local_id := str(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)
	var local_p := players_root.get_node_or_null(local_id)
	if local_p != null and not bool(local_p.get("is_dead")) and local_p.has_method("_select_slot"):
		local_p.call("_select_slot", slot_idx)


func _input(event: InputEvent) -> void:
	if _loading_active:
		return
	if _is_spectating:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_A, KEY_LEFT, KEY_Q]:
				_cycle_spectate_target(-1)
				get_viewport().set_input_as_handled()
				return
			elif event.keycode in [KEY_D, KEY_RIGHT, KEY_E]:
				_cycle_spectate_target(1)
				get_viewport().set_input_as_handled()
				return
			elif event.keycode in [KEY_ESCAPE, KEY_TAB]:
				_exit_spectator_mode(false)
				_show_death_panel()
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				_spectate_dist = maxf(2.4, _spectate_dist - 0.45)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				_spectate_dist = minf(9.0, _spectate_dist + 0.45)
			elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
				_spectate_dragging = mb.pressed
		elif event is InputEventMouseMotion and _spectate_dragging:
			var mm := event as InputEventMouseMotion
			_spectate_yaw -= mm.relative.x * 0.0055
			_spectate_pitch = clampf(_spectate_pitch - mm.relative.y * 0.0045, -0.35, 1.15)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB and _can_toggle_free_cursor():
			toggle_cursor_lock()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_M and _can_toggle_free_cursor():
			_set_map_expanded(not _is_map_expanded())
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _lobby_exit_active:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			_lobby_exit_completed = true
			_lobby_exit_active = false
			if _lobby_exit_quit_on_complete:
				get_tree().quit()
			get_viewport().set_input_as_handled()
		return
	if _loading_active:
		return
	if _in_credits_cutscene:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			_on_space_credits_closed()
			get_viewport().set_input_as_handled()
		return
	if _in_intro_cutscene:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			skip_intro_cutscene()
			get_viewport().set_input_as_handled()
		return
	if lobby_panel.visible or not hud_panel.visible or _is_wiring_menu_open() or _is_tutorial_book_open():
		return
	if event.is_action_pressed("ui_cancel") and not death_panel.visible:
		if _is_map_expanded():
			_set_map_expanded(false)
			get_viewport().set_input_as_handled()
			return
		_set_pause_menu_open(not _is_pause_menu_open())
		get_viewport().set_input_as_handled()
		return
	if _is_pause_menu_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var is_custom_round := bool(_loading_cfg.get("is_custom", false)) or bool(_get_session_settings().get("is_custom", false))
		if not is_custom_round:
			return
		if event.keycode == KEY_P:
			_ensure_phantom_fx()
			var local_id_p := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
			var local_p_key := players_root.get_node_or_null(str(local_id_p)) as Node3D
			if _phantom_fx != null and local_p_key != null and _phantom_fx.has_method("trigger_debug_spawn"):
				_phantom_fx.call("trigger_debug_spawn", world_sector, local_p_key)
			return
		var can_server := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
		if not can_server:
			return
		if event.keycode == KEY_F6:
			var next_w := (int(world_sector.get("current_weather")) + 1) % 6
			world_sector.call("set_weather", next_w, true)
		elif event.keycode == KEY_F7:
			var h_prev := fposmod(float(world_sector.call("get_time_hours")) - 1.0, 24.0)
			world_sector.call("set_time_hours", h_prev)
		elif event.keycode == KEY_F8:
			var h_next := fposmod(float(world_sector.call("get_time_hours")) + 1.0, 24.0)
			world_sector.call("set_time_hours", h_next)


func _process(delta: float) -> void:
	if _lobby_exit_active:
		_step_lobby_exit(delta)
		return
	_sync_lobby_sky_star(delta)
	if _loading_active:
		_step_loading(delta)
	if hud_panel.visible:
		var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
		var local_p := players_root.get_node_or_null(str(local_id))
		var cfg := _get_session_settings()
		var freeze_tag := " [FROZEN]" if world_sector.get("debug_time_freeze") == true else ""
		var fly_tag := " | [FLIGHT: Space/C Up/Down]" if (local_p != null and local_p.get("debug_fly") == true) else ""
		var god_tag := " | [IMMORTAL]" if (local_p != null and local_p.get("immortal") == true) else ""
		var custom_keys := " | F6:Weather F7/F8:Time P:Phantom" if bool(cfg["is_custom"]) else ""
		var w_name := str(world_sector.call("get_weather_name")) if world_sector.has_method("get_weather_name") else "Clear"
		var limit_str := str(world_sector.call("get_formatted_remaining_time")) if world_sector.has_method("get_formatted_remaining_time") else "16:00"
		var desc_tag := ""
		if world_sector.get("is_dropship_ascending") == true:
			var alt_m := int(round(float(world_sector.call("get_dropship_altitude")))) if world_sector.has_method("get_dropship_altitude") else 0
			desc_tag = " | ALT: %dm [ORBITAL LAUNCH]" % alt_m
			_update_cloud_ascent_fade(float(world_sector.get("ascent_progress")))
		elif bool(world_sector.get("is_dropship_descending")):
			var alt_m := int(round(float(world_sector.call("get_dropship_altitude")))) if world_sector.has_method("get_dropship_altitude") else 0
			desc_tag = " | ALT: %dm [CLOUD DESCENT]" % alt_m
		phase_label.text = "Time: %s (%s)%s | Timer: %s | Weather: %s%s | Black Boxes: %d/6 | Seed: %d%s%s%s" % [
			world_sector.get_formatted_time(),
			world_sector.get_phase_label(),
			freeze_tag,
			limit_str,
			w_name,
			desc_tag,
			_get_secured_black_box_count(),
			world_sector.world_seed,
			god_tag,
			fly_tag,
			custom_keys,
		]
		var rem_h := float(world_sector.call("get_remaining_hours")) if world_sector.has_method("get_remaining_hours") else 16.0
		if not _timer_critical_notified and world_sector.get("without_timer") != true and rem_h >= 0.0 and rem_h <= 1.0 and not _mission_won and not _departure_launched:
			_timer_critical_notified = true
			_bts_flash_text = "RED DWARF CRITICAL: SUPERNOVA IN UNDER 1 HOUR! RETURN TO DROPSHIP!"
			_bts_flash_color = Color(1.0, 0.28, 0.22)
			_bts_flash_timer = 6.0
		if world_sector.get("timer_expired") == true and not _mission_won and not _departure_launched:
			if _timer_supernova_kill_delay == 0.0:
				_bts_flash_text = "TIME EXPIRED: RED DWARF SUPERNOVA DETONATION!"
				_bts_flash_color = Color(1.0, 0.22, 0.16)
				_bts_flash_timer = 4.0
			_timer_supernova_kill_delay += delta
			if _timer_supernova_kill_delay >= 0.9:
				if local_p != null and not bool(local_p.get("is_dead")) and local_p.has_method("force_kill_from_supernova"):
					local_p.call("force_kill_from_supernova")
				elif _is_spectating:
					_exit_spectator_mode(false)
					_show_death_panel()
				elif death_panel != null and death_panel.visible and death_title_label != null and not death_title_label.text.begins_with("TIME EXPIRED"):
					_show_death_panel()
		if not _all_boxes_notified and _get_secured_black_box_count() >= 6:
			_all_boxes_notified = true
			_bts_flash_text = "ALL 6 BLACK BOXES SECURED: ACTIVATE FLIGHT CONSOLE TO LAUNCH!"
			_bts_flash_color = Color(0.28, 0.96, 1.0)
			_bts_flash_timer = 5.5
		_update_vitals_hud(delta)
		if _phantom_fx != null and _phantom_fx.has_method("step") and local_p is Node3D:
			_phantom_fx.call("step", delta, world_sector, local_p)
		if _is_spectating:
			_update_spectator_mode(delta)
	else:
		if _toxic_warning_banner != null:
			_toxic_warning_banner.visible = false
		if _bts_ping_banner != null:
			_bts_ping_banner.visible = false
		_toxic_alarm_cooldown = 0.0


func get_selected_crew_count() -> int:
	if crew_count_select != null and crew_count_select.selected >= 0:
		return clampi(crew_count_select.get_item_id(crew_count_select.selected), 2, NetworkManager.MAX_PLAYERS)
	return 2


func _is_networked_multiplayer() -> bool:
	return multiplayer != null and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func _get_connected_crew_count() -> int:
	if not _is_networked_multiplayer():
		return 1
	return 1 + multiplayer.get_peers().size()


func _set_lobby_waiting_ui(waiting: bool, joined_count: int = 1, target_count: int = 2, peer_ids: Array = []) -> void:
	_lobby_waiting = waiting
	if solo_button != null:
		solo_button.visible = not waiting
	if crew_count_row != null:
		crew_count_row.visible = not waiting
	if host_button != null:
		host_button.visible = not waiting
	if join_row != null:
		join_row.visible = not waiting
	if seed_row != null:
		seed_row.visible = not waiting
	if mode_row != null:
		mode_row.visible = not waiting
	if custom_box != null:
		custom_box.visible = (not waiting) and (mode_select != null and mode_select.selected == 1)
	if credits_button != null:
		credits_button.visible = not waiting
	if lobby_exit_button != null:
		lobby_exit_button.visible = not waiting
	if waiting_box != null:
		waiting_box.visible = waiting
	if waiting:
		var is_srv := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
		if waiting_title_label != null:
			waiting_title_label.text = "HOSTING CREW LOBBY: WAITING FOR ALL PLAYERS" if is_srv else "CONNECTED TO HOST: WAITING FOR ALL PLAYERS"
		if waiting_count_label != null:
			waiting_count_label.text = "Crew Joined: %d / %d" % [joined_count, target_count]
		if waiting_roster_label != null:
			var lines: Array[String] = []
			for i in range(target_count):
				if i < peer_ids.size():
					var pid := int(peer_ids[i])
					lines.append("• Slot %d: %s" % [i + 1, "Host (Crew #1)" if pid == 1 else "Crew #%d (Ready)" % pid])
				else:
					lines.append("• Slot %d: Waiting for player..." % (i + 1))
			waiting_roster_label.text = "\n".join(lines)
	_center_lobby_panel()
	call_deferred("_center_lobby_panel")


func _broadcast_lobby_waiting_state() -> void:
	if not multiplayer.is_server() or _match_started:
		return
	var peer_ids: Array[int] = [1]
	for pid in multiplayer.get_peers():
		peer_ids.append(int(pid))
	peer_ids.sort()
	var joined := peer_ids.size()
	_rpc_sync_lobby_waiting_state.rpc(joined, _target_player_count, peer_ids)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby_waiting_state(joined_count: int, target_count: int, peer_ids: Array) -> void:
	if _match_started:
		return
	_target_player_count = clampi(target_count, 1, NetworkManager.MAX_PLAYERS)
	_set_lobby_waiting_ui(true, joined_count, _target_player_count, peer_ids)
	if joined_count < _target_player_count:
		status_label.text = "Waiting for all crew members (%d / %d) before deployment..." % [joined_count, _target_player_count]
	else:
		status_label.text = "All %d crew members connected! Launching expedition..." % _target_player_count


func _ensure_phantom_fx() -> void:
	if _phantom_fx != null and is_instance_valid(_phantom_fx):
		return
	var fx := PHANTOM_ASTRONAUT_FX_SCRIPT.new() as Node3D
	if fx != null:
		fx.name = "PhantomAstronautFX"
		add_child(fx)
		_phantom_fx = fx


func _assign_phantom_session_cfg(cfg: Dictionary) -> Dictionary:
	var out := cfg.duplicate()
	var prng := RandomNumberGenerator.new()
	prng.randomize()
	var chosen_peer := 0
	if prng.randf() < float(PHANTOM_ASTRONAUT_FX_SCRIPT.SESSION_SPAWN_CHANCE):
		var peers: Array[int] = [1]
		if multiplayer.has_multiplayer_peer():
			peers = [multiplayer.get_unique_id()]
			for pid in multiplayer.get_peers():
				peers.append(int(pid))
		chosen_peer = peers[prng.randi_range(0, peers.size() - 1)]
	out["phantom_peer_id"] = chosen_peer
	out["phantom_delay_sec"] = prng.randf_range(float(PHANTOM_ASTRONAUT_FX_SCRIPT.MIN_TRIGGER_DELAY_SEC), float(PHANTOM_ASTRONAUT_FX_SCRIPT.MAX_TRIGGER_DELAY_SEC))
	out["phantom_side"] = 1 if prng.randi_range(0, 1) == 1 else -1
	return out


func _server_start_multiplayer_expedition() -> void:
	if not multiplayer.is_server() or _match_started:
		return
	_match_started = true
	_lobby_waiting = false
	_loading_ready_peers.clear()
	_cutscene_skip_broadcasted = false
	var cfg := _assign_phantom_session_cfg(_get_session_settings())
	var seed_val := _resolve_lobby_seed()
	_rpc_begin_expedition.rpc(seed_val, cfg, false)


func _prepare_round_transition_ui(seed_val: int) -> void:
	_mission_won = false
	_departure_launched = false
	_all_boxes_notified = false
	_timer_critical_notified = false
	_timer_supernova_kill_delay = 0.0
	if _phantom_fx != null and is_instance_valid(_phantom_fx) and _phantom_fx.has_method("reset_round"):
		_phantom_fx.call("reset_round")
	_rain_visor_wetness = 0.0
	_toxic_alarm_cooldown = 0.0
	_exit_spectator_mode(false)
	_close_wiring_menu()
	_close_tutorial_book()
	if _is_map_expanded():
		_set_map_expanded(false)
	if pause_panel != null:
		pause_panel.visible = false
	death_panel.visible = false
	lobby_panel.visible = false
	if rover_telemetry_hud != null:
		rover_telemetry_hud.visible = false
	if quicksand_escape_hud != null:
		quicksand_escape_hud.visible = false
	if _toxic_warning_banner != null:
		_toxic_warning_banner.visible = false
	if _bts_ping_banner != null:
		_bts_ping_banner.visible = false
	if minimap_hud != null:
		minimap_hud.visible = false
		minimap_hud.call("clear_map")
	_sync_cursor_hud_interaction()
	var lm := get_tree().get_first_node_in_group("loot_menu")
	if lm != null and lm.has_method("close_menu"):
		lm.close_menu()
	if _space_intro_layer != null and is_instance_valid(_space_intro_layer):
		_space_intro_layer.queue_free()
		_space_intro_layer = null
	_space_intro_node = null
	_in_intro_cutscene = false
	_cleanup_space_credits()
	if _cloud_entry_fade != null and is_instance_valid(_cloud_entry_fade):
		_cloud_entry_fade.visible = false
	_pending_cabin_local_xfs.clear()
	_set_post_effects(0.0, 0.0, 0.0, 0.0)
	lobby_camera.current = false
	if world_sector != null:
		if world_sector.has_method("set_pending_staged_seed"):
			world_sector.call("set_pending_staged_seed", seed_val)
		world_sector.reset_cycle()
	_reset_black_box_bays()


@rpc("authority", "call_local", "reliable")
func _rpc_begin_expedition(seed_val: int, cfg: Dictionary, is_late_join: bool = false) -> void:
	_match_started = true
	_lobby_waiting = false
	_cutscene_skip_broadcasted = false
	_loading_ready_peers.clear()
	_prepare_round_transition_ui(seed_val)
	_begin_staged_loading(seed_val, cfg, is_late_join)


func _on_cancel_lobby_button_pressed() -> void:
	NetworkManager.disconnect_game()
	status_label.text = "Left crew staging lobby."
	_return_to_lobby()


func _on_solo_button_pressed() -> void:
	_target_player_count = 1
	_lobby_waiting = false
	_match_started = false
	status_label.text = "Starting Solo mode..."
	NetworkManager.start_solo()


func _on_host_button_pressed() -> void:
	_target_player_count = get_selected_crew_count()
	_lobby_waiting = true
	_match_started = false
	var err := NetworkManager.host_game(NetworkManager.DEFAULT_PORT, _target_player_count)
	if err != OK:
		_lobby_waiting = false
		status_label.text = "Failed to host server (code %d). Port may be in use." % err
	else:
		status_label.text = "Server active on port %d. Waiting for crew (1 / %d)..." % [NetworkManager.DEFAULT_PORT, _target_player_count]


func _on_join_button_pressed() -> void:
	_lobby_waiting = true
	_match_started = false
	var address := ip_input.text
	status_label.text = "Connecting to %s..." % (address if not address.strip_edges().is_empty() else "127.0.0.1")
	var err := NetworkManager.join_game(address)
	if err != OK:
		_lobby_waiting = false
		status_label.text = "Failed to start connection (code %d)." % err


func _on_connection_succeeded() -> void:
	if not _is_networked_multiplayer() or _target_player_count <= 1:
		_match_started = true
		_lobby_waiting = false
		_cutscene_skip_broadcasted = false
		lobby_panel.visible = false
		if rover_telemetry_hud != null:
			rover_telemetry_hud.visible = false
		lobby_camera.current = false
		_begin_staged_loading(_resolve_lobby_seed(), _assign_phantom_session_cfg(_get_session_settings()))
		return
	if multiplayer.is_server():
		_broadcast_lobby_waiting_state()
		if _get_connected_crew_count() >= _target_player_count:
			_server_start_multiplayer_expedition()
	else:
		_set_lobby_waiting_ui(true, 1, _target_player_count, [1])
		status_label.text = "Connected to Host! Waiting for all crew members to join..."


func _begin_staged_loading(seed_override: int = -1, cfg_override: Dictionary = {}, is_late_join: bool = false) -> void:
	_loading_cfg = cfg_override if not cfg_override.is_empty() else _assign_phantom_session_cfg(_get_session_settings())
	_loading_seed = seed_override if seed_override > 0 else _resolve_lobby_seed()
	_loading_flat = bool(_loading_cfg.get("flat_world", false))
	_ensure_phantom_fx()
	var my_peer_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var phantom_on := (not is_late_join) and (int(_loading_cfg.get("phantom_peer_id", 0)) == my_peer_id)
	if _phantom_fx != null and is_instance_valid(_phantom_fx) and _phantom_fx.has_method("configure_round"):
		_phantom_fx.call("configure_round", phantom_on, float(_loading_cfg.get("phantom_delay_sec", 90.0)), int(_loading_cfg.get("phantom_side", 1)))
	if world_sector != null and world_sector.has_method("set_pending_staged_seed"):
		world_sector.call("set_pending_staged_seed", _loading_seed)
	_loading_active = true
	_loading_finishing = false
	if _loading_fade_tween != null and is_instance_valid(_loading_fade_tween):
		_loading_fade_tween.kill()
	_loading_fade_tween = null
	_loading_stage = 0
	_loading_warmup_frames = 0
	_loading_elapsed = 0.0
	_loading_visual_pct = 0.02
	_loading_target_pct = 0.14
	_loading_work_done = false
	_loading_local_reported = false
	_loading_barrier_wait = 0.0
	_loading_is_late_client = is_late_join
	_loading_pulse_t = 0.0
	hud_panel.visible = false
	biometric_hud.visible = false
	inventory_hud.visible = false
	crosshair.visible = false
	interact_prompt.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _loading_layer != null:
		_loading_layer.visible = true
	if _loading_root != null:
		_loading_root.modulate = Color.WHITE
		_loading_root.mouse_filter = Control.MOUSE_FILTER_STOP
	if _loading_tip_label != null:
		_loading_tip_label.text = _pick_random_loading_tip()
	_update_loading_ui("Initializing Planetary Seed & Sector Telemetry...")


func _pick_random_loading_tip() -> String:
	if LOADING_TIPS.is_empty():
		return ""
	_loading_tip_rng.randomize()
	var idx := _loading_tip_rng.randi_range(0, LOADING_TIPS.size() - 1)
	if LOADING_TIPS.size() > 1 and idx == _last_loading_tip_idx:
		idx = (idx + _loading_tip_rng.randi_range(1, LOADING_TIPS.size() - 1)) % LOADING_TIPS.size()
	_last_loading_tip_idx = idx
	return LOADING_TIPS[idx]


func _init_loading_screen() -> void:
	if _loading_layer != null:
		return
	var layer := CanvasLayer.new()
	layer.name = "LoadingLayer"
	layer.layer = 10
	layer.visible = false

	var root_ctrl := Control.new()
	root_ctrl.name = "LoadingRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.024, 0.032, 0.050, 1.0)
	root_ctrl.add_child(bg)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -290.0
	card.offset_right = 290.0
	card.offset_top = -125.0
	card.offset_bottom = 125.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.062, 0.092, 0.94)
	style.border_color = Color(0.22, 0.80, 0.96, 0.78)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", style)
	root_ctrl.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "RED DWARF EXPEDITION // SECTOR 01"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Preparing Planetary Terrain, Atmosphere & Orbital Approach"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.74, 0.84, 0.92))
	vbox.add_child(sub)

	var track_holder := Control.new()
	track_holder.custom_minimum_size = Vector2(520.0, 20.0)
	vbox.add_child(track_holder)

	var track := ColorRect.new()
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.color = Color(0.08, 0.12, 0.18, 1.0)
	track_holder.add_child(track)

	var fill := ColorRect.new()
	fill.position = Vector2(2.0, 2.0)
	fill.size = Vector2(12.0, 16.0)
	fill.color = Color(0.24, 0.90, 0.98, 1.0)
	track_holder.add_child(fill)

	var ring_bar := ColorRect.new()
	ring_bar.position = Vector2(2.0, 2.0)
	ring_bar.size = Vector2(40.0, 16.0)
	ring_bar.color = Color(1.0, 0.68, 0.24, 0.45)
	track_holder.add_child(ring_bar)

	var row := HBoxContainer.new()
	vbox.add_child(row)

	var stage_lbl := Label.new()
	stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_lbl.add_theme_font_size_override("font_size", 13)
	stage_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	stage_lbl.text = "Initializing..."
	row.add_child(stage_lbl)

	var pct_lbl := Label.new()
	pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct_lbl.add_theme_font_size_override("font_size", 14)
	pct_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.30))
	pct_lbl.text = "0%"
	row.add_child(pct_lbl)

	var tip_lbl := Label.new()
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.add_theme_font_size_override("font_size", 12)
	tip_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.84))
	tip_lbl.text = LOADING_TIPS[0]
	vbox.add_child(tip_lbl)

	add_child(layer)
	_loading_layer = layer
	_loading_root = root_ctrl
	_loading_stage_label = stage_lbl
	_loading_pct_label = pct_lbl
	_loading_bar_fill = fill
	_loading_bar_track = track
	_loading_tip_label = tip_lbl
	_loading_ring_bar = ring_bar


func _update_loading_ui(stage_text: String = "") -> void:
	if not stage_text.is_empty() and _loading_stage_label != null:
		_loading_stage_label.text = stage_text
	if _loading_pct_label != null:
		_loading_pct_label.text = "%d%%" % clampi(int(round(_loading_visual_pct * 100.0)), 0, 100)
	if _loading_bar_fill != null and _loading_bar_track != null:
		var track_w := maxf(40.0, _loading_bar_track.size.x)
		var fill_w := clampf((track_w - 4.0) * _loading_visual_pct, 4.0, track_w - 4.0)
		_loading_bar_fill.size.x = fill_w
		if _loading_ring_bar != null:
			var shimmer_x := clampf(fill_w - 42.0, 2.0, maxf(2.0, track_w - 44.0))
			_loading_ring_bar.position.x = shimmer_x
			_loading_ring_bar.modulate.a = 0.35 + 0.35 * sin(_loading_pulse_t * 6.5)


func _step_loading(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_loading_pulse_t += dt
	_loading_elapsed += dt
	_loading_warmup_frames += 1

	var is_srv := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	match _loading_stage:
		0:
			if _loading_warmup_frames >= 2:
				if world_sector != null:
					world_sector.call("apply_world_seed_stage", 0, _loading_seed, 1 if _loading_flat else 0)
				_loading_stage = 1
				_loading_warmup_frames = 0
				_loading_target_pct = 0.24
				_update_loading_ui("Constructing 2 km Sector Terrain & Outposts...")
		1:
			if _loading_warmup_frames >= 2:
				if world_sector != null:
					world_sector.call("apply_world_seed_stage", 1, _loading_seed, 1 if _loading_flat else 0)
				_loading_stage = 2
				_loading_warmup_frames = 0
				_loading_target_pct = 0.48
				_update_loading_ui("Generating Alien Flora, Grass & Atmospheric Clouds...")
		2:
			if _loading_warmup_frames >= 2:
				if world_sector != null:
					world_sector.call("apply_world_seed_stage", 2, _loading_seed, 1 if _loading_flat else 0)
				_loading_stage = 3
				_loading_warmup_frames = 0
				_loading_target_pct = 0.70
				_update_loading_ui("Deploying Dropship SAR, Rovers & Expedition Gear...")
		3:
			if _loading_warmup_frames >= 2:
				if is_srv and world_sector != null:
					world_sector.configure_session(float(_loading_cfg.get("start_hour", 6.0)), bool(_loading_cfg.get("freeze_time", false)), int(_loading_cfg.get("weather_choice", 0)), bool(_loading_cfg.get("early_monsters", false)), bool(_loading_cfg.get("without_timer", false)))
					if world_sector.has_method("begin_dropship_descent"):
						world_sector.begin_dropship_descent()
						world_sector.set_descent_paused(true)
					_spawn_initial_rack_items()
					_register_airborne_cabin_items()
					_spawn_player(multiplayer.get_unique_id())
					if _is_networked_multiplayer():
						for pid in multiplayer.get_peers():
							_spawn_player(int(pid))
				elif not _loading_is_late_client and world_sector != null and world_sector.has_method("begin_dropship_descent"):
					world_sector.begin_dropship_descent()
					world_sector.set_descent_paused(true)
				# Keep gameplay world visible behind opaque LoadingOverlay for GPU shader/mesh warmup
				if world_sector != null:
					world_sector.visible = true
				if players_root != null:
					players_root.visible = true
				var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
				var local_p := players_root.get_node_or_null(str(local_id))
				if local_p != null and local_p.has_method("_update_camera_mode"):
					local_p.call("_update_camera_mode")
				_loading_stage = 4
				_loading_warmup_frames = 0
				_loading_target_pct = 0.85
				_update_loading_ui("Pre-Warming Planet Shaders & Geometry...")
		4:
			if _loading_warmup_frames >= 6:
				if _loading_is_late_client:
					_loading_is_late_client = float(world_sector.get("descent_progress")) > 0.35
				if not _loading_is_late_client:
					_begin_space_intro_cutscene(true)
				_loading_stage = 5
				_loading_warmup_frames = 0
				_loading_target_pct = 0.94
				_update_loading_ui("Pre-Warming Orbital Approach Cutscene...")
		5:
			if _loading_warmup_frames >= 6:
				_loading_work_done = true
				_loading_stage = 6
				_loading_target_pct = 1.0
				_update_loading_ui("Deployment Ready. Entering Orbital Approach...")
		6:
			pass

	var time_cap := clampf(_loading_elapsed / MIN_LOADING_DURATION_SEC, 0.0, 0.96)
	var desired_pct := _loading_target_pct if (_loading_work_done and _loading_elapsed >= MIN_LOADING_DURATION_SEC) else minf(_loading_target_pct, maxf(0.12, time_cap))
	var fill_speed := 1.45 if (_loading_work_done and _loading_elapsed >= MIN_LOADING_DURATION_SEC) else 0.72
	_loading_visual_pct = move_toward(_loading_visual_pct, desired_pct, dt * fill_speed)
	_update_loading_ui()

	if _loading_work_done and _loading_elapsed >= MIN_LOADING_DURATION_SEC and _loading_visual_pct >= 0.998 and not _loading_finishing:
		if _is_networked_multiplayer():
			if not _loading_local_reported:
				_loading_local_reported = true
				_update_loading_ui("Syncing Crew: Waiting for all players to finish loading...")
				_rpc_report_loading_ready.rpc_id(1)
			if is_srv:
				_loading_barrier_wait += dt
				if _loading_barrier_wait >= 12.0:
					_rpc_release_loading_barrier.rpc()
		else:
			_finish_staged_loading()


@rpc("any_peer", "call_local", "reliable")
func _rpc_report_loading_ready() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	_loading_ready_peers[sender_id] = true
	_check_loading_barrier_complete()


func _check_loading_barrier_complete() -> void:
	if not multiplayer.is_server() or not _loading_active or _loading_finishing:
		return
	if not _loading_ready_peers.has(1):
		return
	for pid in multiplayer.get_peers():
		if not _loading_ready_peers.has(int(pid)):
			return
	if world_sector != null and world_sector.has_method("get_cabin_ride_local_map"):
		var map: Dictionary = world_sector.call("get_cabin_ride_local_map")
		if not map.is_empty():
			_rpc_sync_cabin_items.rpc(map)
	_rpc_release_loading_barrier.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_release_loading_barrier() -> void:
	if _loading_active and not _loading_finishing:
		_finish_staged_loading()


func _finish_staged_loading() -> void:
	_loading_finishing = true
	_loading_active = false
	if _loading_is_late_client:
		_enter_active_gameplay(false)
	else:
		if _space_intro_node != null and is_instance_valid(_space_intro_node) and _space_intro_node.has_method("set_cutscene_paused"):
			_space_intro_node.call("set_cutscene_paused", false)
	if _loading_root != null and is_instance_valid(_loading_root) and _loading_layer != null and _loading_layer.visible:
		_loading_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _loading_fade_tween != null and is_instance_valid(_loading_fade_tween):
			_loading_fade_tween.kill()
		var tw := _loading_root.create_tween()
		_loading_fade_tween = tw
		tw.tween_property(_loading_root, "modulate:a", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			if is_instance_valid(_loading_layer):
				_loading_layer.visible = false
			if is_instance_valid(_loading_root):
				_loading_root.mouse_filter = Control.MOUSE_FILTER_STOP
			_loading_fade_tween = null
			_loading_finishing = false
		)
	else:
		_loading_finishing = false


func _flush_loading_immediately() -> void:
	if not _loading_active:
		return
	var is_srv := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	if _loading_stage <= 0 and is_srv and world_sector != null:
		world_sector.call("apply_world_seed_stage", 0, _loading_seed, 1 if _loading_flat else 0)
	if _loading_stage <= 1 and is_srv and world_sector != null:
		world_sector.call("apply_world_seed_stage", 1, _loading_seed, 1 if _loading_flat else 0)
	if _loading_stage <= 2 and is_srv and world_sector != null:
		world_sector.call("apply_world_seed_stage", 2, _loading_seed, 1 if _loading_flat else 0)
	if _loading_stage <= 3 and is_srv and world_sector != null:
		world_sector.configure_session(float(_loading_cfg.get("start_hour", 6.0)), bool(_loading_cfg.get("freeze_time", false)), int(_loading_cfg.get("weather_choice", 0)), bool(_loading_cfg.get("early_monsters", false)), bool(_loading_cfg.get("without_timer", false)))
		if world_sector.has_method("begin_dropship_descent"):
			world_sector.begin_dropship_descent()
			world_sector.set_descent_paused(true)
		_spawn_initial_rack_items()
		_register_airborne_cabin_items()
		_spawn_player(multiplayer.get_unique_id())
	_loading_active = false
	_loading_finishing = false
	_loading_work_done = true
	if _loading_layer != null:
		_loading_layer.visible = false


func is_loading_active() -> bool:
	return _loading_active


func get_loading_progress() -> float:
	return _loading_visual_pct


func _register_airborne_cabin_items() -> void:
	if world_sector == null or not world_sector.has_method("register_cabin_ride_item"):
		return
	for item in world_items_root.get_children():
		if item is RigidBody3D and (item as Node3D).global_position.y > 50.0:
			world_sector.register_cabin_ride_item(item)
	if _is_networked_multiplayer() and multiplayer.is_server() and world_sector.has_method("get_cabin_ride_local_map"):
		var map: Dictionary = world_sector.call("get_cabin_ride_local_map")
		if not map.is_empty():
			_rpc_sync_cabin_items.rpc(map)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_cabin_items(map: Dictionary) -> void:
	for k in map.keys():
		var item_name := str(k)
		var lxf: Variant = map[k]
		if not (lxf is Transform3D):
			continue
		_pending_cabin_local_xfs[item_name] = lxf
		var node := world_items_root.get_node_or_null(item_name)
		if node != null and world_sector != null and world_sector.has_method("register_cabin_ride_item"):
			world_sector.register_cabin_ride_item(node, lxf as Transform3D, true)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_cabin_item(item_name: String, local_xf: Transform3D) -> void:
	_pending_cabin_local_xfs[item_name] = local_xf
	var node := world_items_root.get_node_or_null(item_name)
	if node != null and world_sector != null and world_sector.has_method("register_cabin_ride_item"):
		world_sector.register_cabin_ride_item(node, local_xf, true)


func _spawn_isolated_space_bundle(scene_res: PackedScene, bundle_name: String, overlay_name: String, start_paused: bool = false) -> Dictionary:
	var bundle := Node.new()
	bundle.name = bundle_name
	var host_layer := CanvasLayer.new()
	host_layer.name = bundle_name + "Layer"
	host_layer.layer = 0
	var svc := SubViewportContainer.new()
	svc.name = bundle_name + "Container"
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	var sv := SubViewport.new()
	sv.name = bundle_name + "Viewport"
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.audio_listener_enable_3d = true
	svc.add_child(sv)
	host_layer.add_child(svc)
	bundle.add_child(host_layer)

	var inst := scene_res.instantiate()
	if start_paused and inst.has_method("set_cutscene_paused"):
		inst.call("set_cutscene_paused", true)
	sv.add_child(inst)
	add_child(bundle)
	var overlay := inst.get_node_or_null(overlay_name) as CanvasLayer
	if overlay != null:
		overlay.reparent(bundle, false)
		overlay.layer = 6
	return {"bundle": bundle, "node": inst}


func _begin_space_intro_cutscene(start_paused: bool = false) -> void:
	if _space_intro_layer != null and is_instance_valid(_space_intro_layer):
		_space_intro_layer.queue_free()
	_space_intro_layer = null
	_space_intro_node = null
	_in_intro_cutscene = true
	if world_sector != null:
		world_sector.visible = false
	if players_root != null:
		players_root.visible = false
	hud_panel.visible = false
	biometric_hud.visible = false
	inventory_hud.visible = false
	crosshair.visible = false
	interact_prompt.visible = false
	lobby_camera.current = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Render 3D space scene inside an isolated World3D SubViewport (layer 0), while lifting
	# IntroOverlay (layer 6) above RetroPostLayer (layer 1) so dialogue and caption text stay crisp.
	var spawned := _spawn_isolated_space_bundle(SPACE_INTRO_SCENE, "SpaceIntroBundle", "IntroOverlay", start_paused)
	_space_intro_layer = spawned["bundle"] as Node
	_space_intro_node = spawned["node"] as Node
	if _space_intro_node != null and _space_intro_node.has_signal("cutscene_finished"):
		_space_intro_node.connect("cutscene_finished", _on_space_intro_finished)


func _cleanup_space_credits() -> void:
	if _space_credits_layer != null and is_instance_valid(_space_credits_layer):
		_space_credits_layer.queue_free()
	_space_credits_layer = null
	_space_credits_node = null
	_in_credits_cutscene = false
	_credits_from_victory = false


func _on_credits_button_pressed() -> void:
	if _lobby_exit_active or _loading_active or _in_intro_cutscene or _in_credits_cutscene:
		return
	_begin_space_credits_cutscene(false)


func _ensure_lobby_sky_star() -> void:
	if _lobby_exit_fx != null and is_instance_valid(_lobby_exit_fx):
		return
	var fx := LOBBY_SUPERNOVA_FX_SCRIPT.new() as Node
	var fx_parent: Node = world_sector if world_sector != null else self
	fx_parent.add_child(fx)
	var init_h := float(world_sector.call("get_time_hours")) if world_sector != null and world_sector.has_method("get_time_hours") else 6.0
	fx.call("setup", lobby_camera, init_h, world_sector)
	_lobby_exit_fx = fx
	_sync_lobby_sky_star(0.0)


func _sync_lobby_sky_star(delta: float) -> void:
	if _lobby_exit_fx == null or not is_instance_valid(_lobby_exit_fx):
		return
	var should_show := _lobby_exit_active or (
		lobby_panel != null
		and lobby_panel.visible
		and not _in_intro_cutscene
		and not _in_credits_cutscene
		and not _loading_active
	)
	_lobby_exit_fx.visible = should_show
	if should_show and not _lobby_exit_active:
		var h := float(world_sector.call("get_time_hours")) if world_sector != null and world_sector.has_method("get_time_hours") else 6.0
		_lobby_exit_fx.call("update_time_of_day", h, world_sector)
		_lobby_exit_elapsed += delta
		_lobby_exit_fx.call("step_idle", _lobby_exit_elapsed)


func _on_lobby_exit_button_pressed() -> void:
	if _lobby_exit_active or _loading_active or _in_intro_cutscene or _in_credits_cutscene:
		return
	NetworkManager.disconnect_game()
	_ensure_lobby_sky_star()
	_lobby_exit_active = true
	_lobby_exit_elapsed = 0.0
	_lobby_exit_completed = false
	_free_cursor_unlocked = false
	_sync_cursor_hud_interaction()
	if lobby_panel != null:
		lobby_panel.visible = false
	if world_sector != null:
		world_sector.visible = true
	if lobby_camera != null:
		lobby_camera.current = true
	if _lobby_exit_whiteout == null:
		var layer := CanvasLayer.new()
		layer.name = "ExitSupernovaLayer"
		layer.layer = 12
		add_child(layer)
		var rect := ColorRect.new()
		rect.name = "ExitWhiteoutRect"
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.color = Color(0.98, 0.99, 1.0, 0.0)
		layer.add_child(rect)
		_lobby_exit_whiteout = rect
	if _lobby_exit_fx != null and is_instance_valid(_lobby_exit_fx):
		_lobby_exit_fx.visible = true
		_lobby_exit_fx.call("begin_exit", world_sector)
	_step_lobby_exit(0.0)


func _step_lobby_exit(delta: float) -> void:
	_lobby_exit_elapsed += delta
	var done: bool = _lobby_exit_fx != null and bool(_lobby_exit_fx.call("step_fx", _lobby_exit_elapsed, lobby_camera, world_sector, _lobby_exit_whiteout))
	if done:
		_lobby_exit_completed = true
		_lobby_exit_active = false
		if _lobby_exit_quit_on_complete:
			get_tree().quit()


func _begin_space_credits_cutscene(from_victory: bool = false) -> void:
	_cleanup_space_credits()
	_in_credits_cutscene = true
	_credits_from_victory = from_victory
	_free_cursor_unlocked = false
	_sync_cursor_hud_interaction()
	if lobby_panel != null:
		lobby_panel.visible = false
	if death_panel != null:
		death_panel.visible = false
	if pause_panel != null:
		pause_panel.visible = false
	if world_sector != null:
		world_sector.visible = false
	if players_root != null:
		players_root.visible = false
	hud_panel.visible = false
	biometric_hud.visible = false
	inventory_hud.visible = false
	if rover_telemetry_hud != null:
		rover_telemetry_hud.visible = false
	if minimap_hud != null:
		minimap_hud.visible = false
	crosshair.visible = false
	interact_prompt.visible = false
	lobby_camera.current = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_post_effects(0.0, 0.0, 0.0, 0.0)

	var spawned := _spawn_isolated_space_bundle(SPACE_CREDITS_SCENE, "SpaceCreditsBundle", "CreditsOverlay", false)
	_space_credits_layer = spawned["bundle"] as Node
	_space_credits_node = spawned["node"] as Node
	if _space_credits_node != null and _space_credits_node.has_signal("credits_closed"):
		_space_credits_node.connect("credits_closed", _on_space_credits_closed)


func _on_space_credits_closed() -> void:
	var was_victory := _credits_from_victory
	var completed := _space_credits_node != null and _space_credits_node.has_method("is_credits_completed") and bool(_space_credits_node.call("is_credits_completed"))
	_cleanup_space_credits()
	if world_sector != null:
		world_sector.visible = true
	if was_victory and _mission_won and not completed:
		if players_root != null:
			players_root.visible = true
		hud_panel.visible = true
		biometric_hud.visible = true
		inventory_hud.visible = true
		_show_victory_panel()
	elif was_victory:
		NetworkManager.disconnect_game()
		_mission_won = false
		if status_label != null:
			status_label.text = "Ready for drop."
		_return_to_lobby()
	else:
		lobby_camera.current = true
		if lobby_panel != null:
			lobby_panel.visible = true
		_center_lobby_panel()


func skip_intro_cutscene() -> void:
	if not _in_intro_cutscene:
		return
	if _is_networked_multiplayer():
		if multiplayer.is_server():
			if not _cutscene_skip_broadcasted:
				_cutscene_skip_broadcasted = true
				_rpc_execute_skip_cutscene.rpc()
		else:
			_rpc_request_skip_cutscene.rpc_id(1)
	else:
		_execute_skip_intro_cutscene()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_skip_cutscene() -> void:
	if not multiplayer.is_server():
		return
	if not _cutscene_skip_broadcasted:
		_cutscene_skip_broadcasted = true
		_rpc_execute_skip_cutscene.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_execute_skip_cutscene() -> void:
	_execute_skip_intro_cutscene()


func _execute_skip_intro_cutscene() -> void:
	if not _in_intro_cutscene:
		return
	if _space_intro_node != null and is_instance_valid(_space_intro_node) and _space_intro_node.has_method("skip_cutscene") and not bool(_space_intro_node.get("_finished")):
		_space_intro_node.skip_cutscene()
	else:
		_on_space_intro_finished(true)


func _on_space_intro_finished(skipped: bool) -> void:
	if not _in_intro_cutscene:
		return
	if _space_intro_layer != null and is_instance_valid(_space_intro_layer):
		_space_intro_layer.queue_free()
		_space_intro_layer = null
	_space_intro_node = null
	_in_intro_cutscene = false
	_cleanup_space_credits()
	if _is_networked_multiplayer() and multiplayer.is_server() and not _cutscene_skip_broadcasted:
		_cutscene_skip_broadcasted = true
		_rpc_execute_skip_cutscene.rpc()
	_enter_active_gameplay(not skipped)


func _enter_active_gameplay(with_cloud_fade: bool) -> void:
	if _loading_active:
		_flush_loading_immediately()
	if _space_intro_layer != null and is_instance_valid(_space_intro_layer):
		_space_intro_layer.queue_free()
		_space_intro_layer = null
	_space_intro_node = null
	_in_intro_cutscene = false
	_cleanup_space_credits()
	if world_sector != null:
		world_sector.visible = true
	if players_root != null:
		players_root.visible = true
	if multiplayer.is_server() and world_sector != null and world_sector.has_method("set_descent_paused"):
		world_sector.set_descent_paused(false)
	hud_panel.visible = true
	biometric_hud.visible = true
	inventory_hud.visible = true
	crosshair.visible = true
	lobby_camera.current = false
	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var local_p := players_root.get_node_or_null(str(local_id))
	if local_p != null and local_p.has_method("_update_camera_mode"):
		local_p._update_camera_mode()
	_free_cursor_unlocked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if with_cloud_fade:
		_play_cloud_entry_dissolve()


func request_dropship_departure() -> void:
	if _departure_launched or _loading_active or _in_intro_cutscene or _in_credits_cutscene or _lobby_exit_active:
		return
	if _is_networked_multiplayer() and not multiplayer.is_server():
		_rpc_request_dropship_departure.rpc_id(1)
	else:
		_server_begin_dropship_departure()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_dropship_departure() -> void:
	if not multiplayer.is_server():
		return
	_server_begin_dropship_departure()


func _server_begin_dropship_departure() -> void:
	if _departure_launched or _in_credits_cutscene:
		return
	if _is_networked_multiplayer():
		_rpc_begin_dropship_ascent.rpc()
	else:
		_rpc_begin_dropship_ascent()


@rpc("authority", "call_local", "reliable")
func _rpc_begin_dropship_ascent() -> void:
	_departure_launched = true
	_free_cursor_unlocked = false
	_close_wiring_menu()
	_close_tutorial_book()
	if _is_map_expanded():
		_set_map_expanded(false)
	var lm := get_tree().get_first_node_in_group("loot_menu")
	if lm != null and lm.visible and lm.has_method("close_menu"):
		lm.close_menu()
	if pause_panel != null and pause_panel.visible:
		pause_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_bts_flash_text = "DROPSHIP SAR-01 // IGNITION SEQUENCE ACTIVE: ASCENDING TO ORBIT!"
	_bts_flash_color = Color(0.32, 0.94, 1.0)
	_bts_flash_timer = 4.2
	if world_sector != null and world_sector.has_method("begin_dropship_ascent"):
		world_sector.call("begin_dropship_ascent")
		if _is_networked_multiplayer() and multiplayer.is_server() and world_sector.has_method("get_cabin_ride_local_map"):
			var map: Dictionary = world_sector.call("get_cabin_ride_local_map")
			if not map.is_empty():
				_rpc_sync_cabin_items.rpc(map)


func _on_dropship_ascent_finished() -> void:
	if _in_credits_cutscene:
		return
	if _is_networked_multiplayer() and not multiplayer.is_server():
		return
	if _is_networked_multiplayer():
		_rpc_begin_space_ending_credits.rpc()
	else:
		_rpc_begin_space_ending_credits()


@rpc("authority", "call_local", "reliable")
func _rpc_begin_space_ending_credits() -> void:
	if _in_credits_cutscene:
		return
	_mission_won = true
	if world_sector != null and world_sector.has_method("finish_dropship_ascent_immediately"):
		world_sector.call("finish_dropship_ascent_immediately")
	var had_cloud_veil := _cloud_entry_fade != null and is_instance_valid(_cloud_entry_fade) and _cloud_entry_fade.visible
	_begin_space_credits_cutscene(true)
	if had_cloud_veil:
		_play_cloud_entry_dissolve()


func _update_cloud_ascent_fade(ascent_prog: float) -> void:
	var alpha := smoothstep(0.76, 0.98, clampf(ascent_prog, 0.0, 1.0))
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	if alpha <= 0.005:
		if _cloud_entry_fade != null and is_instance_valid(_cloud_entry_fade):
			_cloud_entry_fade.visible = false
		return
	if _cloud_entry_fade == null or not is_instance_valid(_cloud_entry_fade):
		_cloud_entry_fade = ColorRect.new()
		_cloud_entry_fade.name = "CloudEntryFade"
		_cloud_entry_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cloud_entry_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(_cloud_entry_fade)
	_cloud_entry_fade.visible = true
	_cloud_entry_fade.color = Color(0.84, 0.78, 0.76, alpha)


func _play_cloud_entry_dissolve() -> void:
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	if _cloud_entry_fade == null or not is_instance_valid(_cloud_entry_fade):
		_cloud_entry_fade = ColorRect.new()
		_cloud_entry_fade.name = "CloudEntryFade"
		_cloud_entry_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cloud_entry_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(_cloud_entry_fade)
	_cloud_entry_fade.visible = true
	_cloud_entry_fade.color = Color(0.84, 0.78, 0.76, 1.0)
	var tw := _cloud_entry_fade.create_tween()
	tw.tween_property(_cloud_entry_fade, "color:a", 0.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_cloud_entry_fade):
			_cloud_entry_fade.visible = false
	)


func _resolve_lobby_seed() -> int:
	if seed_input == null:
		return randi_range(100000, 999999)
	var raw := seed_input.text.strip_edges()
	if raw.is_empty():
		return randi_range(100000, 999999)
	if raw.is_valid_int():
		return maxi(1, abs(raw.to_int()))
	return maxi(1, abs(raw.hash()))


func _spawn_initial_rack_items() -> void:
	if world_items_root.get_child_count() > 0:
		return
	for fl_slot in get_tree().get_nodes_in_group("rack_flashlight_slots"):
		if fl_slot is Node3D:
			spawn_dropped_flashlight((fl_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO, false)
	for o2_slot in get_tree().get_nodes_in_group("oxygen_canister_slots"):
		if o2_slot is Node3D:
			spawn_oxygen_canister((o2_slot as Node3D).global_transform)
	for rad_slot in get_tree().get_nodes_in_group("rack_radar_slots"):
		if rad_slot is Node3D:
			spawn_dropped_radar((rad_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO)
	for bag_slot in get_tree().get_nodes_in_group("backpack_slots"):
		if bag_slot is Node3D:
			spawn_backpack_item((bag_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO, 1, "[]")
	var op_bag_rng := RandomNumberGenerator.new()
	var seed_val := int(world_sector.get("world_seed")) if world_sector != null else 104729
	op_bag_rng.seed = abs(hash("%d:outpost_backpacks" % seed_val))
	for op_bag_slot in get_tree().get_nodes_in_group("outpost_backpack_slots"):
		if op_bag_slot is Node3D:
			# Every outpost has a guaranteed backpack: Lv1 (58%) > Lv2 (29%) > Lv3 (13%)
			var roll := op_bag_rng.randf()
			var bag_lvl := 1
			if roll >= 0.87:
				bag_lvl = 3
			elif roll >= 0.58:
				bag_lvl = 2
			spawn_backpack_item((op_bag_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO, bag_lvl, "[]")
	for bag2_slot in get_tree().get_nodes_in_group("backpack_lv2_slots"):
		if bag2_slot is Node3D:
			spawn_backpack_item((bag2_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO, 2, "[]")
	for bag3_slot in get_tree().get_nodes_in_group("backpack_lv3_slots"):
		if bag3_slot is Node3D:
			spawn_backpack_item((bag3_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO, 3, "[]")
	for bat_slot in get_tree().get_nodes_in_group("battery_slots"):
		if bat_slot is Node3D:
			spawn_battery_item((bat_slot as Node3D).global_transform)
	_spawn_scattered_black_boxes(seed_val)
	for wb_slot in get_tree().get_nodes_in_group("water_bottle_slots"):
		if wb_slot is Node3D:
			spawn_water_bottle((wb_slot as Node3D).global_transform)
	for mk_slot in get_tree().get_nodes_in_group("medkit_slots"):
		if mk_slot is Node3D:
			spawn_medkit((mk_slot as Node3D).global_transform)
	for rc_slot in get_tree().get_nodes_in_group("rover_case_slots"):
		if rc_slot is Node3D:
			spawn_rover_case_item((rc_slot as Node3D).global_transform, Vector3.ZERO, Vector3.ZERO, false)
	_spawn_outpost_rovers_and_supplies(seed_val)
	_spawn_world_loot_boxes(seed_val)


func _spawn_outpost_rovers_and_supplies(seed_val: int) -> void:
	# Starter Aki, Fuel Can & Signal Flare near Dropship rear gear rack
	var rack := world_sector.get_node_or_null("DropshipSAR/EquipmentRack") as Node3D if world_sector != null else null
	if rack != null:
		var aki_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.75, 0.35, 0.55))
		var fuel_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.75, 0.35, 0.55))
		var flare_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.40, 0.65))
		var warmer_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.38, 0.38, 0.58))
		var toolbox_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.38, 0.38, 0.58))
		var antidote_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.90))
		var revival_xf := rack.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.42, 0.36, 0.92))
		var aki_slot := world_sector.get_node_or_null("DropshipSAR/AkiCharger/AkiSlot") as Node3D
		spawn_rover_aki_item(aki_slot.global_transform if aki_slot != null else aki_xf)
		spawn_fuel_can_item(fuel_xf)
		spawn_flare_item(flare_xf)
		spawn_warmer_item(warmer_xf)
		spawn_toolbox_item(toolbox_xf)
		spawn_antidote(antidote_xf)
		spawn_revival_item(revival_xf)

	if world_sector == null:
		return
	var outposts_raw: Variant = world_sector.get("outposts")
	if not (outposts_raw is Array):
		return
	var ops := outposts_raw as Array
	var rng := RandomNumberGenerator.new()
	rng.seed = abs(hash("%d:outpost_rovers" % seed_val))

	var eligible: Array[Dictionary] = []
	for op_var in ops:
		if not (op_var is Dictionary):
			continue
		var op := op_var as Dictionary
		if bool(op.get("is_lookout", false)):
			continue
		eligible.append(op)
	# Shuffle deterministically
	for i in range(eligible.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := eligible[i]
		eligible[i] = eligible[j]
		eligible[j] = tmp

	var target_rovers := clampi(eligible.size(), 2, 4)
	var spawned_rovers := 0
	for idx in range(eligible.size()):
		var op := eligible[idx]
		var should_spawn_rover := (idx < 2) or (spawned_rovers < target_rovers and rng.randf() < 0.45)
		var pos2d: Vector2 = op.get("pos", Vector2.ZERO)
		var yaw: float = float(op.get("yaw", 0.0))
		if should_spawn_rover:
			var best_xf := _find_outpost_park_xform(pos2d, yaw, rng)
			var init_fuel := rng.randf_range(48.0, 95.0)
			var init_bat := rng.randf_range(48.0, 95.0)
			spawn_rover_vehicle(best_xf, init_fuel, init_bat, false)
			spawned_rovers += 1
		# Also scatter spare Aki & Fuel Cans randomly at outposts
		if rng.randf() < 0.50:
			var sx := pos2d.x + cos(yaw + 0.9) * rng.randf_range(6.0, 10.0)
			var sz := pos2d.y + sin(yaw + 0.9) * rng.randf_range(6.0, 10.0)
			var sy: float = float(world_sector.call("sample_height", sx, sz)) + 0.45
			spawn_rover_aki_item(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(sx, sy, sz)))
		if rng.randf() < 0.55:
			var fx := pos2d.x + cos(yaw - 0.9) * rng.randf_range(6.0, 10.0)
			var fz := pos2d.y + sin(yaw - 0.9) * rng.randf_range(6.0, 10.0)
			var fy: float = float(world_sector.call("sample_height", fx, fz)) + 0.45
			spawn_fuel_can_item(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(fx, fy, fz)))
		if rng.randf() < 0.38:
			var flx := pos2d.x + cos(yaw + 2.1) * rng.randf_range(5.5, 9.0)
			var flz := pos2d.y + sin(yaw + 2.1) * rng.randf_range(5.5, 9.0)
			var fly: float = float(world_sector.call("sample_height", flx, flz)) + 0.45
			spawn_flare_item(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(flx, fly, flz)))
		if rng.randf() < 0.45:
			var wx := pos2d.x + cos(yaw - 2.1) * rng.randf_range(5.2, 8.8)
			var wz := pos2d.y + sin(yaw - 2.1) * rng.randf_range(5.2, 8.8)
			var wy: float = float(world_sector.call("sample_height", wx, wz)) + 0.45
			spawn_warmer_item(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(wx, wy, wz)), Vector3.ZERO, Vector3.ZERO, false, 100.0)
		if rng.randf() < 0.42:
			var tx := pos2d.x + cos(yaw + 0.9) * rng.randf_range(5.0, 9.2)
			var tz := pos2d.y + sin(yaw + 0.9) * rng.randf_range(5.0, 9.2)
			var ty: float = float(world_sector.call("sample_height", tx, tz)) + 0.45
			spawn_toolbox_item(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(tx, ty, tz)))
		if rng.randf() < 0.30:
			var rx := pos2d.x + cos(yaw - 1.4) * rng.randf_range(5.2, 8.8)
			var rz := pos2d.y + sin(yaw - 1.4) * rng.randf_range(5.2, 8.8)
			var ry: float = float(world_sector.call("sample_height", rx, rz)) + 0.45
			spawn_revival_item(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(rx, ry, rz)))
		if rng.randf() < 0.48:
			var ax := pos2d.x + cos(yaw - 0.9) * rng.randf_range(4.8, 8.6)
			var az := pos2d.y + sin(yaw - 0.9) * rng.randf_range(4.8, 8.6)
			var ay: float = float(world_sector.call("sample_height", ax, az)) + 0.42
			spawn_antidote(Transform3D(Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)), Vector3(ax, ay, az)))


func _find_outpost_park_xform(center_2d: Vector2, base_yaw: float, rng: RandomNumberGenerator) -> Transform3D:
	var best_pos := Vector3(center_2d.x + 15.0, float(world_sector.call("sample_height", center_2d.x + 15.0, center_2d.y)), center_2d.y)
	var best_slope := 999.0
	for k in range(8):
		var ang := base_yaw + float(k) * (TAU / 8.0) + rng.randf_range(-0.2, 0.2)
		var dist := rng.randf_range(13.5, 19.5)
		var cx := center_2d.x + cos(ang) * dist
		var cz := center_2d.y + sin(ang) * dist
		var cy: float = float(world_sector.call("sample_height", cx, cz))
		var hx: float = float(world_sector.call("sample_height", cx + 1.5, cz))
		var hz: float = float(world_sector.call("sample_height", cx, cz + 1.5))
		var slope := absf(hx - cy) + absf(hz - cy)
		if slope < best_slope:
			best_slope = slope
			best_pos = Vector3(cx, cy + 0.22, cz)
	var park_yaw := rng.randf_range(0.0, TAU)
	return Transform3D(Basis.from_euler(Vector3(0.0, park_yaw, 0.0)), best_pos)


func _spawn_scattered_black_boxes(seed_val: int) -> void:
	const TARGET_BLACK_BOXES: int = 6
	for op_node in get_tree().get_nodes_in_group("radar_outposts"):
		op_node.set_meta("has_uncollected_black_box", false)
	var low_slots: Array[Node3D] = []
	var high_slots: Array[Node3D] = []
	for slot in get_tree().get_nodes_in_group("black_box_slots"):
		if not (slot is Node3D):
			continue
		var s3 := slot as Node3D
		if str(s3.name).contains("Lookout") or (s3.get_parent() != null and str(s3.get_parent().name).begins_with("LookoutOutpost")):
			high_slots.append(s3)
		else:
			low_slots.append(s3)
	if low_slots.is_empty() and high_slots.is_empty():
		return

	var bb_rng := RandomNumberGenerator.new()
	bb_rng.seed = abs(hash("%d:black_box_spread" % seed_val))
	_shuffle_node_array(low_slots, bb_rng)
	_shuffle_node_array(high_slots, bb_rng)

	var chosen: Array[Node3D] = []
	# Ensure a mix across both high lookout outposts and low research outposts
	var take_high := mini(high_slots.size(), bb_rng.randi_range(1, 3) if not low_slots.is_empty() else TARGET_BLACK_BOXES)
	var take_low := mini(low_slots.size(), TARGET_BLACK_BOXES - take_high)
	for i in range(take_high):
		chosen.append(high_slots[i])
	for i in range(take_low):
		chosen.append(low_slots[i])
	var hi_rem := take_high
	var lo_rem := take_low
	while chosen.size() < TARGET_BLACK_BOXES and (hi_rem < high_slots.size() or lo_rem < low_slots.size()):
		if lo_rem < low_slots.size():
			chosen.append(low_slots[lo_rem])
			lo_rem += 1
		elif hi_rem < high_slots.size():
			chosen.append(high_slots[hi_rem])
			hi_rem += 1

	for bb_slot in chosen:
		var op_path: NodePath = bb_slot.get_parent().get_path() if bb_slot.get_parent() != null else NodePath("")
		spawn_black_box_item(bb_slot.global_transform, Vector3.ZERO, Vector3.ZERO, op_path)


func _shuffle_node_array(arr: Array[Node3D], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Node3D = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _on_connection_failed() -> void:
	status_label.text = "Connection failed. Make sure the Host is active and IP is correct."
	_return_to_lobby()


func _on_server_disconnected() -> void:
	status_label.text = "Disconnected from Host server."
	_return_to_lobby()


func _on_peer_connected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	if not _match_started:
		_broadcast_lobby_waiting_state()
		if _get_connected_crew_count() >= _target_player_count:
			_server_start_multiplayer_expedition()
	else:
		_spawn_player(peer_id)
		_rpc_begin_expedition.rpc_id(peer_id, _loading_seed, _loading_cfg, true)


func _on_peer_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	_loading_ready_peers.erase(peer_id)
	var player_node := players_root.get_node_or_null(str(peer_id))
	if player_node != null:
		player_node.queue_free()
	if not _match_started and _lobby_waiting:
		_broadcast_lobby_waiting_state()
	elif _loading_active:
		_check_loading_barrier_complete()


func _spawn_player(peer_id: int) -> void:
	if players_root.has_node(str(peer_id)):
		return
	var spawn_pos := _pick_safe_spawn_position()
	var cfg := _get_session_settings()
	player_spawner.spawn({
		"peer_id": peer_id,
		"pos": spawn_pos,
		"immortal": bool(cfg["immortal"]),
		"allow_fly": bool(cfg["allow_fly"]),
		"start_fly": bool(cfg["allow_fly"]),
	})


func _custom_spawn_player(data: Variant) -> Node:
	var player := PLAYER_SCENE.instantiate()
	player.name = str(data["peer_id"])
	player.position = data["pos"]
	player.set("immortal", bool(data.get("immortal", false)))
	player.set("allow_debug_fly", bool(data.get("allow_fly", false)))
	if bool(data.get("start_fly", false)):
		player.call_deferred("set_debug_fly", true)
	return player


func _pick_safe_spawn_position() -> Vector3:
	var points := spawn_points.get_children()
	if points.is_empty():
		return Vector3(0.0, 1.0, 15.0)

	var best_pos := (points[0] as Node3D).global_position
	var best_min_dist := -1.0
	for p in points:
		var marker := p as Node3D
		if marker == null:
			continue
		var min_dist := 99999.0
		for existing in players_root.get_children():
			if existing is Node3D:
				min_dist = minf(min_dist, marker.global_position.distance_to(existing.global_position))
		if min_dist > best_min_dist:
			best_min_dist = min_dist
			best_pos = marker.global_position

	if best_min_dist >= 0.0 and world_sector != null and world_sector.has_method("get_dropship_spawn_xform"):
		return (world_sector.get_dropship_spawn_xform(best_pos) as Transform3D).origin
	return best_pos


func spawn_dropped_flashlight(spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3, is_on: bool, battery: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "flashlight",
		"name": "Flashlight_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"is_on": (not is_broken) and shock_remaining <= 0.0 and is_on and battery > 0.0,
		"battery": clampf(battery, 0.0, 100.0),
		"is_broken": is_broken,
		"shock_remaining": maxf(0.0, shock_remaining),
	})


func spawn_oxygen_canister(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO, oxygen_level: float = 100.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "oxygen",
		"name": "OxygenCanister_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"oxygen_level": clampf(oxygen_level, 0.0, 100.0),
	})


func spawn_dropped_radar(spawn_xform: Transform3D, lin_vel: Vector3, ang_vel: Vector3, is_on: bool = true, battery: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "radar",
		"name": "Radar_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"is_on": (not is_broken) and shock_remaining <= 0.0 and is_on and battery > 0.0,
		"battery": clampf(battery, 0.0, 100.0),
		"is_broken": is_broken,
		"shock_remaining": maxf(0.0, shock_remaining),
	})


func spawn_backpack_item(
	spawn_xform: Transform3D,
	lin_vel: Vector3 = Vector3.ZERO,
	ang_vel: Vector3 = Vector3.ZERO,
	backpack_level: int = 1,
	loot_json: String = "[]"
) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "backpack",
		"name": "Backpack_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"backpack_level": clampi(backpack_level, 1, 3),
		"loot_json": loot_json,
	})


func spawn_battery_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO, is_broken: bool = false, shock_remaining: float = 0.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "battery",
		"name": "Battery_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"is_broken": is_broken,
		"shock_remaining": maxf(0.0, shock_remaining),
	})


func spawn_black_box_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO, source_outpost_path: NodePath = NodePath("")) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "black_box",
		"name": "BlackBox_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"source_outpost_path": source_outpost_path,
	})


func spawn_water_bottle(
	spawn_xform: Transform3D,
	lin_vel: Vector3 = Vector3.ZERO,
	ang_vel: Vector3 = Vector3.ZERO,
	water_level: float = 0.0,
	is_toxic: bool = false
) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "water_bottle",
		"name": "WaterBottle_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"water_level": water_level,
		"is_toxic": is_toxic,
	})


func spawn_medkit(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "medkit",
		"name": "Medkit_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
	})


func spawn_drift_stalker(spawn_xform: Transform3D) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "drift_stalker",
		"name": "DriftStalker_%d" % _next_item_id,
		"xform": spawn_xform,
	})


func spawn_sandworm(spawn_xform: Transform3D) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "sandworm",
		"name": "Sandworm_%d" % _next_item_id,
		"xform": spawn_xform,
	})


func spawn_tutorial_book(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "tutorial_book",
		"name": "TutorialBook_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
	})


func spawn_antidote(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "antidote",
		"name": "Antidote_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
	})


func spawn_revival_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "revival",
		"name": "RevivalKit_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
	})


func spawn_rover_case_item(
	spawn_xform: Transform3D,
	lin_vel: Vector3 = Vector3.ZERO,
	ang_vel: Vector3 = Vector3.ZERO,
	is_armed: bool = false
) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "rover_case",
		"name": "RoverCase_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"is_armed": is_armed,
	})


func spawn_rover_vehicle(spawn_xform: Transform3D, fuel: float = 100.0, battery: float = 100.0, lights_on: bool = true, hull_health: float = 100.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "rover_vehicle",
		"name": "Rover_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": Vector3.ZERO,
		"ang_vel": Vector3.ZERO,
		"rover_fuel": clampf(fuel, 0.0, 100.0),
		"rover_battery": clampf(battery, 0.0, 100.0),
		"rover_health": clampf(hull_health, 0.0, 100.0),
		"headlights_on": lights_on and battery > 0.0,
	})


func spawn_rover_aki_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO, level_pct: float = 100.0, is_broken: bool = false, shock_remaining: float = 0.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "rover_aki",
		"name": "RoverAki_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"level_pct": clampf(level_pct, 0.0, 100.0),
		"is_broken": is_broken,
		"shock_remaining": maxf(0.0, shock_remaining),
	})


func spawn_fuel_can_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO, level_pct: float = 100.0) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "fuel_can",
		"name": "FuelCan_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"level_pct": clampf(level_pct, 0.0, 100.0),
	})


func spawn_flare_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "flare_gun",
		"name": "FlareGun_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
	})


func spawn_toolbox_item(spawn_xform: Transform3D, lin_vel: Vector3 = Vector3.ZERO, ang_vel: Vector3 = Vector3.ZERO) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "toolbox",
		"name": "Toolbox_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
	})


func spawn_warmer_item(
	spawn_xform: Transform3D,
	lin_vel: Vector3 = Vector3.ZERO,
	ang_vel: Vector3 = Vector3.ZERO,
	is_on: bool = false,
	battery: float = 100.0,
	is_broken: bool = false,
	shock_remaining: float = 0.0
) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "warmer",
		"name": "Warmer_%d" % _next_item_id,
		"xform": spawn_xform,
		"lin_vel": lin_vel,
		"ang_vel": ang_vel,
		"is_on": (not is_broken) and shock_remaining <= 0.0 and is_on and battery > 0.0,
		"battery": clampf(battery, 0.0, 100.0),
		"is_broken": is_broken,
		"shock_remaining": maxf(0.0, shock_remaining),
	})


func spawn_loot_drop_crate(drop_pos: Vector3, ground_y: float, seed_val: int) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "loot_drop_crate",
		"name": "LootDropCrate_%d" % _next_item_id,
		"xform": Transform3D(Basis.IDENTITY, drop_pos),
		"target_ground_y": ground_y,
		"drop_seed": seed_val,
		"has_landed": false,
		"is_world_cache": false,
	})


func spawn_world_loot_box(box_xform: Transform3D, ground_y: float, seed_val: int) -> Node:
	if not multiplayer.is_server():
		return null
	_next_item_id += 1
	return item_spawner.spawn({
		"kind": "loot_drop_crate",
		"name": "WorldLootBox_%d" % _next_item_id,
		"xform": box_xform,
		"target_ground_y": ground_y,
		"drop_seed": seed_val,
		"has_landed": true,
		"is_world_cache": true,
	})


func _spawn_world_loot_boxes(_seed_val: int) -> void:
	if world_sector == null or not world_sector.has_method("get_loot_box_info"):
		return
	var boxes: Array = world_sector.call("get_loot_box_info")
	for entry_var in boxes:
		if not (entry_var is Dictionary):
			continue
		var entry := entry_var as Dictionary
		var p2: Vector2 = entry.get("pos", Vector2.ZERO)
		var gy: float = float(entry.get("y", 0.0))
		var yaw: float = float(entry.get("yaw", 0.0))
		var bseed: int = int(entry.get("seed", 1))
		var xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), Vector3(p2.x, gy, p2.y))
		spawn_world_loot_box(xf, gy, bseed)


func launch_flare_signal(origin: Vector3, aim_dir: Vector3, flare_seed: int) -> void:
	if multiplayer != null and multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_rpc_launch_flare_signal.rpc_id(1, origin, aim_dir, flare_seed)
		return
	_server_launch_flare(origin, aim_dir, flare_seed)


@rpc("any_peer", "call_local", "reliable")
func _rpc_launch_flare_signal(origin: Vector3, aim_dir: Vector3, flare_seed: int) -> void:
	if not multiplayer.is_server():
		return
	_server_launch_flare(origin, aim_dir, flare_seed)


func _server_launch_flare(origin: Vector3, aim_dir: Vector3, flare_seed: int) -> void:
	var horiz := Vector3(aim_dir.x, 0.0, aim_dir.z)
	if horiz.length_squared() < 0.01:
		horiz = Vector3(0.0, 0.0, -1.0)
	else:
		horiz = horiz.normalized()
	var launch_dir := (horiz * 0.48 + Vector3.UP * 1.35).normalized()
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_spawn_flare_fx.rpc(origin, launch_dir)
	else:
		_spawn_flare_projectile_fx(origin, launch_dir)

	var drop_x := origin.x + horiz.x * 16.0
	var drop_z := origin.z + horiz.z * 16.0
	# Keep landing clear of the immediate Dropship fuselage
	if absf(drop_x) < 11.0 and absf(drop_z) < 11.0:
		drop_x += horiz.x * 14.0
		drop_z += horiz.z * 14.0
	var ground_y: float = float(world_sector.call("sample_height", drop_x, drop_z)) if (world_sector != null and world_sector.has_method("sample_height")) else 0.0
	var t := get_tree().create_timer(5.0)
	t.timeout.connect(func() -> void:
		if is_inside_tree() and (multiplayer == null or not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
			spawn_loot_drop_crate(Vector3(drop_x, ground_y + 280.0, drop_z), ground_y, flare_seed)
	)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_flare_fx(origin: Vector3, launch_dir: Vector3) -> void:
	_spawn_flare_projectile_fx(origin, launch_dir)


func _spawn_flare_projectile_fx(origin: Vector3, launch_dir: Vector3) -> void:
	var fx := Node3D.new()
	fx.name = "FlareSignalFX"
	fx.position = origin
	add_child(fx)

	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.30, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.22, 0.14)
	mat.emission_energy_multiplier = 6.0
	sph.material = mat
	orb.mesh = sph
	fx.add_child(orb)

	var fl_light := OmniLight3D.new()
	fl_light.light_color = Color(1.0, 0.28, 0.18)
	fl_light.light_energy = 5.5
	fl_light.omni_range = 24.0
	fx.add_child(fl_light)

	# Synthesized flare launch pop + fizz whoosh
	var rate := 22050
	var dur := 0.85
	var count := int(rate * dur)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4999
	for i in range(count):
		var t := float(i) / float(rate)
		var pop := sin(TAU * lerpf(240.0, 72.0, minf(1.0, t * 14.0)) * t) * exp(-t * 18.0) * 0.65
		var hiss := rng.randf_range(-1.0, 1.0) * exp(-t * 2.2) * 0.45
		pcm.encode_s16(i * 2, clampi(int(clampf(pop + hiss, -1.0, 1.0) * 29000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	var aud := AudioStreamPlayer3D.new()
	aud.stream = wav
	aud.max_distance = 60.0
	aud.volume_db = 2.0
	fx.add_child(aud)
	aud.play()

	var peak_pos := origin + launch_dir * 40.0
	var tw := fx.create_tween()
	tw.tween_property(fx, "position", peak_pos, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(fl_light, "light_energy", 9.0, 0.18)
	tw.tween_property(fl_light, "light_energy", 0.0, 0.45)
	tw.tween_callback(fx.queue_free)


func _custom_spawn_item(data: Variant) -> Node:
	var kind := str(data.get("kind", "flashlight"))
	var scene: PackedScene = ITEM_SCENES.get(kind, DROPPED_FLASHLIGHT_SCENE)
	var item := scene.instantiate() as Node3D
	item.name = str(data["name"])
	item.transform = data["xform"]
	if kind == "flashlight" or kind == "radar" or kind == "warmer":
		var bat := float(data.get("battery", 100.0))
		var brk := bool(data.get("is_broken", false))
		var shk := maxf(0.0, float(data.get("shock_remaining", 0.0)))
		item.set("is_broken", brk)
		item.set("shock_remaining", 0.0 if brk else shk)
		item.set("battery", bat)
		item.set("is_on", (not brk) and shk <= 0.0 and bool(data.get("is_on", kind == "radar")) and bat > 0.0)
	elif kind == "battery":
		var b_brk := bool(data.get("is_broken", false))
		item.set("is_broken", b_brk)
		item.set("shock_remaining", 0.0 if b_brk else maxf(0.0, float(data.get("shock_remaining", 0.0))))
	elif kind == "oxygen":
		item.set("oxygen_level", float(data.get("oxygen_level", 100.0)))
	elif kind == "water_bottle":
		item.set("water_level", float(data.get("water_level", 0.0)))
		item.set("is_toxic", bool(data.get("is_toxic", false)))
	elif kind == "black_box":
		item.set("source_outpost_path", data.get("source_outpost_path", NodePath("")))
	elif kind == "backpack":
		item.set("backpack_level", clampi(int(data.get("backpack_level", 1)), 1, 3))
		item.set("loot_json", str(data.get("loot_json", "[]")))
	elif kind == "rover_case":
		var armed := bool(data.get("is_armed", false))
		item.set("is_armed", armed)
		item.set("fuse_remaining", 2.8)
	elif kind == "rover_aki":
		var a_brk := bool(data.get("is_broken", false))
		item.set("level_pct", clampf(float(data.get("level_pct", 100.0)), 0.0, 100.0))
		item.set("is_broken", a_brk)
		item.set("shock_remaining", 0.0 if a_brk else maxf(0.0, float(data.get("shock_remaining", 0.0))))
	elif kind == "fuel_can":
		item.set("level_pct", clampf(float(data.get("level_pct", 100.0)), 0.0, 100.0))
	elif kind == "rover_vehicle":
		var rbat := float(data.get("rover_battery", 100.0))
		item.set("rover_fuel", float(data.get("rover_fuel", 100.0)))
		item.set("rover_battery", rbat)
		item.set("rover_health", clampf(float(data.get("rover_health", 100.0)), 0.0, 100.0))
		item.set("headlights_on", bool(data.get("headlights_on", true)) and rbat > 0.0)
	elif kind == "loot_drop_crate":
		var world_cache := bool(data.get("is_world_cache", false))
		item.set("is_world_cache", world_cache)
		item.set("has_landed", bool(data.get("has_landed", world_cache)))
		item.set("target_ground_y", float(data.get("target_ground_y", 0.0)))
		item.set("drop_seed", int(data.get("drop_seed", 1)))
	if item is RigidBody3D and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
		(item as RigidBody3D).linear_velocity = data.get("lin_vel", Vector3.ZERO)
		(item as RigidBody3D).angular_velocity = data.get("ang_vel", Vector3.ZERO)
	if item is RigidBody3D and world_sector != null and (world_sector.get("is_dropship_descending") == true or world_sector.get("is_dropship_ascending") == true):
		var xform_spawn: Transform3D = data["xform"]
		if _pending_cabin_local_xfs.has(item.name):
			var p_lxf: Transform3D = _pending_cabin_local_xfs[item.name] as Transform3D
			world_sector.call_deferred("register_cabin_ride_item", item, p_lxf, true)
		elif xform_spawn.origin.y > 50.0 or (world_sector.has_method("is_point_aboard_dropship") and bool(world_sector.call("is_point_aboard_dropship", xform_spawn.origin))):
			var ds_s := world_sector.get_node_or_null("DropshipSAR") as Node3D
			var spawn_lxf := (ds_s.global_transform.affine_inverse() * xform_spawn) if ds_s != null else Transform3D.IDENTITY
			world_sector.call_deferred("register_cabin_ride_item", item, spawn_lxf, true)
			if _is_networked_multiplayer() and multiplayer.is_server() and ds_s != null:
				_rpc_sync_cabin_item.rpc(str(item.name), spawn_lxf)
	return item


func _init_toxic_warning_hud() -> void:
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null or _toxic_warning_banner != null:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.05, 0.02, 0.86)
	style.border_color = Color(1.0, 0.68, 0.18, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_toxic_warning_style = style

	var banner := PanelContainer.new()
	banner.name = "ToxicWarningBanner"
	banner.visible = false
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.anchors_preset = Control.PRESET_CENTER
	banner.anchor_left = 0.5
	banner.anchor_top = 0.5
	banner.anchor_right = 0.5
	banner.anchor_bottom = 0.5
	banner.offset_left = -290.0
	banner.offset_top = -156.0
	banner.offset_right = 290.0
	banner.offset_bottom = -86.0
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)

	var title := Label.new()
	title.name = "ToxicWarningTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.24))
	title.text = "WARNING: TOXIC PERIMETER. TURN BACK!"
	vbox.add_child(title)

	var sub := Label.new()
	sub.name = "ToxicWarningSub"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72))
	sub.text = "Atmospheric Toxin Active | Antidote Ineffective"
	vbox.add_child(sub)

	banner.add_child(vbox)
	canvas.add_child(banner)
	_toxic_warning_banner = banner
	_toxic_warning_title = title
	_toxic_warning_sub = sub


func _make_alarm_wav(freq_hi: float, freq_lo: float, dur: float) -> AudioStreamWAV:
	var rate := 22050
	var count := maxi(256, int(rate * dur))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.008) * minf(1.0, maxf(0.0, (dur - t) / 0.025))
		var freq := freq_hi if t < dur * 0.48 else freq_lo
		var tone := sin(TAU * freq * t) * 0.62 + sin(TAU * freq * 1.5 * t) * 0.26
		pcm.encode_s16(i * 2, clampi(int(tone * env * 22000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _init_toxic_warning_audio() -> void:
	_toxic_warn_stream = _make_alarm_wav(740.0, 560.0, 0.24)
	_toxic_fatal_stream = _make_alarm_wav(980.0, 680.0, 0.20)
	_bts_ping_stream = _make_alarm_wav(640.0, 960.0, 0.22)
	_toxic_alarm_player = AudioStreamPlayer.new()
	_toxic_alarm_player.name = "ToxicAlarmAudio"
	add_child(_toxic_alarm_player)


func _init_bts_ping_hud() -> void:
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null or _bts_ping_banner != null:
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.05, 0.84)
	style.border_color = Color(1.0, 0.62, 0.16, 0.90)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	_bts_ping_style = style

	var banner := PanelContainer.new()
	banner.name = "BTSPingBanner"
	banner.visible = false
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.anchors_preset = Control.PRESET_CENTER_TOP
	banner.anchor_left = 0.5
	banner.anchor_top = 0.0
	banner.anchor_right = 0.5
	banner.anchor_bottom = 0.0
	banner.offset_left = -265.0
	banner.offset_top = 82.0
	banner.offset_right = 265.0
	banner.offset_bottom = 118.0
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.name = "BTSPingLabel"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
	banner.add_child(lbl)

	canvas.add_child(banner)
	_bts_ping_banner = banner
	_bts_ping_label = lbl


func _update_bts_ping_hud(delta: float, hide_overlay: bool) -> void:
	var best_rem := 0.0
	var best_site := 0
	for panel in get_tree().get_nodes_in_group("bts_wiring_panels"):
		if not is_instance_valid(panel) or not panel.has_method("get_black_box_ping_info"):
			continue
		var info: Dictionary = panel.call("get_black_box_ping_info")
		var sid := int(info.get("site_id", 1))
		var active := bool(info.get("active", false))
		var rem := float(info.get("remaining", 0.0))
		var was_active := bool(_bts_seen_active_sites.get(sid, false))
		if active and not was_active:
			_bts_seen_active_sites[sid] = true
			_bts_flash_timer = 4.5
			_bts_flash_text = "BTS RELAY #%d ONLINE: BLACK BOX OUTPOST ON RADAR (%ds)" % [sid, ceili(rem)]
			_bts_flash_color = Color(1.0, 0.78, 0.24)
			if _toxic_alarm_player != null and _bts_ping_stream != null and not hide_overlay:
				_toxic_alarm_player.stream = _bts_ping_stream
				_toxic_alarm_player.volume_db = -4.0
				_toxic_alarm_player.play()
		elif (not active) and was_active:
			_bts_seen_active_sites[sid] = false
			_bts_flash_timer = 3.5
			_bts_flash_text = "BTS RELAY #%d SIGNAL ENDED (COLLECTED OR LOW POWER)" % sid
			_bts_flash_color = Color(1.0, 0.44, 0.22)
		if active and rem > best_rem:
			best_rem = rem
			best_site = sid

	_bts_flash_timer = maxf(0.0, _bts_flash_timer - delta)
	if _bts_ping_banner == null or _bts_ping_label == null:
		return
	if hide_overlay:
		_bts_ping_banner.visible = false
		return
	if _bts_flash_timer > 0.0 and not _bts_flash_text.is_empty():
		_bts_ping_banner.visible = true
		_bts_ping_label.text = _bts_flash_text
		_bts_ping_label.add_theme_color_override("font_color", _bts_flash_color)
		if _bts_ping_style != null:
			_bts_ping_style.border_color = _bts_flash_color
	elif best_rem > 0.0:
		_bts_ping_banner.visible = true
		_bts_ping_label.text = "BTS #%d BLACK BOX PING ON RADAR: %ds" % [best_site, ceili(best_rem)]
		_bts_ping_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.20))
		if _bts_ping_style != null:
			_bts_ping_style.border_color = Color(1.0, 0.62, 0.16, 0.88)
	else:
		_bts_ping_banner.visible = false


func _update_vitals_hud(delta: float = 0.016) -> void:
	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var local_player := players_root.get_node_or_null(str(local_id))
	if local_player == null:
		return

	var hp := float(local_player.get("health"))
	var o2 := float(local_player.get("oxygen"))
	var hyd := float(local_player.get("hydration"))
	var cold_val := float(local_player.get("cold"))
	var poison := float(local_player.get("poison_level"))
	biometric_hud.call("set_vitals", hp, o2, hyd, poison, cold_val)
	var low_hp := clampf((60.0 - hp) / 60.0, 0.0, 1.0)
	var rain_w := 0.0
	if world_sector != null and world_sector.has_method("get_weather_weight"):
		rain_w = clampf(float(world_sector.call("get_weather_weight", 2)) + float(world_sector.call("get_weather_weight", 3)), 0.0, 1.0)
	var in_cab := local_player.has_method("is_in_cabin") and bool(local_player.call("is_in_cabin"))
	var dead_flag := bool(local_player.get("is_dead"))
	if _is_spectating:
		_rain_visor_wetness = 0.0
		_set_post_effects(0.0, 0.0, 0.0, 0.0)
	else:
		var rain_target := 0.0 if (in_cab or dead_flag) else rain_w
		var rain_rate := 0.55 if rain_target > _rain_visor_wetness else 0.28
		_rain_visor_wetness = move_toward(_rain_visor_wetness, rain_target, maxf(0.0, delta) * rain_rate)
		_set_post_effects(poison, cold_val / 100.0, low_hp, _rain_visor_wetness)

	var fl_on := bool(local_player.get("flashlight_on"))
	var has_o2 := bool(local_player.get("has_oxygen_canister"))
	var has_bb := bool(local_player.get("has_black_box"))
	var act_item := str(local_player.get("active_item"))
	var fl_bat := float(local_player.get("flashlight_battery"))
	var rad_bat := float(local_player.get("radar_battery"))
	var rad_on := bool(local_player.get("radar_on"))
	var w_on := bool(local_player.get("warmer_on"))
	var w_bat := float(local_player.get("warmer_battery"))

	var bag_level := int(local_player.get("backpack_level"))
	if bag_level <= 0 and bool(local_player.get("has_backpack")):
		bag_level = 1
	var heavy_item := str(local_player.get("stowed_heavy_item"))
	var cur_slot := int(local_player.get("active_slot"))
	var slot_list: Array[String] = local_player.call("get_slots") if local_player.has_method("get_slots") else ["tutorial_book"]
	var o2_levels: Array[float] = local_player.call("get_o2_levels") if local_player.has_method("get_o2_levels") else [100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0]
	var water_levels: Array[float] = local_player.call("get_water_levels") if local_player.has_method("get_water_levels") else [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var water_toxic: Array[bool] = local_player.call("get_water_toxic_flags") if local_player.has_method("get_water_toxic_flags") else [false, false, false, false, false, false, false]
	var tool_batteries: PackedFloat32Array = local_player.get("slot_tool_batteries")
	var tool_power: PackedByteArray = local_player.get("slot_tool_power")
	var tool_broken: PackedByteArray = local_player.get("slot_tool_broken")
	var tool_shock: PackedFloat32Array = local_player.get("slot_tool_shock")
	inventory_hud.call("set_inventory", bag_level, slot_list, cur_slot, act_item, has_o2, fl_on, fl_bat, rad_on, rad_bat, has_bb, o2_levels, water_levels, water_toxic, heavy_item, w_on, w_bat, tool_batteries, tool_power, tool_broken, tool_shock)

	var dead := bool(local_player.get("is_dead"))
	var driving_rover := bool(local_player.get("is_driving_rover")) and not dead
	var passenger_rover := bool(local_player.get("is_passenger_rover")) and not dead
	var riding_rover := driving_rover or passenger_rover
	var active_rv: Node = local_player.call("_resolve_active_rover") if (riding_rover and local_player.has_method("_resolve_active_rover")) else null
	if rover_telemetry_hud != null:
		rover_telemetry_hud.visible = riding_rover and not _is_pause_menu_open()
		if rover_telemetry_hud.visible and active_rv != null:
				rover_telemetry_hud.call(
					"set_telemetry",
					float(active_rv.get("rover_fuel")),
					float(active_rv.get("rover_battery")),
					bool(active_rv.get("headlights_on")),
					float(active_rv.get("forward_speed")),
					bool(active_rv.get("aki_installed")),
					float(active_rv.get("rover_health")),
					float(active_rv.get("burn_remaining")),
					bool(active_rv.get("rover_exploded")),
				)
	var toxic_info := {}
	if world_sector != null and world_sector.has_method("get_toxic_zone_info") and not dead:
		toxic_info = world_sector.call("get_toxic_zone_info", (local_player as Node3D).global_position)
	var toxic_zone := str(toxic_info.get("zone", "safe"))
	var toxic_dist := float(toxic_info.get("dist", 0.0))
	var show_toxic_banner := (
		(toxic_zone == "warning" or toxic_zone == "fatal")
		and not dead
		and hud_panel.visible
		and not _is_pause_menu_open()
		and not _is_map_expanded()
	)
	if _toxic_warning_banner != null:
		_toxic_warning_banner.visible = show_toxic_banner
		if show_toxic_banner:
			_toxic_pulse_phase += delta * (9.5 if toxic_zone == "fatal" else 4.8)
			var pulse := 0.55 + 0.45 * sin(_toxic_pulse_phase)
			if toxic_zone == "fatal":
				_toxic_warning_title.text = "EXTREME TOXIC ZONE: TURN BACK IMMEDIATELY!"
				_toxic_warning_sub.text = "Lethal Atmospheric Toxin (%.0fm) | Antidote Blocked" % toxic_dist
				_toxic_warning_title.add_theme_color_override("font_color", Color(1.0, 0.28 + 0.22 * pulse, 0.24))
				_toxic_warning_sub.add_theme_color_override("font_color", Color(1.0, 0.78, 0.74))
				_toxic_warning_style.bg_color = Color(0.24, 0.03, 0.02, 0.78 + 0.16 * pulse)
				_toxic_warning_style.border_color = Color(1.0, 0.22, 0.18, 0.70 + 0.30 * pulse)
			else:
				_toxic_warning_title.text = "WARNING: TOXIC PERIMETER. TURN BACK!"
				_toxic_warning_sub.text = "Poisonous Outer Belt (%.0fm) | Antidote Ineffective" % toxic_dist
				_toxic_warning_title.add_theme_color_override("font_color", Color(1.0, 0.78 + 0.16 * pulse, 0.20))
				_toxic_warning_sub.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
				_toxic_warning_style.bg_color = Color(0.16, 0.08, 0.02, 0.76 + 0.12 * pulse)
				_toxic_warning_style.border_color = Color(1.0, 0.68, 0.18, 0.65 + 0.30 * pulse)

	if show_toxic_banner and _toxic_alarm_player != null:
		_toxic_alarm_cooldown -= delta
		if _toxic_alarm_cooldown <= 0.0:
			var is_fatal := (toxic_zone == "fatal")
			_toxic_alarm_player.stream = _toxic_fatal_stream if is_fatal else _toxic_warn_stream
			_toxic_alarm_player.volume_db = -1.5 if is_fatal else -5.0
			_toxic_alarm_player.play()
			_toxic_alarm_cooldown = 0.42 if is_fatal else 1.15
	else:
		_toxic_alarm_cooldown = 0.0

	_update_bts_ping_hud(delta, dead or not hud_panel.visible or _is_pause_menu_open() or _is_map_expanded())
	_sync_cursor_hud_interaction()

	if controls_label != null:
		controls_label.modulate = Color.WHITE
		if _free_cursor_unlocked:
			controls_label.text = "CURSOR UNLOCKED (No Pause) | Tab: Lock Cursor | Click Inventory / Minimap | M: Map"
		elif _is_map_expanded():
			controls_label.text = "SECTOR MAP OPEN | Scroll / +/-: Zoom | Drag: Pan | M / ESC: Close"
		elif driving_rover and active_rv != null and active_rv.has_method("is_in_quicksand") and bool(active_rv.call("is_in_quicksand")):
			if active_rv.has_method("is_stuck_in_quicksand") and bool(active_rv.call("is_stuck_in_quicksand")):
				controls_label.text = "ROVER TRAPPED IN QUICKSAND! Hull Taking Damage! | E: Exit Rover"
			else:
				controls_label.text = "QUICKSAND! Rover Bogging Down & Taking Hull Damage! | W/S: Escape | E: Exit"
		elif driving_rover:
			controls_label.text = "W/S: Drive | A/D: Steer | Space: Brake | F: Lights | V: 1st/3rd POV | Q/1-8: Slot | G: Drop | LMB: Refuel (Stopped) | E: Exit | M: Map | Tab: Cursor"
		elif passenger_rover:
			controls_label.text = "Rear Bay Passenger (Facing Rear) | Mouse: Look | V: 1st/3rd POV | Q/1-8: Switch | G: Drop | LMB/RMB: Use/Recharge | E: Exit | M: Map | Tab: Cursor"
		elif world_sector != null and world_sector.get("is_dropship_ascending") == true:
			controls_label.text = "ORBITAL ASCENT IN PROGRESS (%.0fm) | V: Exterior Camera | Departing Sector 01..." % float(world_sector.call("get_dropship_altitude"))
		elif act_item == "tutorial_book" and world_sector != null and bool(world_sector.get("is_dropship_descending")):
			controls_label.text = "ATMOSPHERIC DESCENT TO LZ (%.0fm) | LMB: Read Field Guide | V: Exterior Camera | Grab Gear on Rack! | M: Map | Tab: Cursor" % float(world_sector.call("get_dropship_altitude"))
		elif world_sector != null and bool(world_sector.get("is_dropship_descending")):
			controls_label.text = "ATMOSPHERIC DESCENT TO LZ (%.0fm) | Dense Upper Clouds | V: Exterior Camera | Grab Gear on Rack! | M: Map | Tab: Cursor" % float(world_sector.call("get_dropship_altitude"))
		elif act_item == "tutorial_book":
			controls_label.text = "LMB: Open Field Guide | G: Drop Book | Q/1-8: Switch | F: Light | E: Take/Loot | X: Remove Bag | M: Map | Tab: Cursor"
		else:
			controls_label.text = "WASD: Move | Shift: Sprint | C: Crouch | F: Light | Q/1-8: Switch | LMB/RMB: Use/Recharge | G: Drop | X: Remove Bag | E: Take/Loot | V: Camera | F3/B: Flight | M: Map | Tab: Cursor"
	var using_tele := bool(local_player.get("is_using_telescope")) and not dead
	var tele_third_person := bool(local_player.get("_third_person"))
	if telescope_overlay != null:
		telescope_overlay.visible = using_tele and not tele_third_person
		if telescope_overlay.visible and local_player.has_method("get_telescope_magnification"):
			telescope_overlay.call("set_magnification", local_player.call("get_telescope_magnification"))
	if quicksand_escape_hud != null:
		var trapped := (not dead) and (not _is_pause_menu_open()) and bool(local_player.call("is_trapped_in_quicksand")) if local_player.has_method("is_trapped_in_quicksand") else false
		quicksand_escape_hud.visible = trapped
		if trapped:
			var q_bounds: Vector2 = local_player.call("get_quicksand_green_bounds") if local_player.has_method("get_quicksand_green_bounds") else Vector2(0.36, 0.64)
			quicksand_escape_hud.call(
				"set_escape_state",
				float(local_player.get("_quicksand_bar_pos")),
				q_bounds.x,
				q_bounds.y,
				int(local_player.get("_quicksand_escape_hits")),
				int(local_player.get("QUICKSAND_ESCAPE_HITS_REQUIRED")),
				float(local_player.get("_quicksand_feedback_timer")),
				bool(local_player.get("_quicksand_feedback_ok")),
			)
	if minimap_hud != null:
		var lm_open := get_tree().get_first_node_in_group("loot_menu")
		var loot_vis := lm_open != null and bool(lm_open.get("visible"))
		var show_map := (not dead) and hud_panel.visible and not _is_pause_menu_open() and not _is_wiring_menu_open() and not _is_tutorial_book_open() and not loot_vis and not (using_tele and not tele_third_person)
		if not show_map and _is_map_expanded():
			minimap_hud.call("set_expanded", false)
		minimap_hud.visible = show_map
		if show_map and local_player is Node3D:
			var allow_reveal := not (world_sector != null and bool(world_sector.get("is_dropship_descending")) and float(world_sector.call("get_dropship_altitude")) > 22.0)
			minimap_hud.call("update_player_state", world_sector, world_items_root, local_player as Node3D, allow_reveal)
	if dead and not death_panel.visible and not _is_spectating:
		_show_death_panel()
	elif not dead:
		if _is_spectating:
			_exit_spectator_mode(true)
		if death_panel.visible and not _mission_won:
			death_panel.visible = false
			if not _free_cursor_unlocked and _can_toggle_free_cursor():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var lm := get_tree().get_first_node_in_group("loot_menu")
		crosshair.visible = (not _free_cursor_unlocked) and (not _is_map_expanded()) and (not riding_rover or not tele_third_person) and (not using_tele or tele_third_person) and (lm == null or not lm.visible) and not _is_pause_menu_open() and not _is_wiring_menu_open() and not _is_tutorial_book_open()


func _set_post_dizzy(strength: float) -> void:
	if post_process_rect != null and post_process_rect.material is ShaderMaterial:
		(post_process_rect.material as ShaderMaterial).set_shader_parameter("dizzy_strength", clampf(strength, 0.0, 1.0))


func _set_post_effects(dizzy: float, cold_norm: float, low_hp_norm: float = 0.0, rain_drops_norm: float = 0.0) -> void:
	if post_process_rect != null and post_process_rect.material is ShaderMaterial:
		var sm := post_process_rect.material as ShaderMaterial
		sm.set_shader_parameter("dizzy_strength", clampf(dizzy, 0.0, 1.0))
		sm.set_shader_parameter("cold_strength", clampf(cold_norm, 0.0, 1.0))
		sm.set_shader_parameter("low_hp_strength", clampf(low_hp_norm, 0.0, 1.0))
		sm.set_shader_parameter("rain_drops_strength", clampf(rain_drops_norm, 0.0, 1.0))
		var heat_s := float(world_sector.call("get_weather_heat_strength")) if (world_sector != null and world_sector.has_method("get_weather_heat_strength")) else 0.0
		sm.set_shader_parameter("heat_strength", clampf(heat_s, 0.0, 1.0))
		var flash_s := float(world_sector.get("lightning_flash")) if world_sector != null else 0.0
		sm.set_shader_parameter("lightning_flash", clampf(flash_s, 0.0, 1.0))


func _get_secured_black_box_count() -> int:
	var bay := get_tree().get_first_node_in_group("black_box_bays")
	if bay != null and bay.has_method("get_secured_count"):
		return int(bay.call("get_secured_count"))
	return 0


func _reset_black_box_bays() -> void:
	_mission_won = false
	for bay in get_tree().get_nodes_in_group("black_box_bays"):
		if bay.has_method("reset_bay"):
			bay.call("reset_bay")


func _show_victory_panel() -> void:
	_mission_won = true
	_exit_spectator_mode(false)
	_free_cursor_unlocked = false
	_close_wiring_menu()
	_close_tutorial_book()
	if _is_map_expanded():
		_set_map_expanded(false)
	if pause_panel != null:
		pause_panel.visible = false
	var lm := get_tree().get_first_node_in_group("loot_menu")
	if lm != null and lm.has_method("close_menu"):
		lm.close_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if spectate_button != null:
		spectate_button.visible = true
		spectate_button.disabled = false
		spectate_button.text = "Watch Ending / Credits"
	if death_title_label != null:
		death_title_label.text = "MISSION COMPLETE (6/6 BLACK BOXES)"
		death_title_label.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	death_panel.visible = true
	crosshair.visible = false
	interact_prompt.visible = false
	var is_host := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	retry_button.disabled = not is_host
	death_info_label.text = "All 6 Flight Data Black Boxes secured inside Dropship SAR.\nElapsed Sector Time: %s | Seed: %d" % [
		world_sector.get_formatted_time(),
		world_sector.world_seed,
	]


func _show_death_panel() -> void:
	if _mission_won:
		return
	var is_timer_over: bool = world_sector != null and world_sector.get("timer_expired") == true
	if death_title_label != null:
		death_title_label.text = "TIME EXPIRED // RED DWARF SUPERNOVA" if is_timer_over else "CREW MEMBER LOST"
		death_title_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.28))
	_free_cursor_unlocked = false
	_close_wiring_menu()
	_close_tutorial_book()
	if rover_telemetry_hud != null:
		rover_telemetry_hud.visible = false
	if pause_panel != null:
		pause_panel.visible = false
	if telescope_overlay != null:
		telescope_overlay.visible = false
	if quicksand_escape_hud != null:
		quicksand_escape_hud.visible = false
	if minimap_hud != null:
		minimap_hud.visible = false
	var lm := get_tree().get_first_node_in_group("loot_menu")
	if lm != null and lm.has_method("close_menu"):
		lm.close_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	death_panel.visible = true
	crosshair.visible = false
	interact_prompt.visible = false
	if spectate_button != null:
		var live_targets := _get_live_spectate_targets()
		spectate_button.visible = true
		spectate_button.disabled = live_targets.is_empty()
		spectate_button.text = "Spectate Live Crew (%d)" % live_targets.size() if not live_targets.is_empty() else "Spectate (No Live Crew)"
	var is_host := (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	retry_button.disabled = not is_host
	if is_host:
		if is_timer_over:
			death_info_label.text = "The 16-hour mission window expired before Dropship SAR escaped into orbit.\nSector Seed: %d | Deploy again to generate a brand-new valley seed." % world_sector.world_seed
		else:
			death_info_label.text = "Sector Seed: %d\nDeploy again to generate a brand-new valley seed." % world_sector.world_seed
	else:
		if is_timer_over:
			death_info_label.text = "The 16-hour mission window expired before Dropship SAR escaped into orbit.\nSector Seed: %d | Waiting for Host to deploy a new sector seed..." % world_sector.world_seed
		else:
			death_info_label.text = "Sector Seed: %d\nWaiting for Host to deploy a new sector seed..." % world_sector.world_seed


func _init_spectator_system() -> void:
	if _spectate_camera == null:
		_spectate_camera = Camera3D.new()
		_spectate_camera.name = "SpectatorCamera"
		_spectate_camera.fov = 75.0
		_spectate_camera.far = 2600.0
		_spectate_camera.current = false
		add_child(_spectate_camera)
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null or _spectate_hud != null:
		return
	var panel := PanelContainer.new()
	panel.name = "SpectatorHud"
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -290.0
	panel.offset_right = 290.0
	panel.offset_top = -92.0
	panel.offset_bottom = -20.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.09, 0.88)
	style.border_color = Color(0.24, 0.82, 0.96, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0))
	lbl.text = "SPECTATING CREWMATE"
	vbox.add_child(lbl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var prev_btn := Button.new()
	prev_btn.text = "< Prev [A]"
	prev_btn.pressed.connect(func() -> void: _cycle_spectate_target(-1))
	row.add_child(prev_btn)
	var menu_btn := Button.new()
	menu_btn.text = "Death Menu [ESC]"
	menu_btn.pressed.connect(func() -> void:
		_exit_spectator_mode(false)
		_show_death_panel()
	)
	row.add_child(menu_btn)
	var next_btn := Button.new()
	next_btn.text = "Next [D] >"
	next_btn.pressed.connect(func() -> void: _cycle_spectate_target(1))
	row.add_child(next_btn)
	canvas.add_child(panel)
	_spectate_hud = panel
	_spectate_label = lbl


func _get_live_spectate_targets() -> Array[Node3D]:
	var targets: Array[Node3D] = []
	if players_root == null:
		return targets
	var local_id := str(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)
	for child in players_root.get_children():
		if not (child is Node3D) or not is_instance_valid(child):
			continue
		if str(child.name) == local_id:
			continue
		if bool(child.get("is_dead")):
			continue
		targets.append(child as Node3D)
	return targets


func _on_spectate_button_pressed() -> void:
	if _mission_won:
		_begin_space_credits_cutscene(true)
		return
	_enter_spectator_mode()


func _enter_spectator_mode() -> void:
	if _mission_won:
		return
	var targets := _get_live_spectate_targets()
	if targets.is_empty():
		return
	_is_spectating = true
	_spectate_index = posmod(_spectate_index, targets.size())
	_spectate_dragging = false
	var target: Node3D = targets[_spectate_index]
	_spectate_yaw = target.global_rotation.y
	_spectate_pitch = 0.34
	death_panel.visible = false
	crosshair.visible = false
	interact_prompt.visible = false
	if _spectate_hud != null:
		_spectate_hud.visible = true
	if _spectate_camera != null:
		_spectate_camera.current = true
	if players_root != null:
		var local_id := str(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)
		var local_p := players_root.get_node_or_null(local_id)
		if local_p != null and local_p.has_method("_update_camera_mode"):
			local_p.call("_update_camera_mode")
	_rain_visor_wetness = 0.0
	_set_post_effects(0.0, 0.0, 0.0, 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_spectator_mode(0.016)


func _exit_spectator_mode(restore_local_cam: bool = false) -> void:
	_is_spectating = false
	_spectate_dragging = false
	if _spectate_hud != null:
		_spectate_hud.visible = false
	if _spectate_camera != null:
		_spectate_camera.current = false
	if players_root != null:
		var local_id := str(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)
		var local_p := players_root.get_node_or_null(local_id)
		if local_p != null and local_p.has_method("_update_camera_mode") and (restore_local_cam or bool(local_p.get("is_dead"))):
			local_p.call("_update_camera_mode")


func _cycle_spectate_target(step: int) -> void:
	var targets := _get_live_spectate_targets()
	if targets.is_empty():
		_exit_spectator_mode(false)
		_show_death_panel()
		return
	_spectate_index = posmod(_spectate_index + step, targets.size())
	_update_spectator_mode(0.016)


func _update_spectator_mode(_delta: float) -> void:
	if not _is_spectating or _spectate_camera == null:
		return
	var targets := _get_live_spectate_targets()
	if targets.is_empty():
		_exit_spectator_mode(false)
		_show_death_panel()
		return
	_spectate_index = posmod(_spectate_index, targets.size())
	var target: Node3D = targets[_spectate_index]
	var focus := target.global_position + Vector3(0.0, 1.55, 0.0)
	var orbit_basis := Basis.from_euler(Vector3(-_spectate_pitch, _spectate_yaw, 0.0))
	var cam_dir := orbit_basis.z
	var desired_pos := focus + cam_dir * _spectate_dist
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space != null:
		var ray := PhysicsRayQueryParameters3D.create(focus, desired_pos, 1)
		if target is CollisionObject3D:
			ray.exclude = [(target as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"] as Vector3
			desired_pos = focus + (hp - focus) * 0.85
	_spectate_camera.global_position = desired_pos
	_spectate_camera.look_at(focus, Vector3.UP)
	_spectate_camera.current = true
	if _spectate_label != null:
		var thp := int(round(float(target.get("health"))))
		var to2 := int(round(float(target.get("oxygen"))))
		_spectate_label.text = "SPECTATING: Crew #%s (%d/%d) | HP: %d%% | O2: %d%% | Drag: Orbit | Scroll: Zoom" % [str(target.name), _spectate_index + 1, targets.size(), thp, to2]


func _on_retry_button_pressed() -> void:
	if retry_button != null:
		retry_button.disabled = true
	restart_round_new_seed()


func _on_back_lobby_button_pressed() -> void:
	NetworkManager.disconnect_game()
	status_label.text = "Returned to Lobby."
	_return_to_lobby()


func restart_round_new_seed() -> int:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return world_sector.world_seed
	if _loading_active:
		return world_sector.world_seed

	var old_seed: int = int(world_sector.world_seed)
	var new_seed := old_seed
	while new_seed == old_seed:
		new_seed = randi_range(100000, 999999)

	# Despawn previous round entities on the server first so MultiplayerSpawner
	# flushes all removals across peers during staged loading before Stage 3 respawns.
	for child in players_root.get_children():
		players_root.remove_child(child)
		child.queue_free()
	for item in world_items_root.get_children():
		world_items_root.remove_child(item)
		item.queue_free()
	_pending_cabin_local_xfs.clear()
	_loading_ready_peers.clear()
	_cutscene_skip_broadcasted = false
	_match_started = true
	_lobby_waiting = false

	var cfg := _assign_phantom_session_cfg(_get_session_settings())
	if _is_networked_multiplayer():
		_rpc_begin_expedition.rpc(new_seed, cfg, false)
	else:
		_rpc_begin_expedition(new_seed, cfg, false)

	return new_seed


func _return_to_lobby() -> void:
	_pending_cabin_local_xfs.clear()
	_lobby_waiting = false
	_match_started = false
	_mission_won = false
	_departure_launched = false
	_all_boxes_notified = false
	_timer_critical_notified = false
	_timer_supernova_kill_delay = 0.0
	if _phantom_fx != null and is_instance_valid(_phantom_fx) and _phantom_fx.has_method("reset_round"):
		_phantom_fx.call("reset_round")
	_loading_ready_peers.clear()
	_loading_local_reported = false
	_loading_barrier_wait = 0.0
	_cutscene_skip_broadcasted = false
	_loading_active = false
	_loading_finishing = false
	if _loading_fade_tween != null and is_instance_valid(_loading_fade_tween):
		_loading_fade_tween.kill()
	_loading_fade_tween = null
	if _loading_layer != null:
		_loading_layer.visible = false
	_set_lobby_waiting_ui(false)
	_rain_visor_wetness = 0.0
	_exit_spectator_mode(false)
	if _space_intro_layer != null and is_instance_valid(_space_intro_layer):
		_space_intro_layer.queue_free()
		_space_intro_layer = null
	_space_intro_node = null
	_in_intro_cutscene = false
	_cleanup_space_credits()
	if world_sector != null:
		world_sector.visible = true
	if players_root != null:
		players_root.visible = true
	if _cloud_entry_fade != null and is_instance_valid(_cloud_entry_fade):
		_cloud_entry_fade.visible = false
	_close_wiring_menu()
	_close_tutorial_book()
	var lm := get_tree().get_first_node_in_group("loot_menu")
	if lm != null and lm.has_method("close_menu"):
		lm.close_menu()
	_free_cursor_unlocked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	lobby_panel.visible = true
	hud_panel.visible = false
	biometric_hud.visible = false
	inventory_hud.visible = false
	if rover_telemetry_hud != null:
		rover_telemetry_hud.visible = false
	if quicksand_escape_hud != null:
		quicksand_escape_hud.visible = false
	if minimap_hud != null:
		minimap_hud.visible = false
		minimap_hud.call("clear_map")
	_sync_cursor_hud_interaction()
	death_panel.visible = false
	if pause_panel != null:
		pause_panel.visible = false
	crosshair.visible = false
	interact_prompt.visible = false
	lobby_camera.current = true
	for child in players_root.get_children():
		players_root.remove_child(child)
		child.queue_free()
	for item in world_items_root.get_children():
		world_items_root.remove_child(item)
		item.queue_free()
	_pending_cabin_local_xfs.clear()
	world_sector.reset_cycle()
	_reset_black_box_bays()
	_on_mode_selected(mode_select.selected if mode_select != null else 0)
	_center_lobby_panel()
	_set_post_effects(0.0, 0.0)
