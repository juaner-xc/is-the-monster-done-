shader_type canvas_item;
render_mode unshaded;
uniform sampler2D image_a : source_color, filter_linear;
uniform sampler2D image_b : source_color, filter_linear;
uniform float blend_amount : hint_range(0.0,1.0) = 0.0;
uniform float zoom_a = 1.0;
uniform float zoom_b = 1.0;
uniform float pan_a = 0.0;
uniform float pan_b = 0.0;
uniform float veil = 1.0;
uniform float elapsed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec2 ua = (UV-0.5)/zoom_a+0.5+vec2(pan_a,0.0);
	vec2 ub = (UV-0.5)/zoom_b+0.5+vec2(pan_b,0.0);
	vec3 a = texture(image_a,clamp(ua,vec2(0.0),vec2(1.0))).rgb;
	vec3 b = texture(image_b,clamp(ub,vec2(0.0),vec2(1.0))).rgb;
	float n = noise(UV*vec2(31.0,13.0))*0.22+UV.x*0.78;
	float mask = smoothstep(n-0.38,n+0.38,mix(-0.39,1.39,blend_amount));
	vec3 c = mix(a,b,mask);
	float edge = (1.0-smoothstep(0.02,0.20,abs(mask-0.5)))*sin(blend_amount*3.14159);
	c += vec3(0.12,0.075,0.025)*edge;
	// Subtle dust, not a second layer of dramatic visual noise.
	vec2 p=UV*vec2(70.0,25.0)+vec2(-elapsed*0.8,elapsed*0.34);
	vec2 cell=floor(p), local=fract(p)-vec2(hash(cell),hash(cell+13.0));
	float mote=(1.0-smoothstep(0.03,0.105,length(local)))*step(0.96,hash(cell+5.0));
	c += vec3(0.16,0.105,0.05)*mote*veil;
	float shade=smoothstep(.735,.975,UV.y);
	c=mix(c,vec3(.075,.034,.016),shade*.83*veil);
	COLOR=vec4(c,COLOR.a);
}

