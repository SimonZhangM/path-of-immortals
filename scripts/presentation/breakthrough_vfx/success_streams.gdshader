shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float seconds;
uniform float lengths[10];
uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec4 stream;
void vertex() { stream = COLOR; }

float pulse(float x,float width) {
	float v=x/width;
	return exp(-v*v);
}

vec3 feather(vec2 uv,float scale) {
	vec2 p=vec2(532.,98.)-2.*uv/scale;
	float lod = max(0.,log2(2.*length(fwidth(uv))/(2.35*scale)));
	return textureLod(brush,clamp(p,vec2(3.),vec2(637.,193.))/vec2(640.,410.),min(lod,2.7)).rgb;
}

vec3 plume(vec2 uv,float length_px,float progress,float theta,vec3 params) {
	float h=theta*1.15+params.x*15.;
	float mid=params.x+.027*sin(h);
	float size=params.z*(.96+.12*cos(h));
	float amount=smoothstep(mid-.159,mid+.006,progress)*(.87+.15*sin(h+1.1));
	return feather(vec2((mid-uv.x)*length_px*params.y,uv.y),size)*amount;
}

void fragment() {
	int id=int(round(stream.r*16.));
	float t=seconds;
	float power=stream.g*smoothstep(.24,1.92,t)*(1.+.32*pulse(t-2.53,.38));
	float start=.1+.06*float(id%3);
	float reach=smoothstep(start,start+(id>5?1.85:1.45),t);
	float x=UV.x, y=UV.y;
	float u=clamp(x/max(.001,reach),0.,1.);
	float taper=4.*u*(1.-u)*(id>5?.65:1.);
	float phase=stream.b;
	float theta=phase*TAU+.89*t;
	float d=y/max(.001,taper);
	float core=(pulse(d,.96)+.44*pulse(d,2.4)+.23*pulse(d,6.)+.105*pulse(d,18.))*min(1.,taper*8.);
	float wisps=0.;
	for(int j=-3;j<=3;j++){
		if(j==0) continue;
		float n=float(j);
		float lift=(5.+4.3*cos(theta+n*.8+x*7.))*n*stream.g;
		if(id==2)lift*=1.-.83*pulse(x-.69,.115);
		float line=lift*pow(max(0.,sin(u*PI)),1.5)*sin(x*4.3+n*.63+theta*.34);
		wisps+=pulse(y-line,1.32-.16*abs(n))*(1.-.135*abs(n))*smoothstep(0.,.2,taper);
	}
	vec3 light=vec3(1.,.73,.29)*core*.75+vec3(1.,.83,.48)*wisps*.53;
	if(id<=5){
		const vec3 marks[5]=vec3[5](vec3(.859,1.,1.16),vec3(.229,-1.,.69),vec3(.958,1.,1.08),vec3(.415,-1.,.71),vec3(.82,1.,.34));
		float len=lengths[id-1];
		vec3 spark=plume(UV,len,reach,theta,marks[id-1]);
		if(id==1)spark+=plume(UV,len,reach,theta,vec3(.26,-1.,.98));
		if(id==3)spark+=plume(UV,len,reach,theta,vec3(.308,-1.,.95));
		spark*=1.+.27*pulse(t-2.48,.39);
		float arrow=fract(phase+t*.248);
		spark+=feather(vec2((arrow-x)*len,y),.61)*.63*smoothstep(0.,.25,arrow)*smoothstep(0.,.22,reach-arrow);
		if(reach<.997)spark+=feather(vec2((reach*.94-x)*len,y),1.03)*smoothstep(0.,.35,reach)*smoothstep(0.,.27,1.-reach);
		light+=spark*.88;
	}
	light*=power*stream.a*(1.-smoothstep(24.,34.,abs(y)))*smoothstep(0.,.018,x)*smoothstep(0.,.018,1.-x);
	// Compress the crossing filaments without washing out their amber tone.
	vec3 radiance=1.-exp(-light*vec3(1.32,1.16,1.11));
	COLOR=vec4(radiance,.67*radiance.r);
}
