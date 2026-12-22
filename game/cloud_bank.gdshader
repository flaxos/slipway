shader_type spatial;
render_mode unshaded, cull_back;

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42, 0.26, -0.87);
uniform vec4 lit_tint : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.45, 0.60, 0.74, 1.0);
uniform vec4 haze_tint : source_color = vec4(0.56, 0.80, 0.88, 1.0);

varying vec3 world_normal;
varying vec3 world_pos;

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
	float lit_band = smoothstep(0.32, 0.72, ndl * 0.64 + up * 0.36);
	float rim = pow(1.0 - max(dot(n, v), 0.0), 2.4) * smoothstep(0.20, 0.92, dot(-v, -l) * 0.5 + 0.5);

	vec3 dusk_shadow = vec3(0.42, 0.43, 0.56);
	vec3 dusk_lit = vec3(0.99, 0.76, 0.54);
	vec3 night_shadow = vec3(0.09, 0.15, 0.25);
	vec3 night_lit = vec3(0.20, 0.29, 0.43);

	float warm_arc = smoothstep(0.06, 0.44, daylight) * (1.0 - smoothstep(0.56, 0.94, daylight));
	vec3 shadow_col = mix(night_shadow, mix(shadow_tint.rgb, dusk_shadow, warm_arc), smoothstep(0.04, 0.55, daylight));
	vec3 lit_col = mix(night_lit, mix(lit_tint.rgb, dusk_lit, warm_arc), smoothstep(0.04, 0.55, daylight));
	vec3 rim_col = mix(vec3(0.42, 0.58, 0.74), vec3(1.0, 0.94, 0.78), smoothstep(0.08, 0.60, daylight));

	vec3 col = mix(shadow_col, lit_col, lit_band);
	col = mix(col, rim_col, clamp(rim * 0.46, 0.0, 0.46));
	vec3 haze = mix(vec3(0.10, 0.17, 0.26), haze_tint.rgb, smoothstep(0.04, 0.65, daylight));
	float dist_fade = smoothstep(1400.0, 10500.0, distance(CAMERA_POSITION_WORLD, world_pos));
	ALBEDO = mix(col, haze, clamp(dist_fade * 0.42 + sea_mist * 0.24, 0.0, 0.72));
}
