shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float intensity = 1.0;
uniform float layer = 0.0;
uniform sampler2D reality_view : source_color, filter_linear;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	VERTEX.z += 0.18 * sin(UV.y * 13.0 + TIME * 1.1 + layer) * sin(UV.x * 3.14159);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float t = TIME;
	float y = p.y;
	float taper = pow(max(0.0, 1.0 - abs(y)*1.08), 0.65);
	float axis = 0.12*sin(y*8.0+0.5) + 0.055*sin(y*22.0-1.0) + 0.025*sin(y*48.0+t*1.2);
	float jagged = (noise(vec2(y*18.0, 3.4))-0.5)*0.14;
	float width = taper * (0.37 + 0.09*sin(y*14.0+0.5) + jagged);
	float edge = abs(p.x-axis) - width;
	float end_fade = 1.0-smoothstep(0.88,0.99,abs(y));
	float inner = 1.0-smoothstep(-0.018,0.018,edge);
	float rim = exp(-abs(edge)*80.0) * end_fade;
	float aura = exp(-abs(edge)*10.0) * end_fade;
	float flow = noise(vec2((p.x-axis)*12.0 + sin(y*10.0+t)*1.7, y*12.0-t*1.2));
	float ribbon = pow(0.5+0.5*sin(y*34.0 + flow*10.0 - t*3.1 + p.x*15.0),8.0);
	float branch = 0.0;
	for (int i=0;i<5;i++) {
		float k=float(i);
		float by=-0.67+k*0.32;
		float side=mod(k,2.0)*2.0-1.0;
		float reach=side*(p.x-axis)-width;
		float path=by+reach*(0.55+0.21*sin(k*2.0))+0.036*sin(reach*38.0+k);
		float seg=smoothstep(-0.015,0.035,reach)*(1.0-smoothstep(0.22,0.48,reach));
		branch=max(branch,exp(-abs(y-path)*165.0)*seg*(0.65+0.35*sin(t*4.0+k*2.0)));
	}
	float pulse = 0.88+0.12*sin(t*2.4);
	vec3 violet=vec3(0.42,0.09,0.95);
	vec3 cyan=vec3(0.19,0.75,1.0);
	vec3 dark=vec3(0.025,0.008,0.075);
	vec3 inside=mix(dark,vec3(0.21,0.035,0.46),flow*0.8) + cyan*ribbon*0.26;
	vec2 view_uv = vec2(clamp(0.5 + p.x * 0.72 + (flow-0.5)*0.04,0.0,1.0), clamp(UV.y+0.015*sin(t+y*9.0),0.0,1.0));
	vec3 beyond = texture(reality_view, view_uv).rgb;
	inside = mix(inside, beyond * vec3(0.72,0.56,0.94) + violet*ribbon*0.12, 0.68*inner);
	vec3 col=mix(violet,inside,inner);
	col=mix(col,vec3(0.92,0.96,1.0),clamp(rim*0.94+branch*0.75,0.0,1.0));
	if (layer > 0.5) {
		ALBEDO=mix(violet,cyan,rim*0.8);
		ALPHA=clamp((aura*0.26+rim*0.32+branch*0.25)*intensity,0.0,0.75);
	} else {
		ALBEDO=col;
		ALPHA=clamp((inner*0.96 + aura*0.42 + rim*0.8 + branch)*end_fade*intensity,0.0,1.0);
	}
	EMISSION=(violet*aura*0.55 + vec3(0.68,0.89,1.0)*(rim+branch)*0.8)*pulse*intensity;
}
