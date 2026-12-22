shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 magic_color : source_color = vec4(1.0,0.45,0.12,1.0);
void fragment(){
    float x=abs(UV.x-0.5)*2.0;
    float edge=exp(-abs(x-0.88)*35.0);
    float chevron=1.0-smoothstep(0.035,0.14,abs(fract(UV.y*8.0-x*0.36+TIME*2.3)-0.5));
    float end_fade=smoothstep(0.0,0.035,UV.y)*(1.0-smoothstep(0.965,1.0,UV.y));
    ALBEDO=mix(magic_color.rgb,vec3(1.0,0.88,0.68),edge*0.65);
    EMISSION=magic_color.rgb*0.45;
    ALPHA=(0.09+edge*0.75+chevron*0.47*(1.0-x))*end_fade*(1.0-smoothstep(0.94,1.0,x));
}
