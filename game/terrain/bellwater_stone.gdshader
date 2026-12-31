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
	float warp = sin(p.x * 0.027 + p.z * 0.022) * 1.0;
	float buttress = sin(p.x * 0.095 - p.z * 0.045 + warp + p.y * 0.006);
	float fracture = smoothstep(0.77, 0.97, sin(p.x * 0.29 + p.z * 0.22 + warp));
	float ledge = smoothstep(0.49, 0.82, sin(p.y * 0.19 + warp + p.x * 0.015 - p.z * 0.008));
	float distinct = 1.0 - smoothstep(520.0, 1290.0, distance(CAMERA_POSITION_WORLD, p));
	float slope = smoothstep(0.27, 0.83, abs(world_normal.y));
	float shoulder = slope * smoothstep(76.0, 330.0, p.y + warp * 12.0);
	vec3 blue_stone = vec3(0.075, 0.133, 0.17);
	vec3 weathered = vec3(0.23, 0.24, 0.175);
	vec3 crown = vec3(0.31, 0.31, 0.19);
	vec3 color = mix(blue_stone, weathered, clamp(0.48 + buttress * 0.22 + ledge * 0.12, 0.0, 1.0));
	color = mix(color, crown, shoulder * 0.71);
	color *= 1.0 - fracture * (1.0 - slope) * distinct * 0.18;
	color *= mix(0.67, 1.0, smoothstep(-2.0, 17.0, p.y));
	ALBEDO = color;
	ROUGHNESS = 0.98;
}
