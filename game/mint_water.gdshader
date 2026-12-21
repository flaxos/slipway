shader_type spatial;
// Cosmetic ripples only. The gameplay datum remains a flat plane at y=0.
render_mode unshaded, fog_disabled;
uniform float daylight : hint_range(0.0, 1.0) = 0.66;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shallows : source_color = vec4(0.31, 0.68, 0.61, 1.0);
uniform vec4 deep_water : source_color = vec4(0.12, 0.37, 0.40, 1.0);
uniform vec4 pearl : source_color = vec4(0.76, 0.88, 0.71, 1.0);
uniform vec4 distance_haze : source_color = vec4(0.64, 0.74, 0.66, 1.0);
uniform vec4 lamplight : source_color = vec4(0.95, 0.65, 0.36, 1.0);
uniform vec2 aircraft_xz = vec2(0.0, 10.0);
uniform vec4 basin_blue : source_color = vec4(0.15, 0.46, 0.65, 1.0);
uniform vec4 basin_shelf : source_color = vec4(0.27, 0.66, 0.67, 1.0);
uniform float shadow_weight = 0.25;
uniform vec2 reef_center;
uniform vec2 reef_radii = vec2(1.0);
uniform float reef_mouth;
uniform float reef_half_gap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float age = TIME;
	float a = sin(p.y * 0.68 + p.x * 0.22 + age * 0.84);
	float b = sin(p.y * 1.12 - p.x * 0.09 - age * 0.68);
	float c = sin(p.x * 0.46 - p.y * 0.16 + age * 0.44);
	float drift = sin(p.x * 0.025 + p.y * 0.014) * 0.12;
	float estuary = 1.0 - smoothstep(16.0, 132.0, abs(p.x - 12.0));
	vec2 reef_local = (p - reef_center) / reef_radii;
	float reef_angle = atan(reef_local.y, reef_local.x);
	float reef_shape = length(reef_local) + 0.042 * sin(reef_angle * 7.0) + 0.025 * cos(reef_angle * 13.0);
	float angle_to_mouth = abs(atan(sin(reef_angle - reef_mouth), cos(reef_angle - reef_mouth)));
	float broken_ring = smoothstep(reef_half_gap - 0.10, reef_half_gap + 0.16, angle_to_mouth);
	float shelf = (1.0 - smoothstep(0.17, 0.37, abs(reef_shape - 1.0))) * broken_ring;
	float reef_crest = (1.0 - smoothstep(0.02, 0.11, abs(reef_shape - 1.015))) * broken_ring;
	float crease = smoothstep(1.25, 2.05, a + b * 0.68 + c * 0.42);
	float basin = smoothstep(1070.0, 1690.0, -p.y);
	float horizon = smoothstep(95.0, mix(660.0, 2460.0, basin), distance(CAMERA_POSITION_WORLD, world));
	vec3 water = mix(deep_water.rgb, shallows.rgb, clamp(estuary * 0.77 + drift, 0.0, 1.0));
	float basin_shallows = smoothstep(352.0, 485.0, abs(p.x + 12.0) + 14.0 * sin(p.y * 0.018));
	water = mix(water, mix(basin_blue.rgb, basin_shelf.rgb, basin_shallows), basin);
	water = mix(water, shallows.rgb * vec3(1.09, 1.05, 0.90), shelf * 0.76);
	water = mix(water, pearl.rgb, reef_crest * (0.18 + 0.16 * crease));
	water = mix(water, pearl.rgb, crease * (0.23 - horizon * 0.15));
	vec2 for_dock = abs((p - vec2(-11.4, 9.3)) * vec2(0.16, 0.10));
	float dock_shade = 1.0 - smoothstep(0.65, 1.4, max(for_dock.x, for_dock.y));
	vec2 for_plane = (p - aircraft_xz - vec2(-0.5, 0.7)) * vec2(0.20, 0.46);
	float plane_shade = exp(-dot(for_plane, for_plane));
	water *= 1.0 - (dock_shade * 0.27 + plane_shade * shadow_weight);
	float lamp = exp(-pow((p.x + 13.0) * 0.31, 2.0) - pow((p.y - 8.0) * 0.15, 2.0));
	water = mix(water, lamplight.rgb, lamp * (0.20 + 0.25 * crease));
	water *= mix(vec3(0.26, 0.39, 0.55), vec3(1.0), smoothstep(0.0, 0.65, daylight));
	vec3 haze = mix(vec3(0.11, 0.18, 0.26), distance_haze.rgb, daylight);
	ALBEDO = mix(water, haze, horizon * mix(0.69, 0.53, basin) + sea_mist * mix(0.28, 0.13, basin));
}
