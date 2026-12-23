shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Sprint G2 · Painterly GPU Spray Plume Quad Shader (crisp toon sea-foam droplets, dusk-reactive).

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	// Camera-facing particle billboard preserving particle position and scale.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float puff = smoothstep(0.92, 0.16, r);
	float core = smoothstep(0.56, 0.05, r);
	if (puff < 0.04) {
		discard;
	}
	vec3 base_col = _lin(mix(vec3(0.84, 0.94, 0.95), vec3(0.98, 0.99, 0.99), core));
	vec3 dusk_col = _lin(mix(vec3(0.90, 0.76, 0.68), vec3(1.00, 0.91, 0.78), core));
	vec3 night_col = _lin(vec3(0.36, 0.48, 0.64));
	vec3 col = mix(night_col, mix(base_col, dusk_col, clamp(golden, 0.0, 1.0) * 0.72), smoothstep(0.04, 0.56, daylight));
	ALBEDO = col;
	ALPHA = puff * COLOR.a * 0.80;
}
