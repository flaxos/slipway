shader_type spatial;
render_mode unshaded, cull_back;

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

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 l = normalize(sun_dir);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float ndl = dot(n, l) * 0.5 + 0.5;
	float up = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float lit_band = smoothstep(0.28, 0.74, ndl * 0.68 + up * 0.32);
	float under_glow = smoothstep(0.18, 0.65, (1.0 - up) * 0.55 + ndl * 0.45);
	float rim = pow(1.0 - max(dot(n, v), 0.0), 2.2) * smoothstep(0.16, 0.92, dot(-v, -l) * 0.5 + 0.5);

	float warm_arc = clamp(max(golden, smoothstep(0.06, 0.44, daylight) * (1.0 - smoothstep(0.56, 0.94, daylight))), 0.0, 1.0);
	float twi_arc = clamp(max(twilight, warm_arc * 0.65), 0.0, 1.0);

	// Rich apricot-peach cloud bellies & dusty plum-lavender backs matching the concept video!
	vec3 dusk_shadow = _lin(mix(vec3(0.44, 0.39, 0.56), vec3(0.32, 0.27, 0.45), twi_arc * 0.7));
	vec3 dusk_lit = _lin(vec3(1.00, 0.71, 0.46));
	vec3 dusk_belly = _lin(vec3(0.95, 0.58, 0.44));
	vec3 night_shadow = _lin(vec3(0.09, 0.13, 0.24));
	vec3 night_lit = _lin(vec3(0.19, 0.26, 0.42));

	float day_gate = smoothstep(0.03, 0.52, daylight);
	vec3 shadow_col = mix(night_shadow, mix(shadow_tint.rgb, dusk_shadow, warm_arc * 0.92), day_gate);
	vec3 lit_col = mix(night_lit, mix(lit_tint.rgb, dusk_lit, warm_arc * 0.90), day_gate);
	vec3 rim_col = _lin(mix(vec3(0.42, 0.56, 0.76), mix(vec3(1.0, 0.95, 0.82), vec3(1.0, 0.78, 0.48), warm_arc), smoothstep(0.06, 0.56, daylight)));

	vec3 col = mix(shadow_col, lit_col, lit_band);
	col = mix(col, dusk_belly, under_glow * warm_arc * day_gate * 0.34);
	col = mix(col, rim_col, clamp(rim * (0.44 + warm_arc * 0.18), 0.0, 0.62));

	vec3 dusk_haze = mix(haze_tint.rgb, _lin(vec3(0.76, 0.56, 0.58)), warm_arc * 0.68);
	vec3 haze = mix(_lin(vec3(0.10, 0.15, 0.26)), dusk_haze, smoothstep(0.04, 0.62, daylight));
	float dist_fade = smoothstep(1400.0, 10500.0, distance(CAMERA_POSITION_WORLD, world_pos));
	vec3 out_col = mix(col, haze, clamp(dist_fade * 0.42 + sea_mist * 0.24, 0.0, 0.72));
	ALBEDO = out_col;
}
