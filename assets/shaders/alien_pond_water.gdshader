shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.055, 0.165, 0.160);
uniform vec3 deep_color : source_color = vec3(0.015, 0.028, 0.044);
uniform vec3 rim_glow_color : source_color = vec3(0.16, 0.58, 0.52);
uniform float wave_speed = 1.05;
uniform float wave_height = 0.016;

varying float v_norm_r;
varying vec2 v_world_xz;

void vertex() {
	v_norm_r = UV.x;
	v_world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float center_mask = 1.0 - smoothstep(0.65, 1.0, v_norm_r);
	float w1 = sin(v_world_xz.x * 2.1 + TIME * wave_speed) * cos(v_world_xz.y * 1.8 - TIME * wave_speed * 0.8);
	float w2 = sin((v_world_xz.x + v_world_xz.y) * 3.4 - TIME * wave_speed * 1.3);
	VERTEX.y += (w1 * 0.65 + w2 * 0.35) * wave_height * center_mask;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 pix_xz = floor(v_world_xz * 10.0) / 10.0;
	float rx = cos(pix_xz.x * 3.6 + t * 1.3) * 0.075 + cos(pix_xz.y * 5.4 - t) * 0.045;
	float rz = sin(pix_xz.y * 3.8 - t * 1.1) * 0.075 + sin(pix_xz.x * 5.0 + t) * 0.045;
	NORMAL = normalize(vec3(rx, 1.0, rz));

	float edge_mix = smoothstep(0.25, 0.98, v_norm_r);
	float caustic = smoothstep(0.58, 0.95, 0.5 + 0.5 * sin(pix_xz.x * 3.2 - pix_xz.y * 2.7 + t * 0.9) * cos(pix_xz.y * 4.1 + t * 0.7));
	float foam_noise = 0.5 + 0.5 * sin(pix_xz.x * 4.5 + pix_xz.y * 4.1 - t * 0.8);
	float foam_ring = smoothstep(0.74, 0.94, v_norm_r + (foam_noise - 0.5) * 0.14);

	vec3 base = mix(deep_color, shallow_color, edge_mix * 0.82);
	base += rim_glow_color * (caustic * 0.14 + foam_ring * 0.32);

	ALBEDO = base;
	EMISSION = rim_glow_color * (0.04 + caustic * 0.05 + foam_ring * 0.14);
	ROUGHNESS = mix(0.10, 0.28, foam_ring);
	METALLIC = 0.22;
	SPECULAR = 0.85;
	ALPHA = mix(0.95, 0.78, smoothstep(0.55, 1.0, v_norm_r));
}
