shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 magic_color : source_color = vec4(0.72,0.28,1.0,1.0);
uniform float strength = 1.0;
uniform float spin = 0.23;
float band(float r,float center,float w){return 1.0-smoothstep(w,w+0.012,abs(r-center));}
void fragment(){
    vec2 p=UV*2.0-1.0;
    float r=length(p);
    float a=atan(p.y,p.x)+TIME*spin;
    float b=atan(p.y,p.x)-TIME*spin*0.67;
    float outer=band(r,0.91,0.010)+band(r,0.79,0.009);
    float inner=band(r,0.53,0.011)+band(r,0.19,0.011);
    float ticks=(1.0-smoothstep(0.035,0.11,abs(sin(a*18.0))))*smoothstep(0.81,0.83,r)*(1.0-smoothstep(0.87,0.89,r));
    float star=band(r,0.63+0.10*cos(b*6.0),0.012);
    float glyph=band(r,0.69+0.035*cos(a*12.0),0.010);
    float spokes=(1.0-smoothstep(0.018,0.055,abs(sin(b*6.0))))*smoothstep(0.22,0.25,r)*(1.0-smoothstep(0.49,0.53,r));
    float pulse=0.8+0.2*sin(TIME*3.0-r*14.0);
    float haze=exp(-abs(r-0.84)*14.0)*0.25+exp(-r*r*8.0)*0.14;
    float ink=clamp(outer+inner+ticks+star+glyph+spokes,0.0,1.0);
    ALBEDO=mix(magic_color.rgb,vec3(1.0,0.92,0.83),ink*0.36);
    EMISSION=magic_color.rgb*ink*0.65;
    ALPHA=clamp((ink*0.92+haze)*strength*pulse,0.0,1.0)*(1.0-smoothstep(0.96,1.0,r));
}