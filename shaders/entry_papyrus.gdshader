shader_type canvas_item;
render_mode unshaded;
uniform sampler2D plate : source_color, filter_linear, repeat_disable;
uniform float turn = 0.0;
uniform bool quiet = false;
float grain(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float fiber(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),mix(grain(i+vec2(0,1)),grain(i+vec2(1)),f.x),f.y);
}
float margin(vec2 uv){
 vec2 m=min(uv,1.-uv);
 return min(m.x,m.y);
}
void fragment(){
 vec2 aspect=vec2(1.777778,1.);
 vec2 n=normalize(vec2(.88,.56));
 float r=.085+.035*sin(3.14159*turn);
 float fold=mix(dot(aspect,n)+.005,-.19,turn);
 float d=dot(UV*aspect,n)-fold;
 float arc=asin(clamp(d/r,0.,1.));
 vec2 front=UV+n*(arc*r-max(d,0.))/aspect;
 vec2 back=UV+n*((3.14159-arc)*r-d-min(d,0.))/aspect;
 float aa=.0016;
 vec4 result=vec4(0.);
 if(quiet){
  result=vec4(texture(plate,UV).rgb,1.-turn);
 }else if(d<r && margin(back)>0.){
  float speck=grain(floor(back*vec2(1920.,1080.)));
  float cloud=fiber(back*vec2(26.,15.))*.6+fiber(back*vec2(88.,46.))*.4;
  float strands=fiber(back*vec2(65.,710.))+.6*fiber(back*vec2(990.,37.));
  vec3 paper=mix(vec3(.70,.46,.22),vec3(1.,.88,.63),cloud);
  paper+=(strands-.8)*.067+(speck-.5)*.057;
  paper=mix(paper,texture(plate,back).rgb,.115);
  float rim=margin(back);
  paper*=.78+.22*smoothstep(0.,.023,rim);
  float border=1.-smoothstep(.0005,.0017,abs(rim-.019));
  paper=mix(paper,vec3(.40,.23,.09),border*.5);
  float light=.97+.09*cos(arc)-.38*pow(sin(arc),3.);
  result=vec4(paper*light,1.);
 }else if(d<r && margin(front)>=0.){
  float shadow=1.-.28*exp(-max(0.,-margin(back))*24.)*smoothstep(0.,.12,turn);
  result=vec4(texture(plate,front).rgb*shadow*(1.-.34*pow(sin(arc),3.)),1.);
 }else{
  result=vec4(.075,.035,.012,.48*exp(-max(0.,d-r)*15.)*smoothstep(0.,.07,turn)*(1.-smoothstep(.88,1.,turn)));
 }
 COLOR=result;
}
