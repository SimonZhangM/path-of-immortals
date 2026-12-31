shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float seconds;
uniform vec4 left_light : source_color;
uniform vec4 right_light : source_color;
varying vec2 pos;
varying vec4 band;

void vertex(){
	pos = VERTEX;
	band = COLOR;
}

float beam(float x, float r){
	float d = x/r;
	return 1.0/(1.0+d*d);
}
float pulse(float a) {
	float p = .5+.5*cos(a);
	return p*p*p*p;
}

void fragment(){
	int kind = int(round(band.r*8.));
	float tier = round(band.a*8.);
	float side = 2.*band.g-1.;
	float t = seconds;
	float u = UV.x;
	float d = UV.y;
	float a = u*6.283185;
	float weight = band.b;
	vec3 gold = vec3(1.,.51,.095);
	vec3 hue = mix(left_light.rgb,right_light.rgb,smoothstep(555.,1045.,pos.x));
	vec3 ink = gold;
	float soft = 0.;
	float core = 0.;
	if(kind==0){
		float width = tier<.5 ? 16.1 : (tier<1.5?7.4:5.9);
		if(tier==1.) ink=vec3(.15,.52,1.);
		float flow = a*2.+t*side*(tier==1.?1.:-1.)+tier;
		float fall = sin(3.141593*u);
		float x = d/(.18+.82*fall);
		weight *= pow(max(0.,fall),1.2)*smoothstep(147.,193.,abs(pos.x-801.));
		soft = .88*beam(x,.57*width)+.25*beam(x,width);
		core = .54*beam(x,1.);
		for(int i=-3; i<=3; i++){
			float k = float(i);
			float lane = x-k*width*.313-1.15*sin(k*2.2+a+t*.63);
			core += beam(lane,.64)*(.27+.84*pulse(flow+k*2.9));
		}
	} else if(kind==1){
		ink = mix(left_light.rgb,right_light.rgb,band.g);
		float fall = max(0.,sin(3.141593*u));
		float x = d/(.18+.82*fall);
		float sweep = pulse(a-t*1.31-side*2.7);
		soft = (.51+.61*sweep)*beam(x,9.)+.23*beam(x,17.);
		weight *= smoothstep(0.,.105,u)*(1.-smoothstep(.88,1.,u));
		for(int i=-5;i<=5;i++){
			float k = float(i);
			float lane = x-k*2.81-.24*sin(k*1.59);
			float travel = .17+.86*pulse(a*2.-t*(1.74+.49*sin(k*4.1))+k*11.34);
			core += beam(lane,.53)*travel;
			soft += .19*travel*beam(lane,1.67);
		}
	} else if(kind==5){
		float q = .5+.5*cos(1.0833*t);
		float ray = pulse(a*4.-1.7*t);
		ink = vec3(1.,.59,.14);
		soft = (.52+.14*q+.22*ray)*beam(d,4.1)+.28*beam(d,1.6);
		core = .88*beam(d,.83)+(.26+.59*ray)*beam(d-3.4-.82*sin(3.*a+t),.41)
			+(.19+.35*q)*beam(d+2.7,.48);
	} else {
		if(kind==2){
			float rates[8] = float[8](-.2,.14,.17,-.155,.12,-.142,.099,.077);
			float ph = (a-t*rates[int(tier)]-tier*1.457)*(tier<3.?3.:5.);
			float current = pulse(ph);
			if(tier<3.) ink=mix(gold,hue,.77);
			soft = (.29+.58*current)*beam(d,4.3);
			core = (.43+.95*current)*beam(d,.74)
				+.37*pulse(ph+.78)*beam(d-3.35,.58)+.35*pulse(ph-.87)*beam(d+4.1,.45);
			if(tier==7.) core += .44*beam(abs(d)-1.56,.42);
		} else {
			ink = hue;
			float ph = (kind==3?a*5.:a*3.)-1.68*t;
			float line = kind==3?0.:4.6*sin(a*3.-.58*t);
			soft = (.53+.35*pulse(ph))*beam(d,6.4);
			core = (.52+.64*pulse(ph))*beam(d,.79)+.28*beam(d+5.6,.48)
				+(.22+.52*pulse(ph+.9))*beam(d-line,.76);
			if(kind==3) weight *= max(0.,sin(3.141593*u));
		}
		weight *= 1.-smoothstep(809.,816.,pos.y);
	}
	// Ease the outer edge to transparent, even where the background is a bright cloud.
	float extent = kind==0?29.:(kind==1?32.:(kind==2?12.:(kind==5?14.:16.)));
	weight *= 1.-smoothstep(.54,1.,abs(d)/extent);
	if(kind==5) weight *= .72*(1.-.47*smoothstep(0.,1.,(631.-pos.y)/53.));
	if(kind==4) weight *= .85-.55*(1.-smoothstep(0.,100.,abs(pos.x-799.)));
	if(kind==1) weight *= .76;
	vec3 light = (soft*ink+core*mix(ink,vec3(1.),.57))*weight;
	vec3 energy = vec3(1.)-exp(-light*1.3);
	float peak = max(max(energy.r,energy.g),energy.b);
	COLOR = vec4(energy,peak*(kind==1?.64:.50));
}
