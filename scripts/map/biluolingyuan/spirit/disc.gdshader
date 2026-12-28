shader_type canvas_item;
render_mode unshaded,blend_add;
uniform float seconds;
uniform float arrival;
uniform float charge;
uniform float leave;

float ring(float d,float width){
	return exp(-d*d/(width*width));
}
float etched(float d){
	return ring(d,1.35)+.45*ring(d,4.)+.23*ring(d,10.);
}
float wink(float angle,float time){
	float d=abs(mod(angle-time+PI,TAU)-PI);
	return exp(-d*d*23.);
}
void fragment(){
	vec2 p=(UV-.5)*vec2(302.,150.);
	// The dais is skewed to the left towards the viewer.
	vec2 q=vec2(p.x+p.y*.196,p.y/.421);
	float r=length(q);
	float a=atan(q.y,q.x+.0001);
	float f=abs(mod(a-1.92+PI,TAU)-PI)/PI;
	float draw_a=smoothstep(f-.09,f+.04,arrival*1.18);
	float draw_b=smoothstep(1.-f-.13,1.-f+.06,clamp(arrival*2.28-1.06,0.,1.)*1.2);
	float outer=etched(r-89.2)*draw_a;
	float inner=etched(r-49.)*draw_b;
	float hue=.74+.17*cos(a*3.-seconds*1.99)+.09*cos(seconds*3.83+a*4.);
	vec3 green=vec3(.22,1.,.55);
	vec3 lime=vec3(.8,1.,.35);
	float power=(.52+.38*charge)*hue;
	vec3 light=green*(outer+inner)*power;
	light+=lime*ring(r-89.2,1.84)*wink(a,seconds*1.69)*.7*draw_a;
	light+=lime*ring(r-49.,1.43)*wink(a,1.-seconds*2.42)*.74*draw_b;
	light+=green*ring(r-69.,22.)*(.086+.088*hue)*arrival;
	light+=vec3(.2,1.,.48)*.34*ring(r-16.,2.)*draw_b;
	float lotus=charge*charge;
	float dart=.18+.82*pow(max(0.,cos(a*4.+seconds*2.8)),5.);
	light+=green*(.45*ring(r-102.,1.)+.17*ring(r-102.,4.9))*(.34+dart)*lotus;
	light+=lime*ring(r-99.,.9)*smoothstep(.87,.99,cos(a*48.+seconds*2.))*lotus;
	light+=vec3(.025,.46,.18)*ring(r,58.)*lotus*(.8+.25*hue);
	light+=vec3(.69,1.,.59)*(ring(r-38.,1.22)*.32+ring(r-43.,.85)*.19)*lotus;
	COLOR=vec4(light,smoothstep(0.,.16,arrival)*(1.-leave));
}
