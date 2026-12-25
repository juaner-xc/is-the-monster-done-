shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 heading = vec3(0.0, 0.0, -1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float mote_scale = 1.0;
uniform int style = 0;

// A small camera-facing comet aligned with the path, not a decal on the floor.
void vertex() {
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	vec2 projected = (VIEW_MATRIX * vec4(heading, 0.0)).xy;
	vec2 along = length(projected) > 0.015 ? normalize(projected) : vec2(0.0, 1.0);
	vec2 side = vec2(-along.y, along.x);
	float w = style == 0 ? 0.16 : 0.19;
	float l = style == 0 ? 0.42 : 0.34;
	VERTEX = center + vec3(side * (UV.x - 0.5) * w * mote_scale
		+ along * (0.23 - UV.y) * l * mote_scale, 0.0);
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = UV.y - 0.23;
	float r = length(vec2(x, y * 4.8));
	float halo = (1.0 - smoothstep(0.15, 0.94, r)) * 0.32;
	float core = 1.0 - smoothstep(0.10, 0.46, r);
	float p = clamp(y / 0.77, 0.0, 1.0);
	float taper = mix(0.32, 0.035, p);
	float tail = (1.0 - smoothstep(taper * 0.18, taper, x))
		* (1.0 - smoothstep(0.04, 0.98, p)) * smoothstep(-0.035, 0.055, y);
	if (style == 1) {
		float cross_glint = (1.0 - smoothstep(0.035, 0.16, x))
			* (1.0 - smoothstep(0.08, 0.21, abs(y)));
		cross_glint += (1.0 - smoothstep(0.035, 0.10, abs(y) * 2.0))
			* (1.0 - smoothstep(0.10, 0.82, x));
		core = max(core * 0.80, cross_glint * 0.65);
		tail *= 0.8;
	}
	vec3 warm = style == 0 ? vec3(1.0, 0.39, 0.09) : vec3(1.0, 0.75, 0.30);
	vec3 light = style == 0 ? vec3(1.0, 0.84, 0.52) : vec3(1.0, 0.95, 0.76);
	ALBEDO = mix(warm, light, clamp(core + tail * 0.28, 0.0, 1.0));
	EMISSION = ALBEDO * (core * 0.85 + tail * 0.28);
	ALPHA = clamp(max(max(halo, tail * 0.75), core) * opacity, 0.0, 1.0);
}
