shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float draw_width = 616.0;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
varying float local_x;
void vertex(){ local_x = VERTEX.x / draw_width; }

float rand2(vec2 p){
	vec3 s = fract(p.xyx * vec3(.1031,.11369,.13787));
	s += dot(s,s.yzx + 19.19);
	return fract((s.x+s.y)*s.z);
}
float n(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rand2(i),rand2(i+vec2(1,0)),f.x),
		mix(rand2(i+vec2(0,1)),rand2(i+vec2(1)),f.x),f.y);
}
float pool(vec2 p,vec2 c,vec2 r){
	return 1.-smoothstep(.53,1.,length((p-c)/r));
}
float band(float x,float l,float h,float edge){
	return smoothstep(l-edge,l+edge,x)*(1.-smoothstep(h-edge,h+edge,x));
}
// Geometry is fixed in the illustration. The height coordinate is proportional
// to travel time, so a ripple lengthens and accelerates as it falls.
vec3 drop_path(vec2 p, vec2 lip, float bend, float length_scale, vec2 widths,
		float foot, float lane, float rate) {
	float h=max(p.y-lip.y,0.);
	float center=lip.x+bend*(1.-exp(-h/length_scale));
	float width=mix(widths.x,widths.y,1.-exp(-h/107.));
	float u=(p.x-center)/width;
	float mask=(1.-smoothstep(.68,1.1,abs(u)))*smoothstep(-3.,14.,p.y-lip.y)
		*(1.-smoothstep(foot-64.,foot+5.,p.y));
	float travel=2.*h/(1.+sqrt(1.+.012*h));
	return vec3(u*widths.y+lane,travel/rate,mask);
}

vec3 plunge(vec3 src,vec3 lane,float t) {
	// All three textures move downstream. No animated distortion of the source.
	float x=lane.x, s=lane.y-t*121.;
	float mass=n(vec2(.061*x,s*.036));
	float strand=x+5.2*(mass-.5);
	float sheet=n(vec2(.154*strand+31.,.059*s+.8*mass));
	float braid=n(vec2(.318*strand,.098*s+14.+.93*sheet));
	float spray=n(vec2(.5*strand+4.,.198*s+.58*braid));
	float foam=.32*mass+.34*sheet+.24*braid+.10*spray;
	float deep=1.-smoothstep(.23,.61,foam);
	float froth=smoothstep(.48,.76,foam+.055*(spray-.5));
	// Keep shading from the cliffs while replacing the static white flecks.
	vec3 body=src*(1.-vec3(.29,.255,.205)*deep);
	body=mix(body,vec3(.965,.986,1.),froth*.77);
	body+=(braid-.5)*.064+(spray-.5)*.048;
	return mix(src,body,lane.z);
}

// The stage-one painting has three separate depth ranges. Keep the outer
// sky clear. The ravine feeds the mist at the bend below the right-hand pines.
float bank(vec2 p,vec2 center,vec2 radius,float slope){
	vec2 d=p-center;
	d.y+=d.x*slope;
	vec2 q=d/radius;
	return 1.-smoothstep(.08,1.,dot(q,q));
}
float cloud_ink(vec3 base){
	float cool=smoothstep(-.087,.019,base.b-base.r);
	float pale=smoothstep(.46,.84,min(base.b,base.g));
	return cool*pale;
}
vec3 hanging_mist(vec3 base,vec3 air,float coverage,float ink,vec3 wash,float lift) {
	// Use the same shading as the river map, with daylight on the spray.
	vec3 shade=mix(vec3(.155,.124,.095),vec3(.185,.152,.108),lift);
	vec3 cloud=mist_color(base,wash,air,ink,shade,.73);
	cloud+=vec3(.069,.035,.004)*smoothstep(-.22,.25,air.x)*lift;
	return mix(base,clamp(cloud,vec3(0.),vec3(1.)),coverage);
}

// Feather by both landform and water colour so leaves, the ledge and steps stay fixed.
void fragment(){
	vec2 p=UV*1003.;
	float t=clock;
	vec3 src=COLOR.rgb;
	vec3 col=src;
	float x=p.x,y=p.y;
	if(x>168. && x<624. && y>43. && y<510.){
		vec3 lane=drop_path(p,vec2(280,55),97.,150.,vec2(37,78),497.,0.,1.);
		vec3 west=drop_path(p,vec2(216,58),-12.,175.,vec2(12,26),423.,156.,.87);
		vec3 east=drop_path(p,vec2(396,132),72.,112.,vec2(15,24),478.,227.,.88);
		vec3 high=drop_path(p,vec2(340,68),47.,63.,vec2(14,24),170.,283.,.79);
		vec3 far=drop_path(p,vec2(530,269),40.,76.,vec2(20,50),508.,382.,.72);
		vec3 rim=drop_path(p,vec2(495,163),11.,63.,vec2(7,15),294.,472.,.64);
		if(west.z>lane.z) lane=west;
		if(east.z>lane.z) lane=east;
		if(high.z>lane.z) lane=high;
		if(far.z>lane.z) lane=far;
		if(rim.z>lane.z) lane=rim;
		// Neutral whites and blue shadows only. Rock faces and leaves stay put.
		lane.z*=smoothstep(.34,.67,src.b)*(1.-smoothstep(.012,.083,src.r-src.b))
			*(1.-smoothstep(.04,.12,src.g-src.b));
		if(lane.z>.001) col=plunge(src,lane,t);
	}
	if(y>120. && y<654.){
		// Narrow ribbons between the distant, cool ridges. None above the peak.
		float ridge=bank(p,vec2(858.,270.),vec2(128.,67.),.25);
		ridge=max(ridge,bank(p,vec2(912.,344.),vec2(154.,72.),.37));
		ridge=max(ridge,bank(p,vec2(952.,403.),vec2(121.,43.),.15));
		ridge=max(ridge,bank(p,vec2(812.,204.),vec2(86.,34.),.06)*.64);
		float fog=cloud_ink(src);
		// The water at the base drifts past the rocks in two overlapping banks.
		float low=bank(p,vec2(446.,493.),vec2(191.,96.),-.30);
		low=max(low,bank(p,vec2(595.,518.),vec2(212.,102.),.06));
		low=max(low,bank(p,vec2(694.,481.),vec2(124.,91.),.41));
		low=max(low,bank(p,vec2(740.,561.),vec2(155.,68.),-.18));
		low=max(low,bank(p,vec2(827.,597.),vec2(84.,53.),.09)*.69);
		float left=bank(p,vec2(174.,400.),vec2(141.,70.),-.10);
		left=max(left,bank(p,vec2(241.,465.),vec2(74.,59.),.28));
		// The lantern roof, the boulder on the left and the dais stand in front.
		left*=1.-smoothstep(370.,379.,y)*(1.-smoothstep(16.,22.,abs(x-133.)));
		left*=1.-smoothstep(400.+.34*abs(x-133.),409.+.34*abs(x-133.),y)*(1.-smoothstep(216.,223.,x));
		left*=1.-smoothstep(471.,507.,y);
		left*=1.-smoothstep(216.,245.,x)*smoothstep(405.,436.,y);
		float foot=559.+.068*(x-437.)+44.*smoothstep(623.,757.,x);
		low*=1.-smoothstep(foot-14.,foot,y);
		low*=smoothstep(310.,370.,x);
		low*=1.-bank(p,vec2(340.,514.),vec2(106.,53.),-.22);
		low*=1.-bank(p,vec2(828.,525.),vec2(87.,64.),.65);
		float nearby=max(low,left);
		float reach=max(nearby,ridge);
		if(reach>.001){
			// Allow soft air to cover cool shaded rock, but exclude sunlit leaves.
			float boundary=smoothstep(.18,.64,src.b)*smoothstep(-.09,.024,src.b-src.r);
			float clear=max(fog,.75*boundary);
			float t0=fract(t/24.+.13);
			float t1=fract(t/12.+.57);
			float distant=1.-smoothstep(363.,416.,y);
			vec2 valley_pos=vec2(x,y+mix(.10,.32,distant)*(x-830.));
			vec3 high_air=cloud_shape(valley_pos*vec2(1.28,1.58),t0);
			vec2 spray_pos=vec2(.91*x-.44*y,.45*x+.93*y);
			vec3 spray_air=cloud_shape(spray_pos*vec2(1.06,1.12)+vec2(45.,67.),t1);
			float rising=step(ridge,nearby);
			vec3 air=mix(high_air,mix(high_air,spray_air,.79),rising);
			// Translate existing wisps along the slope with two soft, offset passes.
			// Only samples of actual mist can be carried. No displaced silhouettes.
			float f=fract(6.*mix(t0,t1,rising)+.07*sin(y*.035));
			vec2 drift=mix(vec2(22.,-5.),vec2(26.,-16.),rising);
			vec2 off=drift*(.5-f)+vec2(0.,air.z*.39);
			vec3 a=textureLod(TEXTURE,UV+off/1003.,.7).rgb;
			vec3 b=textureLod(TEXTURE,UV+(off+drift*(f<.5?-.5:.5))/1003.,.7).rgb;
			float carry=fog*smoothstep(.64,.91,src.g);
			vec3 first=mix(col,a,carry*cloud_ink(a));
			vec3 second=mix(col,b,carry*cloud_ink(b));
			vec3 wash=mix(first,second,.5+.5*cos(TAU*f));
			float amount=max(.86*ridge,.91*nearby)*clear;
			col=hanging_mist(col,air,amount,fog,wash,rising);
		}
	}
	if(y>618.){
		float lip=band(x-.23*(y-630.),612.,662.,6.)*band(y,638.,734.,9.);
		float stair=band(x,502.,606.,8.)*band(y,772.,807.,7.)+pool(p,vec2(371,795),vec2(22,25));
		float sheet=max(lip,stair)*smoothstep(-.058,.017,src.b-src.r)*smoothstep(.39,.83,src.g);
		float creek=max(max(pool(p,vec2(595,861),vec2(294,56)),pool(p,vec2(740,904),vec2(110,82))),
			max(pool(p,vec2(868,748),vec2(222,62)),pool(p,vec2(866,804),vec2(128,53))));
		creek*=smoothstep(-.032,.055,src.b-src.r);
		if(sheet+creek>.001){
			float streak=n(vec2((x-y*.15)/4.3,(y-94.*t)/15.))-.5;
			float rip=n(vec2((x+36.*t)/21.,(y-9.*t)/4.8))-.5;
			float glint=n(vec2((x+28.*t)/8.,(y-11.*t)/2.4+2.*rip));
			vec2 off=vec2(-2.2,-10.)*sheet*streak+vec2(6.1*rip,1.5*rip+glint-.5)*creek;
			col=mix(src,texture(TEXTURE,UV+off/1003.).rgb,min(1.,sheet+creek)*.92);
			col+=vec3(.98,.99,1.)*(sheet*.27*streak+creek*(.14*rip+.27*smoothstep(.78,1.,glint)));
		}
	}
	float fire=pool(p,vec2(135.,486.),vec2(53,28));
	col+=fire*vec3(.21,.118,.041)*(.46+.24*sin(4.6*t)+.24*sin(7.7*t+.45*sin(t*4.)));
	COLOR=vec4(col,COLOR.a*(1.-smoothstep(.90,1.,local_x)));
}
