shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 core_mud_color : source_color = vec3(0.045, 0.028, 0.024);
uniform vec3 edge_silt_color : source_color = vec3(0.115, 0.072, 0.056);
uniform vec3 mire_ripple_tint : source_color = vec3(0.165, 0.108, 0.082);
uniform float churn_speed = 0.42;

varying float v_norm_r;
varying vec2 v_world_xz;

void vertex() {
	v_norm_r = UV.x;
	v_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float center_mask = 1.0 - smoothstep(0.65, 1.0, v_norm_r);
	float churn = sin(v_world_xz.x * 1.4 + TIME * churn_speed) * cos(v_world_xz.y * 1.3 - TIME * churn_speed * 0.85);
	VERTEX.y += churn * 0.014 * center_mask;
}

void fragment() {
	float t = TIME * churn_speed;
	vec2 pix_xz = floor(v_world_xz * 8.0) / 8.0;
	float swirl = sin(pix_xz.x * 2.1 + t) * cos(pix_xz.y * 2.4 - t * 0.7);
	float grit = fract(sin(dot(pix_xz, vec2(12.9898, 78.233))) * 43758.5453);
	float ripple_mask = smoothstep(0.32, 0.88, 0.5 + 0.5 * swirl) * (1.0 - smoothstep(0.55, 1.0, v_norm_r));

	float rx = cos(pix_xz.x * 3.1 + t * 0.9) * 0.06;
	float rz = sin(pix_xz.y * 3.3 - t * 0.8) * 0.06;
	NORMAL = normalize(vec3(rx, 1.0, rz));

	float edge_mix = smoothstep(0.28, 0.96, v_norm_r);
	vec3 base = mix(core_mud_color, edge_silt_color, edge_mix);
	base = mix(base, mire_ripple_tint, ripple_mask * 0.38);
	base *= (0.86 + 0.22 * grit);

	ALBEDO = base;
	ROUGHNESS = mix(0.46, 0.78, edge_mix);
	METALLIC = 0.02;
	SPECULAR = 0.24;
	ALPHA = 1.0 - smoothstep(0.76, 1.0, v_norm_r + (grit - 0.5) * 0.10);
}
