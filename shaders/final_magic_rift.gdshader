shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 magic_color : source_color=vec4(0.60,0.16,1.0,1.0);
void fragment(){
	vec2 p=UV*2.0-1.0;
	float r=length(p);
	float a=atan(p.y,p.x);
	float t=TIME;
	float spiral=pow(0.5+0.5*sin(a*7.0-r*22.0+t*2.1+sin(r*14.0-t)),5.0);
	float ring=exp(-abs(r-0.82)*21.0);
	float inner=exp(-abs(r-0.70-0.075*sin(a*6.0+t))*34.0);
	float fade=smoothstep(0.10,0.44,r)*(1.0-smoothstep(0.89,1.0,r));
	float energy=clamp((spiral*0.65+ring*0.55+inner*0.44)*fade,0.0,1.0);
	ALBEDO=mix(magic_color.rgb,vec3(0.78,0.88,1.0),ring*0.65);
	EMISSION=magic_color.rgb*0.60;
	ALPHA=energy;
}
