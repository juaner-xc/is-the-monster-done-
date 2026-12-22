shader_type spatial;
render_mode cull_disabled;

uniform sampler2D source_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 winter_tint : source_color = vec4(0.32, 0.43, 0.42, 1.0);
uniform vec4 snow_color : source_color = vec4(0.91, 0.96, 1.0, 1.0);
uniform float model_base = 0.0;
uniform float model_height = 1.0;
uniform bool foliage = false;
uniform bool alpha_cutout = false;
varying vec3 local_pos;
varying vec3 world_normal;

void vertex() {
	local_pos = VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 tex = texture(source_texture, UV);
	if (alpha_cutout && tex.a < 0.2) {
		discard;
	}
	float h = clamp((local_pos.y - model_base) / max(model_height, 0.001), 0.0, 1.0);
	float breakup = sin(local_pos.x * 12.0 + local_pos.z * 7.0) * sin(local_pos.z * 13.0 - local_pos.y * 8.0);
	float up = max(normalize(world_normal).y, 0.0);
	float snow = smoothstep(0.35, 0.65, h + up * 0.27 + breakup * 0.07);
	if (foliage) {
		snow = smoothstep(0.30, 0.68, h + abs(up) * 0.12 + breakup * 0.10);
	}
	float luminance = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 cold = mix(winter_tint.rgb * (0.66 + luminance * 0.65), tex.rgb * vec3(0.65, 0.76, 0.82), 0.23);
	vec3 frost = snow_color.rgb * (0.93 + 0.07 * luminance + 0.025 * breakup);
	ALBEDO = mix(cold, frost, snow);
	ROUGHNESS = 0.92;
	SPECULAR = 0.18;
}
