shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Tactile Weathered Riveted Metal, Hammered Copper & Painted Steel Shader (Phase V1):
// Tuned specifically for Godot 4 `gl_compatibility` (where cubemap reflections are absent):
// adds an analytic Golden-Horizon / Lavender-Sky / Turquoise-Sea environment reflection sheen
// so riveted silver aluminum (LZ-4 Argent Spire) and hammered copper (Drydock Boiler) gleam richly!

uniform sampler2D metal_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.70, 0.73, 0.77, 1.0);
uniform vec4 patina_tint : source_color = vec4(0.38, 0.31, 0.27, 1.0);
uniform float uv_scale = 0.38;
uniform float panel_scale = 0.55;
uniform float normal_strength = 2.8;
uniform float base_metallic = 0.74;
uniform float base_roughness = 0.32;
uniform float patina_amount = 0.28;
uniform float rivet_amount = 0.55;

varying vec3 world_point;
varying vec3 world_normal;
varying vec3 local_point;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void vertex() {
	local_point = VERTEX;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = world_point;
	vec3 lp = local_point;
	vec3 wn = normalize(world_normal);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-4);
	float cam_dist = distance(CAMERA_POSITION_WORLD, p);
	float detail_fade = 1.0 - smoothstep(180.0, 680.0, cam_dist);

	vec3 tx = texture(metal_normal, p.zy * uv_scale).xyz * 2.0 - 1.0;
	vec3 ty = texture(metal_normal, p.xz * uv_scale).xyz * 2.0 - 1.0;
	vec3 tz = texture(metal_normal, p.xy * uv_scale).xyz * 2.0 - 1.0;
	tx.xy *= normal_strength;
	ty.xy *= normal_strength;
	tz.xy *= normal_strength;
	vec3 nx = vec3(wn.x, wn.y + tx.y, wn.z + tx.x * sign(wn.x));
	vec3 ny = vec3(wn.x + ty.x, wn.y, wn.z + ty.y * sign(wn.y));
	vec3 nz = vec3(wn.x + tz.x * sign(wn.z), wn.y + tz.y, wn.z);
	vec3 n_world = normalize(nx * w.x + ny * w.y + nz * w.z);

	vec2 puv = (abs(wn.y) > 0.68 ? lp.xz : (abs(wn.x) > 0.68 ? lp.zy : lp.xy)) * panel_scale;
	vec2 cell = floor(puv);
	vec2 f = fract(puv);
	float panel_var = hash21(cell);
	float seam_x = smoothstep(0.0, 0.035, f.x) * smoothstep(0.0, 0.035, 1.0 - f.x);
	float seam_y = smoothstep(0.0, 0.035, f.y) * smoothstep(0.0, 0.035, 1.0 - f.y);
	float seam = mix(1.0, seam_x * seam_y, rivet_amount * detail_fade);

	vec2 r_uv = fract(puv * 8.0) - 0.5;
	float near_border = 1.0 - smoothstep(0.03, 0.13, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
	float rivet = (1.0 - smoothstep(0.14, 0.28, length(r_uv))) * near_border * rivet_amount * detail_fade;

	vec3 n_final = normalize(mix(wn, n_world, detail_fade));
	vec3 n_view = normalize((VIEW_MATRIX * vec4(n_final, 0.0)).xyz);
	NORMAL = normalize(n_view + vec3((0.5 - f.x) * (1.0 - seam_x), (0.5 - f.y) * (1.0 - seam_y), rivet * 0.35) * 0.22 * detail_fade);

	float rx = texture(metal_roughness, p.zy * uv_scale).r;
	float ry = texture(metal_roughness, p.xz * uv_scale).r;
	float rz = texture(metal_roughness, p.xy * uv_scale).r;
	float r_raw = rx * w.x + ry * w.y + rz * w.z;
	float rust_mask = clamp((r_raw - 0.72) / 0.19, 0.0, 1.0);

	vec3 sheet_col = base_tint.rgb * mix(0.92, 1.10, panel_var * rivet_amount);
	vec3 col = mix(sheet_col, patina_tint.rgb, clamp(rust_mask * patina_amount, 0.0, 0.85));
	col *= mix(0.66, 1.0, seam);

	// Analytic Painterly Sky + Golden-Sun + Turquoise-Water metallic sheen (prevents black-metal in gl_compatibility!)
	vec3 view_w = normalize(CAMERA_POSITION_WORLD - p);
	vec3 refl_w = reflect(-view_w, n_final);
	float fres = pow(1.0 - max(dot(n_final, view_w), 0.0), 2.2);
	vec3 sun_vec = normalize(vec3(-0.66, 0.18, -0.72));
	float sun_hemi = clamp(dot(n_final, sun_vec) * 0.5 + 0.5, 0.0, 1.0);
	vec3 env_sky = mix(vec3(1.0, 0.74, 0.44), vec3(0.56, 0.58, 0.78), smoothstep(-0.10, 0.68, refl_w.y));
	vec3 env_sea = vec3(0.20, 0.48, 0.52);
	vec3 env_col = mix(env_sea, env_sky, smoothstep(-0.28, 0.16, refl_w.y));
	float sun_catch = pow(max(dot(refl_w, sun_vec), 0.0), 7.5);
	env_col += vec3(1.0, 0.78, 0.40) * (sun_catch * 0.72 + pow(sun_hemi, 2.2) * 0.28);

	float sheen_w = base_metallic * (1.0 - rust_mask * patina_amount * 0.72) * (1.0 - base_roughness * 0.50);
	col = mix(col, col * (0.62 + env_col * 0.90) + env_col * (0.16 + fres * 0.26), clamp(sheen_w, 0.0, 0.94));
	col += base_tint.rgb * rivet * 0.15;

	ROUGHNESS = clamp(mix(base_roughness, min(0.95, base_roughness + 0.48), rust_mask * patina_amount) - rivet * 0.08, 0.16, 0.95);
	METALLIC = clamp(base_metallic * 0.28 * (1.0 - rust_mask * patina_amount), 0.02, 0.34);
	SPECULAR = mix(0.76, 0.32, rust_mask * patina_amount);
	ALBEDO = col;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.01, 0.12, ndl) * smoothstep(0.16, 0.46, att);
		vec3 shadow_col = ALBEDO * vec3(0.45, 0.54, 0.75) * 0.45;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO, lit) * LIGHT_COLOR * 0.34 * (0.72 + 0.28 * att);
		vec3 h = normalize(LIGHT + VIEW);
		float sd = smoothstep(0.83, 0.86, max(dot(NORMAL, h), 0.0));
		SPECULAR_LIGHT += LIGHT_COLOR * sd * clamp(base_metallic * 0.55, 0.12, 0.6) * 0.34 * att;
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.08, 0.30, ndl) * 0.34 * att;
	}
}
