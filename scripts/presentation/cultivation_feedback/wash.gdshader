shader_type canvas_item;
render_mode unshaded;
uniform float phase;
float rand(vec2 p){
	vec3 f=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	f+=dot(f,f.yzx+19.19);return fract((f.x+f.y)*f.z);
}
float noise(vec2 p){
	vec2 i=floor(p),a=fract(p);
	a=a*a*(3.-2.*a);
	return mix(mix(rand(i),rand(i+vec2(1.,0.)),a.x),mix(rand(i+vec2(0.,1.)),rand(i+1.),a.x),a.y);
}
void fragment(){
	vec2 p=UV*2.-1.;
	p.y+=.08*p.x+.08*sin(3.*p.x+.4);
	float ink=noise(4.*p+1.4)*.23+noise(p*vec2(8.,19.))*.14+noise(p*vec2(12.,63.))*.08+noise(p*vec2(15.,150.))*.075;
	float d=length(p*vec2(1.04,.97));
	float k=d-ink+.235;
	float v=1.-smoothstep(.42,.92,k);
	float w=1.-smoothstep(.75,.84,k+noise(vec2(15.*p.x,p.y*90.))*.09);
	float dry=noise(p*vec2(12.,77.));
	vec3 base=mix(vec3(.018,.065,.124),vec3(.042,.175,.206),.75*smoothstep(.32,.84,d)+.16*dry);
	float a=clamp(.35*v+.52*w+.16*(1.-smoothstep(.48,1.,d)),0.,.96);
	a*=1.-smoothstep(phase-.17,phase+.03,abs(p.x)-ink*.5);
	base+=vec3(.49,.30,.068)*smoothstep(.84,.99,dry)*smoothstep(.52,.87,d)*.7;
	COLOR=vec4(base,COLOR.a*a);
}
