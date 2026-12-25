shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, blend_mix, cull_disabled;

// Sprint G1 · Forward+ Screen-Space Depth & Normal Ink Outline Pass.
// Attached to a full-screen clip-space quad on Camera3D in Forward+ mode only
// (`hint_normal_roughness_texture` requires Forward+ / Mobile; disabled in Compatibility Low).

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D norm_rough_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 ink_color : source_color = vec4(0.11, 0.13, 0.17, 1.0);
uniform float outline_strength : hint_range(0.0, 1.0) = 0.66;
uniform float depth_threshold = 0.048;
uniform float normal_threshold = 0.38;
uniform float fade_near = 32.0;
uniform float fade_far = 390.0;
uniform float sil_far = 1280.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_view_z(vec2 uv, mat4 inv_proj, out float raw_d) {
	raw_d = texture(depth_tex, uv).r;
	// Reverse-Z depth near 0.0 represents sky/far clip.
	vec4 vp = inv_proj * vec4(uv * 2.0 - 1.0, raw_d, 1.0);
	vp.xyz /= max(abs(vp.w), 1e-5) * sign(vp.w);
	return max(-vp.z, 0.0);
}

void fragment() {
	if (outline_strength <= 0.01) {
		discard;
	}
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float dc_raw;
	float dc = linear_view_z(SCREEN_UV, INV_PROJECTION_MATRIX, dc_raw);
	if (dc_raw <= 0.00008 || dc > sil_far) {
		discard;
	}
	// Suppress outlines beneath water surface (so transparent depth-water never exposes submerged skirt edges).
	vec4 vp_c = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dc_raw, 1.0);
	vp_c.xyz /= max(abs(vp_c.w), 1e-5) * sign(vp_c.w);
	vec3 wpos_c = (INV_VIEW_MATRIX * vec4(vp_c.xyz, 1.0)).xyz;
	float above_water = smoothstep(-0.34, 0.04, wpos_c.y);
	if (above_water <= 0.02) {
		discard;
	}

	float d00_raw; float d10_raw; float d01_raw; float d11_raw;
	float d00 = linear_view_z(SCREEN_UV + vec2(-px.x, -px.y), INV_PROJECTION_MATRIX, d00_raw);
	float d10 = linear_view_z(SCREEN_UV + vec2( px.x, -px.y), INV_PROJECTION_MATRIX, d10_raw);
	float d01 = linear_view_z(SCREEN_UV + vec2(-px.x,  px.y), INV_PROJECTION_MATRIX, d01_raw);
	float d11 = linear_view_z(SCREEN_UV + vec2( px.x,  px.y), INV_PROJECTION_MATRIX, d11_raw);

	// 4-tap Roberts cross on distance-normalized linear depth.
	float rel_diff = max(abs(d11 - d00), abs(d10 - d01)) / max(dc, 1.0);
	float depth_edge = smoothstep(depth_threshold, depth_threshold * 1.9, rel_diff);

	// Normal/roughness crease detection (captures planks, eaves, pontoons and fuselage panels).
	vec4 n00 = texture(norm_rough_tex, SCREEN_UV + vec2(-px.x, -px.y));
	vec4 n10 = texture(norm_rough_tex, SCREEN_UV + vec2( px.x, -px.y));
	vec4 n01 = texture(norm_rough_tex, SCREEN_UV + vec2(-px.x,  px.y));
	vec4 n11 = texture(norm_rough_tex, SCREEN_UV + vec2( px.x,  px.y));
	float n_grad = max(length(n11.rgb - n00.rgb), length(n10.rgb - n01.rgb));
	float norm_edge = smoothstep(normal_threshold, normal_threshold * 1.85, n_grad);

	// Distant cliff peaks and dirigibles retain soft ink silhouettes out to sil_far (1280 m),
	// while interior normal creases cleanly fade out inside fade_far (390 m).
	float dist_fade = 1.0 - smoothstep(fade_near, fade_far, dc);
	float sil_fade = (1.0 - smoothstep(460.0, sil_far, dc)) * mix(1.0, 0.42, smoothstep(260.0, sil_far, dc));
	float edge = clamp(max(depth_edge * sil_fade, norm_edge * dist_fade * 0.85), 0.0, 1.0) * above_water;
	if (edge <= 0.02) {
		discard;
	}
	ALBEDO = ink_color.rgb;
	ALPHA = edge * outline_strength;
}
