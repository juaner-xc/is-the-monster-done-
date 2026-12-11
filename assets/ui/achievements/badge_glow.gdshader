shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float radius = length(UV - vec2(0.5));
	float halo = 1.0 - smoothstep(0.18, 0.48, radius);
	COLOR *= vec4(1.0, 0.78, 0.39, halo * 0.22);
}

