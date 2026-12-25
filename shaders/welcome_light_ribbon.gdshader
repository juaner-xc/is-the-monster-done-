shader_type canvas_item;
render_mode blend_add, unshaded;
// 欢迎界面 · 光带层
// 不是描边曲线，而是会呼吸的魔法光：细而柔和的芯线 + 沿轨迹流动的明暗
// + 贴着光带的丝状薄雾 + 融进背景的泛光。三条光带共用一套曲线函数，
// 与 welcome_light_dust.gdshader 中的定义保持一致。

uniform float clock = 0.0;
uniform float reveal = 0.0; // 0..1 光带自标题中央向两侧生长
uniform float energy = 1.0;
uniform float converge = 0.0; // 0..1 尾声收拢并融进标题

const vec3 CORE_COL = vec3(1.00, 0.92, 0.74);
const vec3 MID_COL = vec3(0.94, 0.71, 0.39);
const vec3 DEEP_COL = vec3(0.62, 0.37, 0.15);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// 上方主光带 / 伴光带 / 下方托底光带：baseY, amp, phase, speed
vec4 ribbon_params(float i) {
	if (i < 0.5) { return vec4(146.0, 41.0, 2.46, 1.00); }
	if (i < 1.5) { return vec4(190.0, 28.0, 0.35, 0.78); }
	return vec4(575.0, 37.0, -1.95, 0.86);
}

float ribbon_y(float s, float t, float i, float pull) {
	vec4 prm = ribbon_params(i);
	float ang = s * TAU;
	float slow = vnoise(vec2(s * 2.4 + i * 7.3, t * 0.065 + i * 3.1)) - 0.5;
	float mid = vnoise(vec2(s * 5.0 + i * 2.7 + 11.0, t * 0.10 + 4.0)) - 0.5;
	float wave = sin(ang * 1.12 + prm.z + t * 0.15 * prm.w)
		+ 0.34 * sin(ang * 2.05 - prm.z * 1.3 + t * 0.11 * prm.w);
	float y = prm.x + prm.y * (0.62 * wave + 1.30 * slow + 0.60 * mid);
	return mix(y, 360.0, pull * 0.72);
}

void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	float t = clock;
	vec3 col = vec3(0.0);
	float span = 1.0 - 0.50 * converge;
	float s = (p.x - 640.0) / (1280.0 * span) + 0.5;
	if (s > -0.03 && s < 1.03) {
		float across = abs(s - 0.5) * 2.0;
		float edge = smoothstep(0.0, 0.17, s) * smoothstep(0.0, 0.17, 1.0 - s);
		for (int k = 0; k < 3; k++) {
			float fi = float(k);
			float weight = 1.0;
			float core_w = 1.30;
			float strand_amt = 1.0;
			// 三条光带先后亮起：主光带先探路，伴光带与托底光带错开一点跟上
			float rr = reveal;
			if (k == 1) {
				rr = clamp((reveal - 0.14) / 0.86, 0.0, 1.0);
			} else if (k == 2) {
				rr = clamp((reveal - 0.18) / 0.82, 0.0, 1.0);
			}
			float born = smoothstep(0.0, 0.06, rr);
			float disc = 1.0 - smoothstep(0.85, 1.0, rr);
			if (k == 1) {
				weight = 0.42;
				core_w = 0.92;
				strand_amt = 0.0;
			} else if (k == 2) {
				weight = 0.72;
				core_w = 1.10;
				strand_amt = 0.55;
			}
			// 生长：软边从中央向两侧晕开，而不是被一刀切齐
			float grow = 1.0 - smoothstep(rr - 0.20, rr + 0.03, across);
			float vis = grow * edge * weight * born;
			if (vis <= 0.0001) {
				continue;
			}
			float y = ribbon_y(s, t, fi, converge);
			float d = p.y - y;
			if (abs(d) > 190.0) {
				continue; // 离光带足够远，泛光已不可见
			}

			// 粗细与明暗都沿轨迹缓慢变化，避免变成等宽的描边线
			float thick = 0.42 + 0.88 * vnoise(vec2(s * 3.1 + fi * 9.7, t * 0.09 + fi * 5.1));
			float flow = vnoise(vec2(s * 4.1 - t * 0.21 + fi * 13.0, fi * 4.0 + t * 0.05));
			float pulse = 0.5 + 0.5 * sin(s * 7.5 - t * 1.0 + fi * 2.2 + flow * 3.2);
			float lum = 0.10 + 0.90 * smoothstep(0.22, 0.86, flow * 0.66 + pulse * 0.44);
			// 薄雾带忽宽忽窄，这是光带像丝绸一样呼吸的关键
			float swell = vnoise(vec2(s * 2.3 + fi * 3.0, t * 0.08 + fi * 1.3));
			// 贴着轨迹的丝状薄雾，让光晕有烟一样的浓淡
			float wisp = 0.45 + 0.90 * vnoise(vec2(s * 10.0 - t * 0.20 + fi * 6.0, d * 0.15 + t * 0.08 + fi));
			// 芯线内部极细的丝理，让亮带不是一块平涂的色
			float silk = 0.74 + 0.48 * vnoise(vec2(s * 48.0 - t * 1.30, d * 0.9 + fi * 4.0 + 7.0));

			// 三层光：细芯线（柔和的高斯衰减）/ 丝状薄雾 / 外扩泛光
			float wc = core_w * (0.55 + 0.45 * thick) * (0.84 + 0.30 * lum);
			float core = exp(-(d * d) / (2.0 * wc * wc)) * silk;
			float wv = 8.0 + 6.0 * thick + 6.0 * swell;
			float veil = exp(-(d * d) / (2.0 * wv * wv)) * wisp;
			float wa = 18.0 + 9.0 * thick;
			float aura = exp(-(d * d) / (2.0 * wa * wa)) * (0.7 + 0.3 * wisp);
			float wb = 34.0 + 16.0 * thick;
			float bloom = exp(-(d * d) / (2.0 * wb * wb));

			// 主光带周围还有两缕游移的细丝，像烟一样绕着芯线飘，忽近忽远
			float wob1 = sin(s * 17.0 - t * 0.55 + fi * 2.3 + flow * 3.0) * 0.5
				+ (vnoise(vec2(s * 3.2 + fi * 5.0, t * 0.14 + 9.0)) - 0.5) * 2.2;
			float wob2 = sin(s * 13.0 + t * 0.42 + fi * 1.1 + flow * 2.0 + 1.7) * 0.5
				+ (vnoise(vec2(s * 2.6 + fi * 8.0 + 4.0, t * 0.11 + 3.0)) - 0.5) * 2.4;
			float o1 = wob1 * (3.0 + 5.0 * thick);
			float o2 = wob2 * (4.0 + 6.5 * thick);
			float sw = 1.15 + 1.25 * thick;
			float strand1 = exp(-((d - o1) * (d - o1)) / (2.0 * sw * sw)) * strand_amt;
			float strand2 = exp(-((d - o2) * (d - o2)) / (2.0 * sw * sw * 1.5)) * strand_amt;

			// 光带里偶尔亮起的小光珠，沿轨迹缓缓游走
			float bead = pow(vnoise(vec2(s * 21.0 - t * 1.15 + fi * 5.0, fi * 9.0 + 1.5)), 5.0) * 2.4;

			// 生长前沿的一点柔光，像魔法正在前面带路
			float hp = (across - max(rr - 0.09, 0.0)) / 0.11;
			float head = exp(-hp * hp) * disc;

			float keep = 1.0 - smoothstep(0.05, 0.85, converge);
			float glow_keep = 1.0 - smoothstep(0.55, 1.0, converge);
			float surge = 1.0 + converge * 1.3;

			vec3 c = CORE_COL * (core * (0.08 + 0.95 * lum) + core * bead * 0.50) * keep
				+ MID_COL * (strand1 * 0.72 + strand2 * 0.5) * (0.14 + 0.26 * lum) * keep
				+ MID_COL * veil * (0.12 + 0.22 * lum) * keep
				+ MID_COL * aura * (0.035 + 0.048 * lum) * keep
				+ DEEP_COL * bloom * 0.10 * glow_keep * surge;
			c += CORE_COL * core * head * 0.75 + MID_COL * veil * head * 0.30 + MID_COL * aura * head * 0.12;
			col += c * vis;
		}
	}
	COLOR = vec4(col * energy, 1.0);
}
