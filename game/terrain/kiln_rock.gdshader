shader_type spatial;
render_mode diffuse_burley;

// Kiln Bay Earth-and-Basalt Mesa Cliffs:
// Stratified warm volcanic earth, dark surf-washed basalt ledges, sunlit Ghibli
// sage-meadow grass on flat plateau tops & mid-cliff terraces, and Poly Haven CC0
// 1K `seaside_rock` normal + roughness detail on sheer rock faces.

uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float primary_scale = 0.024;
uniform float detail_scale = 0.086;
uniform float normal_strength = 2.65;
uniform float grass_amount = 1.0;
uniform vec3 masonry_tint = vec3(0.32, 0.33, 0.30);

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
	float detail_fade = 1.0 - smoothstep(480.0, 1300.0, cam_dist);

	// Seamless triplanar normal + contrast-normalized roughness from Poly Haven seaside_rock
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-4);
	vec3 n_macro = sample_triplanar_normal(p, wn, w, primary_scale, normal_strength);
	vec3 n_micro = sample_triplanar_normal(p, wn, w, detail_scale, normal_strength * 0.62);
	vec3 n_world = normalize(mix(n_macro, n_micro, 0.38));

	// Flat plateau tops & gentle grassy terraces keep calmer micro-normals than sheer cliffs
	float flatness = smoothstep(0.56, 0.86, wn.y) * grass_amount;
	float rock_mask = 1.0 - flatness;
	vec3 final_wn = normalize(mix(wn, n_world, mix(0.26, 1.0, rock_mask)));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, n_view, detail_fade));

	float r_raw = mix(sample_triplanar_rough(p, w, primary_scale), sample_triplanar_rough(p, w, detail_scale), 0.35);
	float r_norm = clamp((r_raw - 0.785) / 0.065, 0.0, 1.0);

	// Stratified volcanic earth & basalt rock layers (horizontal warped bedding, NO vertical stripes)
	float warp = sin(p.x * 0.015 + p.z * 0.012) * 8.0 + cos(p.x * 0.036 - p.z * 0.027) * 3.2;
	float y_strata = p.y + warp;
	float band_a = 0.5 + 0.5 * sin(y_strata * 0.15);
	float band_b = 0.5 + 0.5 * cos(y_strata * 0.36 + sin(p.x * 0.024) * 1.9);

	vec3 wet_basalt = vec3(0.062, 0.105, 0.125);
	vec3 slate_rock = vec3(0.130, 0.180, 0.195);
	vec3 warm_tuff = vec3(0.310, 0.245, 0.175);
	vec3 cliff_earth = vec3(0.385, 0.285, 0.190);
	vec3 meadow_deep = vec3(0.220, 0.335, 0.210);
	vec3 meadow_sun = vec3(0.425, 0.495, 0.285);

	// Build rich earth-and-stone cliff gradient (or dressed volcanic ashlar masonry when grass_amount == 0)
	vec3 rock_col = mix(slate_rock, warm_tuff, clamp(band_a * 0.62 + band_b * 0.32, 0.0, 1.0));
	float earth_shoulder = smoothstep(0.24, 0.60, wn.y) * smoothstep(14.0, 38.0, p.y) * grass_amount;
	rock_col = mix(rock_col, cliff_earth, earth_shoulder * 0.68);
	// When rendered on viaduct piers / retaining walls (grass_amount == 0), lean into dressed coastal stone
	rock_col = mix(masonry_tint * mix(0.84, 1.12, band_b), rock_col, clamp(grass_amount, 0.0, 1.0));
	// Dark wet surf band at sea level
	float surf_wet = 1.0 - smoothstep(-1.0, 14.5, p.y);
	rock_col = mix(rock_col, wet_basalt, surf_wet * 0.78);

	// Sculpted sky-catch & deep crevice relief from scanned normal map on cliff faces
	float up_catch = clamp((n_world.y - wn.y) * 1.15, -0.34, 0.36);
	float crevice = clamp(1.0 - dot(n_world, wn), 0.0, 1.0);
	rock_col *= 1.0 + up_catch * 0.42 * detail_fade;
	rock_col *= 1.0 - crevice * 0.48 * detail_fade;

	// Lush Ghibli sage-and-gold meadow covering flat mesa plateaus & stepped cliff terraces
	float grass_patch = 0.5 + 0.5 * sin(p.x * 0.032 + cos(p.z * 0.026) * 1.8);
	vec3 grass_col = mix(meadow_deep, meadow_sun, clamp(grass_patch * 0.68 + (1.0 - r_norm) * 0.22, 0.0, 1.0));
	vec3 color = mix(rock_col, grass_col, flatness * smoothstep(6.0, 18.0, p.y));

	float rough_rock = mix(mix(0.54, 0.97, r_norm), mix(0.28, 0.74, r_norm), surf_wet);
	ROUGHNESS = mix(0.95, mix(rough_rock, 0.94, flatness), detail_fade);
	SPECULAR = mix(0.36, 0.58, (1.0 - r_norm) * rock_mask * detail_fade);
	ALBEDO = color;
}
