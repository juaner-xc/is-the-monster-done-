shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 ripples[4];
varying vec2 pool_pos;

float view_depth(vec2 uv, float raw_depth, mat4 inverse_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 view = inverse_projection * vec4(ndc, 1.0);
	return -view.z / view.w;
}

void vertex() {
	pool_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = pool_pos;
	float t = TIME;
	vec2 drift = vec2(
		sin(p.x * 3.7 + p.y * 4.5 + t * 1.43) + 0.43 * sin(p.x * 8.0 - p.y * 3.6 - t * 2.0),
		cos(p.x * 3.1 - p.y * 5.1 - t * 1.1) + 0.39 * cos(p.x * 5.3 + p.y * 9.1 + t * 1.8)
	) * 0.21;
	float whitewater = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 offset = p - ripples[i].xy;
		float distance_from_pulse = length(offset);
		float age = ripples[i].z;
		float front = distance_from_pulse - age * 1.95;
		float crest = exp(-abs(front) * 5.2) * ripples[i].w * max(0.0, 1.0 - age * 0.42);
		drift += offset / max(0.07, distance_from_pulse) * sin(front * 21.0) * crest;
		whitewater += max(0.0, cos(front * 22.0)) * crest;
	}

	float screen_depth = view_depth(SCREEN_UV, texture(depth_tex, SCREEN_UV).r, INV_PROJECTION_MATRIX);
	float pool_depth = max(0.0, screen_depth + VERTEX.z);
	vec2 warped_uv = clamp(SCREEN_UV + drift * min(pool_depth, 0.74) * 0.012, vec2(0.001), vec2(0.999));
	float warped_depth = view_depth(warped_uv, texture(depth_tex, warped_uv).r, INV_PROJECTION_MATRIX);
	if (warped_depth + VERTEX.z < 0.014) {
		warped_uv = SCREEN_UV;
	}
	vec3 floor_tint = texture(screen_tex, warped_uv).rgb;
	float deep = 1.0 - exp(-pool_depth * 1.42);
	vec3 mineral = mix(vec3(0.32, 0.68, 0.63), vec3(0.075, 0.39, 0.37), deep);
	vec3 surface = mix(floor_tint, mineral, 0.18 + deep * 0.44);

	vec3 wave_normal = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(drift.x * 0.23, 0.0, drift.y * 0.23));
	float fresnel = pow(1.0 - max(0.0, dot(wave_normal, VIEW)), 3.0);
	float caustic = 1.0 - smoothstep(0.05, 0.20, abs(sin(p.x * 7.1 + p.y * 4.2 + sin(p.y * 4.7 + t) * 0.83)
		+ sin(p.y * 7.7 - p.x * 2.7 - t * 0.67)));
	surface += vec3(0.18, 0.32, 0.25) * caustic * deep * (1.0 - deep) * 0.40;
	surface = mix(surface, vec3(0.65, 0.84, 0.84), fresnel * 0.44);
	float shoreline = (1.0 - smoothstep(0.10, 0.24, pool_depth)) * smoothstep(0.013, 0.065, pool_depth);
	float edge_grain = sin(p.x * 8.1 + p.y * 9.1 + t * 0.92) * sin(p.y * 11.6 - p.x * 3.4 - t * 0.76);
	float edge_detail = smoothstep(-0.12, 0.84, edge_grain);
	surface = mix(surface, vec3(0.80, 0.94, 0.90), shoreline * (0.10 + edge_detail * 0.37));
	surface += vec3(0.47, 0.73, 0.69) * whitewater * 0.39;
	float warm_reflection = exp(-length((p - vec2(-2.8, 2.55)) * vec2(2.1, 0.74)));
	surface += vec3(0.36, 0.23, 0.082) * warm_reflection * (0.53 + 0.47 * sin(p.y * 21.0 + drift.x * 8.0));
	ALBEDO = surface;
	ALPHA = smoothstep(0.001, 0.027, pool_depth);
}
