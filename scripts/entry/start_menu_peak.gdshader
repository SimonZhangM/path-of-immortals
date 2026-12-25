shader_type canvas_item;
render_mode unshaded;
uniform sampler2D fields : filter_linear, repeat_disable;
uniform sampler2D randoms : filter_linear, repeat_enable;
uniform sampler2D flex : filter_linear, repeat_disable;
uniform sampler2D tiles : filter_nearest, repeat_disable;
uniform sampler2D behind : filter_linear_mipmap, repeat_disable;
uniform float seconds;
#include "res://scripts/map/mountain_mist.gdshaderinc"
const vec2 SIZE=vec2(2784.,1566.);

vec2 sway(vec2 p,float a){
	vec4 bends=(textureLod(flex,p/SIZE,0.)*255.-128.)/vec4(31.,31.,81.,81.);
	float travel=.0064*p.x+.0039*p.y;
	float main=.72*sin(a*2.+travel)+.26*sin(3.*a+.74*travel+1.65)+.16*cos(a+.94*travel);
	float detail=.61*sin(a*3.+.022*p.x-.012*p.y-.8)+.33*sin(5.*a+.031*p.y-.013*p.x)+.16*cos(6.*a+travel);
	return bends.xy*main+bends.zw*detail;
}

float air_noise(vec2 p){
	vec2 f=fract(p);
	return textureLod(randoms,(floor(p)+f*f*(3.-2.*f)+.5)/256.,0.).r;
}
float mist(vec2 p,float seconds_local){
	vec2 q=p-vec2(6.5,-.75)*seconds_local;
	q.y+=18.*(air_noise(q/vec2(63.,32.))-.5)+9.*(air_noise((q+seconds_local*vec2(-1.,.73))/vec2(25.,11.))-.5);
	float f=air_noise(q/vec2(43.,14.))*.55+air_noise(q/vec2(19.,8.)-vec2(.083,.046)*seconds_local)*.31+air_noise(q/vec2(7.,3.))*.14;
	return smoothstep(.18,.88,f);
}
float sq(float x){return x*x;}

// Only in water. Fixed sky-white paint has no usable bottom detail.
// Blend that part into the local water colour before computing refraction.
// Dark and warm marks (including the submerged stones) retain their shape.
vec3 under_surface(vec3 art,vec3 depth,float cover){
	float pale=min(art.g,art.b);
	float white=smoothstep(.415,.598,pale)*smoothstep(-.05,.073,art.b-art.r+.11*art.g);
	return mix(art,depth,white*cover);
}

// A travelling front carries two scales of bubbles. Compress and tear
// the filaments as they drift apart. No brightness is read from the art.
vec3 surf(vec2 q,float distance_travelled){
	q.x+=distance_travelled;
	mat2 turn=mat2(vec2(.8,.6),vec2(-.6,.8));
	float swell=air_noise(q/29.)-.5;
	float swirl=air_noise(turn*q/19.+18.)-.5;
	q+=vec2(14.*swirl+7.*swell,16.*swell-3.*swirl);
	float a=air_noise(turn*q/17.+117.)-.5;
	float b=air_noise(q/10.+67.)-.5;
	float c=air_noise(turn*(q+vec2(b,a)*4.)/5.6+52.)-.5;
	return vec3(.77*a+.43*b+.22*c+.31*swirl,.74*b+.63*c+.4*swell,swirl+.62*swell);
}
vec3 breaking(vec3 bed,vec2 coord,float core,float wake,float speed,float t){
	float travel=512.*speed;
	vec3 v=surf(coord,t*travel);
	if(t>.68)v=mix(v,surf(coord,(t-1.)*travel),smoothstep(.68,1.,t));
	float grain=cloud_noise(coord,travel*1.13,4.8,116.,32.,t)-.5;
	float spray=smoothstep(.13,.44,v.y+.32*grain);
	float lace=(1.-smoothstep(.01,.15,abs(v.x+.063*grain)))*(.69+.54*v.y+.26*v.z);
	float crest=smoothstep(-.08,.37,v.x+.16*grain+.22*v.y);
	float wash=clamp(core*(.78+.36*crest+.48*v.z+.32*grain)+wake*.15*crest,0.,1.);
	vec3 col=mix(bed,vec3(.705,.839,.91),wash);
	float froth=clamp(.96*lace+.47*spray+.17*crest+.15*grain,0.,1.);
	return mix(col,vec3(.91,.966,1.),clamp((.73*wake+.22*core)*froth+.23*core,0.,.96));
}

// Short glints lie across the current even while sliding down the slope.
vec2 outlet_light(vec2 p,float s){
	vec2 q=p-vec2(136.,65.)*s;
	float ripple=air_noise(q/vec2(28.,8.))-.5;
	q.y+=ripple*6.4+sin(q.x*.05)*1.9;
	float tuft=air_noise(q/vec2(15.,3.3)+54.)-.5;
	float bright=air_noise(q/vec2(6.,2.3)+29.)-.5;
	return vec2(.47*ripple+.55*tuft+.26*bright,smoothstep(.33,.73,.63*tuft+.81*bright+.35*ripple));
}

// Project the water plane from above. The thin bright side of a wave
// precedes its darker hollow. At the ends of an ellipse a pixel covers
// far less radial distance than directly in front of the impact.
vec3 pool(vec3 base,vec2 p,vec2 uv,vec2 dx,vec2 dy,vec2 masks,float t,sampler2D art){
	bool top=masks.y>masks.x;
	float width=max(masks.x,masks.y);
	vec2 local=(p-(top?vec2(2010.,872.):vec2(1861.,1053.)))*(top?vec2(1.82,1.95):vec2(1.));
	float z=local.y-.045*local.x;
	vec2 d=vec2(local.x-.25*z,4.38*z);
	float r=length(d);
	vec2 dir=d/max(r,1.);
	float front=smoothstep(-9.,3.,z);
	float a=t*TAU;
	float outlet=top?0.:smoothstep(1815.,2065.,p.x)*smoothstep(1085.,1185.,p.y);
	// Keep the eddies and small reflections on the open water near rest.
	// Only the neck of the pool feeds the stream behind the bridge.
	vec2 q=vec2(local.x*.72,z);
	float sheet=air_noise(q/vec2(39.,6.8)+vec2(cos(a),sin(a))*.89)-.5;
	float thread=air_noise(q/vec2(13.,2.65)+vec2(sin(3.*a),cos(2.*a))*.64)-.5;
	float flow=0.;
	float flash=0.;
	if(outlet>.001){
		float x=p.x-1945.;
		vec2 run=vec2(x-.00054*sq(x),z-.00055*sq(x));
		vec2 state=outlet_light(run,t);
		if(t>.54)state=mix(state,outlet_light(run,t-1.),smoothstep(.54,1.,t));
		flow=state.x;
		flash=state.y;
	}

	// The broad fall emits an uneven sequence of fronts. Travel distance
	// advances continuously through the loop, and each crest breaks up
	// into shorter reflected arcs before fading into the shallows.
	float azimuth=atan(d.x,max(.1,d.y));
	vec2 face=vec2(-r,azimuth*95.+r*.13);
	float eddy=cloud_noise(face,324.,37.,7.,3.,t)-.5;
	float ruffle=cloud_noise(face,379.,13.,13.,54.,t)-.5;
	float fine=cloud_noise(face,337.,5.1,26.,173.,t)-.5;
	float chop=air_noise(vec2(local.x/6.8,z/3.6)+vec2(cos(2.*a),sin(2.*a))*.56)-.5;
	float radius=r+eddy*13.+ruffle*8.7+fine*4.5+sheet*3.1+chop*5.7;
	float phase=radius/57.-6.*t+.058*sin(.037*r-3.*a)+.029*cos(.055*r-5.*a);
	float signed_dist=57.*(fract(phase+.5)-.5);
	float span=length(vec2(dir.x,dir.y*4.38));
	float envelope=front*smoothstep(16.,54.,r)*(1.-smoothstep(85.,309.,r));
	float roll=sin(phase*TAU)*envelope;
	float wall=exp(-sq((signed_dist-1.5)/(2.5+span*1.16)));
	float hollow=exp(-sq((signed_dist+6.8)/(3.+span*1.38)));
	float rim=exp(-sq(signed_dist/((top?2.3:1.55)+span*.83)));
	float broken=smoothstep(-.26,.21,.57*ruffle+.76*fine+.34*eddy+.63*thread+.65*chop);
	float strength=envelope*(.12+.88*broken);
	vec2 n=vec2(dir.x*1.55,dir.y*.95);
	vec2 offset=n*(roll*.7+(wall-hollow)*strength*1.39);
	offset+=vec2(.54,1.)*(sheet*.54+thread*.40)+vec2(1.44,1.65)*outlet*flow;
	vec2 v=uv+offset*width/SIZE;
	vec2 margin=textureLod(fields,v,0.).rg;
	float wet=max(margin.x,margin.y);

	float reflection=exp(-sq((local.x-.24*z+12.*sheet+6.*thread)/68.));
	vec3 depth=vec3(.144,.286,.343)+vec3(.118,.15,.17)*reflection;
	depth+=vec3(.052,.113,.104)*smoothstep(22.,125.,z);
	if(top)depth+=vec3(.09,.094,.097);
	vec3 ref=mix(depth,textureLod(art,uv,3.1).rgb,smoothstep(142.,270.,r));
	vec3 moved=under_surface(textureGrad(art,v,dx,dy).rgb,ref,1.);
	vec3 bed=under_surface(base,ref,1.);
	float surface=(1.-smoothstep(114.,266.,r))*.94;
	vec3 c=mix(mix(bed,moved,wet*.76),depth,surface);
	float near_fall=1.-smoothstep(116.,310.,r);
	float film=(.072*sheet+.052*thread)*(.72+.96*reflection+.46*near_fall);
	film+=outlet*(flow*.151+.206*flash);
	c+=vec3(.68,.91,1.)*(film+.021*roll+.12*wall*strength+near_fall*(.047+.083*chop));
	c*=1.-.14*strength*hollow;
	float silver=rim*strength*(.79+.12*reflection)*(top?.68:1.);
	c=mix(c,vec3(.871,.95,.996),silver);
	float contact=exp(-sq(local.x/97.)-sq((z+1.+3.*ruffle)/8.7));
	float wave=(1.-smoothstep(55.,166.,r+eddy*22.))*(1.-smoothstep(11.,35.,z));
	if(wave>.001 || contact>.001){
		vec2 splash=vec2(-2.52*z-.38*r,local.x*.76-.12*z+(top?161.:0.));
		c=breaking(c,splash,contact,.88*wave,top?.43:.69,t);
	}
	float sparkle=smoothstep(.38,.59,chop+.32*thread+.17*fine);
	c=mix(c,vec3(.93,.975,1.),sparkle*(.14+.16*reflection+.33*envelope)*(1.-contact));
	return mix(base,c,width);
}

// Profile of a breaking wave, in screen space. Water piles up against the
// falling curtain, so its illuminated upper edge briefly overlaps the fall.
// The front curls towards the viewer and is shaded by the crest above.
vec3 roller(vec3 surface,vec2 p,float jet,float t,float detail){
	vec2 axis=vec2(-p.x,.32*p.x);
	float mass=cloud_noise(axis,115.,26.,5.,16.,t)-.5;
	float curl=cloud_noise(axis,176.,12.,13.,81.,t)-.5;
	float tooth=cloud_noise(axis,120.,9.,22.,195.,t)-.5;
	float head=smoothstep(-.36,.42,mass+.64*curl+.27*tooth);
	float h=3.+12.*head;
	float y=p.y+h*jet+1.8*tooth+.9*detail;
	float v=y/(6.6+h*.87);
	float front=smoothstep(-.065,.054,v)*(1.-smoothstep(.18,1.15,v));
	float light=exp(-sq((y-.88)/2.43));
	float fold=exp(-sq((v-.44)/.27));
	float sheen=clamp(.53+.38*light-.48*fold+.21*curl+.24*detail+.16*tooth,0.,1.);
	vec3 face=mix(vec3(.32,.504,.585),vec3(.937,.986,1.),sheen);
	float weight=front*jet*(.36+.66*head);
	return mix(surface,face,clamp(weight,0.,.97));
}

// Follow the rock shelves, which are foreshortened and not parallel.
// Sustained turbulence stays close to the lips. Individual streaks escape
// to the right, lengthen over deeper water and die with the current.
vec3 brook(vec3 base,vec2 p,float t,sampler2D art){
	bool inlet=p.y<1347.;
	// The cutoff lies in the dry gap between outlines (95.72 to 99.17).
	// A horizontal split would start a third plume by the right bank.
	bool lower=p.y-1378.+.19*(p.x-2180.)>97.5;
	vec2 d=p-(inlet?vec2(2111.,1310.):(lower?vec2(2372.,1461.):vec2(2194.,1383.)));
	float drop=d.y+.21*d.x;
	float side=d.x-.89*drop;
	float along=.54*d.x+1.39*d.y;
	float across=.38*d.x-d.y;
	vec2 q=vec2(-along,across+(lower?126.:0.));
	float slow=cloud_noise(q,591.,13.,16.,84.,t)-.5;
	q.y+=slow*4.1+2.3*sin(.047*d.x+.03*d.y-t*TAU*5.);
	float curl=cloud_noise(q,701.,7.3,30.,157.,t)-.5;
	q+=vec2(3.2*curl,1.7*curl);
	float streak=cloud_noise(q,806.,3.8,51.,39.,t)-.5;
	float glint=cloud_noise(q,764.,2.5,69.,114.,t)-.5;
	float water=smoothstep(-.024,.096,base.b-base.r+.068*base.g);
	float deep=smoothstep(16.,114.,-across)*.6+smoothstep(43.,155.,across);
	float bank=1.-.67*smoothstep(42.,121.,across);
	vec3 depth=vec3(.19,.332,.407)-vec3(.068,.1,.104)*min(1.,deep);
	float full=(1.-smoothstep(64.,176.,abs(side)))*(1.-smoothstep(20.,lower?100.:58.,drop));
	vec3 low=textureLod(art,p/SIZE,3.12).rgb;
	vec3 ref=mix(low,depth,smoothstep(.0,.79,full));
	vec3 bed=under_surface(base,ref,1.);
	float rush=.46*slow+.45*curl+.38*streak+.25*glint;
	vec2 displacement=vec2(3.6*rush,1.73*rush+1.54*streak);
	vec3 bends=under_surface(textureLod(art,(p+displacement)/SIZE,.62).rgb,ref,1.);
	float margin=textureLod(fields,(p+displacement)/SIZE,0.).a;
	vec3 c=mix(mix(bed,bends,.57*margin*water),depth,water*full*.78);

	// Rippling reflections behind the main crest. Warm rock colours are
	// visible through the film, with deeper blue in each lee.
	float shine=smoothstep(.16,.48,streak+.68*glint+.54*curl);
	c+=vec3(.177,.23,.26)*rush*water*bank;
	c=mix(c,vec3(.79,.92,.986),.27*shine*water*bank);
	if(inlet)return breaking(c,vec2(-2.*drop+.36*side,1.32*across),
		.28*exp(-sq(drop/9.)),.33,1.01,t);

	// On landing the momentum lifts a shallow standing roller. Individual
	// lobes well up along the irregular rock ledge, overturn and peel off.
	float width=lower?118.:87.;
	float edge=1.-smoothstep(.62,1.55,abs(side)/width);
	float jets=exp(-sq(side/width));
	if(lower){
		// A boulder divides this lip into two plunging sheets.
		jets=.87*exp(-sq((side+62.)/44.))+exp(-sq((side-59.)/51.));
	}
	float arch=lower?5.*cos(.047*side):3.8*sin(.065*side+.76);
	float fall=drop+arch;
	vec2 plume=vec2(-2.12*fall+.32*side,1.18*across+(lower?141.:0.));
	plume+=vec2(5.4*curl,4.5*slow);
	float travel=lower?826.:770.;
	vec3 breaking_wave=surf(plume,t*travel);
	if(t>.68)breaking_wave=mix(breaking_wave,surf(plume,(t-1.)*travel),smoothstep(.68,1.,t));
	float tuft=breaking_wave.x+.31*breaking_wave.y;
	float grain=cloud_noise(plume,travel*1.08,4.,98.,32.,t)-.5;
	float body=cloud_noise(vec2(-drop*1.27,side),196.,19.,13.,168.,t)-.5;
	float height=4.6+2.8*jets+2.7*curl;
	float crest=fall-height-3.+8.*body+9.*tuft+3.9*grain;
	float rise=exp(-sq((crest+3.)/7.1));
	float face=exp(-sq((crest-4.2)/8.3));
	float lee=exp(-sq((crest-13.)/6.2));
	float cap=exp(-sq(crest/2.9));
	float lip=jets*(.84+.39*body+.29*streak);
	float wake=edge*(1.-smoothstep(11.,lower?119.:61.,fall));
	float bubbles=smoothstep(-.15,.33,tuft+.29*grain+.26*breaking_wave.z);
	float thread=1.-smoothstep(.01,.125,abs(tuft+.08*grain));
	float spray=smoothstep(.14,.41,breaking_wave.y+.23*grain);

	// The bright rim casts a narrow shadow onto the darker, translucent
	// face. Beyond it foam tears into threads and opens up clear channels.
	vec3 col=c*(1.-lip*(.24*lee+.09*face));
	float foam_bed=exp(-sq((fall-7.+3.*curl)/17.))*jets;
	float churn=clamp(.23*wake*bubbles+lip*(.48*rise+.46*face+.24*bubbles)+.43*foam_bed,0.,1.);
	vec3 scatter=mix(vec3(.38,.584,.68),vec3(.83,.916,.961),
		clamp(.35+.4*rise-.26*face+.25*bubbles+.34*tuft,0.,1.));
	col=mix(col,scatter,churn);
	float lace=thread*(.35+.53*bubbles+.26*breaking_wave.z);
	float white=lip*(.54*cap+.17*rise+.27*spray)+wake*(.64*lace+.27*spray+.11*bubbles)+.12*foam_bed;
	col=mix(col,vec3(.913,.976,1.),clamp(white,0.,.97));
	if(abs(drop)<40.){
		col=roller(col,vec2(d.x+(lower?267.:0.),drop+arch*.67),jets,t,grain);
	}
	return mix(c,col,water);
}

void fragment(){
	vec2 p=UV*SIZE;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	float t=fract(seconds/12.);
	vec4 m=textureLod(fields,UV,0.);
	vec3 c=COLOR.rgb;
	vec2 block=floor(p/64.);
	vec3 tile=texelFetch(tiles,ivec2(block),0).rgb;
	if(tile.b>.5){
		vec2 shift=sway(p,t*TAU);
		if(dot(shift,shift)>.0001){
			vec2 atlas=vec2(textureSize(behind,0));
			vec2 xy=round(tile.rg*255.)*80.+8.+p-block*64.;
			vec4 fixed_at=textureGrad(behind,xy/atlas,dx*SIZE/atlas,dy*SIZE/atlas);
			vec4 moved=textureGrad(behind,(xy-shift)/atlas,dx*SIZE/atlas,dy*SIZE/atlas);
			vec3 sample_color=textureGrad(TEXTURE,UV-shift/SIZE,dx,dy).rgb;
			vec3 leaf=sample_color+(fixed_at.rgb-moved.rgb)*(1.-moved.a);
			c=mix(c,leaf,smoothstep(.003,.147,max(fixed_at.a,moved.a)));
		}
	}
	if(max(m.r,m.g)>.001){
		c=pool(c,p,UV,dx,dy,m.rg,t,TEXTURE);
	}
	if(m.a>.001){
		c=mix(c,brook(c,p,t,TEXTURE),m.a);
	}
	if(m.b>.001){
		vec2 v=p/2.9;
		float f=mist(v,12.*t);
		if(t>.56)f=mix(f,mist(v,12.*(t-1.)),smoothstep(.56,1.,t));
		vec3 cloud=mix(c*(.904+.15*f),vec3(.86,.916,.96),.45*f);
		c=mix(c,cloud,m.b);
	}
	COLOR=vec4(clamp(c,vec3(0.),vec3(1.)),1.);
}
