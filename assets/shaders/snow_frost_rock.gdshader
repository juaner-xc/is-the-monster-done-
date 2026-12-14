shader_type spatial;

uniform vec4 ice_blue : source_color = vec4(0.47, 0.61, 0.68, 1.0);
uniform vec4 frost_white : source_color = vec4(0.78, 0.86, 0.90, 1.0);

varying vec3 rock_position;

void vertex() {
	vec3 p = VERTEX;
	float contour = sin(p.x * 9.0 + p.y * 7.0) * sin(p.z * 11.0 - p.y * 6.0);
	VERTEX += NORMAL * (contour * 0.051 + sin(p.x * 22.0 + p.z * 10.0) * 0.013);
	rock_position = VERTEX;
}

void fragment() {
	vec3 p = rock_position;
	float layers = sin(p.y * 49.0 + sin(p.x * 10.0 + p.z * 12.0) * 2.0);
	float frost_edge = 0.075 + 0.080 * sin(p.x * 10.0 + p.z * 8.0)
		+ 0.040 * sin(p.z * 28.0 - p.x * 25.0);
	float cap = smoothstep(frost_edge - 0.19, frost_edge + 0.15, p.y);
	vec3 ice = ice_blue.rgb * (0.95 + 0.05 * layers * layers);
	vec3 snow = frost_white.rgb * (0.97 + 0.03 * sin(p.x * 48.0) * sin(p.z * 54.0));
	ALBEDO = mix(ice, snow, cap);
	ROUGHNESS = mix(0.37, 0.88, cap);
	SPECULAR = 0.24;
}
