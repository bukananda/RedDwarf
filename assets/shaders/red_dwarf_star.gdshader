shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.48, 0.22);
uniform vec3 rim_color : source_color = vec3(0.45, 0.08, 0.05);
uniform float brightness : hint_range(0.0, 3.0) = 1.25;

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float limb = pow(ndotv, 1.35);
	ALBEDO = mix(rim_color, core_color, limb) * brightness;
}
