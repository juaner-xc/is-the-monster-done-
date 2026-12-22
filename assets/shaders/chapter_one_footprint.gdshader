shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

varying flat vec2 stamp_data;

void vertex() {
	stamp_data = COLOR.ra;
}

float oval(vec2 p, vec2 center, vec2 extents) {
	return length((p - center) / extents);
}

float foot_outline(vec2 p) {
	float pad = oval(p, vec2(-0.09, 0.21), vec2(0.55, 0.54));
	float inner_toe = oval(p, vec2(-0.47, -0.29), vec2(0.20, 0.30));
	float middle_toe = oval(p, vec2(-0.02, -0.44), vec2(0.22, 0.34));
	float outer_toe = oval(p, vec2(0.43, -0.35), vec2(0.20, 0.26));
	return min(min(pad, inner_toe), min(middle_toe, outer_toe));
}

// Finite-difference snow relief adapted from GDQuest Interactive Snow and
// Flyn San's Snow Displacement (MIT; notices under docs/third_party/ch01_snow).
// Local stamp height avoids a high-resolution 800 m terrain mesh.
float compressed_height(vec2 p) {
	return -0.09 * (1.0 - smoothstep(0.48, 1.05, foot_outline(p)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float side_sign = mix(-1.0, 1.0, stamp_data.x);
	p.x *= side_sign;
	float outline = foot_outline(p);
	float remaining = stamp_data.y;
	float edge = mix(0.46, 0.97, remaining);
	float mask = 1.0 - smoothstep(edge - 0.18, edge + 0.08, outline);
	float pressed = 1.0 - smoothstep(0.57, 0.9, outline);
	float rim = smoothstep(0.78, 0.9, outline) * (1.0 - smoothstep(0.99, 1.08, outline));
	float lit_edge = clamp(0.5 - p.y * 0.42 + p.x * 0.18, 0.0, 1.0);
	vec3 compress_color = mix(vec3(0.70, 0.79, 0.85), vec3(0.34, 0.45, 0.53), pressed);
	ALBEDO = mix(compress_color, vec3(0.94, 0.97, 1.0), rim * lit_edge * remaining);
	float step_size = 0.035;
	float dx = (compressed_height(p + vec2(step_size, 0.0)) - compressed_height(p - vec2(step_size, 0.0))) / (2.0 * step_size);
	float dy = (compressed_height(p + vec2(0.0, step_size)) - compressed_height(p - vec2(0.0, step_size))) / (2.0 * step_size);
	vec3 relief_normal = normalize(vec3(-dx * side_sign * remaining, -dy * remaining, 1.0));
	NORMAL_MAP = relief_normal * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = 0.97;
	ALPHA = max(mask * 0.73, rim * 0.48) * remaining;
}
