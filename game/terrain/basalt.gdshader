shader_type spatial;
render_mode diffuse_toon, specular_toon;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = world_point;
	float warp = sin(p.x * 0.23 + p.z * 0.31) * 0.56
		+ sin(p.x * 0.73 - p.z * 0.52) * 0.18;
	float bedding = p.y * 0.43 + p.x * 0.046 - p.z * 0.057 + warp;
	float distance_fade = 1.0 - smoothstep(40.0, 230.0, distance(CAMERA_POSITION_WORLD, p));
	float shelf = smoothstep(0.64, 0.9, fract(bedding));
	float joint = pow(clamp(0.5 + 0.5 * sin(p.x * 0.67 + p.z * 0.79 + warp), 0.0, 1.0), 9.0);
	float vertical = 1.0 - smoothstep(0.20, 0.74, abs(world_normal.y));
	float dry = 0.95 + 0.11 * sin(p.x * 0.70 - p.z * 0.52 + p.y * 0.20);
	float weathering = dry - shelf * 0.23 * vertical - joint * 0.16 * vertical;
	float tide_stain = smoothstep(0.05, 2.15, p.y);
	ALBEDO = COLOR.rgb * mix(0.88, weathering, 0.45 + 0.55 * distance_fade) * mix(0.56, 1.0, tide_stain);
	ROUGHNESS = 0.94;
}
