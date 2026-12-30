shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float target_height : hint_range(240.0, 1080.0) = 540.0;
uniform float color_levels : hint_range(16.0, 128.0) = 48.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.25;
uniform float dizzy_strength : hint_range(0.0, 1.0) = 0.0;
uniform float heat_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cold_strength : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_strength : hint_range(0.0, 1.0) = 0.0;
uniform float rain_drops_strength : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Returns vec3(refraction_dx, refraction_dy, highlight_mask) for one tiled visor droplet layer.
// Note: SCREEN_UV.y = 0 at top and 1 at bottom, so subtracting time from st.y makes drops fall DOWNWARD.
vec3 visor_rain_layer(vec2 uv, float aspect, vec2 grid, float t, float seed_shift) {
	vec2 st = uv * vec2(grid.x * aspect, grid.y);
	float col_id = floor(st.x);
	float col_rand = hash21(vec2(col_id, seed_shift));
	st.y -= t * (0.14 + col_rand * 0.12) - col_rand * 6.28;
	vec2 id = floor(st);
	vec2 f = fract(st) - 0.5;
	float h1 = hash21(id + vec2(seed_shift, 17.3));
	float h2 = hash21(id + vec2(31.7, seed_shift * 2.1));
	if (h1 < 0.34) {
		return vec3(0.0);
	}
	// Strictly downward stick-slip gravity slide across the helmet visor
	float slide = fract(t * (0.18 + h2 * 0.16) + h1 * 1.73);
	float stick = slide + 0.035 * sin(slide * 12.56637);
	float drop_y = mix(-0.34, 0.34, stick);
	float cell_fade = smoothstep(-0.46, -0.26, drop_y) * smoothstep(0.46, 0.26, drop_y);
	float drop_x = (h2 - 0.5) * 0.56 + sin(drop_y * 7.5 + h1 * 12.0) * 0.045;
	vec2 d_pos = f - vec2(drop_x, drop_y);
	float d_len = length(d_pos * vec2(1.0, 1.05));
	float bead = smoothstep(0.18, 0.04, d_len) * cell_fade;
	// Faint wet trickle wake strictly ABOVE the falling drop (f.y < drop_y)
	vec2 trail_d = f - vec2(drop_x, clamp(f.y, -0.42, drop_y));
	float trail_taper = smoothstep(-0.42, drop_y, f.y);
	float trail = smoothstep(0.048 * (0.25 + 0.75 * trail_taper), 0.010, length(trail_d)) * step(f.y, drop_y) * trail_taper * 0.32 * cell_fade;
	// Static clinging round droplets around the visor cell
	vec2 m_off = vec2(fract(h1 * 13.7) - 0.5, fract(h2 * 19.3) - 0.5) * 0.64;
	vec2 m_pos = f - m_off;
	float micro = smoothstep(0.125, 0.03, length(m_pos)) * 0.85;
	vec2 nrm = vec2(0.0);
	if (bead > 0.01) {
		nrm += normalize(d_pos + vec2(0.0001)) * bead * 0.90;
	}
	if (micro > 0.01) {
		nrm += normalize(m_pos + vec2(0.0001)) * micro * 0.55;
	}
	if (trail > 0.01) {
		nrm += vec2(trail_d.x * 5.0, 0.12) * trail * 0.22;
	}
	float glint = smoothstep(0.11, 0.025, length(d_pos - vec2(-0.045, -0.05))) * bead + smoothstep(0.075, 0.02, length(m_pos - vec2(-0.03, -0.035))) * micro * 0.75;
	return vec3(nrm, max(glint, max(bead, max(micro * 0.75, trail)) * 0.32));
}

float bayer2(vec2 p) {
	vec2 a = floor(mod(p, 2.0));
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4x4(vec2 pos) {
	vec2 p = floor(mod(pos, 4.0));
	return (bayer2(floor(p * 0.5)) * 0.25 + bayer2(p)) - 0.5;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / max(1.0, res.y);
	vec2 virt_res = vec2(floor(target_height * aspect), target_height);
	vec2 virt_px = floor(SCREEN_UV * virt_res);
	vec2 snapped_uv = (virt_px + 0.5) / virt_res;

	if (heat_strength > 0.005) {
		float t = TIME;
		float band = smoothstep(0.18, 0.92, snapped_uv.y);
		vec2 mirage = vec2(
			sin(snapped_uv.y * 46.0 - t * 6.2 + sin(snapped_uv.x * 14.0)) * 0.0026,
			cos(snapped_uv.x * 38.0 + t * 4.8) * 0.0014
		) * heat_strength * band;
		snapped_uv = clamp(snapped_uv + mirage, 0.0, 1.0);
	}

	vec2 sample_uv = snapped_uv;
	vec3 rain_fx = vec3(0.0);
	if (rain_drops_strength > 0.005) {
		float rt = TIME;
		// Stronger accumulation around curved outer helmet visor glass, lighter beads at center
		float visor_dist = length((SCREEN_UV - 0.5) * vec2(1.0, 0.88));
		float visor_mask = mix(0.45, 1.15, smoothstep(0.12, 0.62, visor_dist)) * rain_drops_strength;
		vec3 r1 = visor_rain_layer(SCREEN_UV, aspect, vec2(8.0, 6.0), rt, 1.7);
		vec3 r2 = visor_rain_layer(SCREEN_UV + vec2(0.37, 0.19), aspect, vec2(14.0, 11.0), rt * 0.82, 5.3);
		rain_fx = (r1 + r2 * 0.72) * clamp(visor_mask, 0.0, 1.25);
		sample_uv = clamp(sample_uv - rain_fx.xy * 0.022, 0.0, 1.0);
	}

	vec3 col = texture(screen_texture, sample_uv).rgb;
	if (rain_drops_strength > 0.005 && rain_fx.z > 0.01) {
		col = mix(col, col * vec3(0.92, 0.98, 1.06) + vec3(0.10, 0.15, 0.22), clamp(rain_fx.z * 0.42, 0.0, 0.42));
	}
	if (dizzy_strength > 0.005) {
		float t = TIME;
		vec2 wobble = vec2(
			sin(sample_uv.y * 11.0 + t * 4.2) * 0.010,
			cos(sample_uv.x * 9.0 - t * 3.4) * 0.008
		) * dizzy_strength;
		float split = 0.008 * dizzy_strength * (0.6 + 0.4 * sin(t * 5.0));
		float r = texture(screen_texture, clamp(sample_uv + wobble + vec2(split, 0.0), 0.0, 1.0)).r;
		float g = texture(screen_texture, clamp(sample_uv + wobble, 0.0, 1.0)).g;
		float b = texture(screen_texture, clamp(sample_uv + wobble - vec2(split, 0.0), 0.0, 1.0)).b;
		col = vec3(r, g, b);
		float edge_d = length(SCREEN_UV - 0.5) * 2.0;
		col = mix(col, col * vec3(0.78, 1.08, 0.62) + vec3(0.04, 0.10, 0.02), clamp(edge_d * 0.55 * dizzy_strength, 0.0, 0.55));
	}

	if (heat_strength > 0.005) {
		col = mix(col, col * vec3(1.16, 0.96, 0.72) + vec3(0.07, 0.03, 0.0), heat_strength * 0.36);
	}

	if (cold_strength > 0.01) {
		float edge_d = length(SCREEN_UV - 0.5) * 2.0;
		float ice_grain = fract(sin(dot(virt_px, vec2(12.9898, 78.233))) * 43758.5453);
		float frost_mask = smoothstep(0.42 - cold_strength * 0.22, 1.12, edge_d + (ice_grain - 0.5) * 0.14) * cold_strength;
		vec3 frost_col = mix(vec3(0.54, 0.84, 1.0), vec3(0.84, 0.95, 1.0), ice_grain * 0.45);
		col = mix(col, frost_col, clamp(frost_mask * 0.58, 0.0, 0.58));
	}

	if (low_hp_strength > 0.005) {
		float edge_hp = length(SCREEN_UV - 0.5) * 2.0;
		float pulse = 1.0 + (0.14 * sin(TIME * (4.5 + low_hp_strength * 5.0)) * smoothstep(0.25, 0.9, low_hp_strength));
		float blood_edge = smoothstep(0.55 - low_hp_strength * 0.45, 1.18, edge_hp) * low_hp_strength * pulse;
		float global_red = low_hp_strength * 0.28 * pulse;
		vec3 red_col = col * vec3(1.18, 0.32, 0.28) + vec3(0.32, 0.02, 0.02);
		col = mix(col, red_col, clamp(blood_edge * 0.72 + global_red, 0.0, 0.85));
	}

	if (lightning_flash > 0.005) {
		col += vec3(0.68, 0.84, 1.0) * (lightning_flash * 0.48);
	}

	// Subtle edge vignette for claustrophobic sci-fi horror framing
	vec2 centered = SCREEN_UV - 0.5;
	float vig = 1.0 - dot(centered, centered) * vignette_strength * 1.4;
	col *= clamp(vig, 0.0, 1.0);

	// Ordered Bayer dithering + gentle quantization
	float dither = bayer4x4(virt_px) * (dither_strength / color_levels);
	col = floor((col + dither) * color_levels + 0.5) / color_levels;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
