shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float elapsed;
float soft(float d,float r){
	return exp(-d*d/(r*r));
}
float seam(float d){
	return soft(d,1.1)+.39*soft(d,3.5)+.16*soft(d,10.);
}
float sweep(float split_angle, float progress){
	return smoothstep(split_angle-.05,split_angle+.03,progress*1.1);
}
// The two near pedestals stand in front of the northern half of their grooves.
float block(vec2 p,vec2 top){
	vec2 q=p-top;
	float side=abs(q.x);
	return 1.-smoothstep(-1.,.35,max(side-22.,side*.38-10.7-q.y));
}
void fragment(){
	vec2 p=(UV-.5)*vec2(300.,148.);
	float t=elapsed;
	// Perspective of the inlaid rim. Its near arc is wider than the far one.
	float dy=p.y+1.45;
	vec2 v=vec2(p.x+.05*dy,dy/.417)/(1.+.00195*dy);
	float r=length(v);
	float a=atan(v.y,v.x+.0001);
	float k=abs(mod(a+.653+PI,TAU)-PI)/PI;
	float u=smoothstep(1.07,2.0,t);
	float w=smoothstep(1.41,2.31,t);
	float life=1.-smoothstep(2.78,3.98,t);
	float start=smoothstep(1.07,1.28,t);
	float core=smoothstep(1.88,2.43,t);
	float flow=soft(k-u*1.1,.059);
	float ripple=.82+.11*cos(5.*a-3.3*t)+.07*cos(3.*a+4.*t);
	vec3 jade=vec3(.12,1.,.48);
	vec3 bud=vec3(.66,1.,.37);
	vec3 spirit=vec3(.36,1.,.73);
	vec3 light=jade*seam(r-118.)*sweep(k,u)*.49*ripple;
	light+=bud*seam(r-118.)*.53*flow;
	light+=jade*(.41*seam(r-85.)+.26*seam(r-110.))*sweep(k,w)*smoothstep(1.41,1.78,t);
	light+=spirit*(.6*seam(r-48.)+.36*seam(r-34.))*core;
	float rays=smoothstep(.987,.999,cos(16.*a));
	float trace=smoothstep(0.,.05,w)*smoothstep(44.,49.,r)*(1.-smoothstep(109.,116.,r))*sweep(k,w);
	light+=bud*rays*trace*(.12+.36*soft(r-116.+w*79.,16.));
	light+=jade*soft(r,77.)*core*.13;
	light+=bud*soft(r-91.,16.)*ripple*.09*w;
	float outwave=smoothstep(2.93,3.88,t);
	light+=spirit*(seam(r-11.-outwave*113.)*.49)*sin(PI*outwave);
	light+=jade*(.13*soft(r-113.,18.))*sweep(k,u);
	float visible=(1.-block(p,vec2(77.5,30.5)))*(1.-block(p,vec2(-93.,29.)));
	COLOR=vec4(light,start*life*visible);
}
