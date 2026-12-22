shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D flame_tex : source_color, filter_linear;
uniform vec4 magic_color : source_color = vec4(0.64,0.08,1.0,1.0);
uniform float seed = 0.0;
void fragment(){
	float y=1.0-UV.y;
	float t=TIME*3.0+seed;
	float x=UV.x-0.5;
	float curl=sin(y*12.0-t)*0.09*y+sin(y*25.0-t*1.5)*0.035*y;
	float width=mix(0.43,0.045,pow(y,0.75));
	float silhouette=1.0-smoothstep(width*0.46,width,abs(x+curl));
	vec2 uv=vec2(UV.x+curl,fract(UV.y*0.85+t*0.13));
	float tex=texture(flame_tex,uv).a;
	float tongues=0.65+0.35*sin(x*24.0+y*13.0-t);
	float fade=smoothstep(0.0,0.11,y)*(1.0-smoothstep(0.79,1.0,y));
	float ink=silhouette*fade*(0.40+tex*0.6)*tongues;
	vec3 hot=mix(magic_color.rgb,vec3(1.0,0.63,0.91),pow(max(0.0,1.0-y),2.0)*0.7);
	ALBEDO=hot;
	EMISSION=hot*0.55;
	ALPHA=clamp(ink*0.68,0.0,1.0);
}
