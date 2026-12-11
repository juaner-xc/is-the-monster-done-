shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 vents[3];
varying vec3 rock_position;
varying vec3 rock_normal;

void vertex() {
	rock_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rock_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 normal = normalize(rock_normal);
	vec3 weights = pow(abs(normal), vec3(4.0));
	weights /= dot(weights, vec3(1.0));
	vec3 p = rock_position * 0.145;
	float grain = texture(rock_texture, p.yz).r * weights.x
		+ texture(rock_texture, p.xz).r * weights.y
		+ texture(rock_texture, p.xy).r * weights.z;

	float fold = sin(p.x * 0.56 + p.z * 0.41 + sin(p.z * 0.24) * 1.7);
	float fracture = sin(p.x * 1.83 + p.y * 2.05 - p.z * 1.40) * sin(p.z * 2.21 - p.x * 0.85);
	float bed = rock_position.y * 0.115 + fold * 0.86
		+ sin(p.x * 0.84 - p.z * 0.58) * 0.36 + fracture * 0.19 + grain * 0.46;
	float seam = abs(fract(bed) - 0.5);
	float strata = smoothstep(0.02, 0.20, seam);
	float facing = 0.50 + 0.50 * abs(dot(normal, normalize(vec3(-0.55, -0.35, 0.75))));
	float shade = clamp((0.19 + grain * 1.65) * facing * mix(0.68, 1.0, strata), 0.0, 1.0);
	float oxidation = clamp(0.50 + 0.34 * fold + 0.18 * fracture + 0.20 * sin(bed * 1.25), 0.0, 1.0);
	vec3 basalt = mix(vec3(0.027, 0.008, 0.010), vec3(0.27, 0.060, 0.033), shade);
	vec3 scoria = mix(vec3(0.060, 0.012, 0.010), vec3(0.55, 0.146, 0.063), shade);
	vec3 rock = mix(basalt, scoria, oxidation) * mix(0.58, COLOR.r, 0.68);

	// Warm the rock around the actual outlets and the cliff faces below them.
	float heat = 0.0;
	for (int i = 0; i < 3; i++) {
		vec3 offset = rock_position - vents[i];
		offset.y *= 0.42;
		heat = max(heat, 1.0 - smoothstep(3.0, 43.0, length(offset)));
	}
	float fissure = (1.0 - smoothstep(0.012, 0.045, seam)) * smoothstep(0.34, 0.72, grain);
	ALBEDO = rock + heat * (vec3(0.25, 0.037, 0.009) * (0.48 + shade * 0.52)
		+ vec3(0.53, 0.093, 0.010) * fissure);
}
