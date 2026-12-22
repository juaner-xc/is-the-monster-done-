shader_type canvas_item;
// 落水时的屏幕蓝色滤镜：中心淡、四周浓，带水波明暗。

uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge = smoothstep(0.22, 0.86, length((uv - 0.5) * vec2(1.0, 0.82)));
	float wave = 0.5 + 0.5 * sin(uv.y * 20.0 + TIME * 1.7 + sin(uv.x * 8.0 + TIME * 0.8) * 1.4);
	vec3 col = mix(vec3(0.04, 0.26, 0.48), vec3(0.10, 0.46, 0.70), wave * 0.32 + uv.y * 0.30);
	float a = strength * (0.24 + edge * 0.44);
	COLOR = vec4(col, a);
}
