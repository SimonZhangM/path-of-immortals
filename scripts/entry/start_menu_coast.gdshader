shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
#include "res://scripts/map/mountain_mist.gdshaderinc"

uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform float seconds;
const vec2 D=vec2(1920.,1080.);

float noise2(vec2 p) {
	vec2 f=fract(p);
	return textureLod(randoms,(floor(p)+f*f*(3.-2.*f)+.5)/256.,0.).r;
}
float soft(float x,float r) {
	return 1.-smoothstep(0.,r,abs(x));
}

// Cross-fade two moving samples to repeat without reversing the glints.
float drifting_noise(vec2 p,vec2 velocity,float t) {
	vec2 distance_12s=velocity*12.;
	float a=noise2(p+t*distance_12s);
	float b=noise2(p+(t-1.)*distance_12s);
	return mix(a,b,smoothstep(.0,1.,t));
}
float ripples(vec2 p,float t,float inlet) {
	vec2 wave=p*vec2(.091,.72);
	float phase=TAU*t;
	wave.y+=.74*sin(p.x*.035+phase*2.)+.36*sin(p.x*.088-phase*2.);
	float a=drifting_noise(wave,vec2(-.85,mix(.83,-.49,inlet)),t);
	float b=drifting_noise(wave*vec2(.63,.54),vec2(mix(.43,-.24,inlet),-.50),t);
	return a*.68+b*.32;
}

// The shore is an arc in perspective. Each crest spreads along the tangent as the
// remaining water depth decreases. Break it into short combs of foam on the shallows.
struct Breaker {
	vec2 travel;
	float white;
	float blue;
	vec2 advection;
};
Breaker breaker(vec2 p,vec2 center,vec2 radius,float stride,float count,float t,float scale) {
	vec2 q=(p-center)/radius;
	float r=length(q);
	float shore=(1.-r)*radius.y;
	float band=smoothstep(-3.,4.,shore)*(1.-smoothstep(.16,.68,shore/radius.y))
		*smoothstep(.03,.55,q.x);
	vec2 normal=normalize(q/radius+vec2(.000001));
	// At the tips of the bay the wavelength stretches horizontally.
	vec2 direction=vec2(q.x*radius.x/radius.y,q.y)/max(.22,r);
	float phase=t*count;
	vec2 eddy=vec2(cos(TAU*t),sin(TAU*t));
	vec2 flow=(p-center)*vec2(.045,.113)+eddy*.37+normal*.25*sin(2.*TAU*t+q.y*8.);
	float a=noise2(flow+vec2(4.,9.))-.5;
	float b=noise2(flow*2.83+vec2(53.,4.))-.5;
	float c=noise2(flow*6.31+vec2(18.,56.))-.5;
	// Foreshortening narrows a crest where it turns toward the viewer.
	float slope=length(q/radius)*radius.y/max(.08,r);
	float perspective=smoothstep(.10,.72,slope);
	float curve=shore/stride+mix(.33,1.,perspective)*(.32*a+.16*b+.079*c+.055*sin(q.y*18.+q.x*7.+TAU*t));
	float u=fract(curve+phase)-.5;
	float density=noise2(flow*.72+vec2(10.,27.))+.41*b+.28*c;
	float foam=smoothstep(.13,.75,density);
	float width=mix(.037,.10,foam);
	float line=1.-smoothstep(.003,(width+min(.13,1.1/stride)*.55)*mix(.37,1.,perspective),abs(u));
	float lace=soft(u-.13-.15*a,.079)*smoothstep(.39,.87,density+c)*mix(.36,1.,perspective);
	float depth=1.-smoothstep(.025,.40,shore/radius.y);
	float white=band*(line*(.29+.77*foam)+.29*lace)*(.88+.31*depth);
	// Compression on the leading face and a slightly darker trough behind the crest.
	float face=band*(soft(u+.06,.21)-.73*soft(u-.24,.22));
	vec2 offset=direction*band*scale*(.74*sin(TAU*u)+.38*a+.23*b);
	vec2 advection=direction*stride*band*scale*mix(.70,1.,perspective);
	return Breaker(offset*.55,white,face,advection);
}

// Water accelerates as it leaves the sill, separating into ribbons and spray.
// Values are taken along the curved fall instead of shifting the cliff texture.
vec3 cataract(vec3 base,vec2 p,float top,float height,float origin,float runout,
		float slope,float width,float speed,float seed,float t) {
	float y=max(0.,p.y-top);
	float h=y/height;
	float center=origin+runout*(1.-exp(-sqrt(y)*.49))+slope*y;
	float radius=width*(.78+.47*smoothstep(.012,.58,h));
	float x=(p.x-center)/radius;
	float wet=smoothstep(.034,.17,base.b-base.r+.21*base.g)*smoothstep(.44,.81,base.b);
	float core=(1.-smoothstep(.62,1.1,abs(x)))*smoothstep(0.,.035,h)*(1.-smoothstep(.67,1.,h))*wet;
	if (core<.002) return base;
	float along=-(y*(1.45-.37*h)+2.*sqrt(y));
	vec2 stream=vec2(along,x*width+seed);
	float broad=current(stream,speed*.84,4.5,24.,57.,t)-.5;
	stream.y+=broad*(.42+h*1.17)+.42*sin(3.4*x+h*4.);
	float sheet=current(stream,speed,1.85,39.,90.,t)-.5;
	float fine=current(stream,speed*1.14,1.02,49.,211.,t)-.5;
	float broken=current(stream,speed*1.06,1.35,79.,136.,t);
	float thread=noise2(vec2((x+.025*broad)*width*.78+seed,h*2.))-.5;
	float jet=.39*sheet+.33*broad+.24*fine+.26*thread;
	float side=smoothstep(.26,.87,abs(x));
	float spark=smoothstep(.63,.97,broken+.28*sheet+.13*fine);
	float white=clamp(.21+.70*smoothstep(-.27,.33,jet+.047-.094*side)+.34*spark,0.,1.);
	vec3 depth=mix(base*vec3(.78,.86,.95),vec3(.54,.693,.854),.28);
	vec3 water=mix(depth,vec3(1.,1.,.998),white);
	water*=1.+.076*fine+.056*broad;
	float plume=smoothstep(.54,.92,h)*smoothstep(-.29,.28,broad+.34*sheet);
	water=mix(water,vec3(.90,.954,1.),plume*.76);
	return mix(base,water,core*.95);
}

void fragment(){
	vec2 p=UV*D;
	vec3 c=COLOR.rgb;
	vec3 original=c;
	vec4 f=textureLod(fields,UV,0.);
	vec4 edge=textureLod(fields,UV,2.2);
	float t=fract(seconds/12.);
	float time=TAU*t;

	// Keep rock silhouettes still even where a crest runs into an island.
	float sea=f.r*smoothstep(.48,.98,edge.r)*smoothstep(.37,.72,c.b+.06);
	if (sea>.001) {
		// The water plane recedes toward y=375. Fade both displacement and contrast.
		float proximity=smoothstep(374.,921.,p.y);
		float strength=mix(.23,.81,proximity);
		float amplitude=mix(.56,.95,proximity);
		float surface=0.;
		float white=0.;
		vec2 push=vec2(0.);
		vec2 advect=vec2(0.);
		if (p.x>511. && p.y>661. && p.y<804.) {
			Breaker bay=breaker(p,vec2(580.,742.),vec2(241.,56.),10.7,6.,t,1.);
			surface+=bay.blue; white+=bay.white; push+=bay.travel; advect+=bay.advection;
		}
		if (p.x>716. && p.y>770. && p.y<942.) {
			Breaker beach=breaker(p,vec2(789.,848.),vec2(256.,60.),11.6,6.,t,1.07);
			surface+=beach.blue; white+=beach.white; push+=beach.travel; advect+=beach.advection;
		}
		if (p.x>531. && p.y>465. && p.y<603.) {
			// Enter the small harbour on both sides of the distant sail, without
			// crossing either the vessel or the narrow spit of land behind it.
			Breaker far_bay=breaker(p,vec2(674.,544.),vec2(237.,32.),7.15,4.,t,.46);
			Breaker far_tip=breaker(p,vec2(632.,502.),vec2(264.,30.),7.3,4.,t,.36);
			float coast=smoothstep(502.,516.,p.y-.011*(p.x-764.));
			surface+=mix(far_tip.blue*.47,far_bay.blue*.68,coast);
			white+=mix(far_tip.white*.48,far_bay.white*.78,coast);
			push+=mix(far_tip.travel,far_bay.travel,coast);
			advect+=mix(far_tip.advection,far_bay.advection,coast);
		}
		// Below the island, the painted bands run diagonally past the promontory.
		// Let a low swell carry those bands shoreward. There is no beach here.
		float inlet=smoothstep(808.,908.,p.y)*(1.-smoothstep(720.,842.,p.x));
		float slope=.37;
		float ridge=(p.y-911.)+slope*(p.x-622.)+3.4*sin(.017*p.x+.008*p.y);
		float swell=sin(ridge*.213-3.*time)+.34*sin(ridge*.357-5.*time+.014*p.x);
		vec2 half_p=p*.5;
		float k=ripples(half_p,t,inlet);
		float broad=ripples(half_p*vec2(.72,.56)+81.,t,inlet);
		float sx=sin(half_p.y*.85+5.*broad+3.*time);
		float sy=sin(half_p.y*.44+half_p.x*.045-3.*time);
		vec2 offset=vec2(4.*(k-.5)+.45*sx,.49*sy+1.6*(broad-.5));
		offset*=mix(vec2(1.48,1.32),vec2(.91,.66),inlet);
		offset+=vec2(.76,.54)*inlet*swell;
		float daylight=soft(p.x-573.,173.+(p.y-431.)*.36)*soft(p.y-432.,226.);
		vec2 uv=UV+(offset+push*.73)*sea*amplitude/D;
		float inside=textureLod(fields,uv,.8).r;
		vec3 sample_water=textureLod(TEXTURE,uv,.56).rgb;
		float spark=smoothstep(.75,.985,k+.18*(broad-.5));
		vec3 water=mix(c,sample_water,smoothstep(.72,1.,inside)*.91);
		// Carry the original fine foam strokes along with the wave. Cross-fade before
		// either sample resets, and reject displaced samples near land on both sides.
		if(dot(advect,advect)>.02) {
			float phase=fract((p.y<601.?4.:6.)*t+.05*sin(.036*p.x+.057*p.y));
			float l=fract(phase+.5);
			vec2 travel=advect*sea*amplitude*.8/D;
			vec2 u1=uv+travel*(.5-phase);
			vec2 u2=uv+travel*(.5-l);
			float ok1=smoothstep(.75,1.,min(textureLod(fields,u1,1.85).r,textureLod(fields,mix(uv,u1,.5),1.8).r));
			float ok2=smoothstep(.75,1.,min(textureLod(fields,u2,1.85).r,textureLod(fields,mix(uv,u2,.5),1.8).r));
			vec3 w1=mix(water,textureLod(TEXTURE,u1,.65).rgb,ok1);
			vec3 w2=mix(water,textureLod(TEXTURE,u2,.65).rgb,ok2);
			water=mix(w2,w1,.5-.5*cos(phase*TAU));
		}
		water*=1.+(k-.5)*(.139+.22*daylight)+.021*inlet*swell;
		water=mix(water,vec3(.91,.98,1.),spark*(.114+.28*daylight));
		water+=vec3(.049,.070,.073)*surface;
		water=mix(water,vec3(.971,1.,1.),clamp(.61*white,0.,.63));
		c=mix(c,water,sea*strength);
	}
	if (f.g>.01) {
		// Two threads leave the pass. One bends past the paddy walls toward the bridge.
		vec2 tangent=normalize(vec2(1.,.258));
		float along=-(p.x+.29*p.y);
		float crossline=p.y-.256*p.x;
		if(p.x<1260. && p.y<702.) {
			tangent=normalize(vec2(-1.,.214));
			along=p.x-.24*p.y;
			crossline=p.y+.21*p.x;
		} else if(p.x<1122. && p.y>689.) {
			float angle=clamp((p.y-691.)/66.,0.,1.);
			tangent=vec2(-cos(PI*angle),sin(PI*angle));
			vec2 arc=(p-vec2(1115.,721.))*vec2(1.,1.51);
			along=atan(arc.y,-arc.x)*-44.;
			crossline=length(arc);
		}
		RiverSurface water=river_surface(tangent,along*1.78,crossline*1.74,.49,.053,t);
		vec2 uv=UV+water.offset*.54/D;
		float amount=smoothstep(.49,.98,c.b)*smoothstep(.02,.81,edge.g)*textureLod(fields,uv,.43).g;
		vec3 run=light_river(textureLod(TEXTURE,uv,.58).rgb,water);
		// A thin, intermittent filament of white water catches the light on the bend.
		vec2 reach=vec2(along,crossline+.56*sin(along*.135+time*4.));
		float ribbon=current(reach,196.,2.15,13.,30.,t);
		float scatter=current(reach,196.,.92,31.,76.,t);
		float trace=smoothstep(.57,.89,.75*ribbon+.25*scatter);
		run=mix(run,vec3(.85,.961,1.),.38*trace);
		c=mix(c,run,amount*.68);
	}
	if (p.x>1349. && p.x<1415. && p.y>408. && p.y<549.)
		c=cataract(c,p,408.7,140.,1398.,-11.,-.062,16.7,986.,37.,t);
	if (p.x>1120. && p.x<1164. && p.y>504. && p.y<583.)
		c=cataract(c,p,505.,77.,1155.,-7.3,-.26,7.6,720.,124.,t);
	if (p.x>1290. && p.x<1315. && p.y>446. && p.y<496.)
		c=mix(c,cataract(c,p,446.,50.,1296.,5.8,.084,4.2,620.,71.,t),.65);

	// Regional mist, lit by the rising sun. Cross-faded advection keeps both the
	// painted cloud texture and its shadow travelling in the same direction.
	float veil=f.b*smoothstep(.045,.70,textureLod(fields,UV,3.4).b);
	if (veil>.002) {
		float sky=1.-smoothstep(196.,375.,p.y);
		// Separate the sky, distant ridges, gate valley and low foreground bank.
		float distance_weight=.34+.18*smoothstep(235.,465.,p.y)
			+.20*smoothstep(402.,622.,p.y)+.21*smoothstep(645.,942.,p.y);
		float light=dot(original,vec3(.34,.47,.19));
		float cloud=smoothstep(.52,.83,light)*smoothstep(.45,.78,original.b);
		vec2 pos=p*vec2(1.03,1.01);
		vec3 air=cloud_shape(pos,t);
		float k=fract(3.*t+.06*sin(p.y*.023)+.027*sin(p.x*.021));
		float l=fract(k+.5);
		float blend=.5-.5*cos(TAU*k);
		vec2 drift=vec2(45.+air.z*.58,-5.2+air.z*.22)*mix(.38,1.,distance_weight);
		drift.y-=7.*smoothstep(793.,864.,p.y)*smoothstep(793.,855.,p.x);
		vec2 a=UV+drift*(.5-k)/D;
		vec2 b=UV+drift*(.5-l)/D;
		vec3 A=textureLod(TEXTURE,a,.89).rgb;
		vec3 B=textureLod(TEXTURE,b,.89).rgb;
		float safeA=smoothstep(.43,.79,min(A.g,A.b))*smoothstep(.04,.63,textureLod(fields,a,2.).b);
		float safeB=smoothstep(.43,.79,min(B.g,B.b))*smoothstep(.04,.63,textureLod(fields,b,2.).b);
		vec3 moving=mix(mix(c,B,safeB),mix(c,A,safeA),blend);
		// Let the upper bank roll a little over the clear sky without pulling the
		// silhouette of a peak or the cranes into the moving texture.
		float edge_sky=sky*smoothstep(1342.,1395.,p.x)*(1.-smoothstep(1490.,1555.,p.x))
			*(1.-smoothstep(108.,160.,p.y))*smoothstep(.1,.34,c.b-c.r);
		cloud=max(cloud,edge_sky*.68*smoothstep(.62,.90,moving.r));
		vec3 fog=mist_color(c,moving,air,.91,vec3(.17,.142,.104),.84);
		fog+=vec3(.044,.021,-.011)*smoothstep(-.08,.45,air.x);
		float spray=soft(p.x-1375.,41.)*soft(p.y-539.,36.);
		fog=mix(fog,vec3(.938,.965,1.),spray*smoothstep(-.22,.26,air.x+air.y*.36));
		c=mix(c,fog,veil*cloud*mix(.96*distance_weight,.96,spray));
	}

	// The mask describes height above each fixed root. A long gust passes through
	// the clumps with a short trailing sway. No per-pixel jitter or double exposure.
	if(f.a>.001 && p.y>742.) {
		float w=textureLod(fields,UV,1.9).a;
		float u=p.x*.016+p.y*.005;
		float bend=.74*sin(2.*time-u)+.23*sin(3.*time-u*1.26+.58)+.13*sin(5.*time-u*.86);
		float dist=1.94*bend*w;
		vec2 q=UV+vec2(-dist,.099*dist-.089*dist*dist)/D;
		c=mix(c,textureLod(TEXTURE,q,.535).rgb,smoothstep(.0,.12,f.a));
	}
	COLOR.rgb=clamp(c,vec3(0.),vec3(1.));
}
