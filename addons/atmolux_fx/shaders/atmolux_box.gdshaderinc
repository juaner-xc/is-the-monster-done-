// ATMOLUX box block: the uniforms AtmoluxBoxEffect3D writes on its layers and the three
// things every airborne node does with its box. Dust, fireflies, pollen, leaves,
// sparkles and the AREA bubbles all live in a unit box (-0.5..0.5, atmolux_motes) that
// this block maps onto the node's own frame: `bx_size` metres before the root scale,
// so scaling the root scales the box, and the wind in world metres per second becomes
// a drift in box units.
//
// The edge: an element fades out over `bx_fade` of the half size before it reaches a
// face of the box, so the box never shows as a box (a mote wrapping from one face to
// the opposite one would otherwise pop in and out on a plane).

#ifndef ATMOLUX_BOX_INC
#define ATMOLUX_BOX_INC

// Full size of the box in metres, before the node scale (ax_scale).
uniform vec3 bx_size = vec3(6.0, 3.0, 6.0);
// Fraction of the half size over which an element fades out towards a face.
uniform float bx_fade = 0.15;

// A unit-box point to world space.
vec3 ax_box_world(vec3 p) {
	return ax_local(p * bx_size);
}

// A world velocity (ax_wind is one) as box units per second.
vec3 ax_box_drift(vec3 w) {
	vec3 l = vec3(dot(w, ax_gx), dot(w, ax_gy), dot(w, ax_gz));
	return l / max(bx_size * ax_scale, vec3(0.01));
}

// 1 inside the box, 0 on its faces, over bx_fade of the half size.
float ax_box_edge(vec3 p) {
	vec3 f = clamp((0.5 - abs(p)) / max(bx_fade * 0.5, 0.001), 0.0, 1.0);
	return f.x * f.y * f.z;
}

// World height of the box's top face (the box is upright in the node's frame; a
// tilted node still gets the highest corner's height).
float ax_box_top_y() {
	vec3 h = abs(ax_gx) * bx_size.x + abs(ax_gy) * bx_size.y + abs(ax_gz) * bx_size.z;
	return ax_origin.y + 0.5 * h.y * ax_scale;
}

#endif
