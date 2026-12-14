shader_type spatial;
render_mode cull_back;

uniform sampler2D ground_snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool slate = false;
uniform vec4 stone_color : source_color = vec4(0.25, 0.31, 0.34, 1.0);

varying vec3 site;
varying vec2 world_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	site = VERTEX;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (slate) {
		float facet = grain(site.xz * 5.9 + site.y * vec2(3.7, 1.2));
		float strata = grain(site.xz * 1.55 + site.y * vec2(0.8, 0.3));
		float seam = sin(site.y * 19.5 + site.x * 2.5 + site.z * 1.45 + strata * 4.4);
		float band = mix(0.95, 1.04, smoothstep(-0.72, 0.84, seam));
		float damp = smoothstep(-0.22, 0.19, site.y);
		ALBEDO = stone_color.rgb * mix(0.77, 1.07, damp) * band * mix(0.85, 1.16, facet);
		ROUGHNESS = mix(0.54, 0.91, damp);
		SPECULAR = mix(0.44, 0.20, damp);
	} else {
		vec2 p = site.xz;
		float large = grain(p * 1.75);
		float small = grain(p * 12.0);
		float speckle = grain(p * 34.0);
		vec2 ellipse = p / vec2(4.75, 3.10);
		float angle = atan(ellipse.y, ellipse.x);
		float contour = 1.0 + 0.105 * cos(3.0 * angle + 0.55) + 0.062 * sin(5.0 * angle - 0.42) + 0.038 * sin(2.0 * angle);
		float rim = length(ellipse) / contour;
		float beach = max(-0.14, site.y);
		float snow_edge = 1.04 + (large - 0.5) * 0.19 + (small - 0.5) * 0.085;
		float frost = smoothstep(snow_edge, snow_edge + 0.18, rim) * smoothstep(-0.095, 0.012, beach);
		float dry = smoothstep(-0.50, 0.09, site.y);
		vec3 bed = mix(vec3(0.21, 0.31, 0.29), vec3(0.38, 0.40, 0.35), dry);
		bed *= 0.80 + 0.29 * large + 0.15 * small + 0.14 * (speckle - 0.5);
		float sediment = smoothstep(0.60, 0.85, large) * smoothstep(-0.36, 0.03, site.y);
		bed = mix(bed, vec3(0.41, 0.37, 0.29), sediment * 0.55);
		vec3 snow_pattern = texture(ground_snow, world_xz * 0.09).rgb;
		float snow_level = mix(0.61, 0.84, dot(snow_pattern, vec3(0.20, 0.66, 0.14)));
		vec3 snow = vec3(0.96, 0.985, 1.0) * snow_level;
		ALBEDO = mix(bed, snow, frost);
		ROUGHNESS = mix(0.58, 0.97, max(dry * 0.63, frost));
		SPECULAR = mix(0.38, 0.12, frost);
	}
}
