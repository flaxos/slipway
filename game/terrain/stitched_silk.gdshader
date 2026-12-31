shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Stitched Quilted Thermal-Silk & Canvas Airship Envelope Shader (Milestone R5):
// Adds stitched fabric gore seams, quilted horizontal panel bands, subtle wind ripple,
// and warm translucent backlit glow so colossal balloons and 310 m carriers look
// handcrafted, warm, and slightly fantasy instead of flat white plastic spheres.

uniform vec3 silk_base : source_color = vec3(0.95, 0.90, 0.78);
uniform vec3 silk_stripe : source_color = vec3(0.74, 0.28, 0.21);
uniform vec3 silk_accent : source_color = vec3(0.88, 0.62, 0.24);
uniform float stripe_mix = 0.0;
uniform float gore_count = 16.0;
uniform float ring_count = 10.0;
uniform float inner_warmth = 0.28;
uniform float ripple_amp = 0.015;

varying vec3 local_pos;
varying vec3 world_pos;
varying vec3 world_norm;

void vertex() {
	local_pos = VERTEX;
	float wave = sin(VERTEX.y * 0.22 + TIME * 1.6 + VERTEX.x * 0.14) * ripple_amp;
	VERTEX += NORMAL * wave;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_norm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float ang = atan(local_pos.z, local_pos.x);
	float gore_f = fract((ang / 6.2831853 + 0.5) * gore_count);
	float ring_f = fract(local_pos.y * 0.045 * ring_count);

	// Crisp stitched canvas seam ribs + alternating warm quilted fabric panels
	float gore_seam = smoothstep(0.0, 0.055, gore_f) * smoothstep(0.0, 0.055, 1.0 - gore_f);
	float ring_seam = smoothstep(0.0, 0.045, ring_f) * smoothstep(0.0, 0.045, 1.0 - ring_f);
	float stitch = gore_seam * ring_seam;

	float gore_idx = floor((ang / 6.2831853 + 0.5) * gore_count);
	float alt_gore = mod(gore_idx, 2.0);
	float eq_band = 1.0 - smoothstep(0.18, 0.34, abs(n.y));

	vec3 cloth = mix(silk_base * 0.88, silk_base * vec3(0.80, 0.77, 0.72), alt_gore * 0.62);
	cloth = mix(cloth, silk_accent, smoothstep(0.65, 0.95, eq_band) * 0.38 * (1.0 - stripe_mix));
	cloth = mix(cloth, silk_stripe, stripe_mix);
	// Darken stitched seam valleys for sculpted quilted gasbag depth (never blows out white!)
	cloth *= mix(0.66, 1.02, stitch);

	// Subtle canvas weave micro-texture
	float weave = 0.5 + 0.5 * sin(local_pos.x * 1.8) * cos(local_pos.z * 1.8);
	cloth *= mix(0.97, 1.03, weave);

	// Warm sunlit & internal-burner rim translucency (slightly fantasy lantern warmth!)
	float fresnel = pow(1.0 - max(dot(n, v), 0.0), 2.3);
	float underside_glow = smoothstep(0.15, -0.75, n.y) * inner_warmth;
	vec3 warm_emit = mix(vec3(1.0, 0.72, 0.34), vec3(0.45, 0.92, 0.85), 0.25) * underside_glow;

	vec3 emit_col = warm_emit + vec3(0.98, 0.84, 0.56) * fresnel * 0.08;
	if (!OUTPUT_IS_SRGB) {
		emit_col = pow(max(emit_col, vec3(0.0)), vec3(2.2));
	}
	ALBEDO = cloth;
	ROUGHNESS = mix(0.86, 0.72, stitch);
	SPECULAR = 0.24;
	EMISSION = emit_col;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = smoothstep(0.02, 0.18, ndl) * smoothstep(0.16, 0.46, att);
		vec3 shadow_col = ALBEDO * vec3(0.54, 0.54, 0.76) * 0.56;
		DIFFUSE_LIGHT += mix(shadow_col, ALBEDO * 0.94, lit) * LIGHT_COLOR * 0.34 * (0.74 + 0.26 * att);
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(-0.15, 0.34, ndl) * 0.54 * att;
	}
}
