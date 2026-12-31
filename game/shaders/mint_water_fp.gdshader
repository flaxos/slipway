shader_type spatial;
// Grand 4-Biome Ocean Shader + Golden-Hour Adriatic Reflections, Dynamic Electric-Blue
// Drydock Welding-Arc Shimmer, String-Lantern Harbour Reflections & Zeppelin Searchlight Pools.
// Gameplay datum remains flat y=0.
render_mode unshaded, fog_disabled, depth_draw_always;
// Forward+ Depth-Buffered Ocean Variant: dynamic shore/piling/hull foam + shallow turquoise shelf.

uniform float daylight : hint_range(0.0, 1.0) = 0.72;
uniform float golden : hint_range(0.0, 1.0) = 0.0;
uniform float twilight : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float use_depth_foam : hint_range(0.0, 1.0) = 1.0;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shallows : source_color = vec4(0.12, 0.74, 0.66, 1.0);
uniform vec4 deep_water : source_color = vec4(0.05, 0.36, 0.48, 1.0);
uniform vec4 pearl : source_color = vec4(0.92, 0.97, 0.94, 1.0);
uniform vec4 distance_haze : source_color = vec4(0.56, 0.80, 0.88, 1.0);
uniform vec4 lamplight : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform vec2 aircraft_xz = vec2(0.0, 10.0);
uniform vec2 weld_xz = vec2(-15.5, 22.0);
uniform float weld_glow : hint_range(0.0, 2.0) = 0.0;
uniform vec2 zeppelin_xz = vec2(-22.0, -4.5);
uniform float zeppelin_glow : hint_range(0.0, 1.5) = 0.0;
uniform vec4 basin_blue : source_color = vec4(0.07, 0.24, 0.46, 1.0);
uniform vec4 basin_shelf : source_color = vec4(0.16, 0.46, 0.60, 1.0);
uniform float shadow_weight = 0.25;
uniform vec2 focus_xz = vec2(-320.0, 620.0);
uniform float sea_state : hint_range(0.0, 2.0) = 1.0;
uniform vec3 sun_dir = vec3(-0.62, 0.24, -0.76);
uniform vec2 reef_center;
uniform vec2 reef_radii = vec2(1.0);
uniform float reef_mouth;
uniform float reef_half_gap;
varying vec3 world;
varying vec2 base_xz;
varying float g_amp_scale;

vec3 _u_srgb(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

float cloud_shadow_mask(vec2 xz, float t) {
	vec2 uv = xz * 0.00145 + vec2(t * 0.0052, t * 0.0034);
	float c1 = sin(uv.x * 2.1 + sin(uv.y * 1.7) * 0.9) * 0.5 + 0.5;
	float c2 = cos(uv.y * 2.9 - uv.x * 1.3 + cos(uv.x * 0.8)) * 0.5 + 0.5;
	return smoothstep(0.58, 0.84, c1 * 0.58 + c2 * 0.42);
}

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	// C2 quintic Hermite curve eliminates axis-aligned bilinear squares cleanly at all world coordinates.
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 im = mod(i, 256.0);
	float a = hash21(im);
	float b = hash21(mod(im + vec2(1.0, 0.0), 256.0));
	float c = hash21(mod(im + vec2(0.0, 1.0), 256.0));
	float d = hash21(mod(im + vec2(1.0, 1.0), 256.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec2 wave_slope(vec2 p, float t) {
	// Six rotated trig swell + capillary components (C-infinity smooth, zero square-lattice artifacts!)
	float w1 = p.x * 0.137 + p.y * 0.089 - t * 1.18;
	float w2 = p.x * -0.071 + p.y * 0.211 - t * 1.47;
	float w3 = p.x * 0.263 - p.y * 0.173 + t * 1.83;
	float w4 = p.x * -0.191 - p.y * 0.317 - t * 2.21;
	float w5 = p.x * 0.412 + p.y * 0.338 - t * 2.65;
	float w6 = p.x * -0.355 + p.y * 0.449 + t * 2.94;
	float warp_x = sin(w1 * 0.7 + w3 * 0.4) * 0.18;
	float warp_z = cos(w2 * 0.7 - w4 * 0.4) * 0.18;
	return vec2(
		cos(w1 + warp_x) * 0.15 + cos(w2) * -0.09 + cos(w3) * 0.10 + cos(w5) * 0.06 + cos(w6) * -0.04,
		cos(w1 + warp_z) * 0.11 + cos(w2) * 0.17 + cos(w4) * -0.11 + cos(w5) * 0.05 + cos(w6) * 0.05
	);
}

float shoal_foam(vec2 p, vec2 center, float inner_r, float outer_r, float t) {
	float d = length(p - center);
	float wobble = sin(atan(p.y - center.y, p.x - center.x) * 6.0 + t * 0.9) * 4.5 + vnoise(p * 0.05) * 7.0;
	float dd = d + wobble;
	float ring = 1.0 - smoothstep(0.0, outer_r - inner_r, abs(dd - inner_r));
	float surf = smoothstep(0.45, 0.82, sin((dd - t * 3.8) * 0.42) * 0.5 + 0.5);
	return ring * (0.45 + 0.55 * surf);
}

float bay_shelter(vec2 xz) {
	float s = 1.0;
	s = min(s, mix(0.24, 1.0, smoothstep(26.0, 145.0, distance(xz, vec2(-320.0, 635.0)))));
	s = min(s, mix(0.24, 1.0, smoothstep(24.0, 145.0, distance(xz, vec2(0.0, 10.0)))));
	s = min(s, mix(0.28, 1.0, smoothstep(24.0, 145.0, distance(xz, vec2(106.0, -343.0)))));
	s = min(s, mix(0.26, 1.0, smoothstep(28.0, 160.0, distance(xz, vec2(1148.0, -261.0)))));
	s = min(s, mix(0.22, 1.0, smoothstep(220.0, 440.0, distance(xz, vec2(-5320.0, 915.0)))));
	return s;
}

vec4 gerstner_wave(vec2 p, vec2 d, float amp, float wl, float steep, float spd, float t, inout vec3 tan_x, inout vec3 tan_z) {
	float k = 6.2831853 / wl;
	float c = sqrt(9.8 / k) * spd;
	vec2 dir = normalize(d);
	float f = k * (dot(dir, p) - c * t);
	float sf = sin(f);
	float cf = cos(f);
	float qa = steep / max(k * amp, 0.001);
	float a_sin = amp * sf;
	float wa_cf = k * amp * cf;
	tan_x += vec3(-dir.x * dir.x * steep * sf, dir.x * wa_cf, -dir.x * dir.y * steep * sf);
	tan_z += vec3(-dir.x * dir.y * steep * sf, dir.y * wa_cf, -dir.y * dir.y * steep * sf);
	return vec4(dir.x * qa * amp * cf, a_sin, dir.y * qa * amp * cf, steep * max(sf, 0.0));
}

void vertex() {
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	base_xz = w0.xz;
	float edge_fade = 1.0 - smoothstep(95.0, 168.0, length(w0.xz - focus_xz));
	float calm = bay_shelter(w0.xz);
	float amp_scale = clamp(sea_state, 0.25, 2.0) * calm * edge_fade;
	g_amp_scale = clamp(sea_state, 0.25, 2.0) * calm;
	float t = TIME;

	vec3 tan_x = vec3(1.0, 0.0, 0.0);
	vec3 tan_z = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);

	// Ultra-smooth long-period ocean swell displacement (wl >= 38 m on 2.5 m grid: zero grazing Mach facets!)
	if (amp_scale > 0.002) {
		vec4 g1 = gerstner_wave(w0.xz, vec2(0.84, 0.54), 0.15 * amp_scale, 56.0, 0.18 * amp_scale, 0.92, t, tan_x, tan_z);
		vec4 g2 = gerstner_wave(w0.xz, vec2(-0.34, 0.94), 0.09 * amp_scale, 38.0, 0.14 * amp_scale, 1.08, t, tan_x, tan_z);
		disp = g1.xyz + g2.xyz;
	}
	VERTEX += disp;
	world = w0 + disp;
}

void fragment() {
	vec2 p = world.xz;
	float age = TIME;
	float cam_dist = distance(CAMERA_POSITION_WORLD, world);
	float gold_mix = clamp(golden, 0.0, 1.0);
	float twi_mix = clamp(twilight, 0.0, 1.0);

	// Per-pixel 4-Biome spatial weights
	float w_caldera = smoothstep(980.0, 2150.0, p.x);
	float w_pirate = smoothstep(980.0, 2150.0, -p.x);
	float w_citadel = smoothstep(1900.0, 3300.0, -p.y);
	w_caldera *= (1.0 - w_citadel * 0.72);
	w_pirate *= (1.0 - w_citadel * 0.72);
	float w_sunbreak = clamp(1.0 - (w_caldera + w_pirate + w_citadel), 0.0, 1.0);
	float w_sum = max(w_sunbreak + w_caldera + w_pirate + w_citadel, 0.0001);
	w_sunbreak /= w_sum;
	w_caldera /= w_sum;
	w_pirate /= w_sum;
	w_citadel /= w_sum;

	float horizon = smoothstep(320.0, 9600.0, cam_dist);

	// Smooth per-pixel Gerstner normals (zero barycentric 5 m facets) + close ripples
	vec3 px_tx = vec3(1.0, 0.0, 0.0);
	vec3 px_tz = vec3(0.0, 0.0, 1.0);
	float px_fade = g_amp_scale * (1.0 - smoothstep(140.0, 620.0, cam_dist));
	float gerstner_crest = 0.0;
	if (px_fade > 0.004) {
		vec4 pg1 = gerstner_wave(base_xz, vec2(0.84, 0.54), 0.24 * px_fade, 42.0, 0.26 * px_fade, 0.92, age, px_tx, px_tz);
		vec4 pg2 = gerstner_wave(base_xz, vec2(-0.34, 0.94), 0.15 * px_fade, 26.0, 0.22 * px_fade, 1.08, age, px_tx, px_tz);
		vec4 pg3 = gerstner_wave(base_xz, vec2(0.62, -0.78), 0.08 * px_fade, 14.5, 0.20 * px_fade, 1.24, age, px_tx, px_tz);
		vec4 pg4 = gerstner_wave(base_xz, vec2(-0.76, -0.65), 0.045 * px_fade, 8.6, 0.16 * px_fade, 1.40, age, px_tx, px_tz);
		gerstner_crest = clamp(pg1.w + pg2.w * 0.72 + pg3.w * 0.45 + max(pg1.y + pg2.y, 0.0) * 0.95, 0.0, 1.4);
	}
	vec3 g_n = normalize(cross(px_tz, px_tx));
	vec2 slope = wave_slope(p, age);
	float far_aa = 1.0 - smoothstep(130.0, 440.0, cam_dist);
	float detail_fade = far_aa;
	float close_rip = 1.0 - smoothstep(28.0, 195.0, cam_dist);
	float swell_band = sin(p.y * 0.62 + p.x * 0.21 - age * 1.65 + slope.x * 2.4) * 0.55
		+ sin(p.y * 1.35 - p.x * 0.34 + age * 2.15 + slope.y * 2.2) * 0.30;
	slope.y += swell_band * 0.28 * close_rip;
	slope.x += cos(p.x * 0.54 - p.y * 0.28 + age * 1.4) * 0.16 * close_rip;
	vec3 rip_n = normalize(vec3(-slope.x * (0.04 + 0.96 * far_aa), 1.0, -slope.y * (0.04 + 0.96 * far_aa)));
	vec3 n = normalize(vec3(rip_n.x + g_n.x * (0.18 + 0.77 * far_aa), rip_n.y, rip_n.z + g_n.z * (0.18 + 0.77 * far_aa)));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = pow(1.0 - max(dot(n, view_dir), 0.0), 2.75);

	vec2 p_rot = vec2(p.x * 0.80 - p.y * 0.60, p.x * 0.60 + p.y * 0.80);
	float ribbon_noise = vnoise(vec2(p_rot.x * 0.045 + slope.x * 0.8 + age * 0.07, p_rot.y * 0.125 + slope.y * 0.8 - age * 0.11));
	float fine_ripple = vnoise(vec2(p_rot.x * 0.16 - age * 0.14, p_rot.y * 0.29 + age * 0.18));
	float lace_noise = vnoise(p_rot * 0.26 - vec2(age * 0.12, age * 0.18));
	float crest = smoothstep(0.56, 0.84, (ribbon_noise * 0.58 + fine_ripple * 0.30 * far_aa + slope.y * 0.20 + gerstner_crest * 0.26) * (0.28 + 0.72 * far_aa));
	float whitecap = smoothstep(0.58, 0.82, (gerstner_crest * 0.72 + lace_noise * 0.44) * (0.62 + 0.38 * sea_state)) * (1.0 - smoothstep(220.0, 560.0, cam_dist));

	// Shallow shelf & beach tint around Barnacle Jack's and First Light Bay cove (synced to FirstLightBay.beach_height_at waterline)
	float drift = (vnoise(p * 0.005) - 0.5) * 0.30;
	float fl_beach = length((p - vec2(-320.0, 694.0)) / vec2(55.4, 21.7));
	float fl_cove_shelf = clamp(1.0 - smoothstep(0.92, 2.05, fl_beach), 0.0, 1.0);
	float sunbreak_shelf = clamp((1.0 - smoothstep(40.0, 320.0, length(p - vec2(420.0, 520.0)))) * 0.92
		+ (1.0 - smoothstep(14.0, 195.0, length(p - vec2(-24.0, 16.0)))) * 0.85
		+ fl_cove_shelf * 0.88
		+ (1.0 - smoothstep(24.0, 210.0, abs(p.x - 12.0))) * 0.38 + drift, 0.0, 1.0);
	vec3 dusk_deep_sb = mix(_u_srgb(deep_water.rgb), vec3(0.05, 0.25, 0.32), clamp(gold_mix * 0.80 + twi_mix * 0.35, 0.0, 0.92));
	vec3 dusk_shal_sb = mix(_u_srgb(shallows.rgb), vec3(0.11, 0.47, 0.49), clamp(gold_mix * 0.82 + twi_mix * 0.35, 0.0, 0.92));
	vec3 col_sunbreak = mix(dusk_deep_sb, dusk_shal_sb, sunbreak_shelf);
	float sand_glow = clamp((1.0 - smoothstep(18.0, 155.0, length(p - vec2(420.0, 520.0))))
		+ (1.0 - smoothstep(12.0, 86.0, length(p - vec2(-42.0, 22.0)))) * 0.72, 0.0, 1.0);
	vec3 sand_tint = mix(vec3(0.22, 0.83, 0.72), vec3(0.16, 0.57, 0.55), clamp(gold_mix * 0.82 + twi_mix * 0.35, 0.0, 0.92));
	col_sunbreak = mix(col_sunbreak, sand_tint, sand_glow * 0.50);

	vec3 col_caldera = mix(vec3(0.07, 0.30, 0.38), vec3(0.16, 0.58, 0.56), clamp(0.35 + drift, 0.0, 1.0));
	vec3 col_pirate = mix(vec3(0.05, 0.20, 0.47), vec3(0.15, 0.52, 0.67), clamp(0.28 + drift, 0.0, 1.0));
	vec3 col_citadel = mix(vec3(0.04, 0.13, 0.29), vec3(0.14, 0.36, 0.51), clamp(0.25 + drift, 0.0, 1.0));

	vec3 water = col_sunbreak * w_sunbreak + col_caldera * w_caldera + col_pirate * w_pirate + col_citadel * w_citadel;

	// Lanternmouth Bay sheltered sea-green harbour lagoon & sandy approach shallows (-5400, 900)
	float lm_basin = 1.0 - smoothstep(220.0, 560.0, length(p - vec2(-5330.0, 915.0)));
	vec3 lm_deep = mix(vec3(0.06, 0.39, 0.44), vec3(0.05, 0.27, 0.34), clamp(gold_mix * 0.78 + twi_mix * 0.35, 0.0, 0.90));
	vec3 lm_shal = mix(vec3(0.14, 0.68, 0.60), vec3(0.11, 0.46, 0.48), clamp(gold_mix * 0.78 + twi_mix * 0.35, 0.0, 0.90));
	vec3 lm_col = mix(lm_deep, lm_shal, clamp(0.45 + drift + lm_basin * 0.35, 0.0, 1.0));
	water = mix(water, lm_col, lm_basin * 0.88);

	// Forward+ automatic shallow-shelf turquoise + rhythmic contact surf around every rock, cliff, piling & hull!
	float depth_shelf = 0.0;
	float depth_foam = 0.0;
	if (use_depth_foam > 0.5 && cam_dist < 560.0) {
		float raw_d = texture(depth_tex, SCREEN_UV).r;
		if (raw_d > 0.00008) {
			vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_d, 1.0);
			vp.xyz /= max(abs(vp.w), 1e-5) * sign(vp.w);
			float eye_depth = (-vp.z) - (-VERTEX.z);
			if (eye_depth > 0.004) {
				vec3 seabed_w = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).xyz;
				float vdepth = max(world.y - seabed_w.y, 0.0);
				float col_depth = min(vdepth, eye_depth * 1.15);
				float d_fade = 1.0 - smoothstep(230.0, 540.0, cam_dist);
				depth_shelf = smoothstep(8.2, 0.15, col_depth) * d_fade;
				float surf_pulse = sin(col_depth * 7.2 - age * 2.4 + p.x * 0.24 - p.y * 0.19) * 0.5 + 0.5;
				float contact_ring = smoothstep(1.30, 0.05, col_depth);
				float secondary_ring = smoothstep(2.65, 0.50, col_depth) * smoothstep(0.32, 0.78, surf_pulse + lace_noise * 0.35);
				depth_foam = clamp(contact_ring * (0.76 + 0.24 * lace_noise) + secondary_ring * 0.54, 0.0, 1.0) * d_fade;
			}
		}
	}
	vec3 dyn_shal = mix(vec3(0.20, 0.80, 0.70), vec3(0.14, 0.53, 0.54), clamp(gold_mix * 0.76 + twi_mix * 0.30, 0.0, 0.92));
	water = mix(water, dyn_shal, depth_shelf * 0.64);

	// Luminous steaming Turquoise-Mineral Geothermal Hot-Spring Pools
	float sp1 = 1.0 - smoothstep(60.0, 250.0, length(p - vec2(2950.0, -520.0)));
	float sp2 = 1.0 - smoothstep(40.0, 165.0, length(p - vec2(2250.0, -1100.0)));
	float sp3 = 1.0 - smoothstep(40.0, 165.0, length(p - vec2(3520.0, -180.0)));
	float hot_spring = clamp(sp1 + sp2 + sp3, 0.0, 1.0);
	float swirl = 0.5 + 0.5 * sin(length(p - vec2(2950.0, -520.0)) * 0.08 - age * 2.1 + vnoise(p * 0.03) * 5.0);
	vec3 mineral_teal = mix(vec3(0.14, 0.82, 0.78), vec3(0.55, 0.98, 0.90), swirl * 0.65);
	water = mix(water, mineral_teal, hot_spring * 0.82);
	float spring_foam = hot_spring * smoothstep(0.52, 0.88, vnoise(p * 0.07 + vec2(age * 0.15, -age * 0.12)));
	water = mix(water, vec3(0.95, 0.99, 0.96), spring_foam * 0.42);

	// Phase V2 · Hidden Emerald Smuggler's Lagoon (x = -780, z = 1915..2272) & Subterranean Blackwater Cave Canal (z = 2268..2490)
	float em_lagoon_x = 1.0 - smoothstep(42.0, 96.0, abs(p.x + 780.0));
	float em_lagoon_z = smoothstep(1895.0, 1965.0, p.y) * (1.0 - smoothstep(2264.0, 2278.0, p.y));
	float em_lagoon = em_lagoon_x * em_lagoon_z;
	float em_shallows = smoothstep(34.0, 64.0, abs(p.x + 780.0)) * em_lagoon_z;
	vec3 ghibli_emerald = mix(vec3(0.04, 0.56, 0.46), vec3(0.20, 0.84, 0.67), clamp(em_shallows + crest * 0.22, 0.0, 1.0));
	water = mix(water, ghibli_emerald, em_lagoon * 0.90);
	float em_beach_surf = (1.0 - smoothstep(0.0, 5.5, abs(abs(p.x + 780.0) - 55.0 + sin(p.y * 0.12 + age * 1.6) * 2.2))) * em_lagoon_z;
	vec3 pearl_s = _u_srgb(pearl.rgb);
	water = mix(water, pearl_s, em_beach_surf * (0.45 + 0.40 * crest));

	float in_blackwater_cave = (1.0 - smoothstep(26.0, 34.0, abs(p.x + 780.0))) * smoothstep(2266.0, 2276.0, p.y) * (1.0 - smoothstep(2482.0, 2492.0, p.y));

	// Wave-face contrast shading (deep emerald-jade wave troughs vs warm sky-lit wave backs!)
	float band_shade = smoothstep(-0.24, 0.24, slope.y * 0.72 + slope.x * 0.28);
	water *= mix(0.68, 1.18, band_shade * (0.38 + 0.62 * detail_fade));

	// Kettle reef shelf & broken ring foam
	vec2 reef_local = (p - reef_center) / reef_radii;
	float reef_angle = atan(reef_local.y, reef_local.x);
	float reef_shape = length(reef_local) + 0.042 * sin(reef_angle * 7.0) + 0.025 * cos(reef_angle * 13.0);
	float angle_to_mouth = abs(atan(sin(reef_angle - reef_mouth), cos(reef_angle - reef_mouth)));
	float broken_ring = smoothstep(reef_half_gap - 0.10, reef_half_gap + 0.16, angle_to_mouth);
	float shelf = (1.0 - smoothstep(0.17, 0.37, abs(reef_shape - 1.0))) * broken_ring;
	float reef_crest = (1.0 - smoothstep(0.02, 0.11, abs(reef_shape - 1.015))) * broken_ring;
	water = mix(water, vec3(0.24, 0.80, 0.66), shelf * 0.76);
	water = mix(water, pearl_s, reef_crest * (0.28 + 0.25 * crest));

	// Animated shoreline surf foam collars (First Light Bay beach + headlands, Jack's Reef, Shoals & Red-Arch!)
	float fl_shore_ring = 1.0 - smoothstep(0.0, 0.22, abs(fl_beach + (vnoise(p * 0.09) - 0.5) * 0.16 - 1.02));
	float fl_surf_wave = smoothstep(0.42, 0.84, sin((fl_beach * 24.0 + age * 2.2) * 0.95) * 0.5 + 0.5);
	float fl_surf = fl_shore_ring * (0.45 + 0.55 * fl_surf_wave) * (1.0 - smoothstep(0.25, 0.95, 1.0 - lace_noise) * 0.35);
	float foam = clamp(
		shoal_foam(p, vec2(420.0, 520.0), 112.0, 146.0, age) * 0.75 +
		shoal_foam(p, vec2(-66.0, 18.0), 42.0, 62.0, age) * 0.55 +
		shoal_foam(p, vec2(25.5, 49.5), 6.5, 13.5, age) * 0.75 +
		shoal_foam(p, vec2(-320.0, 565.0), 74.0, 96.0, age) * 0.42 +
		fl_surf * 0.92 +
		shoal_foam(p, vec2(-3100.0, -680.0), 185.0, 228.0, age) * 0.62 +
		depth_foam * 0.92 * (1.0 - in_blackwater_cave),
		0.0, 1.0
	);
	water = mix(water, pearl_s, foam * (0.52 + 0.34 * crest));
	water = mix(water, pearl_s, clamp(crest * (0.14 * far_aa + w_citadel * 0.05 * far_aa) + whitecap * 0.68, 0.0, 0.86));

	// Low-sun golden specular shimmer path across Gerstner ripples (silky far rolloff stops aliasing!)
	float cloud_sh = cloud_shadow_mask(p, age);
	vec3 s_dir = normalize(sun_dir);
	vec3 half_vec = normalize(s_dir + view_dir);
	float spec_exp = mix(11.0, mix(34.0, 74.0, 1.0 - gold_mix * 0.45), far_aa);
	float spec_tight = pow(max(dot(n, half_vec), 0.0), spec_exp);
	float spec_broad = pow(max(dot(n, half_vec), 0.0), 10.0) * gold_mix * 0.44;
	float painterly_glint = smoothstep(0.10, 0.66, (spec_tight * 1.48 + crest * 0.24 * far_aa * spec_tight * 3.8) * mix(0.45, 1.0, far_aa) + spec_broad);
	vec3 glint_tint = mix(vec3(0.58, 0.78, 0.94), mix(vec3(1.0, 0.94, 0.78), vec3(1.0, 0.76, 0.38), gold_mix * 0.88), smoothstep(0.08, 0.58, daylight));
	water = mix(water, glint_tint, clamp(painterly_glint * (mix(0.24, 0.52, daylight) + gold_mix * 0.28) * (1.0 - sea_mist * 0.55) * mix(1.0, 0.38, cloud_sh), 0.0, 0.80));

	// Amber-to-violet dusk sky Fresnel reflection on tilted Gerstner wave faces
	vec3 sky_refl_day = vec3(0.52, 0.82, 0.96) * w_sunbreak
		+ vec3(0.92, 0.78, 0.56) * w_caldera
		+ vec3(0.84, 0.64, 0.50) * w_pirate
		+ vec3(0.58, 0.76, 0.94) * w_citadel;
	float sun_facing = clamp(dot(normalize(vec2(-view_dir.x, -view_dir.z)), normalize(vec2(s_dir.x, s_dir.z))) * 0.5 + 0.5, 0.0, 1.0);
	vec3 dusk_refl = mix(vec3(0.32, 0.27, 0.54), vec3(0.99, 0.65, 0.34), pow(sun_facing, 1.25));
	sky_refl_day = mix(sky_refl_day, dusk_refl, clamp(gold_mix * 0.86 + twi_mix * 0.38, 0.0, 0.94));
	vec3 sky_refl = mix(vec3(0.11, 0.17, 0.30), sky_refl_day, smoothstep(0.02, 0.56, daylight));
	float facet_refl = clamp(fresnel * (0.38 + gold_mix * 0.22) + band_shade * close_rip * gold_mix * 0.20, 0.0, 0.78);
	water = mix(water, sky_refl, facet_refl * (1.0 - sea_mist * 0.3));

	// Dock, drydock & aircraft soft water ambient occlusion shadows
	vec2 for_dock = abs((p - vec2(-16.0, 11.0)) * vec2(0.09, 0.055));
	float dock_shade = 1.0 - smoothstep(0.65, 1.4, max(for_dock.x, for_dock.y));
	vec2 for_plane = (p - aircraft_xz - vec2(-0.5, 0.7)) * vec2(0.19, 0.42);
	float plane_shade = exp(-dot(for_plane, for_plane));
	water *= 1.0 - (dock_shade * 0.24 + plane_shade * shadow_weight);

	// Warm Edison string-lantern shimmer on water around The Bent Prop, Drydock, Wren's, Kiln & Arch
	float ripple_mod = 0.32 + 0.52 * crest + 0.26 * fine_ripple;
	float lamp_tavern = exp(-pow((p.x + 22.0) * 0.095, 2.0) - pow((p.y + 4.5) * 0.085, 2.0));
	float lamp_jack = exp(-pow((p.x + 15.0) * 0.095, 2.0) - pow((p.y - 14.0) * 0.075, 2.0));
	float lamp_wren = exp(-pow((p.x - 106.0) * 0.045, 2.0) - pow((p.y + 343.0) * 0.045, 2.0));
	float lamp_kiln = exp(-pow((p.x - 1152.0) * 0.032, 2.0) - pow((p.y + 275.0) * 0.032, 2.0));
	float lamp_arch = exp(-pow((p.x + 3100.0) * 0.018, 2.0) - pow((p.y + 680.0) * 0.018, 2.0));
	float lamp_glow = clamp(lamp_tavern * 0.95 + lamp_jack * 0.65 + lamp_wren * 0.48 + lamp_kiln * 0.48 + lamp_arch * 0.55, 0.0, 1.0);
	float night_boost = mix(0.88, 0.34, clamp(daylight - gold_mix * 0.38, 0.0, 1.0));
	water = mix(water, _u_srgb(lamplight.rgb), lamp_glow * night_boost * ripple_mod);

	// Dynamic Electric-Blue Arc-Welding Reflection Pool beside the Drydock Cradle (00:04-00:07!)
	if (weld_glow > 0.01) {
		float wd = length(p - weld_xz);
		float w_pool = exp(-wd * wd * 0.018) * clamp(weld_glow, 0.0, 1.6);
		water = mix(water, vec3(0.38, 0.90, 1.0), clamp(w_pool * (0.45 + 0.55 * fine_ripple), 0.0, 0.78));
	}

	// Overhead Silver Zeppelin Searchlight Shimmer Pool on Harbour Swells (00:11-00:14!)
	if (zeppelin_glow > 0.01) {
		float zd = length(p - zeppelin_xz);
		float z_pool = exp(-zd * zd * 0.0009) * clamp(zeppelin_glow, 0.0, 1.2);
		water = mix(water, vec3(1.0, 0.93, 0.76), clamp(z_pool * (0.22 + 0.38 * crest), 0.0, 0.42));
	}

	// Day/dusk/night atmosphere, drifting cloud shadow patches & warm-violet twilight horizon haze
	water *= mix(1.0, 0.81, cloud_sh * smoothstep(0.16, 0.62, daylight) * (1.0 - horizon * 0.50));
	vec3 night_tint = mix(vec3(0.24, 0.36, 0.56), vec3(0.42, 0.38, 0.58), twi_mix * 0.6);
	water *= mix(night_tint, vec3(1.0), smoothstep(0.0, 0.58, daylight));

	// Inside Blackwater Subterranean Cave Airbase: sheltered dark emerald water + warm amber hanging-lantern reflections!
	if (in_blackwater_cave > 0.001) {
		vec3 cave_water = mix(vec3(0.02, 0.17, 0.19), vec3(0.05, 0.32, 0.30), clamp(0.35 + crest * 0.45 + fine_ripple * 0.25, 0.0, 1.0));
		float lan_row_inner = exp(-pow((abs(p.x + 780.0) - 8.5) * 0.24, 2.0));
		float lan_row_outer = exp(-pow((abs(p.x + 780.0) - 18.0) * 0.22, 2.0));
		float lan_z_wave = 0.55 + 0.45 * cos((p.y - 2286.0) * 0.241);
		float cave_lan = clamp((lan_row_inner * 0.85 + lan_row_outer * 0.75) * lan_z_wave, 0.0, 1.0);
		cave_water = mix(cave_water, vec3(1.0, 0.69, 0.26), cave_lan * (0.28 + 0.52 * fine_ripple + 0.24 * crest));
		cave_water *= 1.0 - plane_shade * 0.32;
		water = mix(water, cave_water, in_blackwater_cave);
	}

	vec3 haze_day = vec3(0.56, 0.80, 0.88) * w_sunbreak
		+ vec3(0.84, 0.68, 0.48) * w_caldera
		+ vec3(0.81, 0.61, 0.47) * w_pirate
		+ vec3(0.54, 0.67, 0.80) * w_citadel;
	vec3 dusk_haze = mix(vec3(0.58, 0.48, 0.64), vec3(0.95, 0.68, 0.45), pow(sun_facing, 1.2));
	haze_day = mix(haze_day, dusk_haze, gold_mix * 0.74);
	vec3 haze = mix(vec3(0.10, 0.15, 0.26), mix(haze_day, _u_srgb(distance_haze.rgb), 0.42), smoothstep(0.02, 0.60, daylight));
	vec3 out_col = mix(water, haze, clamp(horizon * 0.86 + sea_mist * 0.22, 0.0, 0.98) * (1.0 - in_blackwater_cave));
	if (!OUTPUT_IS_SRGB) {
		out_col = pow(max(out_col, vec3(0.0)), vec3(2.2));
	}
	ALBEDO = out_col;
	ALPHA = 1.0;
}
