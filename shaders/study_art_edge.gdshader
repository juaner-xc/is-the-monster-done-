shader_type canvas_item;
render_mode unshaded;

// The study art contains colored chroma-key residue in its silhouette.
// Packed videos store RGB on the left and the alpha matte on the right.
uniform bool packed_video = false;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

vec4 read_art(sampler2D tex, vec2 uv, vec2 pixel) {
	if (packed_video) {
		float x = clamp(uv.x * 0.5, pixel.x * 0.5, 0.5 - pixel.x * 0.5);
		float y = clamp(uv.y, pixel.y * 0.5, 1.0 - pixel.y * 0.5);
		vec3 rgb = texture(tex, vec2(x, y)).rgb;
		float a = texture(tex, vec2(x + 0.5, y)).r;
		return vec4(rgb, smoothstep(0.04, 0.96, a));
	}
	return texture(tex, uv);
}

// Distinguish the very saturated red/yellow key pixels from warm leather,
// paper and brass. Green/cyan residue is present on the door silhouette.
float key_residue(vec3 c) {
	// Video compression and linear sampling mute the original key colors.
	// Ratios keep the detection effective even after that color blending.
	float r = max(c.r, 0.001);
	float red = smoothstep(0.22, 0.50, c.r) *
		(1.0 - smoothstep(0.29, 0.58, c.g / r)) *
		(1.0 - smoothstep(0.15, 0.43, c.b / r));
	float yellow = smoothstep(0.36, 0.65, c.r) *
		smoothstep(0.76, 0.93, c.g / r) *
		(1.0 - smoothstep(0.15, 0.36, c.b / r));
	float green = smoothstep(0.32, 0.65, c.g) *
		(1.0 - smoothstep(0.25, 0.62, c.r / max(c.g, 0.001)));
	return max(max(red, yellow), green);
}

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec2 step_uv = texel * vec2(packed_video ? 2.0 : 1.0, 1.0) * 1.45;
	vec4 center = read_art(TEXTURE, UV, texel);
	if (center.a < 0.003) {
		COLOR = vec4(0.0);
	} else {
		// Look only around the silhouette. Keep fully opaque interior detail.
		vec4 samples[8];
		samples[0] = read_art(TEXTURE, UV + vec2(step_uv.x, 0.0), texel);
		samples[1] = read_art(TEXTURE, UV - vec2(step_uv.x, 0.0), texel);
		samples[2] = read_art(TEXTURE, UV + vec2(0.0, step_uv.y), texel);
		samples[3] = read_art(TEXTURE, UV - vec2(0.0, step_uv.y), texel);
		samples[4] = read_art(TEXTURE, UV + step_uv * 0.7071, texel);
		samples[5] = read_art(TEXTURE, UV - step_uv * 0.7071, texel);
		samples[6] = read_art(TEXTURE, UV + step_uv * vec2(0.7071, -0.7071), texel);
		samples[7] = read_art(TEXTURE, UV + step_uv * vec2(-0.7071, 0.7071), texel);

		float min_alpha = center.a;
		float sum_alpha = 0.0;
		float sum_weight = 0.0;
		vec3 sum_rgb = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			vec4 s = samples[i];
			float clean = s.a * (1.0 - key_residue(s.rgb));
			float weight = clean * clean;
			sum_alpha += clean;
			sum_rgb += s.rgb * weight;
			sum_weight += weight;
			min_alpha = min(min_alpha, s.a);
		}
		// Detect the complete contaminated rim, including the 2-4 pixel
		// colored chunks in the compressed animation and final still.
		vec2 outer = step_uv * 2.8;
		float outer_alpha = min(
			min(read_art(TEXTURE, UV + vec2(outer.x, 0.0), texel).a,
				read_art(TEXTURE, UV - vec2(outer.x, 0.0), texel).a),
			min(read_art(TEXTURE, UV + vec2(0.0, outer.y), texel).a,
				read_art(TEXTURE, UV - vec2(0.0, outer.y), texel).a));
		float risk = 1.0 - smoothstep(0.55, 0.98, min_alpha);
		float rim = 1.0 - smoothstep(0.55, 0.98, outer_alpha);
		float residue = key_residue(center.rgb);
		float edge = max(risk, rim * smoothstep(0.08, 0.50, residue));
		// A few opaque key chunks lie between touching props and have no
		// nearby transparent texel. Remove only unmistakably neon primaries.
		float exact_red = smoothstep(0.50, 0.73, center.r) *
			(1.0 - smoothstep(0.12, 0.25, center.g)) *
			(1.0 - smoothstep(0.09, 0.21, center.b));
		float exact_yellow = smoothstep(0.60, 0.87, center.r) *
			smoothstep(0.56, 0.83, center.g) *
			(1.0 - smoothstep(0.10, 0.22, center.b));
		edge = max(edge, max(exact_red, exact_yellow));
		float clean_center = center.a * (1.0 - residue * edge);
		float filtered = min(center.a, mix(clean_center, sum_alpha / 8.0, 0.30));
		float alpha = mix(clean_center, filtered, risk) * (1.0 - 0.74 * residue * edge);
		vec3 neighbor_rgb = sum_rgb / max(sum_weight, 0.0001);
		float recolor = edge * max(residue, (1.0 - center.a) * 0.85);
		vec3 rgb = mix(center.rgb, neighbor_rgb, recolor * step(0.001, sum_weight));
		COLOR = vec4(rgb, alpha) * vertex_tint;
	}
}