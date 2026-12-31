shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Sprint G2 · Dynamic Painterly Seaplane Hull V-Wake Ribbon (Porco Rosso step-planing spray lace).
// Follows local hull aft along +Z with sculpted Gerstner surface conform and speed-driven foam breakup.

uniform float speed_ratio : hint_range(0.0, 1.5) = 0.0;
uniform float on_step : hint_range(0.0, 1.0) = 0.0;
uniform float bank_roll : hint_range(-1.0, 1.0) = 0.0;
uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;
uniform float twilight : hint_range(0.0, 1.0) = 0.0;
uniform float sea_state : hint_range(0.0, 2.0) = 1.0;

varying vec3 v_world;

vec3 _lin(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Gently track open-sea vertical Gerstner displacement so V-wake hugs wave faces without clipping.
	float t = TIME;
	float h = (
		sin(wp.x * 0.137 + wp.z * 0.089 - t * 1.18) * 0.11 +
		sin(wp.x * -0.071 + wp.z * 0.211 - t * 1.47) * 0.07
	) * 0.65 * clamp(sea_state, 0.3, 1.8);
	VERTEX.y += h + 0.07;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.x in [0..1] across 24 m wake width; UV.y = 0 at hull step -> 1 at 44 m aft tail
	float u = UV.x * 2.0 - 1.0;
	float v = clamp(UV.y, 0.0, 1.0);
	float len_gate = clamp(0.24 + speed_ratio * 0.62, 0.18, 0.90);
	if (v > len_gate + 0.04) {
		discard;
	}
	float v_norm = v / max(len_gate, 0.05);

	// Aspect-matched world-like wake coordinates (24 m wide vs 44 m long) for organic cellular bubbles
	float t = TIME;
	vec2 w_uv = vec2(u * 12.0, v * 22.0 - t * (3.2 + speed_ratio * 4.8));
	float n1 = vnoise(w_uv * 0.72);
	float n2 = vnoise(w_uv * 1.65 + vec2(4.3, -2.7));
	float n3 = vnoise(w_uv * 3.1 - vec2(1.9, t * 1.4));
	float cells = n1 * 0.45 + n2 * 0.35 + n3 * 0.20;

	// Sinuous bifurcated V-arms + frothy central keel trail broken into organic foam islands
	float wobble = (n1 - 0.5) * 0.075 * (0.3 + v_norm);
	float bank_shift = bank_roll * 0.10 * v_norm;
	float arm_x = mix(0.09, 0.68 - 0.12 * on_step, pow(v_norm, 0.78)) + wobble;
	float arm_w = mix(0.06, 0.22, v_norm);
	float v_arms = max(
		1.0 - smoothstep(0.0, arm_w, abs(u + arm_x - bank_shift)),
		1.0 - smoothstep(0.0, arm_w, abs(u - arm_x - bank_shift))
	);
	float center_boil = (1.0 - smoothstep(0.0, mix(0.09, 0.21, v_norm), abs(u - bank_shift * 0.4 - wobble * 0.5))) * (0.45 + 0.50 * on_step);
	float envelope = max(v_arms, center_boil);

	// Subtract cellular water pockets so sea shines clearly between foam lacework (Concept Video 2 look!)
	float foam_signal = envelope * (0.08 + 1.25 * pow(cells, 1.65)) - (0.32 + 0.26 * v_norm);
	float cel_foam = smoothstep(0.01, 0.09, foam_signal);
	float inner_bright = smoothstep(0.08, 0.22, foam_signal);
	float tail_fade = (1.0 - smoothstep(0.32, 0.92, v_norm)) * smoothstep(0.0, 0.04, v);
	float side_fade = 1.0 - smoothstep(0.76, 0.98, abs(u));
	float speed_vis = smoothstep(0.04, 0.22, speed_ratio);

	float alpha = cel_foam * tail_fade * side_fade * speed_vis * mix(0.55, 0.88, on_step);
	if (alpha <= 0.02) {
		discard;
	}

	vec3 day_foam = _lin(mix(vec3(0.68, 0.90, 0.89), vec3(0.96, 0.99, 0.98), inner_bright));
	vec3 dusk_foam = _lin(mix(vec3(0.78, 0.68, 0.72), vec3(1.00, 0.88, 0.72), inner_bright));
	vec3 night_foam = _lin(vec3(0.26, 0.38, 0.52));
	float gold_mix = clamp(golden + twilight * 0.35, 0.0, 1.0);
	vec3 col = mix(night_foam, mix(day_foam, dusk_foam, gold_mix * 0.76), smoothstep(0.04, 0.58, daylight));

	ALBEDO = col;
	ALPHA = alpha;
}
