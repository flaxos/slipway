shader_type spatial;
// Painterly Adriatic water: anisotropic multi-octave swell ribbons, sun glint path,
// warm harbour reflections, reef shelf and aircraft shadow. Gameplay datum stays flat y=0.
render_mode unshaded, fog_disabled;

uniform float daylight : hint_range(0.0, 1.0) = 0.66;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shallows : source_color = vec4(0.31, 0.69, 0.61, 1.0);
uniform vec4 deep_water : source_color = vec4(0.12, 0.37, 0.41, 1.0);
uniform vec4 pearl : source_color = vec4(0.84, 0.92, 0.80, 1.0);
uniform vec4 distance_haze : source_color = vec4(0.64, 0.74, 0.66, 1.0);
uniform vec4 lamplight : source_color = vec4(0.98, 0.70, 0.38, 1.0);
uniform vec2 aircraft_xz = vec2(0.0, 10.0);
uniform vec4 basin_blue : source_color = vec4(0.15, 0.46, 0.65, 1.0);
uniform vec4 basin_shelf : source_color = vec4(0.27, 0.66, 0.67, 1.0);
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

// Smooth organic wave slope (no repeating Cartesian dot grid)
vec2 wave_slope(vec2 p, float t) {
	float w1 = p.x * 0.137 + p.y * 0.089 - t * 1.18;
	float w2 = p.x * -0.071 + p.y * 0.211 - t * 1.47;
	float w3 = p.x * 0.263 - p.y * 0.173 + t * 1.83;
	float w4 = p.x * -0.191 - p.y * 0.317 - t * 2.21;
	// Domain-warped organic chop
	vec2 warp = vec2(sin(w1) * 1.6 + cos(w2) * 1.1, cos(w1) * 1.3 - sin(w3) * 0.9);
	float n1 = vnoise((p + warp) * 0.085 + vec2(t * 0.12, -t * 0.09));
	float n2 = vnoise((p - warp * 0.6) * 0.195 + vec2(-t * 0.18, t * 0.14));
	vec2 s = vec2(
		cos(w1) * 0.14 + cos(w2) * -0.07 + cos(w3) * 0.08 + (n1 - 0.5) * 0.28,
		cos(w1) * 0.09 + cos(w2) * 0.16 + cos(w4) * -0.09 + (n2 - 0.5) * 0.28
	);
	return s;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float age = TIME;
	float cam_dist = distance(CAMERA_POSITION_WORLD, world);
	float basin = smoothstep(1070.0, 1690.0, -p.y);
	float horizon = smoothstep(95.0, mix(680.0, 2480.0, basin), cam_dist);

	// Flowing anisotropic wave bands & gentle organic ripples
	vec2 slope = wave_slope(p, age);
	float detail_fade = 1.0 - smoothstep(110.0, 720.0, cam_dist);
	vec3 n = normalize(vec3(-slope.x * (0.28 + 0.42 * detail_fade), 1.0, -slope.y * (0.28 + 0.42 * detail_fade)));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = pow(1.0 - max(dot(n, view_dir), 0.0), 3.4);

	// Painterly ribbon streaks (elongated along wave crests, never polka dots)
	float ribbon_noise = vnoise(vec2(p.x * 0.042 + slope.x * 0.9 + age * 0.07, p.y * 0.145 + slope.y * 0.9 - age * 0.11));
	float fine_ripple = vnoise(vec2(p.x * 0.12 - age * 0.13, p.y * 0.34 + age * 0.17));
	float crest = smoothstep(0.62, 0.84, ribbon_noise * 0.68 + fine_ripple * 0.32 + slope.y * 0.22);

	// Base coastal & lagoon depth palette
	float drift = (vnoise(p * 0.008) - 0.5) * 0.26;
	float estuary = 1.0 - smoothstep(16.0, 140.0, abs(p.x - 12.0));
	vec3 water = mix(deep_water.rgb, shallows.rgb, clamp(estuary * 0.76 + drift, 0.0, 1.0));
	float basin_shallows = smoothstep(352.0, 485.0, abs(p.x + 12.0) + 14.0 * sin(p.y * 0.018));
	water = mix(water, mix(basin_blue.rgb, basin_shelf.rgb, basin_shallows), basin);

	// Subtle sunlit wave face variation (Adriatic turquoise band shading)
	float band_shade = smoothstep(-0.18, 0.22, slope.y * 0.7 + slope.x * 0.3);
	water *= mix(0.92, 1.07, band_shade * (0.35 + 0.65 * detail_fade));

	// Kettle reef shelf & broken ring foam
	vec2 reef_local = (p - reef_center) / reef_radii;
	float reef_angle = atan(reef_local.y, reef_local.x);
	float reef_shape = length(reef_local) + 0.042 * sin(reef_angle * 7.0) + 0.025 * cos(reef_angle * 13.0);
	float angle_to_mouth = abs(atan(sin(reef_angle - reef_mouth), cos(reef_angle - reef_mouth)));
	float broken_ring = smoothstep(reef_half_gap - 0.10, reef_half_gap + 0.16, angle_to_mouth);
	float shelf = (1.0 - smoothstep(0.17, 0.37, abs(reef_shape - 1.0))) * broken_ring;
	float reef_crest = (1.0 - smoothstep(0.02, 0.11, abs(reef_shape - 1.015))) * broken_ring;
	water = mix(water, shallows.rgb * vec3(1.10, 1.06, 0.92), shelf * 0.78);
	water = mix(water, pearl.rgb, reef_crest * (0.24 + 0.22 * crest));

	// Crisp stepped painterly crest highlights
	water = mix(water, pearl.rgb, crest * (0.14 * detail_fade + 0.04));

	// Sun / moonlight reflection shimmer path across waves
	vec3 sun_dir = normalize(vec3(-0.42, mix(0.12, 0.34, daylight), -0.90));
	vec3 half_vec = normalize(sun_dir + view_dir);
	float spec = pow(max(dot(n, half_vec), 0.0), mix(26.0, 42.0, daylight));
	float painterly_glint = smoothstep(0.12, 0.64, spec + crest * 0.16 * spec * 3.5);
	vec3 glint_tint = mix(vec3(0.55, 0.76, 0.90), vec3(1.0, 0.91, 0.72), smoothstep(0.10, 0.62, daylight));
	water = mix(water, glint_tint, clamp(painterly_glint * mix(0.22, 0.38, daylight) * (1.0 - sea_mist * 0.55), 0.0, 0.42));

	// Sky reflection tint on grazing angles
	vec3 sky_refl = mix(vec3(0.14, 0.24, 0.35), vec3(0.75, 0.87, 0.86), daylight);
	water = mix(water, sky_refl, fresnel * 0.28 * (1.0 - sea_mist * 0.3));

	// Dock & aircraft soft water shadows
	vec2 for_dock = abs((p - vec2(-11.4, 9.3)) * vec2(0.16, 0.10));
	float dock_shade = 1.0 - smoothstep(0.65, 1.4, max(for_dock.x, for_dock.y));
	vec2 for_plane = (p - aircraft_xz - vec2(-0.5, 0.7)) * vec2(0.19, 0.42);
	float plane_shade = exp(-dot(for_plane, for_plane));
	water *= 1.0 - (dock_shade * 0.27 + plane_shade * shadow_weight);

	// Warm lantern shimmer on water near Jack's, Wren's and Kiln quays
	float lamp_jack = exp(-pow((p.x + 13.0) * 0.24, 2.0) - pow((p.y - 8.0) * 0.13, 2.0));
	float lamp_wren = exp(-pow((p.x - 106.0) * 0.045, 2.0) - pow((p.y + 343.0) * 0.045, 2.0));
	float lamp_kiln = exp(-pow((p.x - 1152.0) * 0.032, 2.0) - pow((p.y + 275.0) * 0.032, 2.0));
	float lamp_glow = clamp(lamp_jack + lamp_wren * 0.45 + lamp_kiln * 0.45, 0.0, 1.0);
	float night_boost = mix(0.75, 0.28, daylight);
	water = mix(water, lamplight.rgb, lamp_glow * night_boost * (0.28 + 0.42 * crest));

	// Day/night atmosphere & horizon haze
	water *= mix(vec3(0.28, 0.42, 0.58), vec3(1.0), smoothstep(0.0, 0.65, daylight));
	vec3 haze = mix(vec3(0.11, 0.18, 0.26), distance_haze.rgb, daylight);
	ALBEDO = mix(water, haze, clamp(horizon * mix(0.66, 0.50, basin) + sea_mist * mix(0.28, 0.13, basin), 0.0, 0.92));
}
