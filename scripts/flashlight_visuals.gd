class_name FlashlightVisuals
extends RefCounted

## Shared helper for duplicating and toggling the SAR flashlight's lens & status LED materials.

const LENS_SURFACE_IDX: int = 2
const LED_SURFACE_IDX: int = 3


static func create_material_pair(model_root: Node3D) -> Dictionary:
	var result := {"lens": null, "led": null}
	var mesh_inst := find_mesh(model_root)
	if mesh_inst == null:
		return result

	var src_lens := mesh_inst.get_active_material(LENS_SURFACE_IDX)
	var src_led := mesh_inst.get_active_material(LED_SURFACE_IDX)
	if src_lens is StandardMaterial3D:
		result["lens"] = src_lens.duplicate() as StandardMaterial3D
	if src_led is StandardMaterial3D:
		result["led"] = src_led.duplicate() as StandardMaterial3D
	bind_overrides(mesh_inst, result["lens"], result["led"])
	return result


static func find_mesh(model_root: Node3D) -> MeshInstance3D:
	if model_root == null:
		return null
	return model_root.get_node_or_null("prop_flashlight") as MeshInstance3D


static func bind_overrides(mesh_inst: MeshInstance3D, lens_mat: StandardMaterial3D, led_mat: StandardMaterial3D) -> void:
	if mesh_inst == null:
		return
	if lens_mat != null:
		mesh_inst.set_surface_override_material(LENS_SURFACE_IDX, lens_mat)
	if led_mat != null:
		mesh_inst.set_surface_override_material(LED_SURFACE_IDX, led_mat)


static func apply_state(light: SpotLight3D, lens_mat: StandardMaterial3D, led_mat: StandardMaterial3D, is_on: bool) -> void:
	if light != null:
		light.visible = is_on
	if lens_mat != null:
		lens_mat.emission_enabled = is_on
		lens_mat.emission_energy_multiplier = 4.0 if is_on else 0.0
		lens_mat.albedo_color = Color(1.0, 0.94, 0.80) if is_on else Color(0.28, 0.28, 0.30)
	if led_mat != null:
		led_mat.emission_enabled = is_on
		led_mat.emission_energy_multiplier = 2.6 if is_on else 0.0
		led_mat.albedo_color = Color(0.20, 0.96, 0.45) if is_on else Color(0.10, 0.16, 0.12)
