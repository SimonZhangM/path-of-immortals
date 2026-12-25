shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// All landmarks refer to the same 1550-wide guide as the particle paths.
// The wrapping clock drives the scenery. The first exhalation plays once.
uniform bool indoors = false;
uniform float cycle = 0.;
uniform float lift = 0.;
uniform float flash = 0.;
uniform vec2 sun_center;
// Reference the existing picture in helpers. The headless shader compiler
// cannot pass the built-in TEXTURE sampler as a function argument.
uniform sampler2D artwork : source_color, filter_linear_mipmap, repeat_disable;
const vec2 DIM = vec2(1550.,872.);

float zone(float x,float lo,float hi,float d) {
	return smoothstep(lo,lo+d,x)*(1.-smoothstep(hi-d,hi,x));
}
float pool(vec2 p,vec2 c,vec2 r) {
	vec2 q=(p-c)/r;
	return exp(-dot(q,q));
}
float veil(vec2 p,vec2 c,vec2 r) {
	return 1.-smoothstep(.68,1.,length((p-c)/r));
}
float noise2(vec2 p) {
	return textureLod(randoms,p/256.,0.).r;
}

// The two crests cross at different angles. Refraction and foam follow
// the painted intertidal shelves, not the rocks, fence or bamboo.
float coast(vec2 p,vec3 c) {
	float ocean;
	if (indoors) {
		ocean=zone(p.y,280.,381.,14.)*zone(p.x,148.,468.,20.);
		ocean*=1.-smoothstep(304.,324.,p.x-1.7*(p.y-300.));
	} else {
		float top=364.+19.*smoothstep(160.,418.,p.x)+17.*smoothstep(493.,607.,p.x);
		float bottom=681.-83.*smoothstep(370.,579.,p.x);
		ocean=zone(p.y,top,bottom,13.)*(1.-smoothstep(528.,642.,p.x));
		ocean*=1.-veil(p,vec2(439.,444.),vec2(123.,36.));
		ocean*=1.-veil(p,vec2(177.,398.),vec2(56.,22.));
	}
	float wet=smoothstep(.015,.155,min(c.b-c.r,c.g-c.r+.045))*smoothstep(.35,.73,c.b);
	float white=smoothstep(.72,.97,c.b)*smoothstep(.42,.86,c.g)*smoothstep(-.034,.039,c.b-c.r);
	return ocean*max(wet,white);
}
vec3 waves(vec2 p,vec3 ink,float phase) {
	float wet=coast(p,ink);
	if(wet<.003) return ink;
	float depth=indoors ? .20 : smoothstep(365.,673.,p.y);
	vec2 world=vec2(p.x,p.y*2.38);
	vec2 n=vec2(.27,.963);
	vec2 q=vec2(dot(world,n),dot(world,vec2(n.y,-n.x)));
	float wind=current(q,462.,91.,6.,12.,cycle)-.5;
	float swell=TAU*(q.x/121.-cycle*4.)+2.2*wind+.7*sin(q.y*.044+phase);
	float cross_wave=TAU*((world.y-world.x*.25)/94.-cycle*3.)+2.*wind;
	q.x+=10.*wind+4.*sin(cross_wave)+2.*sin(q.y*.094+phase);
	float roll=current(q,433.,44.,12.,62.,cycle)-.5;
	float chop=current(q,319.,13.,28.,141.,cycle)-.5;
	float fine=current(q,263.,6.,51.,171.,cycle)-.5;
	float crest=sin(swell)+.41*sin(cross_wave)+.86*roll;
	float ripple=.46*roll+.34*chop+.2*fine;
	vec2 flow=vec2(1.75*cos(swell)-1.06*cos(cross_wave)+3.8*chop,
		1.92*cos(swell)+1.16*cos(cross_wave)+2.65*roll+1.7*fine);
	float strength=indoors ? .31 : mix(.42,1.,depth);
	vec2 sample_at=p+flow*strength*wet;
	vec3 surface=textureLod(artwork,sample_at/DIM,.55).rgb;
	wet*=coast(sample_at,surface);
	float glitter=smoothstep(.255,.404,.49*fine+.31*chop+.20*roll);
	float gloss=smoothstep(.22,.36,ripple+.085*crest);
	float bank=max(pool(p,vec2(355.,593.),vec2(108.,32.)),pool(p,vec2(410.,479.),vec2(200.,18.)));
	bank=max(bank,pool(p,vec2(163.,424.),vec2(83.,16.)));
	float foam=bank*smoothstep(.01,.30,ripple+.1*crest)*smoothstep(.48,.86,ink.g);
	surface*=1.+strength*(.051*crest+.12*ripple);
	surface=mix(surface,vec3(.92,1.,1.),strength*(.27*gloss+.53*glitter+.33*foam));
	return mix(ink,surface,wet);
}

// Short, anchored leaves respond out of phase. Major stems and the
// straight edges of the window frame have zero displacement.
vec2 breeze(vec2 p,float a) {
	float bamboo=0.;
	float reed=0.;
	float flowers=0.;
	if(indoors){
		bamboo=zone(p.x,138.,441.,32.)*zone(p.y,28.+.166*(p.x-140.),289.,29.);
		flowers=veil(p,vec2(149.,376.),vec2(119.,100.))*smoothstep(0.,157.,464.-p.y);
	} else {
		float l=zone(p.x,55.,308.,51.)*zone(p.y,-26.,288.,62.);
		float top=zone(p.x,142.,619.,65.)*(1.-smoothstep(39.,115.,p.y));
		bamboo=max(l,top)*smoothstep(117.,152.,p.x+.33*p.y);
		reed=max(veil(p,vec2(87.,567.),vec2(117.,119.)),veil(p,vec2(222.,576.),vec2(108.,87.)));
		reed=max(reed,veil(p,vec2(336.,656.),vec2(68.,51.)));
		flowers=veil(p,vec2(1496.,739.),vec2(126.,102.));
	}
	float lane=.016*p.x+.007*p.y;
	float pressure=.62+.38*sin(a-lane+.25*sin(2.*a));
	float sway=sin(2.*a-lane+.48*sin(a))+.39*sin(3.*a+.032*p.y)+.16*cos(5.*a+.067*p.x);
	float lift_y=.95*sin(2.*a-.035*p.x)+.38*cos(4.*a+.018*p.y);
	return pressure*vec2(sway*(1.85*bamboo+2.35*reed+1.4*flowers),lift_y*(1.42*bamboo+.8*reed+.68*flowers));
}
vec3 vapor(vec3 ink,vec2 p,float a) {
	float mist;
	if(indoors) {
		mist=veil(p,vec2(369.,249.),vec2(120.,36.));
	} else {
		mist=max(veil(p,vec2(366.,351.),vec2(192.,41.)),veil(p,vec2(648.,369.),vec2(111.,33.)));
		mist=max(mist,veil(p,vec2(622.,278.),vec2(136.,37.)));
	}
	if(mist<.001) return ink;
	vec2 q=vec2((p.x+.44*p.y)/42.,p.y/10.);
	float cloud=noise2(q+vec2(.81*sin(a),.18*cos(a)));
	float fog=smoothstep(.25,.88,cloud)*mist;
	float white=smoothstep(.48,.88,ink.b)*smoothstep(.41,.79,ink.g);
	vec3 nearby=textureLod(artwork,(p+vec2(5.4*sin(a+.013*p.y),1.7*cos(2.*a+.021*p.x)))/DIM,1.).rgb;
	ink=mix(ink,nearby,white*mist*.29);
	return mix(ink,vec3(.90,.964,1.),fog*.23);
}
vec3 fall(vec3 ink,vec2 p,vec2 source,float h,float width,float slope) {
	float y=(p.y-source.y)/h;
	float x=(p.x-source.x)+slope*y+1.8*sin(y*3.2);
	float wet=zone(y,-.08,1.1,.15)*zone(x,-width,width,3.)*smoothstep(.54,.96,ink.b);
	if(wet<.001) return ink;
	vec2 q=vec2(-y*h,x+1.5*sin(y*2.8));
	float streak=.66*current(q,608.,1.6,52.,57.,cycle)+.34*current(q,711.,2.7,39.,158.,cycle);
	return mix(ink,mix(ink*.76,vec3(.96,1.,1.),smoothstep(.21,.76,streak)),wet*.85);
}

void fragment() {
	vec2 p=UV*DIM;
	float a=cycle*TAU;
	vec2 d=vec2(0.);
	float sun_clearance=1.;
	if((indoors && p.x<446. && p.y<470.) || (!indoors && ((p.x<624. && p.y<704.) || p.x>1370.))) {
		d=breeze(p,a);
		if(!indoors && p.x<624. && p.y<289.) {
			// The painted disc is 16.5 guide pixels in radius. Anchor its rim
			// and inner rays, easing back into motion along the nearby leaves.
			sun_clearance=smoothstep(25.,42.,distance(p,sun_center));
			float sky=smoothstep(.57,.84,textureLod(TEXTURE,UV,3.).b);
			d*=sun_clearance*(1.-sky);
		}
	}
	if(!indoors && p.x>1190. && p.x<1258. && p.y>161. && p.y<300.) {
		float h=max(0.,p.y-169.);
		float lamp=zone(p.x,1190.,1258.,10.)*zone(p.y,167.,295.,14.);
		float swing=.022*sin(2.*a+.7)+.009*cos(3.*a-.36);
		d+=lamp*vec2(h*swing+.78*smoothstep(76.,110.,h)*cos(4.*a),-(p.x-1223.)*swing);
	}
	vec2 pos=p+d;
	vec3 ink=textureLod(TEXTURE,pos/DIM,max(0.,log2(length(dFdx(UV)/TEXTURE_PIXEL_SIZE)))).rgb;
	if((indoors && p.x<490. && p.y>279. && p.y<385.) || (!indoors && p.x<651. && p.y>361. && p.y<687.)) {
		ink=waves(pos,ink,a);
	}
	if(p.y<425. && p.x<751.) ink=vapor(ink,p,a);
	if(!indoors) {
		if(p.y>314. && p.y<390. && p.x>473. && p.x<606.) {
			ink=fall(ink,p,vec2(579.,330.),47.,15.,17.);
			ink=fall(ink,p,vec2(503.,332.),31.,6.,7.);
		}
		// Baked pinpricks twinkle separately, leaving his fingers untouched.
		if(p.y>82. && p.y<205. && p.x>747. && p.x<866.) {
			float stars=smoothstep(.48,.88,ink.r)*smoothstep(.78,.98,ink.b);
			float flicker=.5+.5*sin(4.*a+.32*p.x+.15*p.y);
			vec3 low=textureLod(TEXTURE,UV,4.4).rgb;
			ink=mix(ink,low,stars*(.12+.65*flicker)*(1.-flash));
		}
		float gold=pool(p,vec2(227.,133.),vec2(156.,125.));
		ink+=vec3(.058,.038,.012)*gold*sun_clearance*(.5+.5*sin(a+.7*sin(a)));
	} else if(p.y>343.) {
		// Only lit wood receives moving shade. The lattice itself stays rigid.
		float floor_lit=zone(p.y,610.,914.,68.)*smoothstep(1061.,1147.,p.x);
		float door=zone(p.x,1275.,1529.,49.)*zone(p.y,348.,646.,53.);
		float cloth=zone(p.x,200.,686.,84.)*zone(p.y,490.,841.,67.);
		float mask=max(door,max(floor_lit,cloth))*smoothstep(.46,.93,ink.r);
		vec2 q=vec2(p.x+.52*p.y,p.y*2.08);
		q+=vec2(21.*sin(a+q.y*.012)+5.*cos(2.*a),10.*cos(2.*a+q.x*.013));
		float shade=noise2(q/52.)*.64+noise2(q/20.)*.36;
		ink*=1.+(.067-.194*smoothstep(.35,.77,shade))*mask;
	}

	// Rolling highlights follow the blue pigment in the existing painting.
	// The gaps between the back arcs are the silhouette of the character.
	if (p.x>644. && p.x<1248. && p.y>148. && p.y<513.) {
		vec2 q=indoors ? (p-vec2(940.,353.))/vec2(249.,96.) : (p-vec2(962.,381.))/vec2(258.,99.);
		float edge=zone(length(q),.49,1.39,.23);
		float arc=atan(q.y,q.x+.00001);
		float beat=.5+.5*cos(3.*arc-4.*a+.45*sin(arc*4.+a));
		float plume=0.;
		if(indoors){
			plume=veil(p,vec2(737.,228.),vec2(105.,73.));
			beat=mix(beat,.5+.5*cos(.075*p.x+.052*p.y+6.*a),plume);
		}
		float cyan=smoothstep(.075,.26,ink.b-ink.r)*smoothstep(.53,.92,ink.g);
		float white=smoothstep(.79,.98,ink.b)*smoothstep(.72,.97,ink.g);
		float pigment=max(cyan,white*.7);
		if(!indoors) {
			edge*=zone(p.y,292.,511.,24.);
			edge*=1.-smoothstep(1049.,1107.,p.x)*(1.-smoothstep(321.,351.,p.y));
		}
		float m=max(plume,edge)*pigment;
		vec3 soft=textureLod(TEXTURE,UV,3.65).rgb;
		ink=mix(ink,soft,m*(.07+.37*(1.-beat)));
		ink+=m*vec3(.17,.21,.23)*pow(beat,3.)*(.53+.57*lift);
	}
	vec2 focus=indoors ? vec2(733.,227.) : vec2(809.,143.);
	float bounce=pool(p,focus,vec2(64.,57.));
	float palm=pool(p,focus+vec2(-1.,40.),vec2(41.,37.));
	ink+=vec3(.085,.23,.31)*(.73*bounce+.54*palm)*(.32*lift+.81*flash);
	COLOR.rgb=ink;
}
