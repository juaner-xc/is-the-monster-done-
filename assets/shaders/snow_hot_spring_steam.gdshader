shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 tint : source_color = vec4(0.89, 0.96, 1.0, 0.33);
varying vec4 particle_tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 sizing = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float angle = INSTANCE_CUSTOM.x;
	mat4 billboard = mat4(
		vec4(cos(angle) * sizing.x, sin(angle) * sizing.x, 0.0, 0.0),
		vec4(-sin(angle) * sizing.y, cos(angle) * sizing.y, 0.0, 0.0),
		vec4(0.0, 0.0, sizing.z, 0.0),
		VIEW_MATRIX * MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = billboard;
	particle_tint = COLOR;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float cloud = noise2(q * 2.9 + vec2(TIME * -0.32, TIME * 0.19));
	cloud = mix(cloud, noise2(q * 6.5 + vec2(TIME * 0.31, TIME * 0.31)), 0.34);
	float veil = (1.0 - smoothstep(0.05, 1.0, dot(q, q))) * smoothstep(0.18, 0.8, cloud);
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
#endif
	vec4 back = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float contact = smoothstep(0.014, 0.6, -back.z / back.w + VERTEX.z);
	ALBEDO = tint.rgb;
	ALPHA = veil * tint.a * particle_tint.a * contact;
}
