shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.49,0.16,0.95,1.0);
uniform float dissolve : hint_range(0.0,1.0) = 0.0;
uniform float opacity : hint_range(0.0,1.0) = 0.8;
varying vec3 local_pos;
void vertex(){
    local_pos=VERTEX;
    VERTEX += NORMAL * (sin(VERTEX.y*11.0+TIME*2.2)*sin(VERTEX.x*8.0-TIME*1.4))*0.035;
}
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
void fragment(){
    vec3 p=local_pos;
    float w=sin(p.x*12.0+p.y*7.0+TIME*2.0)+sin(p.z*10.0-p.y*13.0-TIME*1.1);
    float grain=hash(floor(p*19.0));
    float field=clamp(0.5+w*0.16+grain*0.17,0.0,1.0);
    float rim=pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),2.1);
    float veins=pow(max(0.0,1.0-abs(w)*2.8),3.0);
    float keep=smoothstep(dissolve-0.045,dissolve+0.025,field);
    float edge=(1.0-smoothstep(0.025,0.12,abs(field-dissolve)))*step(0.01,dissolve);
    ALBEDO=mix(vec3(0.085,0.025,0.155),tint.rgb,clamp(rim*0.85+veins*0.48,0.0,1.0));
    EMISSION=tint.rgb*(rim*0.92+veins*0.50)+vec3(1.0,0.76,0.39)*edge;
    ALPHA=opacity*keep*max(0.46,rim*0.91+veins*0.55);
}