shader_type spatial;
// 湖岸岩石：在 CC0 岩石贴图基础上加冷色调，并在朝上的面自然覆雪。

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 rock_tint : source_color = vec4(0.86, 0.94, 1.08, 1.0);
uniform vec4 snow_color : source_color = vec4(0.90, 0.95, 0.98, 1.0);
uniform float snow_amount = 0.55;
uniform float snow_keep = 0.0;

varying vec3 v_world_normal;
varying vec3 v_local;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local = VERTEX;
}

void fragment() {
	// 原始岩石贴图偏暗，提亮中间调并压向灰蓝，融入雪原的冷色调
	vec3 base = pow(texture(albedo_tex, UV).rgb, vec3(0.52)) * 1.42 * rock_tint.rgb;
	base = max(base, vec3(0.26, 0.31, 0.38));
	float n = sin(v_local.x * 7.0 + v_local.z * 5.0) * sin(v_local.z * 6.0 - v_local.y * 8.0) * 0.14;
	float up = v_world_normal.y + n;
	float snow = smoothstep(0.58 - snow_amount * 0.30, 0.86, up);
	// 石头原本自带的积雪（贴图高亮处）保留，不额外染色
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	snow = max(snow, snow_keep * smoothstep(0.42, 0.66, lum));
	ALBEDO = mix(base, snow_color.rgb, snow);
	ROUGHNESS = mix(texture(orm_tex, UV).g, 0.9, snow);
	SPECULAR = mix(0.35, 0.2, snow);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.85;
}
