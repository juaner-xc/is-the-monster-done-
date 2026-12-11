shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 crust_color : source_color = vec4(0.12, 0.075, 0.065, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.25, 0.018, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.67, 0.17, 1.0);
uniform float scale = 0.5;
uniform float flow_speed = 0.04;
uniform float vein_power = 1.8;
uniform float glow_gain = 1.15;
// Radial shoreline in mesh-local units. Other users of the shared shader can omit it.
uniform float pool_radius = 0.0;

varying vec2 world_xz;
varying vec2 local_xz;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	local_xz = VERTEX.xz;
}

void fragment() {
	vec2 p = world_xz * scale;
	float t = TIME * flow_speed;
	float drift = noise2(p * 0.65 + vec2(-t * 0.9, t * 0.55));
	vec2 flow = p + vec2(t, -t * 1.55) + vec2(drift, -drift) * 0.95;
	float plates = mix(noise2(flow), noise2(flow * 2.2 + vec2(23.1, 9.2)), 0.28);
	float vein = pow(1.0 - abs(plates * 2.0 - 1.0), max(vein_power, 0.1));
	float granules = noise2(p * 8.0 + 8.2);
	float pulse = 0.88 + 0.12 * sin(TIME * 1.1 + drift * 6.28);
	float heat = smoothstep(0.53, 0.99, vein) * pulse;

	if (pool_radius > 0.0) {
		float bank = length(local_xz) / pool_radius + (granules - 0.5) * 0.115;
		heat *= 1.0 - smoothstep(0.75, 1.02, bank);
	}

	vec3 crust = crust_color.rgb * mix(0.54, 1.42, granules);
	vec3 molten = mix(hot_color.rgb, core_color.rgb, smoothstep(0.6, 1.0, heat));
	ALBEDO = mix(crust, molten * glow_gain, smoothstep(0.08, 0.71, heat));
	EMISSION = molten * heat * 0.26;
}
