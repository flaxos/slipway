shader_type spatial;
render_mode unshaded, cull_back;

uniform float daylight : hint_range(0.0, 1.0) = 0.66;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.42, 0.24, -0.87);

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
	float lit_band = smoothstep(0.36, 0.70, ndl * 0.68 + up * 0.32);
	float rim = pow(1.0 - max(dot(n, v), 0.0), 2.6) * smoothstep(0.25, 0.9, dot(-v, -l) * 0.5 + 0.5);

	vec3 day_shadow = vec3(0.71, 0.77, 0.78);
	vec3 day_lit = vec3(0.99, 0.92, 0.80);
	vec3 dusk_shadow = vec3(0.45, 0.48, 0.58);
	vec3 dusk_lit = vec3(0.98, 0.76, 0.58);
	vec3 night_shadow = vec3(0.10, 0.16, 0.25);
	vec3 night_lit = vec3(0.22, 0.30, 0.42);

	float warm_arc = smoothstep(0.05, 0.45, daylight) * (1.0 - smoothstep(0.55, 0.95, daylight));
	vec3 shadow_col = mix(night_shadow, mix(day_shadow, dusk_shadow, warm_arc), smoothstep(0.04, 0.55, daylight));
	vec3 lit_col = mix(night_lit, mix(day_lit, dusk_lit, warm_arc), smoothstep(0.04, 0.55, daylight));
	vec3 rim_col = mix(vec3(0.42, 0.56, 0.70), vec3(1.0, 0.90, 0.72), smoothstep(0.08, 0.60, daylight));

	vec3 col = mix(shadow_col, lit_col, lit_band);
	col = mix(col, rim_col, clamp(rim * 0.42, 0.0, 0.42));
	vec3 haze = mix(vec3(0.11, 0.18, 0.26), vec3(0.68, 0.76, 0.71), daylight);
	float dist_fade = smoothstep(420.0, 2600.0, distance(CAMERA_POSITION_WORLD, world_pos));
	ALBEDO = mix(col, haze, clamp(dist_fade * 0.32 + sea_mist * 0.28, 0.0, 0.65));
}
