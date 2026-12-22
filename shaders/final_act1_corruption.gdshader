shader_type spatial;
render_mode unshaded;
uniform vec4 dish_color : source_color = vec4(0.7,0.3,1.0,1.0);
varying vec3 local_point;
void vertex(){
	local_point = VERTEX;
}
void fragment(){
	vec3 p = local_point * 13.0;
	float veins = abs(sin(p.x + sin(p.z * 1.9 + TIME * 1.2) * 1.4) + cos(p.y * 1.8 - p.z));
	float fissure = 1.0 - smoothstep(0.05, 0.28, veins);
	float pulse = 0.5 + 0.5 * sin(TIME * 3.0 + p.y);
	vec3 base = mix(dish_color.rgb * 0.75, vec3(0.075,0.015,0.14), fissure);
	float rim = pow(1.0 - max(0.0,dot(normalize(NORMAL),normalize(VIEW))),2.0);
	ALBEDO = base + vec3(0.22,0.07,0.37)*rim;
	EMISSION = dish_color.rgb * (0.20 + 0.22*pulse) * (1.0-fissure) + rim*vec3(0.28,0.08,0.4);
}
