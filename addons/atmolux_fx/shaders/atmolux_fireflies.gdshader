shader_type spatial;
render_mode blend_premul_alpha, cull_disabled, unshaded, depth_draw_never, shadows_disabled, fog_disabled;

// ATMOLUX fireflies: each one wanders its own path through the box (a slow drift plus a
// quicker jitter, so the path turns a few times a second and never flows in a line,
// PASS.md F4) and blinks on its own clock: a short soft rise, a longer fall, then dark
// for most of its period (atmolux_motes ax_mote_blink, F2 / F3). The light is a bright
// core inside a soft halo, drawn on one camera-facing quad; premultiplied, so a swarm
// over a shaft never turns into a white wall.

#include "res://addons/atmolux_fx/shaders/atmolux_noise.gdshaderinc"
#include "res://addons/atmolux_fx/shaders/atmolux_common.gdshaderinc"
#include "res://addons/atmolux_fx/shaders/atmolux_motes.gdshaderinc"
#include "res://addons/atmolux_fx/shaders/atmolux_box.gdshaderinc"

// Glow size in metres (scaled already), the blink period in seconds and the lit share
// of it, brightness, the speed of the wander and its reach in box units.
uniform float ff_size = 0.12;
uniform float ff_period = 3.0;
uniform float ff_duty = 0.32;
uniform float ff_intensity = 1.0;
uniform float ff_speed = 1.0;
uniform float ff_wander = 0.12;

varying float v_bright;

void vertex() {
	float i = UV2.x;
	float seed = float(ax_seed);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float t = ax_time * ff_speed;
	vec3 h = ax_mote_hash(i, seed);
	vec3 drift = ax_box_drift(ax_wind) * 0.5;
	// The slow path, and a quicker jitter on top so the firefly turns a few times a
	// second instead of sailing in a line.
	vec3 p = ax_mote_pos(i, t, drift, ff_wander, seed);
	p += ax_wander(t * 5.5 + 7.0, i * 1.37 + seed * 0.003) * ff_wander * 0.3;
	p = fract(p + 0.5) - 0.5;
	vec3 world = ax_box_world(p);
	// Its own period (0.7 to 1.3 of the setting) and phase: no two blink together.
	float period = ff_period * (0.7 + 0.6 * h.y);
	float blink = ax_mote_blink(ax_mote_phase(i, seed), ax_time, period, ff_duty);
	v_bright = blink * ax_box_edge(p) * ax_floor_fade(world.y);
	float dist = length(world - cam);
	v_bright *= smoothstep(0.15, 0.5, dist);
	float s = (0.8 + 0.4 * h.z) * ff_size + ax_pixel_metres(dist) * 3.0;
	vec3 corner = ax_billboard(world, UV - 0.5, vec2(s), right, up);
	if (v_bright < 0.01) {
		corner = ax_hide();
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(corner, 1.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	// A bright core and a halo that falls off softly to the edge of the quad.
	float core = exp(-r * r * 14.0);
	float halo = pow(clamp(1.0 - r, 0.0, 1.0), 2.2) * 0.45;
	// Half of the blink and the fades goes through the renderer curve, half after it
	// (see atmolux_dust).
	float m = sqrt(max(v_bright, 0.0));
	float s = min(ax_out((core * 1.5 + halo) * ff_intensity * m), 1.0) * m;
	vec3 col = mix(ax_col_particle.rgb, vec3(1.0), core * 0.5) * s;
	ALBEDO = ax_dither_rgb(col, FRAGCOORD.xy);
	ALPHA = s;
}
