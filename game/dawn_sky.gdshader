shader_type sky;

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec4 upper : source_color = vec4(0.11, 0.48, 0.84, 1.0);
uniform vec4 lower : source_color = vec4(0.66, 0.89, 1.0, 1.0);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.94, 0.77, 1.0);
uniform vec4 haze_tint : source_color = vec4(0.56, 0.80, 0.88, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 to_sun = normalize(vec3(-0.42, mix(0.08, 0.34, daylight), -0.88));
	float sun_dot = max(dot(dir, to_sun), 0.0);
	float corona = pow(sun_dot, 6.0);
	float tight_glow = pow(sun_dot, 42.0);
	float sun_disk = smoothstep(0.9980, 0.9990, dot(dir, to_sun));

	// Vivid sunlit daylight gradient with crisp horizon brilliance & warm dusk arc
	float elev = smoothstep(-0.04, 0.54, dir.y);
	float warm_arc = smoothstep(0.06, 0.44, daylight) * (1.0 - smoothstep(0.56, 0.96, daylight));
	vec3 day_low = mix(lower.rgb, vec3(0.98, 0.72, 0.46), warm_arc * 0.65);
	vec3 day_high = mix(upper.rgb, vec3(0.24, 0.36, 0.62), warm_arc * 0.42);
	vec3 air = mix(day_low, day_high, pow(elev, 0.78));

	// Subtle high-altitude painterly cirrus streaks across the blue dome
	if (dir.y > 0.04) {
		vec2 uv = dir.xz / (dir.y + 0.24) * 1.15;
		float wisp = noise2(uv * 2.2 + vec2(0.4, -0.3)) * 0.65 + noise2(uv * 5.1 - vec2(1.1, 0.7)) * 0.35;
		float cirrus = smoothstep(0.58, 0.84, wisp) * smoothstep(0.04, 0.28, dir.y) * (1.0 - smoothstep(0.55, 0.92, dir.y));
		vec3 wisp_col = mix(vec3(0.98, 0.96, 0.92), sun_tint.rgb, 0.35 + warm_arc * 0.45);
		air = mix(air, wisp_col, cirrus * 0.24);
	}

	// Warm sun shaft bloom & disk
	air = mix(air, sun_tint.rgb, clamp(corona * 0.26 + tight_glow * 0.36 + sun_disk * 0.82, 0.0, 0.96));

	// Rich starlit deep sapphire night sky
	vec3 night_air = mix(vec3(0.09, 0.16, 0.26), vec3(0.018, 0.042, 0.095), smoothstep(-0.01, 0.62, dir.y));
	if (dir.y > 0.08 && daylight < 0.26) {
		vec2 star_cell = floor((dir.xz / (dir.y + 0.35)) * 95.0);
		float star = step(0.994, hash21(star_cell)) * (1.0 - smoothstep(0.04, 0.26, daylight)) * smoothstep(0.08, 0.30, dir.y);
		night_air += vec3(0.88, 0.92, 1.0) * star * 0.65;
	}

	float dawn = smoothstep(0.03, 0.68, daylight);
	vec3 col = mix(night_air, air, dawn);

	// Soft horizon mist veil blending smoothly into the expanded 12 km ocean
	float horizon_band = 1.0 - smoothstep(-0.02, 0.14, abs(dir.y));
	vec3 mist_col = mix(vec3(0.12, 0.18, 0.26), haze_tint.rgb, dawn);
	col = mix(col, mist_col, clamp(horizon_band * 0.26 + sea_mist * 0.34, 0.0, 0.68));
	COLOR = col;
}
