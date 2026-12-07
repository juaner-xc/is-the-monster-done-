shader_type spatial;
render_mode cull_disabled;

uniform sampler2D face_mask : source_color, filter_linear, repeat_disable;
uniform sampler2D hiss_face : source_color, filter_linear, repeat_disable;

void fragment() {
	// Bring the eyes up and spread the cheeks across the curved face mesh.
	vec2 expression_uv = UV * vec2(0.68, 0.69) + vec2(0.175, 0.183);
	vec4 expression = texture(hiss_face, expression_uv);

	// Continue the photo's fur toward the crown without showing its cutout edge.
	vec2 forehead_uv = vec2(mix(0.44, 0.59, UV.x), mix(0.290, 0.321, UV.y));
	vec3 forehead = texture(hiss_face, forehead_uv).rgb;
	float photo_coverage = smoothstep(0.25, 0.93, expression.a) * smoothstep(0.055, 0.20, UV.y);
	ALBEDO = mix(forehead, expression.rgb, photo_coverage);

	vec2 mask_uv = UV * vec2(0.84, 0.86) + vec2(0.08, 0.075);
	float side_feather = smoothstep(0.0, 0.065, min(UV.x, 1.0 - UV.x));
	ALPHA = texture(face_mask, mask_uv).a * side_feather;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
