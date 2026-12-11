shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strength_px = 3.0;
uniform float range_end = 55.0;
uniform bool upright_billboard = true;
global uniform vec4 ch02_heat_player;
varying flat float source_distance;
varying flat vec4 player_screen;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	source_distance = distance(CAMERA_POSITION_WORLD, origin);

	// Protect the player's silhouette even if the camera is looking through a plume.
	vec4 player_view = VIEW_MATRIX * vec4(ch02_heat_player.xyz, 1.0);
	vec4 clip = PROJECTION_MATRIX * player_view;
	player_screen = vec4(0.0);
	if (ch02_heat_player.w > 0.0 && player_view.z < -0.1) {
		vec2 center = clip.xy / clip.w * vec2(0.5, -0.5) + 0.5;
		vec2 radius = vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1])
				* vec2(0.45, 0.64) / clip.w;
		player_screen = vec4(center, radius);
	}
	if (upright_billboard) {
		vec3 toward_camera = CAMERA_POSITION_WORLD - origin;
		vec3 right = normalize(vec3(toward_camera.z + 0.0001, 0.0, -toward_camera.x));
		vec3 forward = cross(right, vec3(0.0, 1.0, 0.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0),
				vec4(forward, 0.0), vec4(origin, 1.0));
	}
}

void fragment() {
	float height = 1.0 - UV.y;
	float edge = 1.0 - smoothstep(0.35, 1.0, abs(UV.x * 2.0 - 1.0));
	float plume = edge * smoothstep(0.0, 0.18, height) * (1.0 - smoothstep(0.28, 1.0, height));
	float near_fade = smoothstep(1.2, 4.0, length(VERTEX));
	float far_fade = 1.0 - smoothstep(range_end * 0.65, range_end, source_distance);
	float fade = plume * near_fade * far_fade;
	if (player_screen.w > 0.0) {
		float from_player = length((SCREEN_UV - player_screen.xy) / player_screen.zw);
		fade *= smoothstep(0.75, 1.2, from_player);
	}
	if (fade < 0.004 || strength_px < 0.01) {
		discard;
	}

	// World-space phases keep the shimmer rising and prevent the whole sheet moving in unison.
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rise = world.y * 3.8 - TIME * 4.1;
	float sideways = world.x * 1.9 + world.z * 1.5;
	vec2 waves = vec2(
			sin(rise + sin(sideways * 0.71 + TIME) * 1.6) * 0.65 + sin(rise * 1.83 - sideways) * 0.35,
			sin(rise * 0.83 + sideways * 1.1) * 0.42);
	vec2 pixel_size = 1.0 / VIEWPORT_SIZE;
	vec2 bent_uv = clamp(SCREEN_UV + waves * strength_px * pixel_size * fade, pixel_size, 1.0 - pixel_size);

	// Reverse-Z: skip displaced samples that would drag foreground silhouettes into the haze.
	float bent_depth = textureLod(scene_depth, bent_uv, 0.0).r;
	ALBEDO = textureLod(scene_color, bent_uv, 0.0).rgb;
	ALPHA = bent_depth > FRAGCOORD.z ? 0.0 : smoothstep(0.0, 0.20, fade);
}
