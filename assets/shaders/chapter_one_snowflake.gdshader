shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform vec4 flake_color : source_color = vec4(0.92, 0.96, 1.0, 0.75);
uniform vec4 distance_fade = vec4(1.0, 3.0, 30.0, 48.0);
uniform float story_visibility = 1.0;
uniform float storm_blend = 0.0;
uniform float ground_height = 0.0;
uniform bool drift_layer = false;
uniform vec2 wind_vector = vec2(1.0, 0.0);
uniform int shelter_count = 0;
uniform vec4 shelter_centers[24];
uniform vec4 shelter_axes[24];
uniform vec4 shelter_extents[24];

varying flat float flake_alpha;
varying flat float flake_angle;

void vertex() {
	vec3 world_center = MODEL_MATRIX[3].xyz;
	vec3 view_center = (VIEW_MATRIX * vec4(world_center, 1.0)).xyz;
	float distance_to_camera = length(view_center);
	float near_fade = smoothstep(distance_fade.x, distance_fade.y, distance_to_camera);
	float far_fade = 1.0 - smoothstep(distance_fade.z, distance_fade.w, distance_to_camera);
	float ground_fade = smoothstep(ground_height, ground_height + 0.25, world_center.y);
	flake_alpha = min(1.0, flake_color.a + storm_blend * 0.13)
		* COLOR.a * near_fade * far_fade * ground_fade * story_visibility;
	for (int i = 0; i < shelter_count; i++) {
		vec3 rel = world_center - shelter_centers[i].xyz;
		vec3 local = vec3(dot(rel.xz, shelter_axes[i].xy), rel.y, dot(rel.xz, shelter_axes[i].zw));
		if (all(lessThan(abs(local), shelter_extents[i].xyz))) {
			flake_alpha = 0.0;
		}
	}
	flake_angle = INSTANCE_CUSTOM.x;
	vec2 view_wind = (VIEW_MATRIX * vec4(wind_vector.x, 0.0, wind_vector.y, 0.0)).xy;
	vec2 axis = normalize(view_wind + vec2(0.0001, 0.0001));
	vec2 across = vec2(-axis.y, axis.x);
	float stretch = drift_layer ? 3.9 : mix(1.0, 2.15, storm_blend);
	float squash = drift_layer ? 0.38 : 1.0;
	vec2 billboard = axis * VERTEX.x * stretch + across * VERTEX.y * squash;
	VERTEX = view_center + vec3(billboard, 0.0) * length(MODEL_MATRIX[0].xyz) * (1.0 + storm_blend * 0.13);
}

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float radius = length(offset);
	float angle = atan(offset.y, offset.x + 0.00001) + flake_angle;
	float edge = 0.57 + 0.14 * cos(angle * 6.0);
	float shape = 1.0 - smoothstep(edge - 0.25, edge + 0.12, radius);
	ALBEDO = flake_color.rgb;
	float streak = (1.0 - smoothstep(0.05, 0.99, abs(offset.x))) * (1.0 - smoothstep(0.05, 0.83, abs(offset.y)));
	ALPHA = mix(shape, streak * 0.78, drift_layer ? 1.0 : storm_blend * 0.72) * flake_alpha;
}
