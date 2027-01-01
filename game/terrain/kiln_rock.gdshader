shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Grand 4-Biome Earth, Sand & Stratified Cliff Shader:
// Pairs Poly Haven CC0 1K `seaside_rock` triplanar normal + roughness maps with
// real-time per-pixel regional biome geology across all 4 Grand Archipelago regions:
//  - Sunbreak Shoals: warm golden-yellow sand beaches, sunlit limestone/basalt & lush emerald meadows
//  - Caldera Hot Springs: volcanic obsidian-basalt, warm ochre geothermal tuff & sage-gold mesa caps
//  - Red-Arch Pirate Reef: sun-baked terracotta & ochre horizontal canyon sandstone + warm sand coves
//  - Cloud-Deck Citadel: alpine blue-slate fortress rock, tarnished brass mineral veins & frost-bright crowns

uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float primary_scale = 0.022;
uniform float detail_scale = 0.082;
uniform float normal_strength = 2.60;
uniform float grass_amount = 1.0;
uniform vec4 base_tint : source_color = vec4(0.52, 0.42, 0.34, 0.0);
uniform float frontier_wet_rock = 0.0;
uniform vec3 masonry_tint = vec3(0.32, 0.33, 0.30);

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 sample_triplanar_normal(vec3 p, vec3 wn, vec3 w, float scale, float strength) {
	vec3 tx = texture(rock_normal, p.zy * scale).xyz * 2.0 - 1.0;
	vec3 ty = texture(rock_normal, p.xz * scale).xyz * 2.0 - 1.0;
	vec3 tz = texture(rock_normal, p.xy * scale).xyz * 2.0 - 1.0;
	tx.xy *= strength;
	ty.xy *= strength;
	tz.xy *= strength;
	vec3 nx = vec3(wn.x, wn.y + tx.y, wn.z + tx.x * sign(wn.x));
	vec3 ny = vec3(wn.x + ty.x, wn.y, wn.z + ty.y * sign(wn.y));
	vec3 nz = vec3(wn.x + tz.x * sign(wn.z), wn.y + tz.y, wn.z);
	return normalize(nx * w.x + ny * w.y + nz * w.z);
}

float sample_triplanar_rough(vec3 p, vec3 w, float scale) {
	float rx = texture(rock_roughness, p.zy * scale).r;
	float ry = texture(rock_roughness, p.xz * scale).r;
	float rz = texture(rock_roughness, p.xy * scale).r;
	return rx * w.x + ry * w.y + rz * w.z;
}

void fragment() {
	vec3 p = world_point;
	vec3 wn = normalize(world_normal);
	float cam_dist = distance(CAMERA_POSITION_WORLD, p);
	float detail_fade = 1.0 - smoothstep(650.0, 2200.0, cam_dist);

	// Per-pixel 4-Biome weights (matches Biomes.weights & mint_water.gdshader!)
	float w_caldera = smoothstep(980.0, 2150.0, p.x);
	float w_pirate = smoothstep(980.0, 2150.0, -p.x);
	float w_citadel = smoothstep(1900.0, 3300.0, -p.z);
	w_caldera *= (1.0 - w_citadel * 0.72);
	w_pirate *= (1.0 - w_citadel * 0.72);
	float w_sunbreak = clamp(1.0 - (w_caldera + w_pirate + w_citadel), 0.0, 1.0);
	float w_sum = max(w_sunbreak + w_caldera + w_pirate + w_citadel, 0.0001);
	w_sunbreak /= w_sum;
	w_caldera /= w_sum;
	w_pirate /= w_sum;
	w_citadel /= w_sum;

	// Seamless triplanar normal + contrast-normalized roughness from Poly Haven seaside_rock
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-4);
	vec3 n_macro = sample_triplanar_normal(p, wn, w, primary_scale, normal_strength);
	vec3 n_micro = sample_triplanar_normal(p, wn, w, detail_scale, normal_strength * 0.60);
	vec3 n_world = normalize(mix(n_macro, n_micro, 0.36));

	float flatness = smoothstep(0.55, 0.85, wn.y) * grass_amount;
	float rock_mask = 1.0 - flatness;
	vec3 final_wn = normalize(mix(wn, n_world, mix(0.24, 1.0, rock_mask)));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, n_view, detail_fade));

	float r_raw = mix(sample_triplanar_rough(p, w, primary_scale), sample_triplanar_rough(p, w, detail_scale), 0.35);
	float r_norm = clamp((r_raw - 0.785) / 0.065, 0.0, 1.0);

	// Horizontal warped geological strata
	float warp = sin(p.x * 0.011 + p.z * 0.009) * 10.0 + cos(p.x * 0.028 - p.z * 0.022) * 3.8;
	float y_strata = p.y + warp;
	float band_a = 0.5 + 0.5 * sin(y_strata * 0.13);
	float band_b = 0.5 + 0.5 * cos(y_strata * 0.32 + sin(p.x * 0.019) * 1.9);
	float strata_mix = clamp(band_a * 0.62 + band_b * 0.32, 0.0, 1.0);

	// 1) Sunbreak Shoals: warm coastal limestone/basalt, golden-yellow sand beaches, rich olive-sage coastal meadows
	vec3 sb_rock = mix(vec3(0.16, 0.21, 0.24), vec3(0.44, 0.37, 0.27), strata_mix);
	vec3 sb_earth = vec3(0.46, 0.35, 0.22);
	vec3 sb_grass_a = vec3(0.16, 0.33, 0.20);
	vec3 sb_grass_b = vec3(0.35, 0.45, 0.24);
	vec3 sb_sand = vec3(0.88, 0.75, 0.45);

	// 2) Caldera Hot Springs: dark volcanic basalt, glowing ochre sulfur tuff, sage-gold mesa caps
	vec3 ca_rock = mix(vec3(0.19, 0.145, 0.125), vec3(0.42, 0.30, 0.20), strata_mix);
	vec3 ca_earth = vec3(0.46, 0.31, 0.17);
	vec3 ca_grass_a = vec3(0.24, 0.34, 0.20);
	vec3 ca_grass_b = vec3(0.50, 0.48, 0.26);
	vec3 ca_sand = vec3(0.68, 0.56, 0.36);

	// 3) Red-Arch Pirate Reef: dramatic sun-baked terracotta & canyon-ochre sandstone!
	vec3 pr_rock = mix(vec3(0.45, 0.20, 0.14), vec3(0.76, 0.42, 0.23), strata_mix);
	vec3 pr_earth = vec3(0.68, 0.34, 0.18);
	vec3 pr_grass_a = vec3(0.32, 0.38, 0.20);
	vec3 pr_grass_b = vec3(0.58, 0.52, 0.26);
	vec3 pr_sand = vec3(0.88, 0.68, 0.39);

	// 4) Cloud-Deck Citadel: monumental alpine blue-slate, oxidized brass veins & snow-bright ledges
	vec3 ci_rock = mix(vec3(0.14, 0.19, 0.27), vec3(0.34, 0.40, 0.49), strata_mix);
	vec3 ci_earth = vec3(0.44, 0.39, 0.30);
	vec3 ci_grass_a = vec3(0.24, 0.34, 0.32);
	vec3 ci_grass_b = vec3(0.68, 0.75, 0.80);
	vec3 ci_sand = vec3(0.42, 0.46, 0.50);

	vec3 rock_col = sb_rock * w_sunbreak + ca_rock * w_caldera + pr_rock * w_pirate + ci_rock * w_citadel;
	vec3 earth_col = sb_earth * w_sunbreak + ca_earth * w_caldera + pr_earth * w_pirate + ci_earth * w_citadel;
	vec3 grass_deep = sb_grass_a * w_sunbreak + ca_grass_a * w_caldera + pr_grass_a * w_pirate + ci_grass_a * w_citadel;
	vec3 grass_sun = sb_grass_b * w_sunbreak + ca_grass_b * w_caldera + pr_grass_b * w_pirate + ci_grass_b * w_citadel;
	vec3 sand_col = sb_sand * w_sunbreak + ca_sand * w_caldera + pr_sand * w_pirate + ci_sand * w_citadel;

	float earth_shoulder = smoothstep(0.24, 0.60, wn.y) * smoothstep(14.0, 42.0, p.y) * grass_amount;
	rock_col = mix(rock_col, earth_col, earth_shoulder * 0.62);
	// Keep the regional strata and let a local material tint shift the exposed rock.
	vec3 local_tint = base_tint.rgb;
	if (!OUTPUT_IS_SRGB) {
		local_tint = pow(local_tint, vec3(1.0 / 2.2));
	}
	rock_col = mix(rock_col, local_tint * mix(0.69, 1.26, strata_mix), base_tint.a * 0.23);
	// Dressed masonry override for viaducts/piers (grass_amount == 0)
	rock_col = mix(masonry_tint * mix(0.84, 1.12, band_b), rock_col, clamp(grass_amount, 0.0, 1.0));

	// Warm yellow-gold sandy beach band with organically warped coastal shoreline height
	float beach_warp = sin(p.x * 0.075 + p.z * 0.065) * 2.4 + cos(p.z * 0.14 - p.x * 0.09) * 1.1;
	float beach_slope = smoothstep(0.24, 0.68, wn.y);
	float beach_height = smoothstep(-0.8, 2.2, p.y) * (1.0 - smoothstep(5.5 + beach_warp, 12.5 + beach_warp, p.y));
	float beach_mask = beach_slope * beach_height * grass_amount * (w_sunbreak * 0.96 + w_pirate * 0.85 + w_caldera * 0.35);
	rock_col = mix(rock_col, sand_col, clamp(beach_mask, 0.0, 0.96));

	// Dark wet surf rock on sheer sea-level rock (suppressed on sandy beaches)
	float surf_wet = (1.0 - smoothstep(-1.0, 11.5, p.y)) * (1.0 - beach_mask * 0.85);
	vec3 wet_rock = mix(vec3(0.06, 0.11, 0.14), vec3(0.22, 0.10, 0.08), w_pirate);
	vec3 frontier_basalt = max(local_tint * mix(0.58, 0.83, strata_mix), vec3(0.16, 0.105, 0.085));
	wet_rock = mix(wet_rock, frontier_basalt, frontier_wet_rock);
	rock_col = mix(rock_col, wet_rock, surf_wet * 0.72);

	// Sculpted sky-catch & deep crevice relief from scanned normal map + drifting cloud shadows
	float up_catch = clamp((n_world.y - wn.y) * 1.15, -0.34, 0.36);
	float crevice = clamp(1.0 - dot(n_world, wn), 0.0, 1.0);
	rock_col *= 1.0 + up_catch * 0.42 * detail_fade;
	rock_col *= 1.0 - crevice * 0.46 * detail_fade;

	// Lush sunlit meadow on flat mesa plateaus & terraced ledges
	float grass_patch = 0.5 + 0.5 * sin(p.x * 0.028 + cos(p.z * 0.023) * 1.8);
	float grass_micro = 0.5 + 0.5 * cos(p.x * 0.14 - p.z * 0.12 + r_norm * 2.5);
	vec3 grass_col = mix(grass_deep, grass_sun, clamp(grass_patch * 0.56 + grass_micro * 0.24 + (1.0 - r_norm) * 0.20, 0.0, 1.0));
	// High-altitude alpine frost above 380 m in Cloud-Deck Citadel
	float high_frost = smoothstep(370.0, 480.0, p.y) * w_citadel;
	grass_col = mix(grass_col, vec3(0.84, 0.89, 0.94), high_frost * 0.65);

	vec3 color = mix(rock_col, grass_col, flatness * smoothstep(10.0, 22.0, p.y));
	vec2 cuv = p.xz * 0.00145 + vec2(TIME * 0.0052, TIME * 0.0034);
	float c1 = sin(cuv.x * 2.1 + sin(cuv.y * 1.7) * 0.9) * 0.5 + 0.5;
	float c2 = cos(cuv.y * 2.9 - cuv.x * 1.3 + cos(cuv.x * 0.8)) * 0.5 + 0.5;
	float cloud_sh = smoothstep(0.58, 0.84, c1 * 0.58 + c2 * 0.42);
	color *= mix(1.0, 0.78, cloud_sh * smoothstep(6.0, 45.0, cam_dist * 0.25 + p.y));
	// Approximate diffuse sky bounce where wet rock falls below the toon ramp.
	// Keep it local and retain strata variation, including in cast shadow.
	vec3 bounce = max(color * 0.52, frontier_basalt * 0.49);
	if (!OUTPUT_IS_SRGB) {
		color = pow(max(color, vec3(0.0)), vec3(2.2));
		bounce = pow(bounce, vec3(2.2));
	}
	EMISSION = bounce * surf_wet * frontier_wet_rock;

	float rough_rock = mix(mix(0.54, 0.96, r_norm), mix(0.28, 0.72, r_norm), surf_wet);
	ROUGHNESS = mix(0.94, mix(rough_rock, 0.93, flatness), detail_fade);
	SPECULAR = mix(0.36, 0.56, (1.0 - r_norm) * rock_mask * detail_fade);
	ALBEDO = color;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02, 0.14, ndl) * smoothstep(0.16, 0.48, att);
		float crown = smoothstep(0.64, 0.76, ndl) * smoothstep(0.45, 0.85, att);
		vec3 shadow_col = ALBEDO * vec3(0.50, 0.55, 0.75) * 0.60;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO * (1.0 + crown * 0.08), lit) * LIGHT_COLOR * 0.35 * (0.74 + 0.26 * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.18, 0.34, ndl) * 0.58 * att;
	}
}
