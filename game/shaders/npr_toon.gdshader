shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Sprint G1 · Global Ghibli 3-Band Toon Light Ramp for craft, buildings, docks and props.
// Replaces flat Burley shading with cool Mediterranean periwinkle shadows, flat sunlit color bands,
// a warm cream highlight crown, and crisp quantized brass/glass specular dots.

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float use_albedo_tex : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.80;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float toon_shadow_floor : hint_range(0.0, 1.0) = 0.38;

void fragment() {
	vec3 base = albedo_color.rgb;
	if (use_albedo_tex > 0.5) {
		vec4 t = texture(albedo_tex, fract(UV) * uv_scale + uv_offset);
		base *= t.rgb;
	}
	if (use_vertex_color > 0.5) {
		base *= COLOR.rgb;
	}
	ALBEDO = base;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val * 0.45;
	SPECULAR = mix(0.24, 0.65, max(metallic_val, 1.0 - roughness_val));
	EMISSION = emission_color.rgb * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

	if (LIGHT_IS_DIRECTIONAL) {
		float lit_band = smoothstep(0.01, 0.11, ndl) * smoothstep(0.18, 0.46, att);
		float crown = smoothstep(0.64, 0.74, ndl) * smoothstep(0.45, 0.85, att);
		// Shift shaded turns toward cool Mediterranean indigo rather than murky grey.
		vec3 shadow_col = ALBEDO * vec3(0.44, 0.53, 0.74) * toon_shadow_floor;
		vec3 lit_col = ALBEDO * (1.0 + crown * 0.10);
		DIFFUSE_LIGHT += mix(shadow_col, lit_col, lit_band) * LIGHT_COLOR * 0.34 * (0.72 + 0.28 * att);

		// Crisp warm grazing rim on sun-facing silhouettes.
		float rim = pow(1.0 - ndv, 3.0) * smoothstep(-0.1, 0.35, ndl) * att * rim_strength;
		DIFFUSE_LIGHT += vec3(1.0, 0.92, 0.78) * rim * LIGHT_COLOR * 0.28;

		// Hard anime specular glint on metals and gloss surfaces.
		vec3 half_v = normalize(LIGHT + VIEW);
		float spec_thr = mix(0.94, 0.85, max(metallic_val, 1.0 - roughness_val));
		float spec_dot = smoothstep(spec_thr, spec_thr + 0.03, max(dot(NORMAL, half_v), 0.0));
		float spec_amt = max(metallic_val * 0.60, (1.0 - roughness_val) * 0.32);
		SPECULAR_LIGHT += LIGHT_COLOR * spec_dot * spec_amt * 0.34 * att;
	} else {
		float pt_band = smoothstep(-0.08, 0.28, ndl);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * pt_band * 0.34 * att;
	}
}
