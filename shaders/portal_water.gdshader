shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

// Opaque animated blue water filling the portal mouth:
// flowing fbm body, concentric ripples, caustic sparkles, bright rim.

uniform vec4 shallow_color : source_color = vec4(0.30, 0.68, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.02, 0.14, 0.50, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.80, 0.94, 1.0, 1.0);
uniform float flow_speed : hint_range(0.0, 2.0) = 0.35;
uniform float ripple_scale : hint_range(4.0, 40.0) = 14.0;
uniform float brightness : hint_range(0.0, 3.0) = 1.15;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(11.3, 7.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float t = TIME * flow_speed;

	// flowing water body
	float w1 = fbm(uv * 3.0 + vec2(t * 0.9, -t * 0.6));
	float w2 = fbm(uv * 5.5 - vec2(t * 0.7, t * 1.1) + w1);
	float body = mix(0.35, 1.0, w1 * 0.6 + w2 * 0.4);

	// concentric ripples spreading outward
	float rip = sin(r * ripple_scale - t * 4.0) * 0.5 + 0.5;
	rip *= smoothstep(1.0, 0.15, r);
	body += rip * 0.22;

	// caustic-like sparkles
	float spark = pow(max(0.0, w2), 3.0) * 1.4;

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(body, 0.0, 1.0));
	col += highlight_color.rgb * spark * 0.8;
	col += shallow_color.rgb * smoothstep(0.80, 1.0, r) * 0.35;

	// circular mask: nothing renders outside the disc, soft antialiased rim
	ALPHA = 1.0 - smoothstep(0.90, 0.985, r);

	ALBEDO = col * brightness;
	EMISSION = col * brightness * 0.55;
}
