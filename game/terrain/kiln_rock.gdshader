shader_type spatial;
render_mode diffuse_burley;

// Kiln Bay caldera cliffs: retains the locked stylised basalt/weathered/crown palette
// while adding tactile 1K normal + roughness surface detail from Poly Haven's CC0
// `seaside_rock` maps via seamless world-space triplanar projection (zero extra geometry).

uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float primary_scale = 0.026;
uniform float detail_scale = 0.088;
uniform float normal_strength = 2.65;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 sample_triplanar_normal(vec3 p, vec3 wn, vec3 w, float scale, float strength) {
	vec3 tx = texture(rock_normal, p.zy * scale).xyz * 2.0 - 1.0;
	vec3 ty = texture(rock_normal, p.xz * scale).xyz * 2.0 - 1.0;
	vec3 tz = texture(rock_normal, p.xy * scale).xyz * 2.0 - 1.0;
	tx.xy *= strength;
	ty.xy *= strength;
	tz.xy *= strength;
	vec3 nx = vec3(wn.x, wn.y + tx.y, wn.z + tx.x * sign(wn.x));
	vec3 ny = vec3(wn.x + ty.x, wn.y, wn.z + ty.y * sign(wn.y));
	vec3 nz = vec3(wn.x + tz.x * sign(wn.z), wn.y + tz.y, wn.z);
	return normalize(nx * w.x + ny * w.y + nz * w.z);
}

float sample_triplanar_rough(vec3 p, vec3 w, float scale) {
	float rx = texture(rock_roughness, p.zy * scale).r;
	float ry = texture(rock_roughness, p.xz * scale).r;
	float rz = texture(rock_roughness, p.xy * scale).r;
	return rx * w.x + ry * w.y + rz * w.z;
}

void fragment() {
	vec3 p = world_point;
	vec3 wn = normalize(world_normal);
	float cam_dist = distance(CAMERA_POSITION_WORLD, p);

	// Locked stylised Kiln Bay / Bellwater stone albedo palette
	float warp = sin(p.x * 0.027 + p.z * 0.022) * 1.0;
	float buttress = sin(p.x * 0.095 - p.z * 0.045 + warp + p.y * 0.006);
	float fracture = smoothstep(0.77, 0.97, sin(p.x * 0.29 + p.z * 0.22 + warp));
	float ledge = smoothstep(0.49, 0.82, sin(p.y * 0.19 + warp + p.x * 0.015 - p.z * 0.008));
	float distinct = 1.0 - smoothstep(520.0, 1290.0, cam_dist);
	float slope = smoothstep(0.27, 0.83, abs(wn.y));
	float shoulder = slope * smoothstep(76.0, 330.0, p.y + warp * 12.0);
	vec3 blue_stone = vec3(0.075, 0.133, 0.17);
	vec3 weathered = vec3(0.23, 0.24, 0.175);
	vec3 crown = vec3(0.31, 0.31, 0.19);
	vec3 color = mix(blue_stone, weathered, clamp(0.48 + buttress * 0.22 + ledge * 0.12, 0.0, 1.0));
	color = mix(color, crown, shoulder * 0.71);
	color *= 1.0 - fracture * (1.0 - slope) * distinct * 0.18;
	color *= mix(0.67, 1.0, smoothstep(-2.0, 17.0, p.y));

	// Two-scale seamless triplanar normal + roughness from Poly Haven seaside_rock (1K)
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-4);
	float detail_fade = 1.0 - smoothstep(420.0, 1150.0, cam_dist);
	vec3 n_macro = sample_triplanar_normal(p, wn, w, primary_scale, normal_strength);
	vec3 n_micro = sample_triplanar_normal(p, wn, w, detail_scale, normal_strength * 0.65);
	vec3 n_world = normalize(mix(n_macro, n_micro, 0.36));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, n_view, detail_fade));

	// Normalize seaside_rock_rough_1k.jpg around its actual scanned mean (~0.818)
	float r_macro = sample_triplanar_rough(p, w, primary_scale);
	float r_micro = sample_triplanar_rough(p, w, detail_scale);
	float r_raw = mix(r_macro, r_micro, 0.38);
	float r_norm = clamp((r_raw - 0.785) / 0.065, 0.0, 1.0);

	// Subtle damp-shelf sheen near the surf line; matte tactile volcanic stone above
	float wet_band = 1.0 - smoothstep(-1.0, 22.0, p.y);
	float rough_dry = mix(0.54, 0.97, r_norm);
	float rough_wet = mix(0.30, 0.80, r_norm);
	ROUGHNESS = mix(0.96, mix(rough_dry, rough_wet, wet_band), detail_fade);
	SPECULAR = mix(0.35, 0.62, (1.0 - r_norm) * detail_fade);

	// Directional sky-hemisphere & crevice relief driven purely by the scanned normal map
	// so facets read crisply even in soft dusk shadow without leaving our locked palette.
	float up_catch = clamp((n_world.y - wn.y) * 1.15, -0.32, 0.36);
	float crevice = clamp(1.0 - dot(n_world, wn), 0.0, 1.0);
	vec3 dusk_ledge_tint = mix(blue_stone * 0.85, crown * 1.08, smoothstep(-0.30, 0.32, up_catch));
	vec3 sculpted = mix(color, dusk_ledge_tint, abs(up_catch) * 0.68 * detail_fade);
	sculpted *= 1.0 - crevice * 0.42 * detail_fade;
	ALBEDO = sculpted;
}
