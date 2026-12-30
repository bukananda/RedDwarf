shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_back;

uniform float ghost_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float bottom_fade_start : hint_range(0.0, 1.5) = 0.02;
uniform float bottom_fade_end : hint_range(0.05, 1.8) = 0.48;
uniform float pulse_phase = 0.0;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 1.65);
	float pulse = 1.0 + 0.06 * sin(TIME * 2.0 + pulse_phase);

	vec3 core_col = vec3(0.92, 0.94, 0.98) * (0.95 + 0.15 * pow(ndv, 1.2));
	vec3 rim_col = vec3(1.0, 1.0, 1.0) * 1.85;
	vec3 ghost_rgb = mix(core_col, rim_col, rim) * pulse;

	float fade_y = smoothstep(bottom_fade_start, bottom_fade_end, v_local_y);
	float ghost_a = mix(0.56, 0.95, rim) * fade_y;

	ALBEDO = ghost_rgb;
	ALPHA = clamp(ghost_a * ghost_alpha, 0.0, 1.0);
}
