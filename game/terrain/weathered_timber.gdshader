shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Weathered Timber Planks & Salt-Worn Harbour Wood Shader (Milestone R5):
// Combines warm hand-painted wood plank variation, plank seam grooves, iron nail studs,
// and Poly Haven CC0 1K normal/roughness detail so wooden pontoons, homes, bridges, and
// carrier flight decks feel handcrafted and tactile instead of sterile flat boxes.

uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 wood_tint : source_color = vec3(0.49, 0.35, 0.24);
uniform float plank_scale = 0.72;
uniform float detail_scale = 0.28;
uniform float normal_strength = 1.45;
uniform float wear_amount = 0.32;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = world_pos;
	vec3 wn = normalize(world_norm);
	float cam_dist = distance(CAMERA_POSITION_WORLD, p);
	float fade = 1.0 - smoothstep(140.0, 620.0, cam_dist);

	// Choose clean plank UV projection based on dominant world face
	vec2 uv = abs(wn.y) > 0.65 ? p.xz : (abs(wn.x) > 0.65 ? p.zy : p.xy);
	vec2 plank_uv = uv * vec2(plank_scale, plank_scale * 0.22);
	float plank_id = floor(plank_uv.x);
	float plank_row = floor(plank_uv.y + hash21(vec2(plank_id, 3.1)) * 2.0);
	float plank_frac = fract(plank_uv.x);
	float end_frac = fract(plank_uv.y + hash21(vec2(plank_id, 3.1)) * 2.0);

	// Crisp dark plank grooves & subtle per-board sun-bleached tone shift
	float seam_x = smoothstep(0.0, 0.036, plank_frac) * smoothstep(0.0, 0.036, 1.0 - plank_frac);
	float seam_y = smoothstep(0.0, 0.018, end_frac) * smoothstep(0.0, 0.018, 1.0 - end_frac);
	float seam = mix(1.0, seam_x * seam_y, fade);
	float board_var = hash21(vec2(plank_id, plank_row));

	// Subtle horizontal wood grain streaks + Poly Haven scanned surface micro-relief
	float grain = 0.5 + 0.5 * sin(uv.y * 5.8 + sin(uv.x * 2.4 + board_var * 6.0) * 1.4);
	vec3 n_tex = texture(grain_normal, uv * detail_scale).xyz * 2.0 - 1.0;
	n_tex.xy *= normal_strength * fade;
	NORMAL = normalize(NORMAL + vec3(n_tex.x, n_tex.y, 0.0) * 0.42);
	float r_tex = texture(grain_roughness, uv * detail_scale).r;

	vec3 warm_wood = wood_tint * mix(0.86, 1.13, board_var);
	vec3 bleached = mix(warm_wood, vec3(0.76, 0.67, 0.53), wear_amount * smoothstep(0.35, 0.92, grain));
	vec3 col = mix(wood_tint * 0.54, bleached, seam);
	// Wet salt darkening close to sea level
	float salt_wet = 1.0 - smoothstep(0.2, 2.2, p.y);
	col *= mix(1.0, 0.72, salt_wet);
	if (!OUTPUT_IS_SRGB) {
		// wood_tint is source_color; only convert the hardcoded bleached grain mix back cleanly.
		col = mix(col, pow(max(col, vec3(0.0)), vec3(1.55)), wear_amount);
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.88, clamp(0.62 + (r_tex - 0.75) * 1.8, 0.48, 0.96), fade);
	SPECULAR = mix(0.22, 0.44, salt_wet);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02, 0.13, ndl) * smoothstep(0.16, 0.46, att);
		vec3 shadow_col = ALBEDO * vec3(0.54, 0.56, 0.75) * 0.60;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO, lit) * LIGHT_COLOR * 0.36 * (0.76 + 0.24 * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.18, 0.34, ndl) * 0.64 * att;
	}
}
