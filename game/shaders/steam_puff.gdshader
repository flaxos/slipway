shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Sprint G7 · Painterly Studio Ghibli GPU Steam Plume Puff Shader.
// Replaces solid sphere snowmen with billowing cauliflower-edged sunlit cream & twilight-violet steam.

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;
uniform float twilight : hint_range(0.0, 1.0) = 0.0;

varying float v_seed;

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x * 19.3 + float(INSTANCE_ID) * 1.7;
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
	// Soft multi-octave painterly billow silhouette (organic clouds, zero cloverleaf symmetry!)
	float n1 = vnoise(UV * 3.1 + vec2(v_seed, -TIME * 0.18)) - 0.5;
	float n2 = vnoise(UV * 6.4 - vec2(v_seed * 0.7, TIME * 0.24)) - 0.5;
	float d = r - (n1 * 0.30 + n2 * 0.14);
	float mask = smoothstep(0.92, 0.24, d);
	if (mask < 0.03) {
		discard;
	}
	float top_lit = smoothstep(-0.55, 0.65, -p.y + n1 * 0.65);
	float warm = clamp(max(golden, twilight * 0.65), 0.0, 1.0);
	vec3 day_top = _lin(vec3(0.98, 0.97, 0.94));
	vec3 day_bot = _lin(vec3(0.78, 0.82, 0.88));
	vec3 dusk_top = _lin(vec3(1.00, 0.90, 0.76));
	vec3 dusk_bot = _lin(vec3(0.58, 0.50, 0.68));
	vec3 night_col = _lin(vec3(0.34, 0.38, 0.52));

	vec3 top_c = mix(day_top, dusk_top, warm * 0.85);
	vec3 bot_c = mix(day_bot, dusk_bot, warm * 0.88);
	vec3 col = mix(night_col, mix(bot_c, top_c, top_lit), smoothstep(0.05, 0.52, daylight));
	ALBEDO = col * COLOR.rgb;
	ALPHA = mask * COLOR.a * 0.84;
}
