shader_type canvas_item;
render_mode unshaded;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
void fragment() {
    vec2 uv = UV;
    float wave = 1.0 - 1.37 * progress;
    float edge = exp(-abs(uv.x-wave)*24.0);
    float envelope = sin(progress*3.14159);
    vec2 p = vec2(uv.x*1.78,uv.y)*49.0;
    p += vec2(TIME*0.65,-TIME*0.42);
    vec2 cell = floor(p);
    vec2 f = fract(p)-vec2(hash(cell),hash(cell+9.1));
    float star = (1.0-smoothstep(0.025,0.105,length(f))) * step(0.75,hash(cell+30.0));
    float wake = exp(-abs(uv.x-wave-0.08)*7.0);
    float glow = edge*0.13 + star*wake*0.67;
    COLOR = vec4(vec3(0.88,0.62,0.28),glow*envelope);
}
