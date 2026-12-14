shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Shared additive glow shader.
// u_mode 0 = bright central core, 1 = horizontal light beam, 2 = ground pool.
uniform int u_mode = 0;
uniform float u_time = 0.0;
uniform float u_intensity = 2.0;
uniform vec3 u_color : source_color = vec3(0.30, 0.72, 1.00);

void fragment() {
	vec2 p = UV - 0.5;
	float a = 0.0;
	vec3 col = u_color;

	if (u_mode == 0) {
		float r = length(p) * 2.0;
		float core = exp(-r * r * 42.0) * 3.4;
		float halo = exp(-r * r * 5.5) * 0.85;
		float pulse = 0.88 + 0.12 * sin(u_time * 5.0);
		a = (core + halo) * u_intensity * pulse;
		col = mix(u_color, vec3(1.0), clamp(core * 0.85, 0.0, 1.0));
	} else if (u_mode == 1) {
		float band = exp(-pow(p.y * 40.0, 2.0));
		float falloff = exp(-pow(p.x * 2.5, 2.0) * 1.3);
		float flicker = 0.82 + 0.18 * sin(u_time * 11.0);
		a = band * falloff * u_intensity * flicker;
		col = mix(u_color, vec3(1.0), band * 0.75);
	} else {
		float r = length(p) * 2.0;
		a = exp(-r * r * 4.2) * u_intensity * 0.55;
	}

	ALBEDO = col * a;
	ALPHA = 1.0;
}
