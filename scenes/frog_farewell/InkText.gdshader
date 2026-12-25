shader_type canvas_item;
render_mode unshaded;

// Very faint dry-ink variation; preserve the glyph coverage and antialiasing.
void fragment() {
	float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	vec4 ink = COLOR;
	ink.rgb *= mix(0.96, 1.035, grain);
	COLOR = ink;
}
