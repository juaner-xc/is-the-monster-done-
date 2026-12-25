shader_type canvas_item;
render_mode unshaded;

// Preserve the original paper fibers, soften the yellow cast and edge contrast.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	// Crop the torn transparent outline from the existing achievement paper.
	vec4 paper = texture(TEXTURE, mix(vec2(0.055), vec2(0.945), UV));
	float lightness = dot(paper.rgb, vec3(0.299, 0.587, 0.114));
	float grain = (hash(floor(UV * vec2(1920.0, 1080.0))) - 0.5) * 0.021;
	vec3 tint = vec3(0.910, 0.851, 0.729);
	float edge = pow(abs(UV.x * 2.0 - 1.0), 6.0) + pow(abs(UV.y * 2.0 - 1.0), 6.0);
	float detail = (lightness - 0.72) * 0.35 + grain - edge * 0.022;
	COLOR = vec4(clamp(tint + detail, 0.0, 1.0), 1.0);
}
