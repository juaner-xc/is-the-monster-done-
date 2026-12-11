shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D smoke_mask : repeat_disable, filter_linear;
varying vec4 particle_color;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float angle = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = mat4(
		vec4(cos(angle) * size.x, sin(angle) * size.x, 0.0, 0.0),
		vec4(-sin(angle) * size.y, cos(angle) * size.y, 0.0, 0.0),
		vec4(0.0, 0.0, size.z, 0.0),
		VIEW_MATRIX * MODEL_MATRIX[3]
	);
	particle_color = COLOR;
}

void fragment() {
	// The original alpha contains the cloud detail. Lighten its baked smoke RGB for steam.
	float density = texture(smoke_mask, UV).a;
	vec3 shaded_edge = vec3(0.67, 0.75, 0.80);
	vec3 white_core = vec3(0.99, 0.99, 0.98);
	ALBEDO = mix(shaded_edge, white_core, smoothstep(0.05, 0.60, density)) * particle_color.rgb;
	ALPHA = min(density * 1.2, 1.0) * particle_color.a;
}
