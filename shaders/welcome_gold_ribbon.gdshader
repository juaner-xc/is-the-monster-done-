shader_type canvas_item;
render_mode unshaded;

uniform vec4 gold : source_color = vec4(0.91, 0.77, 0.47, 1.0);
uniform vec4 highlight : source_color = vec4(1.0, 0.94, 0.77, 1.0);
uniform float phase = 0.0;
uniform float clock = 0.0;

void fragment() {
	float edge = 1.0 - smoothstep(0.23, 0.50, abs(UV.y - 0.5));
	float ends = smoothstep(0.0, 0.13, UV.x) * smoothstep(0.0, 0.13, 1.0 - UV.x);
	float gleam = 0.5 + 0.5 * sin(UV.x * 10.0 - clock * 0.66 + phase);
	float breath = 0.88 + 0.12 * sin(clock * 1.15 + phase);
	COLOR = vec4(mix(gold.rgb, highlight.rgb, gleam * 0.48), COLOR.a * edge * ends * breath);
}
