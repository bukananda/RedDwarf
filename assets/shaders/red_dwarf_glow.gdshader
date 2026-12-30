shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.42, 0.20);
uniform vec3 outer_color : source_color = vec3(0.88, 0.06, 0.03);
uniform float falloff_power : hint_range(1.0, 12.0) = 4.2;
uniform float intensity : hint_range(0.1, 10.0) = 1.65;

void fragment() {
	float vdot = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim_fade = smoothstep(0.05, 0.96, vdot);
	float glow = pow(rim_fade, falloff_power);
	vec3 col = mix(outer_color, core_color, pow(rim_fade, 1.8));
	ALBEDO = col * glow * intensity;
	ALPHA = 1.0;
}
