shader_type spatial;
render_mode cull_disabled;

uniform sampler2D basalt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D basalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D basalt_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 pits[4];
varying vec3 world_position;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float near_rim = 0.0;
	for (int index = 0; index < 4; index++) {
		vec4 pit = pits[index];
		if (pit.z > 0.0) {
			vec2 offset = (p - pit.xy) / pit.zw;
			float distance_to_center = length(offset);
			if (distance_to_center < 2.4) {
				float angle = atan(offset.y, offset.x);
				float rim = 1.0 + 0.10 * sin(angle * 3.0)
					+ 0.06 * sin(angle * 7.0 + 0.8);
				if (distance_to_center < rim * 0.97) {
					discard;
				}
				near_rim = max(near_rim, 1.0 - smoothstep(1.08, 2.35, distance_to_center / rim));
			}
		}
	}

	float macro = noise(p * 0.17);
	vec2 uv = p * 0.37 + vec2(macro, noise(p.yx * 0.24)) * 0.23;
	vec3 basalt = texture(basalt_color, uv).rgb;
	ALBEDO = basalt * mix(vec3(0.65, 0.69, 0.76), vec3(0.99, 0.91, 0.84), macro);
	ROUGHNESS = mix(0.73, 0.98, texture(basalt_roughness, uv).r);

	// Project the texture's tangent-space relief onto the horizontal terrain.
	vec3 relief = texture(basalt_normal, uv).xyz * 2.0 - 1.0;
	vec3 world_relief = vec3(relief.x, 0.0, -relief.y);
	vec3 view_relief = mat3(VIEW_MATRIX) * world_relief;
	NORMAL = normalize(NORMAL + 0.36 * (view_relief - NORMAL * dot(view_relief, NORMAL)));

	float field = noise(p * 0.53 + vec2(noise(p * 1.33)) * 0.65);
	float width = mix(0.017, 0.056, noise(p * 0.74));
	float seam = 1.0 - smoothstep(width * 0.22, width, abs(field - 0.52));
	float hot = seam * near_rim * smoothstep(0.23, 0.63, noise(p * 0.38 + 8.0));
	float pulse = 0.84 + 0.16 * sin(TIME * 1.6 + field * 19.0 + p.x * 0.7);
	ALBEDO *= 1.0 - seam * near_rim * 0.55;
	EMISSION = vec3(0.082, 0.023, 0.009) * near_rim
		+ mix(vec3(0.88, 0.12, 0.01), vec3(1.0, 0.55, 0.12), hot) * hot * pulse;
}

