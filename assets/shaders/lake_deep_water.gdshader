shader_type spatial;
render_mode unshaded, cull_disabled;
// 冰层下方的深水：透过半透明冰面与破洞看到，提供深度感与微光。

uniform vec4 deep_color : source_color = vec4(0.025, 0.13, 0.26, 1.0);
uniform vec4 teal_color : source_color = vec4(0.06, 0.34, 0.48, 1.0);

varying vec2 v_p;

void vertex() {
	v_p = UV;
}

void fragment() {
	vec2 p = v_p;
	float t = TIME;
	float w1 = sin(p.x * 1.7 + p.y * 1.3 + t * 0.9) * sin(p.y * 2.1 - p.x * 0.8 - t * 0.6);
	float w2 = sin(p.x * 3.3 - p.y * 2.7 + t * 1.4 + sin(p.y * 1.1 + t * 0.5) * 1.5);
	vec3 col = mix(deep_color.rgb, teal_color.rgb, 0.34 + 0.28 * w1);
	col += vec3(0.10, 0.24, 0.30) * smoothstep(0.55, 0.95, w2) * 0.32;
	ALBEDO = col;
}
