shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform sampler2D willow : filter_linear_mipmap, repeat_disable;
uniform float seconds;
const vec2 D=vec2(1920.,1080.);
const vec2 NATIVE=vec2(2787.,1568.);
const vec2 ATLAS=vec2(1024.,704.);
float soft(float d,float r){return 1.-smoothstep(0.,r,abs(d));}

vec4 stem_motion(vec2 p){
	// Top, free tip, gust amplitude in source pixels, phase offset. Neighbouring
	// sprays share the same wind, but their different lengths stagger the tips.
	if(p.x<1600.) return vec4(275.,504.,7.6,.07);
	if(p.x<1710.) return vec4(237.,379.,4.65,.41);
	if(p.x<1810.) return vec4(224.,353.,4.15,.67);
	if(p.x<1920.) return vec4(312.,443.,4.2,1.05);
	if(p.x<1970.) return vec4(292.,435.,4.55,1.35);
	if(p.x<2170.) return vec4(320.,454.,3.21,1.52);
	if(p.x<2550.) return vec4(32.,92.,2.05,1.92);
	if(p.x<2644.) return vec4(169.,270.,3.67,2.34);
	return vec4(168.,310.,5.65,2.54);
}
vec2 sway(vec2 p,float phase){
	vec4 strand=stem_motion(p);
	float u=clamp((p.y-strand.x)/(strand.y-strand.x),0.,1.);
	float delay=strand.w+u*.98+.14*sin(p.x*.092);
	float breeze=.70*sin(2.*phase-delay)+.24*sin(3.*phase-1.57*delay+.48)
		+.15*sin(phase-.72*delay+1.74)+.063*sin(5.*phase-u*3.2-.071*p.x);
	float dx=strand.z*breeze*u*smoothstep(0.,.39,u);
	// A real hanging stem rises a fraction when drawn sideways.
	return vec2(dx,-.5*dx*dx/max(4.,p.y-strand.x));
}

// Source pixels to the two packed strips in tools/start_menu_tree/willows.gd.
// Sample the plate and the moving leaf at the same detail level as the painting.
vec2 sheet_pixel(vec2 p){
	if(p.x>1492. && p.x<2092. && p.y>204. && p.y<532.)
		return p-vec2(1480.,192.);
	if(p.x>2388. && p.x<2764. && p.y>14. && p.y<340.)
		return p-vec2(2376.,0.)+vec2(624.,0.);
	return vec2(-1.);
}
vec3 clear_plate(vec3 fallback,vec2 st,float lod){
	if(st.x<0.) return fallback;
	// The 2787 px painting and the even-width sheet round mip widths
	// differently. Blend back to the painting within the unused margin.
	float x=st.x<624.?min(st.x,624.-st.x):min(st.x-624.,1024.-st.x);
	float y=min(st.y,352.-st.y);
	float inset=smoothstep(14.,24.,min(x,y));
	return mix(fallback,textureLod(willow,st/ATLAS,lod).rgb,inset);
}

float cloud_key(vec3 c){
	float mist=smoothstep(.48,.807,dot(c,vec3(.21,.61,.18)))*smoothstep(.39,.72,c.b);
	float chroma=max(max(c.g-c.b,c.r-c.b),c.b-c.r-.119);
	return mist*(1.-smoothstep(.056,.167,chroma));
}
vec3 waterfall(vec3 c,vec2 p,float fall,float t){
	// Short, slower silver threads on far cliffs and wider, faster sheets close up.
	float nearbank=smoothstep(285.,955.,p.y);
	float icy=smoothstep(.32,.72,c.b)*smoothstep(-.012,.106,c.b-c.r+.087*c.g);
	float slope=p.y>870.?.24:(p.x<750.?-.055:.112);
	float crossflow=p.x+slope*p.y;
	// Accumulate travel time along the fall. Using y / speed(y) here
	// makes the streaks turn uphill where the speed gradient is steep.
	float travel=log((p.y+120.)/420.);
	vec2 line=vec2(-travel,crossflow);
	float softflow=current(line,1.,6.,30.,43.,t)-.5;
	line.y+=.64*softflow;
	float filament=current(line,.9,1.83,54.,87.,t)-.5;
	float silk=current(line,1.21,3.65,38.,146.,t)-.5;
	float streak=.46*filament+.34*silk+.20*softflow;
	float foam=smoothstep(.048,.38,streak);
	vec3 run=c*(.95+.45*streak);
	run=mix(run,vec3(.911,.970,1.),foam*.72+.072);
	return mix(c,run,fall*icy*mix(.68,1.,nearbank));
}

void fragment(){
	float t=fract(seconds/12.);
	float phase=TAU*t;
	vec2 p=UV*D;
	vec2 native=UV*NATIVE;
	vec4 field=textureLod(fields,UV,.0);
	float lod=clamp(log2(max(length(dFdx(native)),length(dFdy(native)))),0.,2.);
	vec2 st=sheet_pixel(native);
	vec3 c=clear_plate(COLOR.rgb,st,lod);
	vec3 base=c;
	if(field.r>.002){
		// Facets travel towards the spillway. Sample only water on both
		// sides of the displacement so that island rims do not breathe.
		float aqua=smoothstep(.08,.29,c.b-c.r+.09*c.g)*smoothstep(.43,.76,c.g);
		vec2 line=vec2(p.x-.2*p.y,p.y+.07*p.x);
		float w=current(line,206.,2.7,15.,18.,t)-.5;
		float r=current(line+vec2(22.*w,1.8*w),183.,1.34,23.,79.,t)-.5;
		float high=current(line,327.,1.9,29.,172.,t);
		vec2 target=UV+vec2(w*3.66+r*.72,r*1.37+.36*sin(.26*p.y+phase*3.))/D;
		vec3 slip=textureLod(TEXTURE,target,lod).rgb;
		float safe=textureLod(fields,target,.6).r*smoothstep(.09,.28,slip.b-slip.r+.085*slip.g);
		float shine=smoothstep(.68,.93,high+.28*r);
		vec3 wave=mix(c,slip,.70*safe)*(1.+.09*w+.05*r);
		wave=mix(wave,vec3(.884,.985,1.),shine*.28);
		c=mix(c,wave,aqua*field.r*smoothstep(.06,.66,textureLod(fields,UV,1.85).r));
	}
	if(field.g>.001) c=waterfall(c,p,field.g,t);
	if(field.a>.005){
		float leaf=smoothstep(.013,.14,c.g-c.b)*smoothstep(.16,.42,c.g);
		float wind=.85*sin(phase*2.-p.x*.021-p.y*.016)+.32*sin(phase*3.-p.y*.042)+.16*cos(p.x*.12-phase*4.);
		vec2 q=UV+vec2(1.4,.43)*field.a*wind/D;
		vec3 other=textureLod(TEXTURE,q,lod).rgb;
		float safe=smoothstep(.0,.096,other.g-other.b);
		c=mix(c,other,field.a*leaf*safe);
	}
	if(field.b>.001){
		// Depth changes continuously. The distant cloud bank glides along
		// the peaks while water vapour rises from the foot of each fall.
		float deep=.13+.31*smoothstep(200.,480.,p.y)+.49*smoothstep(483.,931.,p.y);
		float plume=soft(p.y-705.,71.)*soft(p.x-1370.,340.)
			+soft(p.y-985.,67.)*soft(p.x-933.,217.)
			+soft(p.y-518.,45.)*soft(p.x-1424.,138.)
			+soft(p.y-505.,70.)*soft(p.x-982.,75.);
		float depth=min(1.,deep+.23*plume);
		float clock=t+.013*sin(phase+.27)+.008*sin(2.*phase-.6);
		// Distant wisps travel a shorter distance in one full loop.
		float layers=smoothstep(.24,.67,depth);
		vec3 shape=vec3(0.);
		if(layers<1.) shape=cloud_shape(p*vec2(2.18,1.57),clock);
		if(layers>0.) shape=mix(shape,cloud_shape(p*vec2(.99,1.15),clock),layers);
		float k=fract(clock*2.+.05*sin(p.y*.023)+.041*sin(p.x*.017));
		float l=fract(k+.5);
		float blend=.5-.5*cos(k*TAU);
		vec2 drift=vec2(64.+.64*shape.z,-5.+.48*shape.z)*depth;
		drift=mix(drift,vec2(18.+.45*shape.z,-40.+.28*shape.z),plume);
		vec2 q=UV+drift*(.5-k)/D;
		vec2 r=UV+drift*(.5-l)/D;
		vec3 a=clear_plate(textureLod(TEXTURE,q,.79).rgb,sheet_pixel(q*NATIVE),lod);
		vec3 b=clear_plate(textureLod(TEXTURE,r,.79).rgb,sheet_pixel(r*NATIVE),lod);
		float open_a=cloud_key(a)*smoothstep(.0,.48,textureLod(fields,q,2.).b);
		float open_b=cloud_key(b)*smoothstep(.0,.48,textureLod(fields,r,2.).b);
		vec3 moving=mix(mix(c,b,open_b),mix(c,a,open_a),blend);
		vec3 fog=mist_color(c,moving,shape,.88,vec3(.123,.103,.075),.79);
		float lit=soft(p.y-340.,210.)*.52+.11;
		fog+=vec3(.093,.052,.021)*lit*smoothstep(-.24,.29,shape.x);
		fog=mix(fog,vec3(.926,.962,1.),.48*plume*smoothstep(-.2,.22,shape.x+shape.y*.34));
		float softbank=smoothstep(.03,.59,textureLod(fields,UV,2.55).b);
		c=mix(c,fog,field.b*softbank*cloud_key(base)*(.35+.62*depth));
	}
	// Pulse only in cyan veins, not the blue windows between boughs.
	if(p.x>1440.&&p.x<1705.&&p.y>104.&&p.y<464.){
		float tint=smoothstep(.17,.49,base.b-base.r)*smoothstep(.36,.82,base.g);
		float pulse=pow(.5+.5*cos(p.y*.045-phase*4.-p.x*.012),2.);
		float bounds=soft(p.x-mix(1607.,1632.-.59*(p.y-237.),smoothstep(176.,243.,p.y)),109.);
		c+=vec3(.156,.258,.32)*pulse*tint*bounds*smoothstep(104.,157.,p.y)*soft(p.y-276.,205.);
	}
	if(st.x>=0.){
		vec2 q=(st-sway(native,phase)+vec2(0.,352.))/ATLAS;
		vec4 leaf=textureLod(willow,q,lod);
		c=c*(1.-leaf.a)+leaf.rgb;
	}
	COLOR.rgb=clamp(c,vec3(.0),vec3(1.));
}
