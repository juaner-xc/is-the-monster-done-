shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;
// 冻结外壳：正面和背面都画，靠 alpha 叠出"厚冰"的层数感。
// 颜色全部走 uniform，材质按实例创建，所以每个敌人可以有自己的融化进度。

uniform vec3 ice_tint : source_color = vec3(0.58, 0.83, 1.0);
uniform vec3 rim_tint : source_color = vec3(0.84, 0.96, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.15;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.68;
uniform float rim_power : hint_range(1.0, 8.0) = 2.4;
// 晶面密度：局部坐标上的锯齿，模拟冰里的层理与裂面。
uniform float facet_density = 6.5;
uniform float facet_alpha : hint_range(0.0, 1.0) = 0.26;
// 0 = 冻住，1 = 化完。敌人解冻时由 Tween 推动这个值。
uniform float melt : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);

	float fx = sin(v_local.x * facet_density + v_local.y * 5.3);
	float fy = sin(v_local.z * facet_density * 0.85 + v_local.y * 3.7);
	float facets = smoothstep(0.55, 0.95, abs(fx * fy));

	float alpha = base_alpha + rim * rim_alpha + facets * facet_alpha;
	alpha *= 1.0 - melt;

	ALBEDO = mix(ice_tint, rim_tint, rim);
	ALPHA = clamp(alpha, 0.0, 1.0);
	EMISSION = rim_tint * (0.10 + rim * 0.5) * (1.0 - melt);
}
