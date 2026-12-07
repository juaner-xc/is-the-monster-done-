// ATMOLUX shared noise. Hashes, value noise and fbm, all cheap enough for Compatibility
// and all deterministic from a seed, so the same effect looks the same on every renderer
// and in the browser. Nothing here reads a texture: the pack ships no image files, so
// every mote, every wisp of haze and every flicker comes out of these functions.

#ifndef ATMOLUX_NOISE_INC
#define ATMOLUX_NOISE_INC

const float AX_TAU = 6.2831853;

float ax_hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

float ax_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ax_hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec2 ax_hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 ax_hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float ax_vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ax_hash12(i);
	float b = ax_hash12(i + vec2(1.0, 0.0));
	float c = ax_hash12(i + vec2(0.0, 1.0));
	float d = ax_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float ax_vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = ax_hash13(i);
	float n100 = ax_hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = ax_hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = ax_hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = ax_hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = ax_hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = ax_hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = ax_hash13(i + vec3(1.0, 1.0, 1.0));
	float x00 = mix(n000, n100, f.x);
	float x10 = mix(n010, n110, f.x);
	float x01 = mix(n001, n101, f.x);
	float x11 = mix(n011, n111, f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}

float ax_fbm2(vec2 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += amp * ax_vnoise2(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

float ax_fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += amp * ax_vnoise3(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

// A slow, smooth wander in -1..1 built from three sines of unrelated periods: the path
// of a mote or a firefly, continuous in time so nothing jumps at any frame.
vec3 ax_wander(float t, float seed) {
	vec3 ph = ax_hash33(vec3(seed, seed * 1.7 + 3.1, seed * 0.3 + 7.7)) * AX_TAU;
	vec3 fr = vec3(0.37, 0.53, 0.29) + ax_hash33(vec3(seed * 2.1, seed, seed * 0.9)) * 0.4;
	return vec3(sin(t * fr.x + ph.x) + 0.5 * sin(t * fr.y * 1.9 + ph.y),
		sin(t * fr.y + ph.y) + 0.5 * sin(t * fr.z * 2.3 + ph.z),
		sin(t * fr.z + ph.z) + 0.5 * sin(t * fr.x * 1.7 + ph.x)) / 1.5;
}

#endif
