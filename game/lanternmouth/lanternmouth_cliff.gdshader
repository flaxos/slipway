shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Lanternmouth Bay · Stratified Sandstone Headland, Sandy Beach & Coastal Foam Shader (Sprint LB-1).
// Elevates the 5x relief Coast vertex paint with Poly Haven CC0 1K triplanar rock normals/roughness,
// warm ochre/honey/ironstone sedimentary cliff strata, dark wet tideline glint, animated coastal
// surf foam collars, drifting cloud shadows, and Slipway's 3-band Ghibli toon ramp.
// Compatible with both Forward+ High and OpenGL Compatibility Low presets.

uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_rock_maps : hint_range(0.0, 1.0) = 1.0;
uniform float normal_strength : hint_range(0.0, 3.0) = 1.65;
uniform float primary_scale = 0.032;
uniform float detail_scale = 0.115;
uniform float squall_factor : hint_range(0.0, 1.0) = 0.0;
uniform float golden_factor : hint_range(0.0, 1.0) = 0.0;
uniform float daylight_factor : hint_range(0.0, 1.0) = 1.0;
uniform vec3 haze_tint = vec3(0.76, 0.86, 0.90);

varying vec3 local_pos;
varying vec3 world_pos;
varying vec3 world_norm;
varying float steepness;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	steepness = clamp(1.0 - NORMAL.y, 0.0, 1.0);
}

vec3 sample_triplanar_normal(vec3 p, vec3 wn, vec3 w, float scale, float strength) {
	vec3 tx = texture(rock_normal, p.zy * scale).xyz * 2.0 - 1.0;
	vec3 ty = texture(rock_normal, p.xz * scale).xyz * 2.0 - 1.0;
	vec3 tz = texture(rock_normal, p.xy * scale).xyz * 2.0 - 1.0;
	tx.xy *= strength;
	ty.xy *= strength;
	tz.xy *= strength;
	vec3 nx = vec3(wn.x, wn.y + tx.y, wn.z + tx.x * sign(wn.x));
	vec3 ny = vec3(wn.x + ty.x, wn.y, wn.z + ty.y * sign(wn.y));
	vec3 nz = vec3(wn.x + tz.x * sign(wn.z), wn.y + tz.y, wn.z);
	return normalize(nx * w.x + ny * w.y + nz * w.z);
}

float sample_triplanar_rough(vec3 p, vec3 w, float scale) {
	float rx = texture(rock_roughness, p.zy * scale).r;
	float ry = texture(rock_roughness, p.xz * scale).r;
	float rz = texture(rock_roughness, p.xy * scale).r;
	return rx * w.x + ry * w.y + rz * w.z;
}

void fragment() {
	vec3 p = local_pos;
	vec3 wp = world_pos;
	vec3 wn = normalize(world_norm);
	float cam_dist = distance(CAMERA_POSITION_WORLD, wp);
	float detail_fade = 1.0 - smoothstep(420.0, 1650.0, cam_dist);

	// Convert Coast vertex paint accurately for both Forward+ (linear) and Compatibility (sRGB)
	vec3 paint = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2)) : COLOR.rgb;
	// Geometric face steepness from fragment derivatives eliminates decimated cliff-base sand bleed!
	vec3 dpx = dFdx(local_pos);
	vec3 dpy = dFdy(local_pos);
	vec3 geo_cross = cross(dpx, dpy);
	float geo_len = length(geo_cross);
	float face_steep = geo_len > 1e-6 ? clamp(1.0 - abs(geo_cross.y / geo_len), 0.0, 1.0) : steepness;
	float eff_steep = max(steepness, face_steep);

	float cliff_mask = smoothstep(0.14, 0.42, eff_steep);
	float beach_mask = (1.0 - smoothstep(1.35, 3.4, p.y)) * (1.0 - cliff_mask * 0.90);
	float heath_mask = smoothstep(3.2, 10.5, p.y) * smoothstep(0.62, 0.88, wn.y);
	// Calibrate sunlit sand luminance in un-tonemapped Compatibility (--low) so beaches stay warm gold (never white blowout!)
	if (OUTPUT_IS_SRGB) {
		paint *= mix(0.86, 0.72, beach_mask);
	}

	// Multi-band ochre / honey / ironstone sandstone strata with undercut bedding seams
	float vein = p.y + 0.42 * sin(0.045 * p.x + 0.032 * p.z) + 0.22 * sin(0.19 * p.z - 0.11 * p.x);
	float strata_broad = 0.5 + 0.5 * sin(vein * 1.15);
	float strata_fine = 0.92 + 0.095 * sin(vein * 3.1) + 0.038 * sin(vein * 11.4);
	float seam = smoothstep(0.86, 0.985, sin(vein * 3.85 + 0.4 * sin(p.x * 0.14)));
	strata_fine -= 0.18 * seam;

	// Pure layered coastal sandstone palette for sheer cliff faces (prevents decimated beach/grass color bleed!)
	vec3 sandstone_dark_srgb = vec3(0.41, 0.26, 0.19);
	vec3 sandstone_mid_srgb = vec3(0.68, 0.46, 0.29);
	vec3 sandstone_honey_srgb = vec3(0.82, 0.62, 0.40);
	vec3 rock_srgb = mix(sandstone_dark_srgb, mix(sandstone_mid_srgb, sandstone_honey_srgb, strata_broad), clamp(0.32 + strata_broad * 0.68, 0.0, 1.0)) * strata_fine;
	vec3 rock_albedo = OUTPUT_IS_SRGB ? rock_srgb : pow(max(rock_srgb, vec3(0.0)), vec3(2.2));

	// Shimmering wind-swept sand ripples on Galewatch, Saltcreek & Cedarstrand beaches
	float ripples = 0.965 + 0.032 * sin(p.x * 2.8 + p.z * 2.2 + sin(p.x * 0.85 - p.z * 0.65) * 1.8);
	// Clifftop coastal heath & eucalyptus moss micro-mottling
	float heath_mottle = 0.92 + 0.11 * sin(p.x * 0.09 + cos(p.z * 0.08) * 1.9) + 0.05 * cos(p.x * 0.31 - p.z * 0.27);

	vec3 albedo = paint * mix(ripples, 1.0, smoothstep(1.2, 3.0, p.y));
	float sheer_rock = cliff_mask * smoothstep(0.75, 2.05, p.y);
	albedo = mix(albedo, rock_albedo, sheer_rock * 0.96);
	albedo = mix(albedo, albedo * vec3(0.95, 1.03, 0.94) * heath_mottle, heath_mask * 0.55);

	// Triplanar Poly Haven seaside_rock detail normals + crevice relief
	float r_norm = 0.55;
	if (use_rock_maps > 0.5 && detail_fade > 0.02) {
		vec3 w = pow(abs(wn), vec3(4.0));
		w /= max(w.x + w.y + w.z, 1e-4);
		vec3 n_macro = sample_triplanar_normal(wp, wn, w, primary_scale, normal_strength);
		vec3 n_micro = sample_triplanar_normal(wp, wn, w, detail_scale, normal_strength * 0.55);
		vec3 n_world = normalize(mix(n_macro, n_micro, 0.34));
		float n_blend = mix(0.18, 0.92, cliff_mask) * detail_fade;
		vec3 final_wn = normalize(mix(wn, n_world, n_blend));
		vec3 n_view = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, n_view, n_blend));

		float r_raw = mix(sample_triplanar_rough(wp, w, primary_scale), sample_triplanar_rough(wp, w, detail_scale), 0.35);
		r_norm = clamp((r_raw - 0.785) / 0.065, 0.0, 1.0);
		float crevice = clamp(1.0 - dot(n_world, wn), 0.0, 1.0);
		float up_catch = clamp((n_world.y - wn.y) * 1.05, -0.28, 0.32);
		albedo *= 1.0 + up_catch * 0.34 * cliff_mask * detail_fade;
		albedo *= 1.0 - crevice * 0.38 * cliff_mask * detail_fade;
	}

	// Wet dark tideline rock/sand collar right above sea level
	float wet_band = 1.0 - smoothstep(0.06, 0.82 + cliff_mask * 0.65, p.y);
	float submerged = 1.0 - smoothstep(-1.4, 0.02, p.y);
	albedo *= mix(1.0, mix(0.68, 0.56, cliff_mask), wet_band);
	albedo = mix(albedo, albedo * vec3(0.45, 0.74, 0.72), submerged * 0.55);

	// Animated coastal surf foam collar where turquoise sea laps beaches & cliff bases
	float wave_t = TIME * (1.35 + squall_factor * 0.65);
	float wave_osc = sin(wave_t + p.x * 0.065 + p.z * 0.055) * 0.14 + cos(wave_t * 0.72 - p.x * 0.11 + p.z * 0.09) * 0.08;
	float foam_y = p.y - wave_osc;
	float foam_height = smoothstep(-0.18, 0.06, foam_y) * (1.0 - smoothstep(0.18 + squall_factor * 0.18 + cliff_mask * 0.24, 0.48 + squall_factor * 0.26 + cliff_mask * 0.34, foam_y));
	float foam_lace = 0.55 + 0.45 * sin(p.x * 0.85 - p.z * 0.72 + wave_t * 1.6) * cos(p.x * 0.42 + p.z * 0.94 - wave_t * 1.1);
	float foam_mask = clamp(foam_height * smoothstep(0.32, 0.78, foam_lace + cliff_mask * 0.22 + squall_factor * 0.18), 0.0, 0.88);
	vec3 foam_col = mix(vec3(0.86, 0.96, 0.95), vec3(0.98, 0.92, 0.84), golden_factor * 0.55) * mix(0.42, 1.0, daylight_factor);
	if (!OUTPUT_IS_SRGB) {
		foam_col = pow(max(foam_col, vec3(0.0)), vec3(2.2));
	}
	albedo = mix(albedo, foam_col, foam_mask);

	// Drifting painterly cloud shadows matching kiln_rock.gdshader & npr_toon.gdshader
	vec2 cuv = wp.xz * 0.00145 + vec2(TIME * 0.0052, TIME * 0.0034);
	float c1 = sin(cuv.x * 2.1 + sin(cuv.y * 1.7) * 0.9) * 0.5 + 0.5;
	float c2 = cos(cuv.y * 2.9 - cuv.x * 1.3 + cos(cuv.x * 0.8)) * 0.5 + 0.5;
	float cloud_sh = smoothstep(0.58, 0.84, c1 * 0.58 + c2 * 0.42);
	albedo *= mix(1.0, 0.80, cloud_sh * smoothstep(6.0, 40.0, cam_dist * 0.22 + max(p.y, 0.0)));

	// Subtle distant coastal atmospheric depth wash so towering cliffs read majestically from afar
	float far_haze = smoothstep(950.0, 4400.0, cam_dist) * 0.46;
	vec3 haze_lin = OUTPUT_IS_SRGB ? haze_tint : pow(max(haze_tint, vec3(0.0)), vec3(2.2));
	albedo = mix(albedo, haze_lin, far_haze);

	float rough_dry = mix(mix(0.86, 0.94, beach_mask), mix(0.62, 0.94, r_norm), cliff_mask);
	float rough_wet = mix(0.32, 0.52, r_norm);
	ROUGHNESS = mix(mix(rough_dry, rough_wet, wet_band), 0.72, foam_mask);
	SPECULAR = mix(mix(0.20, 0.46, wet_band), 0.34, cliff_mask * (1.0 - r_norm) * detail_fade);
	ALBEDO = albedo;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.01, 0.14, ndl) * smoothstep(0.16, 0.48, att);
		float crown = smoothstep(0.62, 0.76, ndl) * smoothstep(0.45, 0.85, att);
		vec3 shadow_col = ALBEDO * vec3(0.52, 0.56, 0.76) * 0.60;
		float gain = OUTPUT_IS_SRGB ? 0.28 : 0.36;
		float crown_w = OUTPUT_IS_SRGB ? 0.03 : 0.09;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO * (1.0 + crown * crown_w), lit) * LIGHT_COLOR * gain * (0.75 + 0.25 * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.18, 0.34, ndl) * 0.58 * att;
	}
}
