shader_type sky;

uniform float linear_space = 0.0;
uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;
uniform float twilight : hint_range(0.0, 1.0) = 0.0;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.62, 0.24, -0.76);
uniform vec4 upper : source_color = vec4(0.11, 0.48, 0.84, 1.0);
uniform vec4 lower : source_color = vec4(0.66, 0.89, 1.0, 1.0);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.94, 0.77, 1.0);
uniform vec4 haze_tint : source_color = vec4(0.56, 0.80, 0.88, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(127.1, 311.7, 74.7));
	p += dot(p, p.yzx + 34.5);
	return fract((p.x + p.y) * p.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	float a = fract((p3.x + p3.y) * p3.z) * 6.2831853;
	return vec2(cos(a), sin(a));
}

// Quintic Perlin gradient noise (C2 continuous, rotated octaves eliminate axial sky diamonds!)
float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hash22(i), f);
	float b = dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return clamp(mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.72 + 0.5, 0.0, 1.0);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float gold_mix = clamp(max(golden, smoothstep(0.06, 0.44, daylight) * (1.0 - smoothstep(0.56, 0.92, daylight)) * 0.85), 0.0, 1.0);
	float twi_mix = clamp(max(twilight, gold_mix * (1.0 - smoothstep(0.35, 0.82, daylight))), 0.0, 1.0);

	// Synced western sun direction (rotates smoothly into the amber-to-violet sunset corridor)
	vec3 to_sun = normalize(sun_dir);
	float sun_dot = max(dot(dir, to_sun), 0.0);
	float wide_scatter = pow(sun_dot, 3.0);
	float corona = pow(sun_dot, 8.5);
	float tight_glow = pow(sun_dot, 52.0);
	float sun_disk = smoothstep(0.9980, 0.9992, dot(dir, to_sun));

	// Multi-band painterly sky dome: fiery amber-gold horizon -> dusty rose-coral mid-sky -> luminous twilight violet zenith
	float elev = clamp(smoothstep(-0.03, 0.64, dir.y), 0.0, 1.0);
	float mid_band = smoothstep(0.03, 0.22, elev) * (1.0 - smoothstep(0.26, 0.62, elev));

	vec3 dusk_horizon = mix(vec3(1.00, 0.64, 0.28), vec3(0.95, 0.45, 0.34), twi_mix * 0.60);
	vec3 dusk_mid = mix(vec3(0.84, 0.46, 0.49), vec3(0.49, 0.31, 0.56), twi_mix * 0.74);
	vec3 dusk_zenith = mix(vec3(0.22, 0.20, 0.48), vec3(0.11, 0.10, 0.28), twi_mix * 0.82);

	vec3 day_low = mix(lower.rgb, dusk_horizon, gold_mix * 0.90);
	vec3 day_high = mix(upper.rgb, dusk_zenith, clamp(gold_mix * 0.76 + twi_mix * 0.52, 0.0, 0.97));
	vec3 air = mix(day_low, day_high, pow(elev, 0.68));
	air = mix(air, dusk_mid, mid_band * clamp(gold_mix * 0.62 + twi_mix * 0.22, 0.0, 0.78));

	float horiz_mask = 1.0 - smoothstep(0.0, 0.40, max(dir.y, 0.0));
	air += vec3(1.0, 0.60, 0.22) * wide_scatter * horiz_mask * (0.14 + gold_mix * 0.44);

	if (dir.y > 0.025) {
		vec2 uv = dir.xz / (dir.y + 0.22) * 1.12;
		vec2 uv_r = vec2(uv.x * 0.80 - uv.y * 0.60, uv.x * 0.60 + uv.y * 0.80);
		vec2 uv_r2 = vec2(uv.x * 0.48 + uv.y * 0.88, -uv.x * 0.88 + uv.y * 0.48);
		float w1 = gnoise(uv_r * 2.05 + vec2(0.4, -0.3));
		float w2 = gnoise(uv_r2 * 4.55 - vec2(1.1, 0.7));
		float w3 = gnoise(uv * 9.2 + vec2(2.3, 1.4));
		float wisp = w1 * 0.54 + w2 * 0.31 + w3 * 0.15;
		float cirrus = smoothstep(0.50, 0.84, wisp) * smoothstep(0.025, 0.22, dir.y) * (1.0 - smoothstep(0.52, 0.90, dir.y));
		vec3 wisp_lit = mix(vec3(0.99, 0.96, 0.92), vec3(1.0, 0.69, 0.44), gold_mix * 0.85);
		vec3 wisp_shade = mix(vec3(0.76, 0.84, 0.92), vec3(0.44, 0.34, 0.52), clamp(gold_mix * 0.75 + twi_mix * 0.5, 0.0, 1.0));
		vec3 wisp_col = mix(wisp_shade, wisp_lit, smoothstep(0.42, 0.82, w1 + sun_dot * 0.35));
		air = mix(air, wisp_col, cirrus * (0.26 + gold_mix * 0.28));
	}

	vec3 active_sun = mix(sun_tint.rgb, vec3(1.0, 0.80, 0.46), gold_mix * 0.80);
	air = mix(air, active_sun, clamp(corona * (0.26 + gold_mix * 0.20) + tight_glow * 0.44 + sun_disk * 0.90, 0.0, 0.98));

	// Crisp 1-pixel spherical pinpoint stars (zero grid distortion at any camera elevation!)
	vec3 night_air = mix(vec3(0.10, 0.14, 0.26), vec3(0.022, 0.036, 0.092), smoothstep(-0.01, 0.62, dir.y));
	float star_vis = clamp((1.0 - smoothstep(0.04, 0.28, daylight)) + twi_mix * 0.58 * smoothstep(0.18, 0.58, dir.y), 0.0, 1.0);
	if (dir.y > 0.08 && star_vis > 0.02) {
		vec3 s_grid = dir * 240.0;
		vec3 s_cell = floor(s_grid);
		vec3 s_jitter = vec3(hash31(s_cell + 1.3), hash31(s_cell + 7.1), hash31(s_cell + 13.7)) * 0.5 - 0.25;
		float s_dist = length(fract(s_grid) - 0.5 - s_jitter);
		float s_pin = smoothstep(0.13, 0.02, s_dist) * step(0.986, hash31(s_cell));
		float s_fade = star_vis * smoothstep(0.08, 0.28, dir.y);
		night_air += vec3(0.92, 0.94, 1.0) * s_pin * s_fade * 0.95;
		air += vec3(0.96, 0.94, 1.0) * s_pin * s_fade * 0.62;
	}

	float dawn = smoothstep(0.02, 0.62, daylight);
	vec3 col = mix(night_air, air, dawn);

	float horizon_band = 1.0 - smoothstep(-0.02, 0.14, abs(dir.y));
	vec3 dusk_haze = mix(haze_tint.rgb, mix(vec3(0.95, 0.66, 0.44), vec3(0.58, 0.47, 0.62), 1.0 - sun_dot * 0.65), gold_mix * 0.78);
	vec3 mist_col = mix(vec3(0.12, 0.16, 0.27), dusk_haze, dawn);
	col = mix(col, mist_col, clamp(horizon_band * 0.28 + sea_mist * 0.34, 0.0, 0.68));
	if (linear_space > 0.5) {
		col = pow(max(col, vec3(0.0)), vec3(2.2));
	}
	COLOR = col;
}
