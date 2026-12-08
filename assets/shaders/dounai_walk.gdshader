shader_type spatial;

uniform sampler2D coat_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D coat_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D coat_roughness : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D coat_metalness : hint_default_black, filter_linear_mipmap_anisotropic;
uniform float gait_phase = 0.0;
uniform float gait_weight = 0.0;

void vertex() {
	// The imported sculpt faces -X and its shoes lie on either side of Z=0.
	float side = smoothstep(-0.025, 0.025, VERTEX.z);
	float step_phase = fract(gait_phase + step(0.5, side) * 0.5);
	float stance = 1.0 - 4.0 * step_phase;
	float swing = smoothstep(0.5, 1.0, step_phase);
	float stride = mix(stance, mix(-1.0, 1.0, swing), step(0.5, step_phase));
	float lift = sin(PI * clamp((step_phase - 0.5) * 2.0, 0.0, 1.0));
	float leg = 1.0 - smoothstep(-0.47, -0.22, VERTEX.y);
	float arm = smoothstep(0.104, 0.156, abs(VERTEX.z))
		* smoothstep(-0.30, -0.24, VERTEX.y) * (1.0 - smoothstep(-0.11, -0.055, VERTEX.y));
	VERTEX.x -= gait_weight * stride * (0.114 * leg - 0.038 * arm);
	VERTEX.y += gait_weight * (0.072 * lift * leg
		+ 0.012 * (1.0 - leg) * (0.5 - 0.5 * cos(gait_phase * TAU * 2.0)));
}

void fragment() {
	ALBEDO = texture(coat_color, UV).rgb;
	NORMAL_MAP = texture(coat_normal, UV).rgb;
	ROUGHNESS = texture(coat_roughness, UV).r;
	METALLIC = texture(coat_metalness, UV).r;
}
