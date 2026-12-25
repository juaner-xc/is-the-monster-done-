shader_type canvas_item;
render_mode unshaded;
// 欢迎界面 · 环境泛光层
// 深褐墨色底 + 随呼吸缓慢明灭的暖色光池，让光带与光尘像从空气里长出来。

uniform float clock = 0.0;
uniform float glow = 1.0;

void fragment() {
	// 以 720 高为单位的中心坐标，横向按 16:9 展开
	vec2 p = (UV - vec2(0.5)) * vec2(1280.0, 720.0) / 720.0;

	vec3 ink = mix(vec3(0.022, 0.018, 0.014), vec3(0.050, 0.038, 0.026), smoothstep(-0.22, 0.95, p.y));
	vec3 warm = vec3(0.140, 0.092, 0.045);
	vec3 amber = vec3(0.100, 0.061, 0.026);

	// 标题背后的中央暖光
	float r = length(p * vec2(1.0, 1.22));
	float halo = exp(-r * r * 2.45);
	// 光带附近的横向光池
	vec2 tp = (p - vec2(-0.16, -0.60)) * vec2(0.42, 1.0);
	float top_pool = exp(-dot(tp, tp) * 3.6);
	vec2 bp = (p - vec2(0.05, 0.70)) * vec2(0.44, 1.0);
	float bot_pool = exp(-dot(bp, bp) * 4.4);

	float breath = 0.86 + 0.14 * sin(clock * 0.55);
	float breath2 = 0.82 + 0.18 * sin(clock * 0.42 + 1.3);
	vec3 col = ink;
	col += warm * halo * glow * breath * 0.50;
	col += amber * (top_pool * 0.9 + bot_pool * 0.5) * glow * breath2;

	// 边缘压暗，让视线收在标题上
	float vig = smoothstep(0.58, 1.28, length((UV - vec2(0.5)) * vec2(1.5, 1.0)));
	col *= 1.0 - 0.50 * vig;
	COLOR = vec4(col, COLOR.a);
}
