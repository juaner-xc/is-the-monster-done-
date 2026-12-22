shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform float progress = 0.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 5.0;
	float t = progress;
	float r = mix(0.5, 2.0, 1.0 - pow(1.0 - t, 2.0));
	float d = length(p);
	float w = mix(0.09, 0.035, t);
	float ring = 1.0 - smoothstep(w * 0.45, w, abs(d - r));
	float echo = (1.0 - smoothstep(0.035, 0.07, abs(d - r * 0.8))) * 0.45;
	float a = mod(atan(p.y, p.x) + 0.392699, 0.785398) - 0.392699;
	float along = d * cos(a);
	float across = abs(d * sin(a));
	float u = (along - r - w) / max(0.12, 0.5 * (1.0 - t));
	float spikes = step(0.0, u) * step(u, 1.0) * (1.0 - smoothstep(0.015, max(0.02, 0.13 * (1.0-u)), across));
	float core = (1.0 - smoothstep(0.12, 0.27, d)) * max(0.0, 1.0 - t * 4.0);
	ALBEDO = mix(vec3(1.0, 0.35, 0.08), vec3(1.0, 0.95, 0.72), core);
	ALPHA = clamp(max(max(ring, echo), max(spikes, core)) * (1.0 - t), 0.0, 1.0);
}
