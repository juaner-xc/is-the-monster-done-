shader_type canvas_item;
render_mode blend_add, unshaded;
// 欢迎界面 · 光尘层
// 光尘贴着三条光带的轨迹缓慢漂浮、明灭，并额外撒了一层极淡的游离微尘。
// 曲线定义与 welcome_light_ribbon.gdshader 保持一致。

uniform float clock = 0.0;
uniform float reveal = 0.0;
uniform float energy = 1.0;
uniform float converge = 0.0;
uniform float density = 0.76;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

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

// 单颗光尘：柔和的点状亮度 + 外圈很淡的光晕
float mote_dot(float dx, float dy, float radius) {
	float q = dx * dx + dy * dy;
	float r2 = radius * radius;
	return exp(-q / (r2 * 0.55)) + exp(-q / (r2 * 3.6)) * 0.34;
}

void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	float t = clock;
	float span = 1.0 - 0.50 * converge;
	float s = (p.x - 640.0) / (1280.0 * span) + 0.5;
	float across = abs(s - 0.5) * 2.0;
	vec3 col = vec3(0.0);

	if (s > -0.04 && s < 1.04 && converge < 0.98) {
		// ---- 贴着光带轨迹漂浮的光尘 ----
		float cell_w = 72.0;
		float cell_h = 20.0;
		for (int k = 0; k < 3; k++) {
			float fi = float(k);
			float weight = 1.0;
			// 与光带层一致的错峰生长：光带到哪儿，光尘才飘到哪儿
			float rr = reveal;
			if (k == 1) {
				rr = clamp((reveal - 0.14) / 0.86, 0.0, 1.0);
			} else if (k == 2) {
				rr = clamp((reveal - 0.18) / 0.82, 0.0, 1.0);
			}
			float dust_disc = 1.0 - smoothstep(0.86, 1.0, rr);
			float dir = 1.0;
			if (k == 1) {
				weight = 0.58;
				dir = -1.0;
			} else if (k == 2) {
				weight = 0.78;
			}
			float trail = (1.0 - smoothstep(rr - 0.20, rr + 0.03, across)) * dust_disc * smoothstep(0.0, 0.06, rr);
			if (trail <= 0.0001) {
				continue;
			}
			float d = p.y - ribbon_y(s, t, fi, converge);
			if (abs(d) > 132.0) {
				continue;
			}
			float env = exp(-(d * d) / (2.0 * 46.0 * 46.0));
			vec2 grid = vec2(s * 1280.0 / cell_w, d / cell_h);
			vec2 base = floor(grid);
			vec2 fr = fract(grid);
			vec2 seed = vec2(fi * 19.0 + 3.0, fi * 7.0 + 11.0);
			for (int oy = -1; oy <= 1; oy++) {
				for (int ox = -1; ox <= 1; ox++) {
					vec2 c = base + vec2(float(ox), float(oy));
					vec2 h = hash22(c + seed);
					if (h.x > density) {
						continue;
					}
					vec2 h2 = hash22(c.yx + seed * 1.7 + 5.0);
					float speed = 0.030 + 0.060 * h.y;
					float px = fract(h2.x + t * speed * dir);
					float py = 0.18 + 0.64 * h2.y + 0.09 * sin(t * (0.35 + 0.5 * h.y) + h.x * 6.2831853);
					float dx = (float(ox) + px - fr.x) * cell_w;
					float dy = (float(oy) + py - fr.y) * cell_h;
					float radius = 0.62 + 2.25 * h2.y * h2.y * (0.86 + 0.14 * float(k == 0));
					float twinkle = 0.34 + 0.66 * (0.5 + 0.5 * sin(t * (0.85 + 1.7 * h.y) + h2.x * 6.2831853));
					float wrap = smoothstep(0.0, 0.14, px) * smoothstep(1.0, 0.86, px);
					float a = mote_dot(dx, dy, radius) * twinkle * wrap * env * weight * trail * 2.05;
					vec3 dcol = mix(vec3(1.00, 0.87, 0.60), vec3(0.95, 0.67, 0.35), h2.y);
					col += dcol * a;
				}
			}
		}

		// ---- 游离在背景里的极淡微尘，让空气也有重量 ----
		float amb = (1.0 - smoothstep(0.1, 0.8, converge)) * (1.0 - smoothstep(0.62, 0.92, reveal));
		vec2 ag = p / 56.0;
		vec2 ab = floor(ag);
		vec2 af = fract(ag);
		for (int ay = -1; ay <= 1; ay++) {
			for (int ax = -1; ax <= 1; ax++) {
				vec2 c = ab + vec2(float(ax), float(ay));
				vec2 h = hash22(c + vec2(71.0, 23.0));
				if (h.x > 0.36) {
					continue;
				}
				vec2 h2 = hash22(c.yx + vec2(13.0, 57.0));
				float px = fract(h2.x + t * (0.010 + 0.022 * h.y));
				float py = fract(h2.y - t * (0.014 + 0.020 * h.y));
				float dx = (float(ax) + px - af.x) * 56.0;
				float dy = (float(ay) + py - af.y) * 56.0;
				float radius = 0.55 + 1.15 * h2.y * h2.y;
				float twinkle = 0.25 + 0.75 * (0.5 + 0.5 * sin(t * (0.5 + 1.1 * h.x) + h2.x * 6.2831853));
				float wrap = smoothstep(0.0, 0.18, px) * smoothstep(1.0, 0.82, px)
					* smoothstep(0.0, 0.18, py) * smoothstep(1.0, 0.82, py);
				float a = mote_dot(dx, dy, radius) * twinkle * wrap * amb * 0.44;
				col += vec3(0.98, 0.78, 0.48) * a;
			}
		}
	}
	COLOR = vec4(col * energy, 1.0);
}
