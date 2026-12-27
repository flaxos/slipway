shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Sweeping Coastal Lighthouse & Runway Threshold Approach Beam Shader
// Works cleanly on both Vulkan Forward+ High and OpenGL Compatibility Low.
uniform vec4 beam_color : source_color = vec4(1.0, 0.88, 0.56, 1.0);
uniform float cone_length : hint_range(4.0, 320.0) = 210.0;
uniform float intensity : hint_range(0.0, 2.0) = 0.62;
uniform float mist_drift : hint_range(0.0, 2.0) = 0.48;

varying vec3 v_normal;
varying vec3 v_view;
varying vec3 v_world;
varying float v_axial;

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

void vertex() {
	v_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_view = normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// CylinderMesh spans +cone_length*0.5 (Fresnel lens apex) to -cone_length*0.5 (far flare end)
	v_axial = clamp((cone_length * 0.5 - VERTEX.y) / max(cone_length, 0.01), 0.0, 1.0);
}

void fragment() {
	float t = clamp(v_axial, 0.0, 1.0);
	float lens_hot = smoothstep(0.0, 0.025, t) * (1.0 + 0.55 * (1.0 - smoothstep(0.02, 0.16, t)));
	float axial_falloff = pow(1.0 - t, 1.48);
	float ndv = clamp(abs(dot(normalize(v_normal), normalize(v_view))), 0.0, 1.0);
	float edge_soft = pow(ndv, 1.38);
	float wisp = 0.82 + 0.18 * vnoise(v_world.xz * 0.032 + vec2(TIME * 0.18 * mist_drift, -v_world.y * 0.04));
	float alpha = clamp(lens_hot * axial_falloff * edge_soft * intensity * wisp, 0.0, 0.78);
	vec3 col = mix(beam_color.rgb, vec3(1.0, 0.98, 0.90), (1.0 - smoothstep(0.0, 0.14, t)) * 0.45);
	ALBEDO = col * alpha;
	ALPHA = alpha;
}
