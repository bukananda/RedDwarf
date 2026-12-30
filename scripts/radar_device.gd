extends Node3D

## Connects the live 256x256 SubViewport radar screen texture onto the 3D prop_radar mesh.

const SCREEN_SURFACE_IDX: int = 2
const LED_SURFACE_IDX: int = 3

@onready var mesh_root: Node3D = $RadarMesh
@onready var broken_mesh: Node3D = $BrokenMesh
@onready var viewport: SubViewport = $RadarViewport
@onready var display: Control = $RadarViewport/RadarDisplay

var _screen_mat: StandardMaterial3D = null
var _led_mat: StandardMaterial3D = null


func _ready() -> void:
	var mesh_inst := mesh_root.get_node_or_null("prop_radar") as MeshInstance3D
	if mesh_inst == null:
		return
	var tex := viewport.get_texture()
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.albedo_texture = tex
	_screen_mat.emission_enabled = true
	_screen_mat.emission_texture = tex
	_screen_mat.emission_energy_multiplier = 1.65
	_screen_mat.roughness = 0.22
	_screen_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mesh_inst.set_surface_override_material(SCREEN_SURFACE_IDX, _screen_mat)

	var src_led := mesh_inst.get_active_material(LED_SURFACE_IDX)
	if src_led is StandardMaterial3D:
		_led_mat = src_led.duplicate() as StandardMaterial3D
		mesh_inst.set_surface_override_material(LED_SURFACE_IDX, _led_mat)


func set_tracked_owner(owner_node: Node3D) -> void:
	if display != null:
		display.set("tracked_owner", owner_node)


func set_power_state(is_on: bool, battery_pct: float, broken: bool = false) -> void:
	if mesh_root != null:
		mesh_root.visible = not broken
	if broken_mesh != null:
		broken_mesh.visible = broken
	if display != null:
		display.set("radar_on", (not broken) and is_on)
		display.set("battery", 0.0 if broken else battery_pct)
	var lit := (not broken) and is_on and battery_pct > 0.0
	if _screen_mat != null:
		_screen_mat.emission_energy_multiplier = 1.65 if lit else (0.0 if broken else 0.35)
	if _led_mat != null:
		_led_mat.emission_enabled = lit
		_led_mat.emission_energy_multiplier = 2.2 if lit else 0.0


func set_active(active: bool) -> void:
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
