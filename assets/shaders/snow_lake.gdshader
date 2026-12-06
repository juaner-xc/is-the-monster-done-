shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;

uniform vec4 deep_water : source_color = vec4(0.067, 0.218, 0.325, 1.0);
uniform vec4 shallow_water : source_color = vec4(0.157, 0.48, 0.56, 1.0);
uniform vec4 sky_glint : source_color = vec4(0.49, 0.71, 0.80, 1.0);
uniform vec4 shore_ice : source_color = vec4(0.66, 0.83, 0.90, 1.0);

varying vec2 lake_position;

void vertex() {
	lake_position = VERTEX.xz;
}

void fragment() {
	vec2 p = lake_position;
	float shore = UV.x + 0.29 * sin(p.x * 1.1 + p.y * 0.67)
		+ 0.14 * sin(p.x * 2.7 - p.y * 1.7);
	float depth = 1.0 - smoothstep(-16.0, -0.35, shore);
	float wave = sin(p.y * 3.0 + p.x * 0.31 + sin(p.x * 0.43 + TIME * 0.8) - TIME * 1.5);
	float cross_wave = sin(p.x * 1.55 + p.y * 1.76 + TIME * 1.12);
	float sky = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 color = mix(shallow_water.rgb, deep_water.rgb, depth);
	color = mix(color, sky_glint.rgb, sky * 0.55);
	color += (0.027 * wave + 0.017 * cross_wave) * vec3(0.52, 0.84, 1.0);
	float reflection = smoothstep(0.87, 1.0, wave) * smoothstep(0.1, 0.92, cross_wave);
	color = mix(color, sky_glint.rgb, reflection * (0.10 + sky * 0.19));
	float edge_ice = smoothstep(-1.5, -0.10, shore);
	float ice_grain = sin(p.x * 6.3 + p.y * 5.0) * sin(p.x * 3.8 - p.y * 7.2);
	color = mix(color, shore_ice.rgb * (0.91 + ice_grain * 0.10), edge_ice * 0.87);
	float rim = smoothstep(-0.34, -0.12, shore) * (1.0 - smoothstep(-0.12, 0.16, shore));
	ALBEDO = mix(color, shore_ice.rgb, rim * 0.48);
	ALPHA = 1.0 - smoothstep(-0.04, 0.60, shore);
}
