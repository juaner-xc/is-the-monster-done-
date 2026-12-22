shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// 湖岸冰晶：菲涅尔边缘发亮的半透明晶体。

uniform vec4 tint : source_color = vec4(0.38, 0.72, 0.94, 1.0);
uniform vec4 rim_color : source_color = vec4(0.82, 0.95, 1.0, 1.0);
uniform float alpha = 0.86;
uniform float rim_power = 2.0;

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = mix(tint.rgb, rim_color.rgb, f * 0.8);
	ROUGHNESS = 0.07;
	SPECULAR = 0.8;
	METALLIC = 0.0;
	EMISSION = rim_color.rgb * f * 0.32;
	ALPHA = alpha;
}
