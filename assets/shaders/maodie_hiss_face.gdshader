shader_type spatial;
render_mode cull_disabled;

uniform sampler2D face_mask : source_color, filter_linear, repeat_disable;
uniform sampler2D hiss_face : source_color, filter_linear, repeat_disable;
uniform vec4 face_tint : source_color = vec4(1.0);

void fragment() {
	vec4 neutral = texture(face_mask, UV) * face_tint;
	// Fit the open mouth around the original nose and feather it into the cheeks.
	vec2 expression_uv = (UV - vec2(0.515, 0.585)) * vec2(1.32, 1.55) + vec2(0.53, 0.425);
	vec4 expression = texture(hiss_face, expression_uv);
	float muzzle = 1.0 - smoothstep(0.70, 1.0,
		length((UV - vec2(0.515, 0.68)) / vec2(0.245, 0.245)));
	muzzle *= smoothstep(0.412, 0.466, expression_uv.y);
	vec3 fur = expression.rgb * vec3(1.02, 1.06, 1.03);
	ALBEDO = mix(neutral.rgb, fur, muzzle * smoothstep(0.35, 0.9, expression.a));
	ALPHA = neutral.a;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
