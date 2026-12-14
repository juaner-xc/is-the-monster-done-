// ATMOLUX motes: where the airborne things are. Dust, fireflies, pollen, sparkles and
// bubbles all place their quads with these, so one vertex shader include is shared by
// every particle node (SPEC: the particle nodes share one include).
//
// An element is a hashed point in a unit box (-0.5..0.5 on every axis) that drifts with
// the wind, wanders on its own path and wraps around inside the box, so the box is
// always full and no element is ever spawned or killed on the CPU.

#ifndef ATMOLUX_MOTES_INC
#define ATMOLUX_MOTES_INC

#include "res://addons/atmolux_fx/shaders/atmolux_noise.gdshaderinc"

// Three hashes in 0..1 for element `i` of this layer (seeded).
vec3 ax_mote_hash(float i, float seed) {
	return ax_hash33(vec3(i * 0.37 + 1.1 + seed * 0.013, i * 0.91 + 2.3, i * 1.73 + 3.7 + seed * 0.007));
}

// Where element `i` rests, in the unit box.
vec3 ax_mote_base(float i, float seed) {
	return ax_mote_hash(i, seed) - 0.5;
}

// Element `i` at time `t`: its rest point, plus a wander of `wander` box units, plus a
// steady drift of `drift` box units per second, wrapped into the unit box.
vec3 ax_mote_pos(float i, float t, vec3 drift, float wander, float seed) {
	vec3 h = ax_mote_hash(i, seed);
	vec3 p = h - 0.5 + ax_wander(t * (0.6 + 0.8 * h.z), i + seed) * wander + drift * t;
	return fract(p + 0.5) - 0.5;
}

// A phase in 0..1 that is the element's own: the start of its blink, the spin of its
// leaf, the step of its twinkle.
float ax_mote_phase(float i, float seed) {
	return ax_hash11(i * 7.31 + seed * 0.011 + 0.5);
}

// A size between `lo` and `hi` that is the element's own.
float ax_mote_size(float i, float seed, float lo, float hi) {
	return mix(lo, hi, ax_hash11(i * 3.17 + seed * 0.017 + 1.3));
}

// A firefly's light over time: 0 for most of the period, a short soft rise and a longer
// fall over `duty` of it, each element on its own phase so no two blink together
// (PASS.md F2 / F3). `period` in seconds, `duty` the lit fraction.
float ax_mote_blink(float phase, float t, float period, float duty) {
	float x = fract(t / max(period, 0.1) + phase);
	float d = clamp(duty, 0.02, 0.9);
	if (x > d) {
		return 0.0;
	}
	float u = x / d;
	return u < 0.3 ? smoothstep(0.0, 0.3, u) : 1.0 - smoothstep(0.3, 1.0, u);
}

// A twinkle: the element is bright for a short while, then another takes over. The
// `slot` changes every `period` seconds, so the same point never shines for long
// (PASS.md D1 for sparkles).
float ax_mote_twinkle(float i, float t, float period, float seed) {
	float slot = floor(t / max(period, 0.1));
	float r = ax_hash12(vec2(i + seed * 0.001, slot));
	float x = fract(t / max(period, 0.1));
	return r > 0.85 ? sin(x * 3.14159) : 0.0;
}

// How much the beam lights a mote: 1 on the shaft axis, 0 outside its radius. `p` is the
// mote, `a` a point on the axis, `d` the axis direction (normalised) and `radius` the
// beam's half width, all world space. Used by the dust that lives inside a shaft.
float ax_mote_in_beam(vec3 p, vec3 a, vec3 d, float radius) {
	vec3 v = p - a;
	float along = dot(v, d);
	float r = length(v - d * along);
	return 1.0 - smoothstep(radius * 0.6, radius, r);
}

#endif
