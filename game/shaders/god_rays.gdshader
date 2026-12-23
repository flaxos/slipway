shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_add, fog_disabled;

// Sprint G2 · Soft Conical Crepuscular God-Ray Light Shafts (zero quad silhouettes).
// Uses smooth radial silhouette fade to 0.0 at grazing edges + dappled cloud-gap streaks.

uniform vec4 beam_color : source_color = vec4(1.0, 0.84, 0.55, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.16;

varying vec3 v_world;
varying vec3 v_nrm;
varying float v_local_y;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Inverse-transpose normal matrix keeps cone silhouette normals perpendicular under 6:1 height scaling.
	v_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_local_y = VERTEX.y;
}

void fragment() {
	if (intensity <= 0.005) {
		discard;
	}
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world);
	float ndv = clamp(dot(normalize(v_nrm), view_dir), 0.0, 1.0);
	float radial_soft = pow(ndv, 3.4);
	// Strict object-space Y endpoints fade so shaft tips always dissolve cleanly to 0.0 (never clip).
	float ty = clamp(v_local_y + 0.5, 0.0, 1.0);
	float vert = smoothstep(0.0, 0.36, ty) * (1.0 - smoothstep(0.50, 1.0, ty));
	float cam_fade = smoothstep(65.0, 210.0, distance(CAMERA_POSITION_WORLD, v_world));
	float streaks = 0.65 + 0.35 * sin(UV.x * 18.8495 + TIME * 0.16 + v_world.x * 0.02);
	float alpha = radial_soft * vert * cam_fade * streaks * intensity;
	if (alpha <= 0.003) {
		discard;
	}
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = alpha;
}
