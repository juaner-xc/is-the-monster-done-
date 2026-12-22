shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 magic_color : source_color = vec4(0.65,0.13,0.95,1.0);
uniform float strength : hint_range(0.0,2.0) = 1.0;
void fragment(){
    vec2 p=UV*2.0-1.0;
    float branch=0.22*sin(p.x*13.0)+0.12*sin(p.x*37.0)+0.045*sin(p.x*90.0);
    float d=abs(p.y-branch);
    float narrow=1.0-smoothstep(0.015,0.045,d);
    float bloom=exp(-d*8.0)*0.32;
    float forks=exp(-abs(p.y-branch-0.33*sin(p.x*18.0))*23.0)*0.35;
    float ends=1.0-smoothstep(0.86,1.0,abs(p.x));
    float pulse=0.77+0.23*sin(TIME*2.5+p.x*16.0);
    ALBEDO=mix(magic_color.rgb,vec3(0.97,0.72,1.0),narrow);
    EMISSION=magic_color.rgb*(narrow+bloom);
    ALPHA=clamp((narrow+bloom+forks)*ends*pulse*strength,0.0,1.0);
}