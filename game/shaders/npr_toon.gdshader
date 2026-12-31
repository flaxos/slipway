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
uniform float world_uv_tile : hint_range(0.0, 4.0) = 0.0;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float use_normal_tex : hint_range(0.0, 1.0) = 0.0;
uniform float normal_depth : hint_range(0.0, 3.0) = 0.72;
uniform sampler2D rough_tex : filter_linear_mipmap_anisotropic;
uniform float use_rough_tex : hint_range(0.0, 1.0) = 0.0;
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.80;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.26;
uniform float toon_shadow_floor : hint_range(0.0, 1.0) = 0.56;

varying vec3 v_world;
varying vec3 v_world_n;
varying vec3 v_local_m;
varying vec3 v_local_n;

float cloud_shadow_mask(vec2 xz, float t) {
	vec2 uv = xz * 0.00145 + vec2(t * 0.0052, t * 0.0034);
	float c1 = sin(uv.x * 2.1 + sin(uv.y * 1.7) * 0.9) * 0.5 + 0.5;
	float c2 = cos(uv.y * 2.9 - uv.x * 1.3 + cos(uv.x * 0.8)) * 0.5 + 0.5;
	return smoothstep(0.58, 0.84, c1 * 0.58 + c2 * 0.42);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 obj_scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	v_local_m = VERTEX * obj_scale;
	v_local_n = normalize(NORMAL);
}

void fragment() {
	vec3 base = albedo_color.rgb;
	vec2 sample_uv = fract(UV) * uv_scale + uv_offset;
	if (world_uv_tile > 0.01) {
		vec3 an = abs(v_local_n);
		vec2 tri_uv = an.y >= max(an.x, an.z) ? v_local_m.xz : (an.x >= an.z ? v_local_m.zy : v_local_m.xy);
		sample_uv = fract(tri_uv * world_uv_tile) * uv_scale + uv_offset;
	}
	if (use_albedo_tex > 0.5) {
		vec4 t = texture(albedo_tex, sample_uv);
		base *= t.rgb;
	}
	if (use_vertex_color > 0.5) {
		base *= COLOR.rgb;
	}
	if (use_normal_tex > 0.5) {
		vec3 nt = texture(normal_tex, sample_uv).xyz * 2.0 - 1.0;
		nt.xy *= normal_depth;
		NORMAL = normalize(NORMAL + (TANGENT * nt.x + BINORMAL * nt.y));
	}
	float r_eff = roughness_val;
	if (use_rough_tex > 0.5) {
		float rt = texture(rough_tex, sample_uv).r;
		r_eff = clamp(roughness_val * (0.72 + rt * 0.56), 0.14, 0.98);
	}
	ALBEDO = base;
	ROUGHNESS = r_eff;
	METALLIC = metallic_val * 0.45;
	SPECULAR = mix(0.24, 0.65, max(metallic_val, 1.0 - r_eff));
	EMISSION = emission_color.rgb * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

	if (LIGHT_IS_DIRECTIONAL) {
		float csh = cloud_shadow_mask(v_world.xz, TIME);
		float lit_band = smoothstep(0.01, 0.11, ndl) * smoothstep(0.18, 0.46, att) * mix(1.0, 0.72, csh);
		float crown = smoothstep(0.64, 0.74, ndl) * smoothstep(0.45, 0.85, att) * (1.0 - csh * 0.65);
		// Luminous Mediterranean twilight shadow bounce with subtle sky hemisphere lift (never crushes to pitch black!)
		float sky_lift = mix(0.86, 1.14, smoothstep(-0.4, 0.65, v_world_n.y));
		vec3 shadow_col = ALBEDO * vec3(0.56, 0.58, 0.78) * toon_shadow_floor * sky_lift;
		vec3 lit_col = ALBEDO * (1.0 + crown * 0.10);
		DIFFUSE_LIGHT += mix(shadow_col, lit_col, lit_band) * LIGHT_COLOR * 0.36 * (0.76 + 0.24 * att);

		// Crisp warm grazing rim on sun-facing silhouettes.
		float rim = pow(1.0 - ndv, 3.0) * smoothstep(-0.1, 0.35, ndl) * att * rim_strength;
		DIFFUSE_LIGHT += vec3(1.0, 0.92, 0.78) * rim * LIGHT_COLOR * 0.30;

		// Hard anime specular glint on metals and gloss surfaces.
		vec3 half_v = normalize(LIGHT + VIEW);
		float spec_thr = mix(0.94, 0.85, max(metallic_val, 1.0 - roughness_val));
		float spec_dot = smoothstep(spec_thr, spec_thr + 0.03, max(dot(NORMAL, half_v), 0.0));
		float spec_amt = max(metallic_val * 0.60, (1.0 - roughness_val) * 0.32);
		SPECULAR_LIGHT += LIGHT_COLOR * spec_dot * spec_amt * 0.34 * att;
	} else {
		float pt_band = smoothstep(-0.20, 0.34, ndl);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * pt_band * 0.64 * att;
	}
}
