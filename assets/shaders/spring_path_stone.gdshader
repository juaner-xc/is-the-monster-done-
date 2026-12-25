shader_type spatial;
render_mode cull_disabled;
uniform sampler2D source_texture : source_color, filter_linear_mipmap;
uniform float model_base = 0.0;
uniform float model_height = 1.0;
varying vec3 local_pos;
varying vec3 world_pos;
void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 tex = texture(source_texture, UV).rgb;
	float value = dot(tex, vec3(0.299, 0.587, 0.114));
	float h = clamp((local_pos.y - model_base) / max(model_height, 0.001), 0.0, 1.0);
	float patch = sin(world_pos.x * 4.8 + world_pos.z * 3.1) * sin(world_pos.z * 5.3 - world_pos.x * 1.7);
	float fine = sin(world_pos.x * 18.2) * sin(world_pos.z * 19.7);
	float frost = smoothstep(0.53, 0.87, patch * 0.44 + h * 0.52 + fine * 0.07);
	float buried = 1.0 - smoothstep(0.08, 0.31, h);
	vec3 stone = vec3(0.30, 0.39, 0.45) * (0.72 + value * 0.7 + patch * 0.08);
	ALBEDO = mix(stone, vec3(0.77, 0.86, 0.92), max(frost * 0.76, buried * 0.66));
	ROUGHNESS = 0.95;
	SPECULAR = 0.14;
}
