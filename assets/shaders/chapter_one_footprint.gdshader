shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;

varying flat vec2 stamp_data;

void vertex() {
	stamp_data = COLOR.ra;
}

float oval(vec2 p, vec2 center, vec2 extents) {
	return length((p - center) / extents);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= mix(-1.0, 1.0, stamp_data.x);
	float pad = oval(p, vec2(-0.09, 0.21), vec2(0.55, 0.54));
	float inner_toe = oval(p, vec2(-0.47, -0.29), vec2(0.20, 0.30));
	float middle_toe = oval(p, vec2(-0.02, -0.44), vec2(0.22, 0.34));
	float outer_toe = oval(p, vec2(0.43, -0.35), vec2(0.20, 0.26));
	float outline = min(min(pad, inner_toe), min(middle_toe, outer_toe));
	float remaining = stamp_data.y;
	float edge = mix(0.46, 0.97, remaining);
	float mask = 1.0 - smoothstep(edge - 0.18, edge + 0.08, outline);
	float pressed = 1.0 - smoothstep(0.57, 0.9, outline);
	ALBEDO = mix(vec3(0.61, 0.70, 0.77), vec3(0.24, 0.34, 0.43), pressed);
	ROUGHNESS = 1.0;
	ALPHA = mask * remaining * 0.68;
}
