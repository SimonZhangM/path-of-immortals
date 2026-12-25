shader_type canvas_item;
render_mode unshaded;
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform sampler2D randoms : filter_linear, repeat_enable;
uniform float seconds;
uniform sampler2D flex : filter_linear, repeat_disable;
uniform sampler2D tiles : filter_nearest, repeat_disable;
uniform sampler2D behind : filter_linear_mipmap, repeat_disable;
const vec2 SIZE=vec2(2784.,1566.);
const vec2 D = vec2(960.,540.);

float noise(vec2 u){
	vec2 f = fract(u);
	return textureLod(randoms, (floor(u)+f*f*(3.-2.*f)+.5)/256., 0.).r;
}
float spot(vec2 v, vec2 width){
	vec2 p=v/width;
	return exp(-dot(p,p));
}
float near(float x, float half_width){
	return 1.-smoothstep(0.,half_width,abs(x));
}
float crest(vec2 p, float t){
	vec2 wave=vec2(p.x*.091,p.y*.72);
	wave.y+=.74*sin(p.x*.035+t*1.08)+.36*sin(p.x*.088-t*1.23);
	float a=noise(wave+vec2(-t*.85,t*.83));
	float b=noise(wave*vec2(.63,.54)+vec2(t*.43,-t*.5));
	return a*.68+b*.32;
}

vec2 sway(vec2 p,float a){
	vec4 bends=(textureLod(flex,p/SIZE,0.)*255.-128.)/vec4(31.,31.,81.,81.);
	float travel=.0064*p.x+.0039*p.y;
	float main=.72*sin(a*2.+travel)+.26*sin(3.*a+.74*travel+1.65)+.16*cos(a+.94*travel);
	float detail=.61*sin(a*3.+.022*p.x-.012*p.y-.8)+.33*sin(5.*a+.031*p.y-.013*p.x)+.16*cos(6.*a+travel);
	return bends.xy*main+bends.zw*detail;
}

// The pier and beach use the same field, waves and reflection as the first
// preview. Close the loop on the displacements before sampling the painting.
vec4 tide(vec2 p, float t, float amber, float l){
	float k=crest(p,t);
	float k2=crest(p*vec2(.72,.56)+81.,t*.61);
	float sx=sin(p.y*.85 + 5.*k2 + t*1.7);
	vec2 offset=vec2((k-.5)*4.+sx*.45, .49*sin(p.y*.44 + p.x*.045-t*1.5)+(k2-.5)*1.6);
	float intensity=.72;
	float gloss=smoothstep(.752,.99,k+.18*(k2-.5));
	// Long bands of reflected lantern light break up into small facets.
	offset.x*=1.16+1.23*amber;
	offset.y*=.85;
	float sparkle=amber*.86;

	sparkle+=.91*spot(p-vec2(267,265),vec2(21,76));
	// Follow the silver edge of the actual beach, leaving the dry sand still.
	float band=smoothstep(288.,314.,p.y)*(1.-smoothstep(425.,447.,p.y));
	float dy=p.y-338.;
	float d=p.x-(676.-.12*dy-.029*dy*dy);
	float wet=near(d,48.)*band;
	float swash=sin(t*1.72-p.y*.044+1.8*k2)+.22*sin(3.04*t-p.y*.071);
	offset+=wet*vec2(-5.2,-1.85)*swash;
	float foam=wet*smoothstep(.42,.83,l)*(.11+swash*.064+.145*k);
	return vec4(offset,(k-.5)*(.21+.47*sparkle)*intensity,clamp(foam+gloss*(.18+sparkle*.72)*intensity,0.,.82));
}

vec3 warmth(vec3 c,vec4 mask,float a){
	float room=mask.b/mask.a;
	float seed=TAU*mask.g/mask.a;
	float flame=.54*sin(4.*a+seed+.73*cos(2.*a+seed))
		+.28*sin(7.*a-2.*seed)+.17*sin(11.*a+4.2*seed)+.082*cos(17.*a+3.*seed);
	float indoor=.68*sin(3.*a+seed+.46*sin(2.*a+seed))+.24*sin(5.*a-1.6*seed)+.11*cos(9.*a+2.3*seed);
	float f=mix(flame,indoor,room);
	float paper=smoothstep(.40,.88,c.r)*smoothstep(.025,.36,c.r-c.b);
	float core=smoothstep(.73,.98,c.g)*smoothstep(.73,.98,c.r);
	float cover=smoothstep(.012,.74,mask.a);
	float lit=(.86*paper+.41*core)*cover;
	// Pull back the bright panes in the troughs, so flame peaks still
	// keep their amber colour. Preserve the pier lights and dark mullions.
	vec3 inner=vec3(.083,.164,.128)*lit*(f-.093);
	vec3 pane=vec3(.165,.235,.165)*lit*(f-.145);
	pane+=vec3(.115,.064,.027)*lit*min(f,0.)*c;
	inner=mix(inner,pane,room);
	float spread=smoothstep(.006,.54,mask.a)*(1.-.53*cover);
	float halo=(.086+.084*f)*spread*mix(1.,.43,room);
	return c+inner+vec3(1.,.537,.197)*halo;
}

// Periodic value noise in the moving air's own time coordinate. Each
// octave spans an integer number of rows, so eddies pass the loop seam.
float eddy(float x,float time,float rows){
	float y=fract(time)*rows;
	float i=floor(y);
	vec2 f=fract(vec2(x,y));
	f=f*f*(3.-2.*f);
	float u=floor(x)+f.x+.5;
	float a=textureLod(randoms,vec2(u,i+.5)/256.,0.).r;
	float b=textureLod(randoms,vec2(u,mod(i+1.,rows)+.5)/256.,0.).r;
	return mix(a,b,f.y)-.5;
}

vec3 chimney(vec3 c,vec2 pt,float cycle){
	float h=562.9-pt.y;
	float x=pt.x-2256.3;
	float drift=h*(.124+.00356*h);
	float side=x-drift;
	// Separate the pale blue pigment of the still plume from the trees.
	// Narrow the key at the flue to leave the lip and both tile ridges alone.
	float rim=smoothstep(-.2,1.25,h);
	float base=mix(8.5,16.,smoothstep(4.,16.,h));
	float protect=1.-smoothstep(base-1.5,base+1.5,abs(x));
	protect=mix(protect,1.,smoothstep(11.,21.,h));
	float field=1.-smoothstep(24.+h*.16,32.+h*.22,abs(side));
	field*=1.-smoothstep(102.,124.,h);
	float pale=smoothstep(-.013,.094,c.b-c.g)*smoothstep(.19,.316,c.b);
	vec3 air=vec3(.018,.157,.243)+vec3(.051,.075,.073)*smoothstep(29.,91.,h);
	float shade=noise(pt/vec2(12.,8.))-.5;
	air+=vec3(.018,.045,.047)*shade;
	vec3 forest=mix(c,air,field*pale*mix(.986,.70,smoothstep(60.,116.,h)));

	// The fast narrow draft gradually slows down and fans out downwind.
	// Distort only the density. All painted ridges and leaves stay in place.
	float age=h*(1.+.0041*h)/30.;
	float lag=age/12.-cycle;
	float lift=smoothstep(0.,24.,h);
	float width=5.75+.214*h;
	float wind=.268*sin(TAU*(2.*lag+.12)+.014*h)+.213*sin(TAU*(3.*lag-.25)+.021*h);
	float v=side/width-lift*wind;
	float rolling=eddy(25.2+v*.89,lag,14.);
	float bend=eddy(173.+v*1.32,lag+.024*rolling,21.);
	float z=v+(.17+.50*lift)*bend;
	float clock=lag+.023*rolling+.012*bend+.009*z*z;
	float body=eddy(110.+z*1.62,clock,18.);
	float folds=eddy(63.+z*3.01+rolling,clock-.008*bend,29.);
	float wisp=eddy(17.+z*5.6+bend,clock+.005*folds,56.);
	float vapor=.56*body+.31*folds+.13*wisp+.22*rolling;
	float turbulence=mix(.24,1.,lift);
	float density=exp(-z*z*(.91-.19*lift))*(.96+1.36*vapor*turbulence);
	// Overlapping small puffs leave the chimney at staggered times.
	// Follow a curved centreline and broaden as they rise into the wind.
	float puffs=0.;
	for(int i=-1;i<=1;i++){
		float id=floor(lag*16.+.5)+float(i);
		float spin=TAU*id/16.;
		float distance_in_time=lag*16.-id;
		float dy=(distance_in_time+.073*sin(5.*spin))*21./(1.+.0082*h);
		float dx=(v-.47*sin(7.*spin+.027*h)-.25*cos(3.*spin))*width;
		float reach=6.94+.112*h+1.36*sin(3.*spin+.53);
		vec2 axis=vec2(dx+.21*dy,dy)/reach;
		float fade=1.-smoothstep(1.05,1.49,abs(distance_in_time));
		puffs+=exp(-dot(axis,axis)*1.19)*(.89+.17*cos(5.*spin))*fade;
	}
	float billow=smoothstep(3.,14.,h)*(1.-smoothstep(42.,89.,h));
	density+=billow*(.71*puffs-.32*density);
	density+=.16*exp(-.44*v*v)*lift;
	float dispersion=(1.-smoothstep(32.,141.,h))*(1.-.21*smoothstep(0.,50.,h));
	float alpha=smoothstep(.025,1.22,max(0.,density))*dispersion;
	vec3 tint=mix(vec3(.76,.875,1.),vec3(.508,.708,.922),smoothstep(5.,88.,h));
	tint+=vec3(.079,.065,.048)*(folds+body);
	vec3 plume=mix(forest,tint,alpha);
	return mix(c,plume,rim*protect);
}

void fragment(){
	vec2 p=UV*SIZE;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	float t=fract(seconds/12.);
	float angle=TAU*t;
	vec3 c=COLOR.rgb;
	vec2 block=floor(p/64.);
	vec3 tile=texelFetch(tiles,ivec2(block),0).rgb;
	if(tile.b>.5){
		vec2 shift=sway(p,angle);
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
	vec4 m=textureLod(fields,UV,.56);
	if(p.x>2217. && p.x<2460. && p.y>421. && p.y<564.){
		c=chimney(c,p,t);
	}
	vec2 v=UV*D;
	vec3 orig=c;
	float l=dot(c,vec3(.23,.64,.13));
	if(m.r>.001){
		float amber=smoothstep(.032,.26,c.r-c.b);
		vec4 flow=tide(v,t*12.,amber,l);
		if(t>2./3.)flow=mix(flow,tide(v,t*12.-12.,amber,l),smoothstep(2./3.,1.,t));
		vec2 q=UV+flow.xy*m.r/D;
		float ok=textureLod(fields,q,0.).r;
		vec3 wave=mix(c,textureLod(TEXTURE,q,.47).rgb,ok*.92);
		wave*=1.+flow.z;
		vec3 tint=mix(vec3(.65,.84,1.),vec3(1.,.78,.43),amber);
		c=mix(c,mix(wave,tint,flow.w),m.r);
	}
	if(v.x<320. || v.y>267.){
		float light=smoothstep(.20,.56,orig.r-orig.b)*smoothstep(.56,.93,l);
		float s=12.*t;
		float wink=.4+.32*sin(v.x*.121+2.43*s)+.26*sin(v.y*.53+v.x*.061-s*1.7);
		if(t>2./3.)wink=mix(wink,.4+.32*sin(v.x*.121+2.43*(s-12.))+.26*sin(v.y*.53+v.x*.061-(s-12.)*1.7),smoothstep(2./3.,1.,t));
		c+=vec3(.25,.20,.095)*light*wink;
	}
	if(v.y<125. && v.x<528.){
		c+=vec3(.34,.41,.52)*smoothstep(.39,.81,l)*sin(angle*3.+floor(v.x*.36)*1.732)*smoothstep(.0,.024,orig.b-orig.r);
	}
	if(m.a>.008)c=warmth(c,m,angle);
	COLOR.rgb=clamp(c,vec3(0.),vec3(1.));
}
