shader_type spatial;
// Grand 4-Biome Ocean Shader: sparkling emerald-turquoise Sunbreak Shoals with warm
// yellow-sand shoals & shoreline surf foam, glowing mineral-turquoise Caldera Hot Springs,
// deep cobalt Red-Arch Pirate Reef, and storm-indigo Cloud-Deck Citadel waters.
// Gameplay datum remains flat y=0.
render_mode unshaded, fog_disabled;

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shallows : source_color = vec4(0.12, 0.74, 0.61, 1.0);
uniform vec4 deep_water : source_color = vec4(0.05, 0.37, 0.47, 1.0);
uniform vec4 pearl : source_color = vec4(0.92, 0.97, 0.94, 1.0);
uniform vec4 distance_haze : source_color = vec4(0.56, 0.80, 0.88, 1.0);
uniform vec4 lamplight : source_color = vec4(1.0, 0.72, 0.36, 1.0);
uniform vec2 aircraft_xz = vec2(0.0, 10.0);
uniform vec4 basin_blue : source_color = vec4(0.07, 0.24, 0.46, 1.0);
uniform vec4 basin_shelf : source_color = vec4(0.16, 0.46, 0.60, 1.0);
uniform float shadow_weight = 0.25;
uniform vec2 reef_center;
uniform vec2 reef_radii = vec2(1.0);
uniform float reef_mouth;
uniform float reef_half_gap;
varying vec3 world;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec2 wave_slope(vec2 p, float t) {
	float w1 = p.x * 0.137 + p.y * 0.089 - t * 1.18;
	float w2 = p.x * -0.071 + p.y * 0.211 - t * 1.47;
	float w3 = p.x * 0.263 - p.y * 0.173 + t * 1.83;
	float w4 = p.x * -0.191 - p.y * 0.317 - t * 2.21;
	vec2 warp = vec2(sin(w1) * 1.6 + cos(w2) * 1.1, cos(w1) * 1.3 - sin(w3) * 0.9);
	float n1 = vnoise((p + warp) * 0.085 + vec2(t * 0.12, -t * 0.09));
	float n2 = vnoise((p - warp * 0.6) * 0.195 + vec2(-t * 0.18, t * 0.14));
	return vec2(
		cos(w1) * 0.14 + cos(w2) * -0.07 + cos(w3) * 0.08 + (n1 - 0.5) * 0.28,
		cos(w1) * 0.09 + cos(w2) * 0.16 + cos(w4) * -0.09 + (n2 - 0.5) * 0.28
	);
}

// Soft pulsing shoreline surf foam collar around sandy shoals and island lagoons
float shoal_foam(vec2 p, vec2 center, float inner_r, float outer_r, float t) {
	float d = length(p - center);
	float wobble = sin(atan(p.y - center.y, p.x - center.x) * 6.0 + t * 0.9) * 4.5 + vnoise(p * 0.05) * 7.0;
	float dd = d + wobble;
	float ring = 1.0 - smoothstep(0.0, outer_r - inner_r, abs(dd - inner_r));
	float surf = smoothstep(0.45, 0.82, sin((dd - t * 3.8) * 0.42) * 0.5 + 0.5);
	return ring * (0.45 + 0.55 * surf);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float age = TIME;
	float cam_dist = distance(CAMERA_POSITION_WORLD, world);

	// Per-pixel 4-Biome spatial weights (matches Biomes.weights in GDScript!)
	float w_caldera = smoothstep(980.0, 2150.0, p.x);
	float w_pirate = smoothstep(980.0, 2150.0, -p.x);
	float w_citadel = smoothstep(1900.0, 3300.0, -p.y);
	w_caldera *= (1.0 - w_citadel * 0.72);
	w_pirate *= (1.0 - w_citadel * 0.72);
	float w_sunbreak = clamp(1.0 - (w_caldera + w_pirate + w_citadel), 0.0, 1.0);
	float w_sum = max(w_sunbreak + w_caldera + w_pirate + w_citadel, 0.0001);
	w_sunbreak /= w_sum;
	w_caldera /= w_sum;
	w_pirate /= w_sum;
	w_citadel /= w_sum;

	float horizon = smoothstep(320.0, 9600.0, cam_dist);

	// Organic flowing swell waves
	vec2 slope = wave_slope(p, age);
	float detail_fade = 1.0 - smoothstep(180.0, 1150.0, cam_dist);
	vec3 n = normalize(vec3(-slope.x * (0.28 + 0.44 * detail_fade), 1.0, -slope.y * (0.28 + 0.44 * detail_fade)));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = pow(1.0 - max(dot(n, view_dir), 0.0), 3.3);

	float ribbon_noise = vnoise(vec2(p.x * 0.042 + slope.x * 0.9 + age * 0.07, p.y * 0.145 + slope.y * 0.9 - age * 0.11));
	float fine_ripple = vnoise(vec2(p.x * 0.12 - age * 0.13, p.y * 0.34 + age * 0.17));
	float crest = smoothstep(0.60, 0.84, ribbon_noise * 0.68 + fine_ripple * 0.32 + slope.y * 0.22);

	// 4 distinct regional ocean palettes
	float drift = (vnoise(p * 0.005) - 0.5) * 0.30;
	float sunbreak_shelf = clamp((1.0 - smoothstep(40.0, 320.0, length(p - vec2(420.0, 520.0)))) * 0.92
		+ (1.0 - smoothstep(20.0, 175.0, length(p - vec2(-46.0, 14.0)))) * 0.85
		+ (1.0 - smoothstep(24.0, 210.0, abs(p.x - 12.0))) * 0.42 + drift, 0.0, 1.0);
	vec3 col_sunbreak = mix(deep_water.rgb, shallows.rgb, sunbreak_shelf);
	// Warm golden-sand refracted turquoise glow right around Sunbreak sandy atolls
	float sand_glow = clamp((1.0 - smoothstep(18.0, 155.0, length(p - vec2(420.0, 520.0))))
		+ (1.0 - smoothstep(14.0, 86.0, length(p - vec2(-64.0, 18.0)))) * 0.85, 0.0, 1.0);
	col_sunbreak = mix(col_sunbreak, vec3(0.28, 0.84, 0.68), sand_glow * 0.55);

	vec3 col_caldera = mix(vec3(0.07, 0.30, 0.38), vec3(0.16, 0.58, 0.56), clamp(0.35 + drift, 0.0, 1.0));
	vec3 col_pirate = mix(vec3(0.05, 0.20, 0.47), vec3(0.15, 0.52, 0.67), clamp(0.28 + drift, 0.0, 1.0));
	vec3 col_citadel = mix(vec3(0.04, 0.13, 0.29), vec3(0.14, 0.36, 0.51), clamp(0.25 + drift, 0.0, 1.0));

	vec3 water = col_sunbreak * w_sunbreak + col_caldera * w_caldera + col_pirate * w_pirate + col_citadel * w_citadel;

	// Luminous steaming Turquoise-Mineral Geothermal Hot-Spring Pools (Caldera Hot Springs!)
	float sp1 = 1.0 - smoothstep(60.0, 250.0, length(p - vec2(2950.0, -520.0)));
	float sp2 = 1.0 - smoothstep(40.0, 165.0, length(p - vec2(2250.0, -1100.0)));
	float sp3 = 1.0 - smoothstep(40.0, 165.0, length(p - vec2(3520.0, -180.0)));
	float hot_spring = clamp(sp1 + sp2 + sp3, 0.0, 1.0);
	float swirl = 0.5 + 0.5 * sin(length(p - vec2(2950.0, -520.0)) * 0.08 - age * 2.1 + vnoise(p * 0.03) * 5.0);
	vec3 mineral_teal = mix(vec3(0.14, 0.82, 0.78), vec3(0.55, 0.98, 0.90), swirl * 0.65);
	water = mix(water, mineral_teal, hot_spring * 0.82);
	float spring_foam = hot_spring * smoothstep(0.52, 0.88, vnoise(p * 0.07 + vec2(age * 0.15, -age * 0.12)));
	water = mix(water, vec3(0.95, 0.99, 0.96), spring_foam * 0.42);

	// Sunlit wave-face shading
	float band_shade = smoothstep(-0.18, 0.22, slope.y * 0.7 + slope.x * 0.3);
	water *= mix(0.91, 1.09, band_shade * (0.35 + 0.65 * detail_fade));

	// Kettle reef shelf & broken ring foam
	vec2 reef_local = (p - reef_center) / reef_radii;
	float reef_angle = atan(reef_local.y, reef_local.x);
	float reef_shape = length(reef_local) + 0.042 * sin(reef_angle * 7.0) + 0.025 * cos(reef_angle * 13.0);
	float angle_to_mouth = abs(atan(sin(reef_angle - reef_mouth), cos(reef_angle - reef_mouth)));
	float broken_ring = smoothstep(reef_half_gap - 0.10, reef_half_gap + 0.16, angle_to_mouth);
	float shelf = (1.0 - smoothstep(0.17, 0.37, abs(reef_shape - 1.0))) * broken_ring;
	float reef_crest = (1.0 - smoothstep(0.02, 0.11, abs(reef_shape - 1.015))) * broken_ring;
	water = mix(water, vec3(0.24, 0.80, 0.66), shelf * 0.76);
	water = mix(water, pearl.rgb, reef_crest * (0.28 + 0.25 * crest));

	// Crisp animated shoreline surf foam collars around Sunbreak sandy beaches & Deadman's Arch
	float foam = clamp(
		shoal_foam(p, vec2(420.0, 520.0), 112.0, 146.0, age) * 0.75 +
		shoal_foam(p, vec2(-66.0, 18.0), 42.0, 62.0, age) * 0.62 +
		shoal_foam(p, vec2(-3100.0, -680.0), 185.0, 228.0, age) * 0.55,
		0.0, 1.0
	);
	water = mix(water, pearl.rgb, foam * (0.48 + 0.32 * crest));

	// Painterly whitecap highlights
	water = mix(water, pearl.rgb, crest * (0.16 * detail_fade + 0.04 + w_citadel * 0.07));

	// Sun / moonlight reflection shimmer path across waves
	vec3 sun_dir = normalize(vec3(-0.42, mix(0.12, 0.34, daylight), -0.88));
	vec3 half_vec = normalize(sun_dir + view_dir);
	float spec = pow(max(dot(n, half_vec), 0.0), mix(26.0, 44.0, daylight));
	float painterly_glint = smoothstep(0.12, 0.62, spec + crest * 0.16 * spec * 3.6);
	vec3 glint_tint = mix(vec3(0.55, 0.76, 0.92), vec3(1.0, 0.93, 0.75), smoothstep(0.10, 0.62, daylight));
	water = mix(water, glint_tint, clamp(painterly_glint * mix(0.22, 0.44, daylight) * (1.0 - sea_mist * 0.55), 0.0, 0.48));

	// Regional sky reflection tint on grazing angles
	vec3 sky_refl_day = vec3(0.52, 0.82, 0.96) * w_sunbreak
		+ vec3(0.92, 0.78, 0.56) * w_caldera
		+ vec3(0.84, 0.64, 0.50) * w_pirate
		+ vec3(0.58, 0.76, 0.94) * w_citadel;
	vec3 sky_refl = mix(vec3(0.12, 0.22, 0.34), sky_refl_day, daylight);
	water = mix(water, sky_refl, fresnel * 0.32 * (1.0 - sea_mist * 0.3));

	// Dock & aircraft soft water shadows
	vec2 for_dock = abs((p - vec2(-11.4, 9.3)) * vec2(0.16, 0.10));
	float dock_shade = 1.0 - smoothstep(0.65, 1.4, max(for_dock.x, for_dock.y));
	vec2 for_plane = (p - aircraft_xz - vec2(-0.5, 0.7)) * vec2(0.19, 0.42);
	float plane_shade = exp(-dot(for_plane, for_plane));
	water *= 1.0 - (dock_shade * 0.27 + plane_shade * shadow_weight);

	// Warm lantern shimmer on water near Jack's, Wren's, Kiln & Deadman's Arch coves
	float lamp_jack = exp(-pow((p.x + 18.0) * 0.11, 2.0) - pow((p.y - 10.0) * 0.09, 2.0));
	float lamp_wren = exp(-pow((p.x - 106.0) * 0.045, 2.0) - pow((p.y + 343.0) * 0.045, 2.0));
	float lamp_kiln = exp(-pow((p.x - 1152.0) * 0.032, 2.0) - pow((p.y + 275.0) * 0.032, 2.0));
	float lamp_arch = exp(-pow((p.x + 3100.0) * 0.018, 2.0) - pow((p.y + 680.0) * 0.018, 2.0));
	float lamp_glow = clamp(lamp_jack * 0.85 + lamp_wren * 0.45 + lamp_kiln * 0.45 + lamp_arch * 0.55, 0.0, 1.0);
	float night_boost = mix(0.78, 0.28, daylight);
	water = mix(water, lamplight.rgb, lamp_glow * night_boost * (0.28 + 0.42 * crest));

	// Day/night atmosphere & regional multi-km horizon haze
	water *= mix(vec3(0.26, 0.40, 0.58), vec3(1.0), smoothstep(0.0, 0.62, daylight));
	vec3 haze_day = vec3(0.56, 0.80, 0.88) * w_sunbreak
		+ vec3(0.84, 0.68, 0.48) * w_caldera
		+ vec3(0.81, 0.61, 0.47) * w_pirate
		+ vec3(0.54, 0.67, 0.80) * w_citadel;
	vec3 haze = mix(vec3(0.10, 0.17, 0.26), mix(haze_day, distance_haze.rgb, 0.55), daylight);
	ALBEDO = mix(water, haze, clamp(horizon * 0.86 + sea_mist * 0.22, 0.0, 0.98));
}
