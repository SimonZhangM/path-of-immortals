shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float elapsed = 0.0;
instance uniform vec4 facets; // two points along the brightest facets in source pixels
instance uniform vec4 schedule; // peak times, size, tint
varying flat vec4 anim;

void vertex(){
	float sec=mod(elapsed, 12.0);
	vec2 age=mod(sec-schedule.xy+6.,12.)-6.;
	anim=vec4(age, min(abs(age.x),abs(age.y)),schedule.z);
}
float star(vec2 p, float s, float t){
	float a=.17*sin(t*3.1) + .09;
	vec2 v=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p/s;
	vec2 q=abs(v);
	float d=length(v);
	return exp(-.13*d*d)*1.45
	      + .88*exp(-q.x*.062-q.y*1.30)+1.06*exp(-q.x*1.36-q.y*.050)
	      + .44*exp(-abs(q.x-q.y)*1.93-d*.234);
}
void fragment(){
	vec3 base=COLOR.rgb;
	vec3 tint=schedule.w>1.5 ? vec3(.35,1.,.88) : (schedule.w>.5 ? vec3(.72,.53,1.) : vec3(.50,.82,1.));
	vec3 shine=vec3(0.);
	if (anim.z < .96) {
		bool second=abs(anim.y)<abs(anim.x);
		float age=second ? anim.y : anim.x;
		float scale=anim.w*(second?.82:1.);
		vec2 p=(UV/TEXTURE_PIXEL_SIZE)-(second?facets.zw:facets.xy);
		float bloom=smoothstep(-.48,-.035,age)*(1.-smoothstep(.04,.69,age));
		float spark=smoothstep(-.23,.0,age)*(1.-smoothstep(.012,.41,age));
		float envelope=1.-smoothstep(12.,67.*scale,length(p));
		float veining=smoothstep(.031,.18,base.b-base.r)*smoothstep(.22,.65,base.b);
		float sweep=(p.x*.8-p.y*.6)/scale-105.*(age+.14);
		float prism=exp(-.012*sweep*sweep)*.65+.23*exp(-.002*(sweep+9.)*(sweep+9.));
		shine+=tint*(.095+.34*prism)*envelope*veining*bloom;
		shine+=tint*exp(-length(p)/(.6+13.*scale))*.34*bloom*envelope;
		shine+=mix(tint,vec3(1.),.71)*spark*star(p,scale*(.48+.82*spark),age)*envelope;
		// Tiny separated motes peel away from the flash and disappear.
		for(int j=0;j<5;j++){
			float i=float(j);
			float life=clamp((age+.21-.074*i)*1.29,0.,1.);
			float f=sin(PI*life);
			vec2 d=scale*vec2(sin(21.*i+schedule.x)*(9.+14.*life),-4.-26.*life+7.*cos(7.*i));
			float r=length(p-d);
			shine+=mix(tint,vec3(1.),.44)*f*f*(1.08*exp(-r*r*.52)+.17*exp(-.074*r*r));
		}
	}
	COLOR=vec4(shine,1.);
}
