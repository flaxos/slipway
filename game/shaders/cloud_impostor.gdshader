shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

// Sprint G2 · Distant Painterly Cumulonimbus Tower Impostors (Porco Rosso / TaleSpin horizon).
// Cylindrical Y-axis billboard quads driven by MultiMesh INSTANCE_CUSTOM = (seed, flat_base, style, scale_bias).

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;
uniform float twilight : hint_range(0.0, 1.0) = 0.0;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(-0.62, 0.24, -0.76);
uniform vec4 lit_tint : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.45, 0.60, 0.74, 1.0);
uniform vec4 haze_tint : source_color = vec4(0.56, 0.80, 0.88, 1.0);

varying vec4 v_custom;
varying vec3 v_world_center;
varying vec3 v_right_w;
varying vec3 v_up_w;
varying vec3 v_to_cam_dir;

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(7.3, 11.9);
		a *= 0.48;
	}
	return v;
}

float cloud_field(vec2 q, float seed, float anvil) {
	// Tower spine + flanked cauliflower lobes + flat horizontal convective base
	float base_box = length(vec2(q.x * 0.72, (q.y + 0.24) * 1.45));
	float main_tower = length(vec2(q.x * 1.18, (q.y - 0.14) * 0.96));
	float crown = length(vec2((q.x - 0.08 * sin(seed)) * 1.45, (q.y - 0.42) * 1.25));
	float left_lobe = length(vec2((q.x + 0.34) * 1.35, (q.y + 0.04) * 1.25));
	float right_lobe = length(vec2((q.x - 0.33) * 1.30, (q.y - 0.02) * 1.28));
	float d = min(min(base_box, main_tower), min(crown, min(left_lobe, right_lobe)));
	// Anvil spread near upper crown for taller citadel towers
	float anvil_shelf = length(vec2(q.x * 0.78, (q.y - 0.44) * 2.4)) + 0.14 * (1.0 - anvil);
	d = min(d, anvil_shelf);

	float n1 = fbm(q * vec2(2.6, 3.0) + vec2(seed * 3.7, seed * 1.9));
	float n2 = fbm(q * vec2(6.2, 6.8) - vec2(seed * 2.1, seed * 4.3));
	float lobes = (n1 - 0.46) * 0.42 + (n2 - 0.48) * 0.18;
	float base_cut = smoothstep(-0.46, -0.22, q.y);
	float top_fade = 1.0 - smoothstep(0.54, 0.88, abs(q.x));
	return (1.0 - d + lobes) * base_cut * top_fade;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_world_center = center;
	float sx = length(vec3(MODEL_MATRIX[0].xyz));
	float sy = length(vec3(MODEL_MATRIX[1].xyz));

	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	to_cam.y = 0.0;
	if (dot(to_cam, to_cam) < 1e-4) {
		to_cam = vec3(0.0, 0.0, 1.0);
	} else {
		to_cam = normalize(to_cam);
	}
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 up = vec3(0.0, 1.0, 0.0);
	v_right_w = right;
	v_up_w = up;
	v_to_cam_dir = normalize(CAMERA_POSITION_WORLD - center);

	vec3 wp = center + right * (VERTEX.x * sx) + up * (VERTEX.y * sy);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	UV = VERTEX.xy + vec2(0.5);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float seed = v_custom.x;
	float anvil = clamp(v_custom.y, 0.0, 1.0);

	float field = cloud_field(q, seed, anvil);
	float alpha = smoothstep(0.32, 0.45, field);
	if (alpha < 0.02) {
		discard;
	}

	// Approximate painterly sphere/cauliflower normal via finite differences + upward bias
	float eps = 0.045;
	float fx = cloud_field(q + vec2(eps, 0.0), seed, anvil) - field;
	float fy = cloud_field(q + vec2(0.0, eps), seed, anvil) - field;
	vec3 bill_n = normalize(v_to_cam_dir * 0.55 - v_right_w * fx * 4.5 + v_up_w * (0.28 - fy * 4.0));
	vec3 l = normalize(sun_dir);
	float ndl = dot(bill_n, l) * 0.5 + 0.5;
	float up = clamp(q.y * 0.5 + 0.55, 0.0, 1.0);

	// 4-step Ghibli painterly cumulonimbus shading: sunlit crown, warm body, soft periwinkle mid, flat dusk base
	float puff_detail = vnoise(q * 7.5 + vec2(seed * 5.2, -seed * 2.8));
	float shade_metric = ndl * 0.60 + up * 0.40 + (puff_detail - 0.5) * 0.14;
	float mid_band = smoothstep(0.32, 0.48, shade_metric);
	float hi_band = smoothstep(0.62, 0.78, shade_metric);
	float edge_rim = (1.0 - smoothstep(0.35, 0.68, field)) * smoothstep(0.38, 0.85, ndl);

	float warm_arc = clamp(max(golden, smoothstep(0.06, 0.44, daylight) * (1.0 - smoothstep(0.56, 0.94, daylight))), 0.0, 1.0);
	float twi_arc = clamp(max(twilight, warm_arc * 0.65), 0.0, 1.0);
	float day_gate = smoothstep(0.03, 0.52, daylight);

	vec3 dusk_shadow = _lin(mix(vec3(0.42, 0.36, 0.55), vec3(0.28, 0.23, 0.42), twi_arc * 0.75));
	vec3 dusk_lit = _lin(vec3(1.00, 0.72, 0.44));
	vec3 dusk_belly = _lin(vec3(0.92, 0.54, 0.44));
	vec3 night_shadow = _lin(vec3(0.08, 0.12, 0.22));
	vec3 night_lit = _lin(vec3(0.18, 0.25, 0.40));

	vec3 shadow_col = mix(night_shadow, mix(shadow_tint.rgb, dusk_shadow, warm_arc * 0.92), day_gate);
	vec3 mid_col = mix(shadow_col, mix(night_lit, mix(lit_tint.rgb, dusk_lit, warm_arc * 0.82), day_gate), 0.62);
	vec3 lit_col = mix(night_lit, mix(lit_tint.rgb, dusk_lit, warm_arc * 0.92), day_gate);

	vec3 col = mix(shadow_col, mid_col, mid_band);
	col = mix(col, lit_col, hi_band);
	col = mix(col, dusk_belly, (1.0 - up) * warm_arc * day_gate * 0.34);

	// Backlit silver-gold sun corona scatter along sunlit cloud rims
	float back_scatter = pow(clamp(dot(-v_to_cam_dir, l) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	vec3 rim_col = _lin(mix(vec3(1.0, 0.98, 0.92), vec3(1.0, 0.80, 0.46), warm_arc));
	col = mix(col, rim_col, clamp(edge_rim * (0.45 + 0.55 * back_scatter) * day_gate, 0.0, 0.78));

	vec3 dusk_haze = mix(haze_tint.rgb, _lin(vec3(0.78, 0.56, 0.58)), warm_arc * 0.66);
	vec3 haze = mix(_lin(vec3(0.10, 0.15, 0.26)), dusk_haze, smoothstep(0.04, 0.62, daylight));
	float cam_d = distance(CAMERA_POSITION_WORLD, v_world_center);
	float dist_fade = smoothstep(2200.0, 9600.0, cam_d);
	col = mix(col, haze, clamp(dist_fade * 0.48 + sea_mist * 0.24, 0.0, 0.78));

	ALBEDO = col;
	ALPHA = alpha * (1.0 - dist_fade * 0.18);
}
