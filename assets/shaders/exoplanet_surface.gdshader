shader_type spatial;
render_mode cull_back;

uniform vec3 star_dir = vec3(-0.78, 0.34, 0.52);
uniform vec3 deep_ocean_color : source_color = vec3(0.03, 0.14, 0.28);
uniform vec3 shallow_sea_color : source_color = vec3(0.09, 0.44, 0.52);
uniform vec3 coastal_land_color : source_color = vec3(0.26, 0.38, 0.25);
uniform vec3 high_land_color : source_color = vec3(0.58, 0.31, 0.18);
uniform vec3 rim_atmo_color : source_color = vec3(0.36, 0.74, 0.96);
uniform float sea_level : hint_range(0.25, 0.70) = 0.51;
uniform float spin_speed = 0.015;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0, 0, 0)), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y),
		f.z
	);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

varying vec3 local_dir;

void vertex() {
	local_dir = normalize(VERTEX);
}

void fragment() {
	float ang = TIME * spin_speed;
	mat3 rot = mat3(
		vec3(cos(ang), 0.0, sin(ang)),
		vec3(0.0, 1.0, 0.0),
		vec3(-sin(ang), 0.0, cos(ang))
	);
	vec3 p = rot * normalize(local_dir);
	float continents = fbm(p * 4.2 + vec3(2.4, 0.7, 1.3));
	float detail = fbm(p * 16.0);
	float micro = fbm(p * 44.0 + vec3(1.1, 3.2, 0.4));
	float polar = smoothstep(0.70, 0.94, abs(p.y) + detail * 0.12);
	float terrain = clamp(continents * 0.68 + detail * 0.22 + micro * 0.14, 0.0, 1.0);
	float ocean_mask = 1.0 - smoothstep(sea_level - 0.014, sea_level + 0.014, terrain);

	float depth_t = clamp((sea_level - terrain) / 0.22, 0.0, 1.0);
	vec3 ocean_col = mix(shallow_sea_color, deep_ocean_color, smoothstep(0.0, 1.0, depth_t));

	float elev_t = clamp((terrain - sea_level) / 0.34, 0.0, 1.0);
	float lush = smoothstep(0.35, 0.72, detail) * (1.0 - smoothstep(0.22, 0.58, elev_t));
	vec3 land_col = mix(coastal_land_color, high_land_color, smoothstep(0.08, 0.62, elev_t));
	land_col = mix(land_col, coastal_land_color * 1.08, lush * 0.55);

	vec3 base_col = mix(land_col, ocean_col, ocean_mask);
	base_col = mix(base_col, vec3(0.84, 0.90, 0.95), polar * 0.80);

	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float ndotl = dot(world_n, normalize(star_dir));
	float day_lit = smoothstep(-0.18, 0.35, ndotl);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.1);

	// Night-side bioluminescent / thermal pockets on continents
	float bio = smoothstep(0.66, 0.80, detail) * (1.0 - smoothstep(-0.12, 0.18, ndotl)) * (1.0 - ocean_mask);

	ALBEDO = base_col * (0.14 + 0.98 * day_lit);
	ROUGHNESS = mix(0.88, 0.18, ocean_mask * (1.0 - polar));
	SPECULAR = mix(0.18, 0.78, ocean_mask * (1.0 - polar));
	EMISSION = rim_atmo_color * fresnel * (0.20 + 0.76 * day_lit) + vec3(0.14, 0.68, 0.62) * bio * 0.65;
}
