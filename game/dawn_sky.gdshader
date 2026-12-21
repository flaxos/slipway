shader_type sky;

uniform float daylight : hint_range(0.0, 1.0) = 0.66;
uniform float sea_mist : hint_range(0.0, 1.0) = 0.0;
uniform vec4 upper : source_color = vec4(0.34, 0.62, 0.68, 1.0);
uniform vec4 lower : source_color = vec4(0.91, 0.75, 0.61, 1.0);
uniform vec4 sun_tint : source_color = vec4(1.0, 0.89, 0.67, 1.0);

void sky(){
	vec3 to_sun = normalize(vec3(-0.42, 0.13, -0.9));
	float glow = pow(max(dot(EYEDIR, to_sun), 0.0), 8.0);
	float sun_disk = smoothstep(0.9981, 0.9987, dot(EYEDIR, to_sun));
	vec3 air = mix(lower.rgb, upper.rgb, smoothstep(-0.035, 0.43, EYEDIR.y));
	air = mix(air, sun_tint.rgb, glow * 0.24 + sun_disk * 0.67);
	vec3 night_air = mix(vec3(0.11, 0.17, 0.25), vec3(0.022, 0.048, 0.092), smoothstep(-0.008, 0.65, EYEDIR.y));
	float dawn = smoothstep(0.03, 0.73, daylight);
	COLOR = mix(night_air, air, dawn);
	COLOR = mix(COLOR, vec3(0.43, 0.48, 0.48), sea_mist * 0.38);
}
