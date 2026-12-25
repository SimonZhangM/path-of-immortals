shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform float seconds;
const vec2 D=vec2(1920.,1080.);

float grain(vec2 p){
	vec2 f=fract(p);
	return textureLod(randoms,(floor(p)+f*f*(3.-2.*f)+.5)/256.,0.).r;
}
float spot(vec2 p,vec2 r){
	vec2 q=p/r;
	return 1.-smoothstep(0.,1.,dot(q,q));
}
float cold(vec3 c){
	// Stone and foliage are darker or warmer than the glacial water.
	return smoothstep(.32,.55,c.g)*smoothstep(.02,.18,c.g-c.r+.105*c.b)
		*smoothstep(.39,.66,c.b);
}

// Rime follows stationary, broken shelves. Below the white lip a narrow
// blue cut shadows the open water. Nothing in this pattern scrolls.
vec3 winter_ice(vec3 base,vec3 water,vec2 p,float t){
	vec2 q=p*vec2(1.,2.15);
	float flow=grain(q/vec2(23.,16.))-.5;
	float chips=grain(q/vec2(5.2,4.1))-.5;
	float powder=grain(q*.68)-.5;
	vec2 st=(p+vec2(flow*10.+chips*4.,flow*4.6+chips*2.3+powder*.83))/D;
	float broad=textureLod(fields,st,2.48).a;
	float ice=textureLod(fields,st,.97).a;
	float band=.52*broad+.48*ice+.122*chips+.051*powder;
	float crust=smoothstep(.35,.61,band);
	float rim=1.-smoothstep(.007,.21,abs(band-.54));
	float bevel=textureLod(fields,st-vec2(.9,1.65)/D,1.).a;
	float underside=max(0.,bevel-crust);
	float plume=grain(vec2(q.x*.018+flow*.17,q.y*.084+chips*.14));
	float nap=grain(q/vec2(13.,4.)+flow*1.2);
	float dust=smoothstep(.43,.82,.67*plume+.33*nap+.37*chips+.26*powder);
	vec3 blue=vec3(.49,.744,.907)+vec3(.112,.091,.064)*(flow+.6*chips+.29*powder);
	vec3 under=mix(base,blue,.48);
	under=mix(under,vec3(.874,.928,1.),.17+.42*plume+.21*nap);
	vec3 frost=mix(under,vec3(.989,.985,1.),.77*dust);
	// Thin slanting fissures break up in the thicker patches of powder.
	vec2 vein=vec2(q.x+.54*q.y,q.y-.3*q.x)+vec2(flow*4.+chips*1.7,flow*6.);
	float hair=abs(fract(vein.x/39.+.23*grain(vein/23.))-.5);
	float cleft=(1.-smoothstep(.0,.033,hair))*smoothstep(.51,.83,grain(vein/32.));
	frost-=vec3(.24,.162,.064)*cleft*(1.-dust);
	frost+=vec3(.09,.079,.064)*smoothstep(.76,.97,nap+.54*powder)*(.68+.32*sin(t*TAU*2.+flow*7.));
	vec3 result=mix(water,water*vec3(.54,.71,.85),.68*underside);
	result=mix(result,frost,crust);
	result=mix(result,vec3(.98,.995,1.),.58*rim);
	// Reflected shadow under the arches and overhanging pines.
	float cast=spot(p-vec2(1580.,612.),vec2(102.,31.))+.84*spot(p-vec2(1609.,1016.),vec2(43.,32.));
	result=mix(result,water,.27*cast);
	return mix(water,result,.66+.34*smoothstep(523.,897.,p.y));
}

vec3 cascade(vec3 c,vec2 p,vec4 f,float t){
	float wet=smoothstep(.24,.57,c.g)*smoothstep(-.01,.168,c.b-c.r+.031);
	float lean=p.y>845.?.282:(p.x>1418.&&p.x<1500.&&p.y>782.?.348:
		(p.x>1600.?.174:(p.x<1400.?.084:-.025)));
	float along=p.x+p.y*lean;
	vec2 line=vec2(-p.y,along);
	float slow=current(line,368.,4.,22.,42.,t)-.5;
	float fast=current(line,583.,1.63,38.,85.,t)-.5;
	float mist=current(line,434.,2.7,14.,142.,t)-.5;
	float streams=slow*.41+fast*.4+mist*.19;
	vec3 silk=mix(c*(.96+.46*streams),vec3(.888,.968,1.),.086+.49*smoothstep(.10,.32,streams));
	// A few still, fluted strands at the lips and sides, with irregular free ends.
	float thread=grain(vec2(along*.67,p.y*.018));
	float limit=grain(vec2(along*.16,p.y*.013));
	float frozen=smoothstep(.02,.34,f.a)+.68*smoothstep(.49,.83,thread*.75+limit*.4);
	vec3 crystal=mix(c,vec3(.55,.791,.984),.43);
	crystal=mix(crystal,vec3(.98,1.,1.),smoothstep(.18,.92,thread)*.85);
	return mix(c,mix(silk,crystal,clamp(frozen,0.,1.)),wet*f.g);
}

float is_cloud(vec3 c){
	float light=dot(c,vec3(.27,.55,.18));
	float chroma=max(max(c.r-c.b,c.b-c.r-.104),c.r-c.g);
	return smoothstep(.466,.768,light)*(1.-smoothstep(.068,.184,chroma));
}

void fragment(){
	vec2 p=UV*D;
	float t=fract(seconds/12.);
	float phase=t*TAU;
	vec3 base=COLOR.rgb;
	vec3 c=base;
	vec4 f=textureLod(fields,UV,0.);
	if(f.r>.001){
		// The tributary crosses the high bridge, doubles back, then spills
		// into the main river. The far river enters from the opposite bank.
		float depth=smoothstep(493.,1020.,p.y);
		float direction=1.;
		float bend=.27;
		if(p.x>1330.&&p.y<780.){
			direction=p.y<553.||p.y>698.?1.:-1.;
			bend=p.y<553.?.16:(p.y<698.?-.26:.24);
		}else if(p.x<769.&&p.y<684.){
			direction=(p.y>611.&&p.y<674.)?-1.:1.;
			bend=.19*direction;
		}
		float turn=smoothstep(903.,989.,p.y);
		float across=p.y-p.x*bend;
		vec2 line=vec2(-p.x*direction,across);
		float r=current(line,108.,2.3,11.,16.,t)-.5;
		float s=current(line+vec2(13.*r,.52*r),145.,1.3,16.,114.,t)-.5;
		float light=current(line,134.,2.1,9.,78.,t);
		if(turn>0.){
			vec2 eddy=vec2(p.x-.18*p.y,p.y+.22*p.x);
			r=mix(r,current(eddy,104.,2.8,10.,27.,t)-.5,turn);
			s=mix(s,current(eddy,121.,1.7,15.,153.,t)-.5,turn);
			light=mix(light,current(eddy,103.,2.4,9.,59.,t),turn);
		}
		vec2 offset=vec2(r*2.7+s*.84,s*.79+r*.51)*(.65+.56*depth);
		vec2 target=UV+offset/D;
		vec3 sample_c=textureLod(TEXTURE,target,.54).rgb;
		float safe=cold(sample_c)*textureLod(fields,target,.4).r;
		vec3 water=mix(base,sample_c,.65*safe)*(1.+.056*r+.067*s);
		water=mix(water,vec3(.891,.979,1.),.25*smoothstep(.695,.982,light+s*.4));
		if(f.a>0.||textureLod(fields,UV,3.4).a>.004) water=winter_ice(base,water,p,t);
		float open=smoothstep(.23,.90,textureLod(fields,UV,2.56).r);
		// The lower channel disappears into foreground fog, including the ice.
		float vanish=1.-smoothstep(977.,1040.,p.y-.34*(p.x-1200.));
		float depth_key=1.-smoothstep(.54,.94,f.b);
		c=mix(c,water,open*f.r*cold(base)*vanish*depth_key);
	}
	if(f.g>.002) c=cascade(c,p,f,t);
	if(f.b>.001){
		float depth=smoothstep(198.,930.,p.y);
		float sky=1.-smoothstep(225.,401.,p.y);
		float lift=spot(p-vec2(1424.,842.),vec2(105.,36.))
			+spot(p-vec2(1422.,651.),vec2(154.,48.))
			+spot(p-vec2(1671.,908.),vec2(104.,65.))
			+spot(p-vec2(1730.,518.),vec2(137.,42.))
			+spot(p-vec2(1221.,783.),vec2(62.,21.));
		float clock=t+.012*sin(phase-.63)+.006*sin(phase*2.);
		// The snow and the wind travel together, from the right. Near clouds
		// pass faster. Advection has two alternating samples to avoid reversals.
		float layer=smoothstep(.09,.69,depth);
		vec3 shape=vec3(0.);
		if(layer<1.) shape=cloud_shape(vec2(-p.x*1.95,p.y*1.32),clock);
		if(layer>0.) shape=mix(shape,cloud_shape(vec2(-p.x*.96,p.y*1.08),clock),layer);
		float k=fract(clock*2.+.038*sin(p.x*.019)-.04*cos(p.y*.021));
		float b=fract(k+.5);
		float blend=.5-.5*cos(k*TAU);
		vec2 drift=vec2(-26.-45.*depth+shape.z*.71,-3.-4.*depth+shape.z*.31);
		drift=mix(drift,vec2(-18.+shape.z*.37,-37.+shape.z*.3),lift);
		vec2 q=UV+drift*(.5-k)/D;
		vec2 v=UV+drift*(.5-b)/D;
		vec3 c1=textureLod(TEXTURE,q,.73).rgb;
		vec3 c2=textureLod(TEXTURE,v,.73).rgb;
		float s1=is_cloud(c1)*smoothstep(.01,.42,textureLod(fields,q,2.).b);
		float s2=is_cloud(c2)*smoothstep(.01,.42,textureLod(fields,v,2.).b);
		vec3 roll=mix(mix(c,c2,s2),mix(c,c1,s1),blend);
		vec3 mist=mist_color(c,roll,shape,.93,vec3(.125,.099,.055),.77);
		float sun=1.-smoothstep(155.,1423.,p.x);
		mist+=vec3(.082,.047,.011)*sun*smoothstep(-.25,.31,shape.x+.4*shape.y);
		mist=mix(mist,vec3(.828,.911,1.),lift*.54*smoothstep(-.32,.24,shape.x));
		float rim=smoothstep(.02,.59,textureLod(fields,UV,2.38).b);
		float air=clamp(.51+.44*depth-.05*sky+.14*lift,0.,1.);
		c=mix(c,mist,f.b*rim*air*is_cloud(base));
	}
	COLOR.rgb=clamp(c,vec3(0.),vec3(1.));
}
