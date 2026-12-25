shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform float seconds;
const vec2 D=vec2(2787.,1568.);

float bell(float v){return exp(-v*v);}
float fleck(vec2 p, vec2 size){
	vec2 v=p/size;
	return exp(-dot(v,v));
}

float smoke_key(vec3 c){
	// Keep black basalt, scarlet seams, stonework and burnt trees still.
	return smoothstep(.15,.40,c.b)*smoothstep(.13,.32,c.g)
		*(1.-smoothstep(.24,.52,c.r-c.g))*(1.-smoothstep(.10,.23,c.g-c.b));
}
float molten(vec3 c){
	return smoothstep(.63,.97,c.r)*smoothstep(.24,.58,c.r-c.b+.16*c.g)
		*(.46+.54*smoothstep(.025,.30,c.g));
}

// Wind moves towards the rift from both sides. Only the density field
// travels a long distance. XY is the local displacement of one cloud edge.
vec3 storm(vec2 p,float t){
	float x=2204.-p.x;
	float range_x=sqrt(x*x+8100.);
	float wind=x/range_x;
	vec2 q=vec2(range_x,p.y+.145*range_x);
	float mass=cloud_noise(q,383.,109.,4.,82.,t)-.5;
	float rise=cloud_noise(q+vec2(17.*mass,29.*mass),276.,69.,4.,13.,t)-.5;
	q.y+=32.*mass+13.*rise;
	float fold=cloud_noise(q,238.,38.,7.,171.,t)-.5;
	float curl=cloud_noise(q+vec2(6.*rise,9.*fold),209.,18.,11.,43.,t)-.5;
	float vapor=cloud_noise(q+vec2(0.,7.*curl),198.,11.,16.,106.,t)-.5;
	vec2 offset=vec2(wind*(8.4*mass+3.7*rise+1.2*fold),3.6*rise-2.1*mass+1.45*fold+.51*curl);
	float density=.48*mass+.33*rise+.28*fold+.16*curl+.09*vapor;
	return vec3(offset,density);
}

vec3 storm_light(vec3 cloud,float density,float weight){
	// Use the same texel for form and light. The white opening stays bright,
	// with warm moving penumbrae on the lower faces of the clouds.
	float rim=smoothstep(.19,.65,cloud.r-cloud.b)*(1.-smoothstep(.50,.93,cloud.g));
	float light=density*weight;
	vec3 tint=vec3(.074,.041,.045)+vec3(.224,.09,.009)*rim;
	return cloud*(1.+.17*light)+tint*light;
}

// Across a cool shelf the vapour stays pale. Around an opening in the
// gorge its underside picks up the molten light, without bleaching it.
vec3 smoke(vec3 source,vec3 moving,vec3 air,float hot,float amount){
	float height=smoothstep(-.26,.32,air.x+.073*air.y);
	float billow=smoothstep(-.08,.46,air.x+.13*air.y);
	vec3 c=mix(source,moving,.83);
	vec3 shade=mix(vec3(.075,.069,.065),vec3(.046,.08,.096),hot);
	c-=shade*(1.-height);
	vec3 tint=mix(vec3(.78,.76,.81),vec3(1.,.77,.66),hot);
	tint+=vec3(.24,.21,.21)*air.y;
	c=mix(c,tint,.32*billow);
	c+=vec3(.092,.032,.009)*hot*height;
	return mix(source,c,amount);
}

// Each channel has a continuous coordinate through bends, drops and narrow
// gaps under the bridge. A crawling skin of cooler slag breaks up the light.
vec3 melt(vec3 source,vec4 field,vec2 p,float t){
	vec2 flow=field.ba*2.-1.;
	float reach=smoothstep(.05,.72,field.g)*smoothstep(.26,.86,length(flow));
	float along=-atan(flow.y,flow.x+.000001)/TAU;
	float layer=cloud_noise(vec2(along,field.g),1.,.61,5.,11.,t)-.5;
	float fissure=cloud_noise(vec2(along+.014*layer,field.g),1.,.27,13.,138.,t)-.5;
	float thread=cloud_noise(vec2(along+.011*fissure,field.g),1.,.17,29.,207.,t)-.5;
	float heat=layer*.60+fissure*.36+thread*.14;
	float crust=smoothstep(.03,.41,-heat+.073*(1.-field.g));
	float hot=smoothstep(-.015,.36,heat);
	float near=smoothstep(570.,1250.,p.y);
	vec3 cool=source*vec3(.76,.37,.33);
	vec3 gold=mix(vec3(1.,.44,.043),vec3(1.,.95,.53),smoothstep(.16,.78,source.g+.26*heat));
	vec3 lava=mix(source,cool,.62*crust);
	lava=mix(lava,gold,.59*hot);
	lava+=vec3(.025,.139,.074)*hot*field.g;
	return mix(source,lava,molten(source)*reach*(.65+.33*near));
}

// The centre of the painted funnel rises towards the back as its radius grows.
vec3 aperture(vec3 c,vec2 p,float t,float pulse){
	vec2 q=p-vec2(2204.6,499.);
	q.y+=min(37.,abs(q.x)*.14);
	q.y*=2.44;
	float r=length(q);
	float a=atan(q.y,q.x+.0001);
	float keep=smoothstep(.16,.78,c.r)*smoothstep(.05,.42,c.r-c.b);
	float disk=1.-smoothstep(176.,273.,r);
	float phase=TAU*t;
	float angle=3.*a-2.*phase-.052*r;
	float ridge=pow(.5+.5*cos(angle+.32*sin(2.*a-phase)),4.);
	float spin=pow(.5+.5*cos(2.*a-3.*phase-.084*r),7.);
	float streak=pow(.5+.5*cos(.161*r-2.*a+phase*3.+.32*sin(angle)),5.);
	float light=(.68*ridge+.4*spin)*(.5+.88*streak);
	c+=disk*keep*(vec3(.209,.098,.038)*light+vec3(.033,.011,.007)*pulse);
	c*=1.+.17*disk*keep*(ridge-.43);
	c+=vec3(.078,.21,.08)*fleck(q,vec2(33.,34.))*(.43+.57*pulse);
	return c;
}

// The filament never bends. A broad wave runs from the heart into the cloud,
// with a compact glint inside it and a weaker echo on the red edges.
vec3 pillar(vec3 c,vec2 p,float t){
	float x=abs(p.x-(2202.32+p.y*.00457));
	float u=fract(t*3.+(p.y-499.)/647.);
	float wave=bell((fract(u+.37)-.5)/.075);
	float tip=bell((u-.106)/.017);
	float echo=bell((u-.32)/.061);
	float shaft=(1.-smoothstep(494.,508.,p.y))*smoothstep(12.,99.,p.y);
	shaft*=smoothstep(.40,.90,c.r)*(1.-.96*smoothstep(111.,119.,p.y)*(1.-smoothstep(132.,139.,p.y)));
	float hum=.45+.18*sin(2.*TAU*t-p.y*.012)+.14*sin(5.*TAU*t+.011*p.y);
	float light=hum+.82*wave+.71*tip+.28*echo;
	vec3 core=vec3(.14,.42,.23)*bell(x/1.56)*light;
	vec3 fringe=vec3(.13,.046,.012)*bell(x/6.6)*light;
	vec3 halo=vec3(.125,.016,.018)*bell(x/29.)*(.54*hum+.91*wave+.22*echo);
	vec3 star=vec3(.32,.163,.053)*tip*bell(x/14.);
	c+=shaft*(core+fringe+halo+star);
	c+=vec3(.119,.012,.007)*fleck(p-vec2(2201.,93.),vec2(89.,62.))*wave*smoothstep(.15,.73,c.r);
	return c;
}

void fragment(){
	vec3 source=COLOR.rgb;
	vec3 c=source;
	vec2 p=UV*D;
	vec4 f=textureLod(fields,UV,0.);
	float t=fract(seconds/12.);
	float phase=TAU*t;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	if(f.r>.002){
		float clock=t+.007*sin(phase+.61)+.003*sin(2.*phase);
		if(p.y<405.){
			// Fade the displacement, never blend two offset copies of the sky.
			float edge=textureLod(fields,UV,4.0).r;
			float keep=f.r*smoothstep(.52,.99,edge);
			float front=1.-smoothstep(42.,357.,p.y);
			vec3 air=storm(p,clock);
			vec2 offset=air.xy*keep*(.21+.79*front);
			offset.y*=smoothstep(0.,15.,p.y);
			offset.x*=smoothstep(0.,18.,min(p.x,D.x-p.x));
			vec2 uv=UV+offset/D;
			c=textureGrad(TEXTURE,uv,dx,dy).rgb;
			c=storm_light(c,air.z,keep*(.39+.61*front));
		}else{
			float edge=textureLod(fields,UV,2.65).r;
			float k=fract(clock*3.+.081*sin(p.x*.0087-phase)-.078*cos(p.y*.012+phase));
			float b=fract(k+.5);
			float fade=.5-.5*cos(k*TAU);
			vec3 shape=vec3(0.);
			float depth=smoothstep(495.,1382.,p.y);
			float lift=max(fleck(p-vec2(1624.,1153.),vec2(145.,158.)),fleck(p-vec2(1323.,1379.),vec2(148.,157.)));
			lift=max(lift,.87*fleck(p-vec2(1863.,506.),vec2(124.,90.)));
			lift=max(lift,.84*fleck(p-vec2(1928.,896.),vec2(95.,71.)));
			lift=max(lift,.71*fleck(p-vec2(1484.,762.),vec2(101.,93.)));
			float hot=clamp(lift+.39*smoothstep(.09,.39,source.r-source.b),0.,1.);
			// Separate fixed coordinate systems avoid stretching the smoke over a long valley.
			float near_fog=smoothstep(600.,1100.,p.y);
			if(near_fog<1.) shape=cloud_shape(p*vec2(1.36,1.07),clock);
			if(near_fog>0.) shape=mix(shape,cloud_shape(p*vec2(.86,.9),clock),near_fog);
			if(lift>.001) shape=mix(shape,cloud_shape(vec2(-p.y*.87+p.x*.2,p.x*.8),clock),lift);
			vec2 delta=mix(vec2(28.+53.*depth,-5.-11.*depth),vec2(18.,-58.),lift);
			delta+=vec2(.56,.31)*shape.z;
			float keep=f.r*smoothstep(.03,.59,edge)*smoothstep(.5,.94,edge/max(f.r,.1))*smoke_key(source);
			vec2 uv1=UV+delta*(.5-k)/D;
			vec2 uv2=UV+delta*(.5-b)/D;
			vec3 a=textureLod(TEXTURE,uv1,.55).rgb;
			vec3 d=textureLod(TEXTURE,uv2,.55).rgb;
			float mask1=smoothstep(.08,.78,textureLod(fields,uv1,2.1).r)*smoke_key(a);
			float mask2=smoothstep(.08,.78,textureLod(fields,uv2,2.1).r)*smoke_key(d);
			vec3 moving=mix(mix(source,d,mask2),mix(source,a,mask1),fade);
			c=smoke(source,moving,shape,hot,keep);
		}
	}
	if(f.g>.01) c=melt(c,f,p,t);
	if(p.x>1920.&&p.x<2490.&&p.y>317.&&p.y<615.){
		float flare=pow(.5+.5*cos(phase*3.-.72),5.);
		c=aperture(c,p,t,flare);
	}
	if(abs(p.x-2204.)<195.&&p.y<525.) c=pillar(c,p,t);
	COLOR.rgb=clamp(c,vec3(0.),vec3(1.));
}
