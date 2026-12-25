shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always;

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;
uniform float twilight : hint_range(0.0, 1.0) = 0.0;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.48, 0.18, -0.86);
uniform vec4 lit_tint : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.45, 0.60, 0.74, 1.0);
uniform vec4 haze_tint : source_color = vec4(0.56, 0.80, 0.88, 1.0);

varying vec3 world_normal;
varying vec3 world_pos;
varying float lobe_relief;

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash31(vec3 p) {
	p = fract(p * vec3(127.1, 311.7, 74.7));
	p += dot(p, p.yzx + 34.5);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void vertex() {
	vec3 wp0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn0 = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Softly sculpt spherical volume puffs into cauliflower Ghibli cumulus turrets (flatter convective bases!)
	float drift_t = TIME * 0.08;
	float b1 = vnoise3(wp0 * 0.042 + vec3(drift_t, 0.0, -drift_t * 0.6));
	float b2 = vnoise3(wp0 * 0.095 - vec3(0.0, drift_t * 0.5, drift_t));
	float billow = (b1 - 0.45) * 0.34 + (b2 - 0.5) * 0.14;
	float flat_base = smoothstep(-0.35, 0.35, NORMAL.y);
	VERTEX += NORMAL * (billow * mix(0.24, 0.72, flat_base));
	world_normal = normalize(wn0 + vec3(b2 - 0.5, (b1 - 0.45) * 0.6, b1 - 0.5) * 0.48);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lobe_relief = billow;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 l = normalize(sun_dir);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float puff_detail = vnoise3(world_pos * 0.055) - 0.5;
	float ndl = dot(n, l) * 0.5 + 0.5 + lobe_relief * 0.28 + puff_detail * 0.18;
	float up = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float shade_val = ndl * 0.66 + up * 0.34;
	float mid_band = smoothstep(0.18, 0.44, shade_val);
	float lit_band = smoothstep(0.54, 0.76, shade_val);
	float under_glow = smoothstep(0.16, 0.68, (1.0 - up) * 0.62 + ndl * 0.38);
	float back_scatter = pow(clamp(dot(-v, l) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	float rim = pow(1.0 - max(dot(n, v), 0.0), 2.0) * smoothstep(0.15, 0.90, back_scatter * 0.75 + ndl * 0.25);

	float warm_arc = clamp(max(golden, smoothstep(0.06, 0.44, daylight) * (1.0 - smoothstep(0.56, 0.94, daylight))), 0.0, 1.0);
	float twi_arc = clamp(max(twilight, warm_arc * 0.68), 0.0, 1.0);

	// Rich apricot-peach cloud bellies & dusty plum-lavender backs matching the concept video!
	vec3 dusk_shadow = _lin(mix(vec3(0.46, 0.38, 0.58), vec3(0.32, 0.24, 0.46), twi_arc * 0.75));
	vec3 dusk_lit = _lin(vec3(1.00, 0.71, 0.42));
	vec3 dusk_belly = _lin(vec3(0.96, 0.54, 0.40));
	vec3 night_shadow = _lin(vec3(0.09, 0.13, 0.24));
	vec3 night_lit = _lin(vec3(0.19, 0.26, 0.42));

	float day_gate = smoothstep(0.03, 0.52, daylight);
	vec3 shadow_col = mix(night_shadow, mix(shadow_tint.rgb, dusk_shadow, warm_arc * 0.92), day_gate);
	vec3 lit_col = mix(night_lit, mix(lit_tint.rgb, dusk_lit, warm_arc * 0.92), day_gate);
	vec3 mid_col = mix(shadow_col, lit_col, 0.56);
	vec3 rim_col = _lin(mix(vec3(0.48, 0.62, 0.80), mix(vec3(1.0, 0.96, 0.86), vec3(1.0, 0.78, 0.46), warm_arc), smoothstep(0.06, 0.56, daylight)));

	vec3 col = mix(shadow_col, mid_col, mid_band);
	col = mix(col, lit_col, lit_band);
	col = mix(col, dusk_belly, under_glow * warm_arc * day_gate * 0.36);
	col = mix(col, rim_col, clamp(rim * (0.48 + warm_arc * 0.24), 0.0, 0.72));

	vec3 dusk_haze = mix(haze_tint.rgb, _lin(vec3(0.76, 0.56, 0.58)), warm_arc * 0.68);
	vec3 haze = mix(_lin(vec3(0.10, 0.15, 0.26)), dusk_haze, smoothstep(0.04, 0.62, daylight));
	float dist_fade = smoothstep(1400.0, 10500.0, distance(CAMERA_POSITION_WORLD, world_pos));
	vec3 out_col = mix(col, haze, clamp(dist_fade * 0.42 + sea_mist * 0.24, 0.0, 0.72));
	ALBEDO = out_col;
	ALPHA = 1.0;
}
