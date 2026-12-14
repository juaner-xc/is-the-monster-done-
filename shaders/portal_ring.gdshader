shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Crackling blue energy ring with turbulent electric filaments.
uniform float u_time = 0.0;
uniform vec3 u_core_color : source_color = vec3(0.80, 0.96, 1.00);
uniform vec3 u_edge_color : source_color = vec3(0.05, 0.42, 1.00);
uniform float u_intensity = 2.6;
uniform float u_ring_radius = 0.36;
uniform float u_ring_width = 0.030;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float t = u_time;

	// Angular turbulence makes the ring wobble like an electric arc.
	float warp = fbm(vec2(ang * 3.0, t * 1.5));
	float fine = fbm(vec2(ang * 16.0 + t * 2.2, r * 9.0 - t * 3.0));
	float rr = u_ring_radius + (warp - 0.5) * 0.048 + (fine - 0.5) * 0.020;

	float d = abs(r - rr);
	float ring = exp(-pow(d / u_ring_width, 2.0) * 2.6);

	// Bright crackling filaments running along the ring.
	float fil = pow(max(0.0, fbm(vec2(ang * 24.0 - t * 3.4, t * 2.1)) - 0.42), 2.0) * 11.0;
	ring *= (1.0 + fil);

	// A few forked bolts jumping inward from the ring.
	float bolt = 0.0;
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float focus = cos(ang - (t * 0.7 + fk * 2.1));
		float strand = pow(max(0.0, focus), 90.0);
		float jag = fbm(vec2(ang * 30.0 + fk * 7.0, r * 22.0 - t * 6.0));
		bolt += strand * smoothstep(0.14, u_ring_radius, r) * (0.35 + jag * 0.9);
	}

	// Plasma haze inside the portal and spark spray outside.
	float haze = fbm(vec2(uv * 7.5 + vec2(t * 0.35, -t * 0.5)));
	float inner = smoothstep(0.40, 0.08, r) * pow(haze, 3.2) * 0.55;
	float spray = smoothstep(u_ring_radius + 0.01, u_ring_radius + 0.20, r)
			* pow(fbm(vec2(ang * 10.0, r * 14.0 - t * 1.4)), 3.0) * 1.7;
	spray *= smoothstep(0.52, 0.30, r);

	float a = (ring * 1.35 + inner * 0.45 + spray * 0.9 + bolt * 0.55) * u_intensity;
	vec3 col = mix(u_edge_color, u_core_color, clamp(ring * 0.9 + bolt * 0.5 + inner, 0.0, 1.0));

	ALBEDO = col * a;
	ALPHA = 1.0;
}
