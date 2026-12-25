shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Sprint G7 · Hand-Painted Coastal Beach Sand Shader.
// Replaces flat monotone sand pancakes & brick dashes with wind-rippled golden sand,
// damp shoreline tide darkening, organic kelp/pebble wrack dapple, Poly Haven micro-relief,
// and synchronized drifting cloud shadows.

uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dry_sand : source_color = vec4(0.66, 0.56, 0.40, 1.0);
uniform vec4 sunlit_sand : source_color = vec4(0.76, 0.65, 0.48, 1.0);
uniform vec4 wet_sand : source_color = vec4(0.36, 0.29, 0.20, 1.0);
uniform vec4 wrack_tint : source_color = vec4(0.26, 0.30, 0.20, 1.0);

varying vec3 v_world;
varying vec3 v_wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 im = mod(i, 256.0);
	return mix(
		mix(hash21(im), hash21(mod(im + vec2(1.0, 0.0), 256.0)), u.x),
		mix(hash21(mod(im + vec2(0.0, 1.0), 256.0)), hash21(mod(im + vec2(1.0, 1.0), 256.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = v_world;
	float cam_d = distance(CAMERA_POSITION_WORLD, p);
	float detail_fade = 1.0 - smoothstep(80.0, 360.0, cam_d);

	// Soft wind-blown sand ripples + organic dune variation
	float ripple = sin(p.z * 2.1 + sin(p.x * 0.45) * 1.4) * 0.5 + 0.5;
	float dune = vnoise(p.xz * 0.085);
	float pebble = vnoise(p.xz * 1.15);
	vec3 col = mix(dry_sand.rgb, sunlit_sand.rgb, clamp(dune * 0.65 + ripple * 0.24, 0.0, 1.0));
	col *= mix(0.94, 1.04, pebble);

	// Damp tide-line shoreline band (warped organically by noise along cove waterline y = 0..1.18 m)
	float tide_warp = (vnoise(p.xz * 0.14) - 0.5) * 0.42;
	float wet_mask = 1.0 - smoothstep(0.18 + tide_warp, 1.14 + tide_warp, p.y);
	col = mix(col, wet_sand.rgb, wet_mask * 0.85);

	// Subtle organic kelp/shell wrack scatter near high-water mark (replaces boxy dashed bricks!)
	float wrack_band = (1.0 - smoothstep(0.0, 0.34, abs(p.y - (1.06 + tide_warp * 0.7))));
	float wrack_spots = smoothstep(0.66, 0.86, vnoise(p.xz * 0.55) * 0.6 + pebble * 0.4);
	col = mix(col, wrack_tint.rgb, wrack_band * wrack_spots * 0.55);

	// Subtle micro-relief from scanned Poly Haven map
	vec3 nt = texture(sand_normal, p.xz * 0.14).xyz * 2.0 - 1.0;
	vec3 n_w = normalize(v_wnrm + vec3(nt.x, 0.0, nt.y) * 0.35 * detail_fade);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_w, 0.0)).xyz);

	// Drifting cloud shadows synchronized with ocean & cliffs
	vec2 cuv = p.xz * 0.00145 + vec2(TIME * 0.0052, TIME * 0.0034);
	float c1 = sin(cuv.x * 2.1 + sin(cuv.y * 1.7) * 0.9) * 0.5 + 0.5;
	float c2 = cos(cuv.y * 2.9 - cuv.x * 1.3 + cos(cuv.x * 0.8)) * 0.5 + 0.5;
	float cloud_sh = smoothstep(0.58, 0.84, c1 * 0.58 + c2 * 0.42);
	col *= mix(1.0, 0.80, cloud_sh);

	float r_tex = texture(sand_roughness, p.xz * 0.14).r;
	ALBEDO = col;
	ROUGHNESS = mix(clamp(0.84 + (r_tex - 0.75) * 0.4, 0.72, 0.96), 0.34, wet_mask * 0.8);
	SPECULAR = mix(0.18, 0.52, wet_mask);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02, 0.16, ndl) * smoothstep(0.16, 0.48, att);
		vec3 shadow_col = ALBEDO * vec3(0.56, 0.55, 0.74) * 0.62;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO, lit) * LIGHT_COLOR * 0.34 * (0.72 + 0.28 * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.14, 0.36, ndl) * 0.26 * att;
	}
}
