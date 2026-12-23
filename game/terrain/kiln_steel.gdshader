shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Kiln Bay gantry crane weathered steel: retains our locked stylised IRON / BRICK
// colours while applying Poly Haven's CC0 1K `rusty_metal_sheet` normal + roughness
// maps via seamless world-space triplanar projection (zero extra geometry).

uniform sampler2D steel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.235, 0.294, 0.290, 1.0);
uniform vec4 patina_tint : source_color = vec4(0.34, 0.23, 0.18, 1.0);
uniform float uv_scale = 0.42;
uniform float normal_strength = 6.5;
uniform float base_metallic = 0.42;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = world_point;
	vec3 wn = normalize(world_normal);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-4);
	float cam_dist = distance(CAMERA_POSITION_WORLD, p);
	float detail_fade = 1.0 - smoothstep(140.0, 380.0, cam_dist);

	// Triplanar normal sample (amplified cleanly for thin-sheet rust pitting)
	vec3 tx = texture(steel_normal, p.zy * uv_scale).xyz * 2.0 - 1.0;
	vec3 ty = texture(steel_normal, p.xz * uv_scale).xyz * 2.0 - 1.0;
	vec3 tz = texture(steel_normal, p.xy * uv_scale).xyz * 2.0 - 1.0;
	tx.xy *= normal_strength;
	ty.xy *= normal_strength;
	tz.xy *= normal_strength;
	vec3 nx = vec3(wn.x, wn.y + tx.y, wn.z + tx.x * sign(wn.x));
	vec3 ny = vec3(wn.x + ty.x, wn.y, wn.z + ty.y * sign(wn.y));
	vec3 nz = vec3(wn.x + tz.x * sign(wn.z), wn.y + tz.y, wn.z);
	vec3 n_world = normalize(nx * w.x + ny * w.y + nz * w.z);
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, n_view, detail_fade));

	// Contrast-normalize rusty_metal_sheet_rough_1k.jpg (raw range ~0.68..0.92)
	float rx = texture(steel_roughness, p.zy * uv_scale).r;
	float ry = texture(steel_roughness, p.xz * uv_scale).r;
	float rz = texture(steel_roughness, p.xy * uv_scale).r;
	float r_raw = rx * w.x + ry * w.y + rz * w.z;
	float rust_mask = clamp((r_raw - 0.72) / 0.19, 0.0, 1.0);

	// Smooth oil-worn steel catches dusk sun & crane lantern; oxidized patches go dead matte
	ROUGHNESS = mix(0.28, 0.96, rust_mask);
	METALLIC = mix(base_metallic, 0.06, rust_mask);
	SPECULAR = mix(0.68, 0.28, rust_mask);

	// Keep exact stylised base_tint; let scanned normal + roughness carry the tactile weathered steel detail
	float plate_relief = clamp((n_world.y - wn.y) * 0.65, -0.16, 0.20);
	vec3 col = mix(base_tint.rgb * 1.04, patina_tint.rgb, rust_mask * 0.24 * detail_fade);
	col *= 1.0 + plate_relief * detail_fade;
	ALBEDO = col;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02, 0.13, ndl) * smoothstep(0.16, 0.46, att);
		vec3 shadow_col = ALBEDO * vec3(0.42, 0.52, 0.74) * 0.42;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO, lit) * LIGHT_COLOR * 0.34 * (0.72 + 0.28 * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.08, 0.30, ndl) * 0.34 * att;
	}
}
