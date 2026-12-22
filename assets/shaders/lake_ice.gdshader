shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// 第一章冰湖：PBR 冰面贴图（CC0 tevy.dev Lake Ice）+ 深度渐变 + 薄冰区 + 踩踏裂纹 + 破洞。
// UV = 湖面局部 xz（米）；UV2.x = 岸线有符号距离（湖内为负）；UV2.y = 0 湖心 → 1 岸边。

uniform sampler2D ice_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_orm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 deep_color : source_color = vec4(0.035, 0.20, 0.40, 1.0);
uniform vec4 mid_color : source_color = vec4(0.12, 0.43, 0.66, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.46, 0.74, 0.88, 1.0);
uniform vec4 crack_color : source_color = vec4(0.90, 0.97, 1.0, 1.0);
uniform vec4 snow_color : source_color = vec4(0.90, 0.95, 0.98, 1.0);

uniform float tile_size = 3.2;
uniform float deep_distance = 21.0;
uniform float ice_alpha_deep = 0.88;
uniform float thin_alpha = 0.80;

uniform vec4 cracks[20];      // xy = 局部坐标, z = 半径, w = 强度
uniform vec4 holes[8];        // xy = 局部坐标, z = 半径, w = 张开度 0..1
uniform vec4 thin_zones[6];   // xy = 局部坐标, z = 半径, w = 强度

varying float v_shore;
varying vec2 v_p;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n + 17.13));
}

// F2 - F1 近似到 Voronoi 边界的距离
float voro_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

void vertex() {
	v_p = UV;
	v_shore = UV2.x;
}

void fragment() {
	vec2 p = v_p;
	float shore_d = v_shore;
	float inside = max(-shore_d, 0.0);
	float depth_t = smoothstep(0.0, deep_distance, inside);

	// ---- 破洞：直接镂空，露出下方深水层 ----
	float rim_glow = 0.0;
	float hole_crack = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 h = holes[i];
		if (h.w <= 0.001) {
			break;
		}
		vec2 rel = p - h.xy;
		float d = length(rel);
		if (d > h.z * 2.7) {
			continue;
		}
		float ang = atan(rel.y, rel.x);
		float jag = 1.0 + 0.09 * sin(ang * 5.0 + float(i) * 2.1) + 0.05 * sin(ang * 9.0 - float(i) * 1.3);
		float rr = h.z * jag * mix(0.42, 1.0, clamp(h.w, 0.0, 1.0));
		if (d < rr) {
			discard;
		}
		float lip = 1.0 - smoothstep(0.0, 0.34, d - rr);
		rim_glow = max(rim_glow, lip * clamp(h.w * 2.0, 0.0, 1.0));
		float spokes = abs(fract(ang / 6.2831853 * 12.0 + 0.35 * sin(ang * 3.0 + float(i))) - 0.5) * 2.0;
		float line = (1.0 - smoothstep(0.0, 0.16, spokes)) * (1.0 - smoothstep(rr * 0.9, rr * 2.3, d)) * smoothstep(rr, rr + 0.08, d);
		hole_crack = max(hole_crack, line * clamp(h.w * 1.5, 0.0, 1.0));
	}

	// ---- 冰面底色：岸边浅青 → 湖心深蓝 ----
	vec2 tuv = p / tile_size;
	vec3 tex = texture(ice_color, tuv).rgb;
	vec3 orm = texture(ice_orm, tuv).rgb;
	vec3 ntex = texture(ice_normal, tuv).rgb;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	float tex_frost = smoothstep(0.34, 0.70, lum);

	vec3 ice = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.0, 0.40, depth_t));
	ice = mix(ice, deep_color.rgb, smoothstep(0.32, 1.0, depth_t));
	vec3 col = ice * (0.74 + 0.62 * lum);
	col = mix(col, snow_color.rgb * 0.96, tex_frost * 0.58);

	// ---- 湖面天然大裂纹（Voronoi 边） ----
	vec2 wq = p * 0.26 + vec2(sin(p.y * 0.31), cos(p.x * 0.27)) * 0.55;
	float nat = 1.0 - smoothstep(0.0, 0.05, voro_edge(wq));
	float nat_mask = 0.45 + 0.35 * sin(p.x * 0.9 + p.y * 0.7 + 1.3);
	col = mix(col, crack_color.rgb, clamp(nat * nat_mask, 0.0, 1.0) * 0.42);

	// ---- 薄冰危险区：更透更暗 + 密集碎裂纹 ----
	float thin = 0.0;
	for (int i = 0; i < 6; i++) {
		vec4 z = thin_zones[i];
		if (z.w <= 0.001) {
			break;
		}
		float d = length(p - z.xy);
		float m = (1.0 - smoothstep(z.z * 0.30, z.z, d)) * z.w;
		thin = max(thin, m);
	}
	if (thin > 0.01) {
		vec2 tq = p * 0.62 + vec2(3.7, 1.9);
		float fine = 1.0 - smoothstep(0.0, 0.085, voro_edge(tq));
		float fine2 = 1.0 - smoothstep(0.0, 0.035, abs(voro_edge(tq * 1.7 + 5.0) - 0.05));
		col = mix(col, col * vec3(0.72, 0.84, 1.0) + vec3(0.0, 0.015, 0.045), thin * 0.62);
		col = mix(col, crack_color.rgb, clamp(fine * 0.72 + fine2 * 0.45, 0.0, 1.0) * thin * 0.82);
	}

	// ---- 踩踏裂纹 ----
	float crack_glow = 0.0;
	float crack_halo = 0.0;
	for (int i = 0; i < 20; i++) {
		vec4 c = cracks[i];
		if (c.w <= 0.001) {
			break;
		}
		vec2 rel = p - c.xy;
		float r = c.z;
		float d = length(rel);
		if (d > r * 1.35) {
			continue;
		}
		float ang = atan(rel.y, rel.x);
		float nd = d / r;
		float spokes = abs(fract(ang / 6.2831853 * 7.0 + 0.22 * sin(ang * 3.0 + float(i) * 1.7)) - 0.5) * 2.0;
		float spoke_line = (1.0 - smoothstep(0.0, 0.15 * (0.45 + nd), spokes)) * (1.0 - smoothstep(0.50, 1.25, nd));
		float ring = 1.0 - smoothstep(0.0, 0.075, abs(d - r * 0.52 + 0.05 * r * sin(ang * 8.0 + float(i))));
		ring *= 1.0 - smoothstep(0.80, 1.05, nd);
		float core = 1.0 - smoothstep(0.0, 0.22, nd);
		float g = max(max(spoke_line, ring * 0.9), core * 0.7) * c.w;
		crack_glow = max(crack_glow, g);
		crack_halo = max(crack_halo, (1.0 - smoothstep(0.1, 1.15, nd)) * c.w);
	}
	col *= 1.0 - 0.24 * crack_halo;
	col = mix(col, crack_color.rgb, clamp(crack_glow + hole_crack * 0.85, 0.0, 1.0) * 0.92);
	col = mix(col, vec3(0.93, 0.98, 1.0), rim_glow * 0.9);

	// ---- 岸边积雪与雪檐（延伸到岸上的冰裙也盖成雪） ----
	float drift_noise = sin(p.x * 0.9 + sin(p.y * 0.6) * 1.7) * 0.5 + 0.5;
	float drift = 1.0 - smoothstep(0.0, 2.2 + drift_noise * 3.0, inside);
	drift *= clamp(0.5 + 0.5 * sin(p.y * 1.7 + p.x * 0.8), 0.0, 1.0) * 0.85;
	float edge_noise = sin(p.x * 1.3 + p.y * 0.9) * 0.30 + sin(p.y * 2.7 - p.x * 1.1) * 0.16;
	float edge_snow = smoothstep(-1.35 + edge_noise, -0.05 + edge_noise * 0.4, shore_d);
	vec3 snow = snow_color.rgb * (0.93 + 0.05 * sin(p.x * 3.1 + p.y * 2.3));
	float snow_mask = clamp(edge_snow * 0.94 + drift * 0.55, 0.0, 1.0);
	col = mix(col, snow, snow_mask);

	// ---- 输出 ----
	ALBEDO = col;
	float alpha = mix(ice_alpha_deep, 0.965, smoothstep(0.0, 0.55, depth_t));
	alpha = mix(alpha, thin_alpha, thin * 0.65);
	alpha = mix(alpha, 1.0, clamp(snow_mask + rim_glow * 0.8 + crack_glow * 0.35, 0.0, 1.0));
	ALPHA = alpha;
	float rough = mix(0.05 + 0.30 * orm.g, 0.62, snow_mask);
	ROUGHNESS = mix(rough, 0.46, thin * 0.5);
	SPECULAR = 0.62;
	METALLIC = 0.0;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), ntex, 0.78 - 0.4 * snow_mask);
	NORMAL_MAP_DEPTH = 1.15;
}
