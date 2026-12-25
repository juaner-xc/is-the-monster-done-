shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float rift : hint_range(0.0, 1.0) = 0.0;
uniform float clock_time = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}
float mist(vec2 p) {
	return noise(p)*0.57 + noise(p*2.03+7.1)*0.29 + noise(p*4.11-3.7)*0.14;
}

void fragment() {
	// Local canvas art coordinates: surface of the soup, not the body of the pot.
	vec2 p = UV * vec2(640.0, 500.0) - vec2(320.0, 370.0);
	float t = clock_time;
	float power = max(charge * 0.78, rift);
	float cold = smoothstep(0.03, 0.84, rift);
	vec3 warm = vec3(1.0, 0.63, 0.19);
	vec3 blue = vec3(0.28, 0.76, 1.0);
	vec3 tint = mix(warm, blue, cold);
	vec3 pearl = mix(vec3(1.0, 0.92, 0.59), vec3(0.76, 0.94, 1.0), cold);

	// Ripples in the liquid, foreshortened to the elliptical opening.
	vec2 q = p / vec2(133.0, 27.0);
	float radial = length(q);
	float angle = atan(q.y, q.x + 0.0001);
	float turbulence = mist(q*3.5 + vec2(t*.22, -t*.16));
	float ripple = 0.5 + 0.5 * sin(radial * 20.0 - angle * 2.0 + t * (1.6+rift*2.0) + turbulence*3.5);
	float surface = (1.0-smoothstep(0.78,1.07,radial));
	float liquid_glow = surface * (0.075 + ripple*ripple*0.18 + turbulence*0.14) * power;
	float mouth = exp(-dot(q*0.8,q*0.8)) * power * 0.21;
	float halo = exp(-dot(p/vec2(166.,76.),p/vec2(166.,76.))) * power * 0.075;

	// Rising, twisting aurora-like vapor. Soft volume, no hard zigzag or falling snow.
	float height = 70.0 + 200.0 * rift;
	float h = -p.y / height;
	float extent = smoothstep(0.0,0.10,h) * (1.0-smoothstep(0.73,1.0,h));
	float x = p.x / (46.0 + 73.0 * h + 24.0 * rift);
	float detail = mist(vec2(x*2.2, h*5.7+t*.48));
	float sway = sin(h*6.0 - t*1.3)*0.39*h;
	float a = sin(h*10.6-t*(2.2+rift*1.4))*0.70;
	float b = sin(h*10.6-t*(2.2+rift*1.4)+2.4)*0.70;
	float ribbon = exp(-pow(abs((x-sway-a-detail*.23)*3.1),2.0));
	float ribbon2 = exp(-pow(abs((x-sway-b+detail*.19)*3.8),2.0));
	float cloud = exp(-pow(abs((x-sway)*1.30),2.0)) * smoothstep(0.25,0.79,detail);
	float vapor = extent * power * (cloud*0.27 + ribbon*0.24 + ribbon2*0.15) * (0.55+detail*.65);
	float core = extent * rift * ribbon * smoothstep(0.4,0.7,detail) * 0.16;

	// Subtle colored illumination on the rim, and light from within.
	// A tiny luminous fissure flickers INSIDE the soup just before the CG close-up.
	float arc_x = 0.09*sin(q.y*8.0+t*3.0)+0.04*sin(q.y*21.0-t*2.0);
	float arc = exp(-abs(q.x-arc_x)*38.0) * (1.0-smoothstep(0.52,0.89,abs(q.y)));
	float discharge = smoothstep(0.68,0.95,rift) * (0.68+0.32*sin(t*13.0)*sin(t*13.0));
	vec3 light = tint*(halo+mouth+vapor+liquid_glow) + pearl*(liquid_glow*0.34+core+arc*discharge*0.75);
	COLOR = vec4(light, 1.0);
}
