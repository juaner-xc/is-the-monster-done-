// ATMOLUX shared block, 3D side. The uniforms every AtmoluxEffect3D layer gets, the
// palette, and the four things step 0's probe decided for the whole pack
// (_dev/probe/NOTES.md):
//   ax_gain, ax_gain_pow  the renderer curve: strength ^ pow x gain (0.85 x s^0.45 on
//                    Compatibility, which blends 8-bit sRGB; 1 x s elsewhere)
//   ax_floor_fade()  the contact with the floor is a fade by height, no depth texture
//   ax_fin_fade()    a fin seen edge-on fades out, so a beam has no line in it
//   ax_dither()      2/255 of hash noise on the final value, which breaks every band
//
// Every layer's final strength goes through ax_out(): level x gain x brightness.

#ifndef ATMOLUX_COMMON_INC
#define ATMOLUX_COMMON_INC

// ---------------------------------------------------------------- the common block
// AtmoluxEffect3D._push_common() writes all of these on every layer, every frame.

uniform float ax_time = 0.0;
uniform float ax_level = 1.0;
uniform float ax_age = -1.0;
uniform float ax_scale = 1.0;
uniform float ax_gain = 1.0;
uniform float ax_gain_pow = 1.0;
uniform int ax_seed = 1;
uniform float ax_pixel_angle = 0.002;
// The node's own frame: origin, and its three axes normalised (scale is ax_scale).
uniform vec3 ax_origin = vec3(0.0);
uniform vec3 ax_gx = vec3(1.0, 0.0, 0.0);
uniform vec3 ax_gy = vec3(0.0, 1.0, 0.0);
uniform vec3 ax_gz = vec3(0.0, 0.0, 1.0);
uniform vec3 ax_wind = vec3(0.0);
// The direction the key light comes **from**, world space, normalised. The airborne
// layers are unshaded and fake a lit side against this.
uniform vec3 ax_sun = vec3(-0.7660, 0.5736, -0.2900);
// The floor: world height, on/off, and the metres over which a layer fades out above it
// (already multiplied by the node scale).
uniform float ax_floor_y = 0.0;
uniform float ax_floor_on = 0.0;
uniform float ax_floor_soft = 0.5;
// Dither amplitude in 1/255 steps. 2 is the probe's number (NOTES.md D).
uniform float ax_dither = 2.0;

// The palette, written by AtmoluxPalette.apply_to(). ax_col_light is already forced
// brighter than ax_col_haze, so a shader can use them as they come.
uniform vec4 ax_col_light : source_color = vec4(1.0, 0.86, 0.58, 1.0);
uniform vec4 ax_col_glow : source_color = vec4(1.0, 0.92, 0.75, 1.0);
uniform vec4 ax_col_mote : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform vec4 ax_col_haze : source_color = vec4(0.62, 0.66, 0.74, 0.35);
uniform vec4 ax_col_particle : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 ax_col_shade : source_color = vec4(0.25, 0.3, 0.42, 1.0);
uniform float ax_brightness = 1.0;

// ---------------------------------------------------------------- strength

// A layer's final strength: its own value times the play/stop level and the palette
// brightness, through the renderer curve (gain x s ^ pow; the identity on Forward+ and
// Mobile, step 2's measured curve on Compatibility).
float ax_out(float s) {
	float v = max(s * ax_level * ax_brightness, 0.0);
	if (ax_gain_pow != 1.0) {
		v = pow(v, ax_gain_pow);
	}
	return v * ax_gain;
}

// 1 above the floor, 0 at it, over ax_floor_soft metres. 1 everywhere when the node has
// no floor. Step 0's answer to "no depth texture on Compatibility" (NOTES.md B).
float ax_floor_fade(float world_y) {
	if (ax_floor_on < 0.5) {
		return 1.0;
	}
	return clamp((world_y - ax_floor_y) / max(ax_floor_soft, 0.001), 0.0, 1.0);
}

// 1 for a fin seen face-on, 0 for one seen edge-on, so the beam never shows a line
// where a fin is seen along its plane. `n` is the fin normal and `to_cam` the direction
// to the camera, both world space, both normalised (NOTES.md C: 0.22 -> 0.07 per px).
float ax_fin_fade(vec3 n, vec3 to_cam) {
	return smoothstep(0.0, 0.7, abs(dot(n, to_cam)));
}

// Hash noise in -0.5..0.5 scaled to ax_dither / 255, from the pixel position. Static on
// purpose (no time term): a band breaks just as well and nothing shimmers.
float ax_dither_at(vec2 fragcoord) {
	vec3 p3 = fract(vec3(fragcoord.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return (fract((p3.x + p3.y) * p3.z) - 0.5) * (ax_dither / 255.0);
}

vec3 ax_dither_rgb(vec3 c, vec2 fragcoord) {
	return max(c + vec3(ax_dither_at(fragcoord)), vec3(0.0));
}

float ax_dither_a(float a, vec2 fragcoord) {
	return clamp(a + ax_dither_at(fragcoord), 0.0, 1.0);
}

// ---------------------------------------------------------------- placing things

// A point in the node's own frame (metres before scale) to world space.
vec3 ax_local(vec3 p) {
	return ax_origin + (ax_gx * p.x + ax_gy * p.y + ax_gz * p.z) * ax_scale;
}

// A direction in the node's own frame to world space.
vec3 ax_local_dir(vec3 d) {
	return ax_gx * d.x + ax_gy * d.y + ax_gz * d.z;
}

// A camera-facing quad corner: `centre` in world space, `corner` the quad corner in
// -0.5..0.5, `size` in metres, `right` and `up` the camera's own axes
// (INV_VIEW_MATRIX[0].xyz and [1].xyz, which the include cannot read itself).
vec3 ax_billboard(vec3 centre, vec2 corner, vec2 size, vec3 right, vec3 up) {
	return centre + right * (corner.x * size.x) + up * (corner.y * size.y);
}

// A quad corner that always faces the camera but keeps `axis` as its up, for things
// that stand (a bubble trail, a steam column).
vec3 ax_axis_billboard(vec3 centre, vec2 corner, vec2 size, vec3 axis, vec3 cam_pos) {
	vec3 to_cam = cam_pos - centre;
	vec3 right = normalize(cross(axis, to_cam));
	if (dot(right, right) < 0.0001) {
		right = vec3(1.0, 0.0, 0.0);
	}
	return centre + right * (corner.x * size.x) + axis * (corner.y * size.y);
}

// Somewhere no pixel is: for an element that is not alive this frame.
vec3 ax_hide() {
	return vec3(0.0, -100000.0, 0.0);
}

// How many metres one screen pixel covers at `dist` from the camera, so a mote can keep
// a minimum size of a pixel or two and never flicker out of existence.
float ax_pixel_metres(float dist) {
	return ax_pixel_angle * max(dist, 0.01);
}

// ---------------------------------------------------------------- time

float ax_since(float t0) {
	return ax_time - t0;
}

float ax_progress(float t, float t0, float t1) {
	return clamp((t - t0) / max(t1 - t0, 0.0001), 0.0, 1.0);
}

float ax_ease_out(float x, float k) {
	return 1.0 - pow(1.0 - clamp(x, 0.0, 1.0), k);
}

// Up fast, down slow: 0 at 0, 1 at `peak`, 0 at 1.
float ax_bump(float x, float peak) {
	float p = clamp(x, 0.0, 1.0);
	if (p < peak) {
		return p / max(peak, 0.0001);
	}
	return 1.0 - (p - peak) / max(1.0 - peak, 0.0001);
}

// A slow shimmer in 0.7..1.3 of unrelated periods (5-20 s): the breathing of a shaft,
// never a blink (PASS.md H10). The seed is wrapped first: an ax_seed of a billion
// inside a sine is one constant, not a phase.
float ax_shimmer(float t, float seed) {
	float ph = fract(seed * 0.001) * 6.2832;
	float a = sin(t * 0.31 + ph * 2.1) * 0.5 + sin(t * 0.77 + ph * 0.7) * 0.3 + sin(t * 1.23 + ph) * 0.2;
	return 1.0 + 0.3 * a;
}

// ---------------------------------------------------------------- shapes

// A soft disc from a quad's UV: 1 at the centre, 0 at the edge, with `soft` deciding how
// much of the radius is the fall-off (1 = all of it).
float ax_disc(vec2 uv, float soft) {
	float d = length(uv - 0.5) * 2.0;
	return 1.0 - smoothstep(1.0 - clamp(soft, 0.0, 1.0), 1.0, d);
}

// The across-the-beam profile of a shaft from UV.x: 1 on the axis, 0 at the edge,
// `edge` sharpens (2) or softens (0.7) the fall-off.
float ax_beam_profile(float across, float edge) {
	float r = abs(across * 2.0 - 1.0);
	return pow(clamp(1.0 - r, 0.0, 1.0), edge);
}

// A fake sphere normal on a camera-facing quad, lit against the sun direction, so a puff
// has a bright side and a shadow side. `right` and `up` are the camera axes.
float ax_lit_side(vec2 uv, vec3 right, vec3 up) {
	vec2 c = (uv - 0.5) * 2.0;
	float z = sqrt(max(1.0 - dot(c, c), 0.0));
	vec3 n = normalize(right * c.x + up * c.y + cross(right, up) * z);
	return 0.5 + 0.5 * dot(n, ax_sun);
}

#endif
