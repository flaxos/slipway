shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Soft Volumetric Searchlight & Harbour Lantern Beam Shader (Concept Video Beat 4: 00:10-00:14)
uniform vec4 beam_color : source_color = vec4(1.0, 0.92, 0.74, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.66;
uniform float mist_drift : hint_range(0.0, 2.0) = 0.55;

varying vec3 v_normal;
varying vec3 v_view;
varying vec3 v_world;
varying float v_local_y;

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
	v_view = normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 0.0 + 1.0)).xyz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// CylinderMesh height = 54.0 -> VERTEX.y runs +27.0 (source top) down to -27.0 (bottom tip)
	v_local_y = clamp((27.0 - VERTEX.y) / 54.0, 0.0, 1.0);
}

void fragment() {
	float axial = clamp(v_local_y, 0.0, 1.0);
	float source_fade = smoothstep(0.0, 0.06, axial) * pow(1.0 - axial, 1.35);
	float edge_soft = pow(clamp(abs(dot(normalize(v_normal), normalize(v_view))), 0.0, 1.0), 1.75);
	float wisp = 0.80 + 0.20 * vnoise(v_world.xz * 0.06 + vec2(TIME * 0.16 * mist_drift, -v_world.y * 0.05));
	float alpha = clamp(source_fade * edge_soft * intensity * wisp, 0.0, 0.85);
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = alpha;
}
