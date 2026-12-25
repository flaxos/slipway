shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Phase V2 · Unified 2D-Meets-3D Ghibli Hand-Inked Basalt, Timber & Cavern Stone Shader:
// Pairs stepped painterly lighting bands with crisp view-space Fresnel silhouette ink lines,
// rock-strata cavity ink creases, mist-shrouded canyon depth, and warm subterranean lantern bounce
// so world geometry and cel-outlined aircraft share one cohesive Porco Rosso x TaleSpin soul!

uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 lit_color : source_color = vec4(0.36, 0.37, 0.39, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.16, 0.19, 0.24, 1.0);
uniform vec4 moss_color : source_color = vec4(0.24, 0.38, 0.23, 1.0);
uniform vec4 ink_color : source_color = vec4(0.07, 0.08, 0.10, 1.0);
uniform float uv_scale = 0.055;
uniform float ink_strength : hint_range(0.0, 1.0) = 0.78;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.65;
uniform float canyon_mist : hint_range(0.0, 1.0) = 0.38;
uniform float cave_warmth : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wp = world_pos;
	vec3 wn = normalize(world_nrm);
	vec3 tri_w = pow(abs(wn), vec3(4.0));
	tri_w /= max(tri_w.x + tri_w.y + tri_w.z, 1e-4);

	vec3 nx = texture(rock_normal, wp.zy * uv_scale).xyz * 2.0 - 1.0;
	vec3 ny = texture(rock_normal, wp.xz * uv_scale).xyz * 2.0 - 1.0;
	vec3 nz = texture(rock_normal, wp.xy * uv_scale).xyz * 2.0 - 1.0;
	vec3 nt = nx * tri_w.x + ny * tri_w.y + nz * tri_w.z;

	float cam_d = distance(CAMERA_POSITION_WORLD, wp);
	float detail_fade = 1.0 - smoothstep(140.0, 720.0, cam_d);

	// Columnar basalt vertical jointing & horizontal volcanic strata creases
	float col_joint = abs(sin(wp.x * 0.42 + wp.z * 0.38 + nt.x * 0.85));
	float strata = abs(sin(wp.y * 0.24 + cos(wp.x * 0.05 + wp.z * 0.05) * 1.6 + nt.y * 0.7));
	float joint_crease = (1.0 - smoothstep(0.0, 0.11, col_joint)) * 0.72 + (1.0 - smoothstep(0.0, 0.09, strata)) * 0.58;
	float normal_cavity = smoothstep(0.32, 0.78, length(nt.xy)) * 0.45;

	vec3 n_perturbed = normalize(wn + vec3(nt.x, nt.y * 0.6, nt.x * 0.5) * 0.48 * detail_fade);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_perturbed, 0.0)).xyz);

	// Stepped 3-band painterly Ghibli cel color ramp
	vec3 sun_dir = normalize(vec3(-0.45, 0.62, -0.64));
	float ndl = dot(n_perturbed, sun_dir) * 0.5 + 0.5;
	float cel_band = smoothstep(0.34, 0.39, ndl) * 0.55 + smoothstep(0.64, 0.70, ndl) * 0.45;
	vec3 rock_col = mix(shadow_color.rgb, lit_color.rgb, cel_band);

	// Lush emerald-olive moss & cliff-top canopy cap on upward-facing outdoor ledges + cloud shadows
	float up_mask = smoothstep(0.56, 0.84, wn.y) * (1.0 - cave_warmth) * moss_amount * smoothstep(3.5, 14.0, wp.y);
	vec3 moss_cel = mix(moss_color.rgb * 0.68, moss_color.rgb * 1.18, cel_band);
	rock_col = mix(rock_col, moss_cel, up_mask);
	if (cave_warmth < 0.25) {
		vec2 cuv = wp.xz * 0.00145 + vec2(TIME * 0.0052, TIME * 0.0034);
		float cloud_sh = smoothstep(0.58, 0.84, (sin(cuv.x * 2.1 + sin(cuv.y * 1.7) * 0.9) * 0.5 + 0.5) * 0.58 + (cos(cuv.y * 2.9 - cuv.x * 1.3 + cos(cuv.x * 0.8)) * 0.5 + 0.5) * 0.42);
		rock_col *= mix(1.0, 0.80, cloud_sh * (1.0 - cave_warmth));
	}

	// Wet dark waterline band at sea level (y = 0..2.8 m)
	float wet_band = 1.0 - smoothstep(0.2, 2.8, wp.y);
	rock_col = mix(rock_col, rock_col * 0.56 + _lin(vec3(0.02, 0.07, 0.08)), wet_band * 0.75);

	// Warm amber subterranean lantern bounce inside Blackwater Cave Airbase
	if (cave_warmth > 0.01) {
		float lantern_wave = 0.62 + 0.38 * sin(wp.z * 0.14) * cos(wp.x * 0.12);
		float water_caustic = (1.0 - smoothstep(0.5, 9.5, wp.y)) * (0.5 + 0.5 * sin(wp.z * 0.9 - TIME * 2.1 + wp.x * 0.7));
		vec3 warm_stone = mix(_lin(vec3(0.16, 0.12, 0.10)), _lin(vec3(0.46, 0.31, 0.19)), clamp(lantern_wave * 0.75 + (1.0 - abs(wn.y)) * 0.25, 0.0, 1.0));
		warm_stone += _lin(vec3(0.08, 0.20, 0.18)) * water_caustic * 0.45;
		rock_col = mix(rock_col, warm_stone, cave_warmth);
	}

	// Crisp hand-drawn view-space Fresnel silhouette outline + rock joint ink lines!
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - wp);
	float ndv = clamp(dot(n_perturbed, view_w), 0.0, 1.0);
	float rim_ink = (1.0 - smoothstep(0.14, 0.27, ndv)) * (1.0 - up_mask * 0.45);
	float total_ink = clamp((rim_ink * 0.85 + joint_crease * 0.65 + normal_cavity * 0.35) * ink_strength * detail_fade, 0.0, 0.92);
	rock_col = mix(rock_col, ink_color.rgb, total_ink);

	// Atmospheric canyon mist ribbon in mid-canyon altitudes (y = 18..145 m outdoors)
	if (canyon_mist > 0.01 && cave_warmth < 0.5) {
		float mist_band = smoothstep(8.0, 46.0, wp.y) * (1.0 - smoothstep(105.0, 185.0, wp.y));
		float mist_dist = smoothstep(45.0, 340.0, cam_d);
		rock_col = mix(rock_col, _lin(vec3(0.74, 0.84, 0.86)), clamp(mist_band * canyon_mist * (0.28 + 0.48 * mist_dist), 0.0, 0.58));
	}

	ALBEDO = rock_col;
	ROUGHNESS = mix(0.86, 0.36, wet_band * 0.7);
	SPECULAR = mix(0.18, 0.55, wet_band);
	vec3 emit_cave = rock_col * cave_warmth * 0.28;
	EMISSION = emit_cave;
}
