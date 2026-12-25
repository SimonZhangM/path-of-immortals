shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform float seconds;
const vec2 D=vec2(2787.,1568.);
float bell(float x){return exp(-x*x);}
float spot(vec2 v,vec2 w){v/=w;return exp(-dot(v,v));}

// Each bank has one moving contour. Let the inner light and the shadows
// drift through it faster than its outline. Thin plumes lift into the wind.
vec4 vapour(vec2 p,float t,float distance_scale,float plume){
	vec2 q=p*mix(1.44,.76,distance_scale);
	q.y+=.146*q.x;
	float mass=cloud_noise(vec2(-q.x,q.y),253.,107.,4.,41.,t)-.5;
	float fold=cloud_noise(vec2(-q.x,q.y+37.*mass),211.,65.,4.,131.,t)-.5;
	vec3 drift=cloud_shape(q+vec2(25.*mass,39.*fold),t);
	vec2 offset=vec2(12.5*mass+4.7*fold+.29*drift.z,5.4*fold-2.63*mass+2.95*drift.x);
	offset+=vec2(-6.2,1.94)*sin(TAU*t-.0022*p.x+.0012*p.y);
	float rising=cloud_noise(p.yx,165.,27.,6.,101.,t)-.5;
	offset.y-=plume*(.37*offset.x+3.2*drift.x+2.7*rising);
	return vec4(offset*(.41+.68*distance_scale),.56*mass+.51*fold+.88*drift.x+.34*plume*rising,drift.y);
}
void fragment(){
	vec2 p=UV*D;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	float t=fract(seconds/12.);
	float phase=TAU*t;
	vec4 m=textureLod(fields,UV,0.);
	vec3 original=COLOR.rgb;
	vec3 c=original;
	if(m.r>.002){
		float depth=smoothstep(210.,1370.,p.y);
		float cliffs=smoothstep(687.,936.,p.x)*smoothstep(258.,455.,p.y);
		float lower=smoothstep(486.,767.,p.y);
		float plume=(1.-smoothstep(820.,1230.,abs(p.x-1746.)))*lower;
		vec3 wide=textureLod(TEXTURE,UV,3.28).rgb;
		float guard=smoothstep(.48,.773,min(wide.b,wide.g))*smoothstep(.48,.68,min(c.g,c.b));
		float mask=textureLod(fields,UV,2.).g;
		float strength=m.r*mix(1.,guard,cliffs)*(1.-smoothstep(.0,.56,mask+m.g));
		vec4 air=vapour(p,t,depth,plume);
		float detail=1.-smoothstep(.28,.47,abs(wide.g-c.g));
		vec2 shift=air.xy*strength*mix(1.,guard*guard*detail,cliffs);
		c=textureGrad(TEXTURE,UV+shift/D,dx,dy).rgb;
		float sunset=smoothstep(-.105,.102,c.r-c.b);
		vec3 glow=mix(vec3(.811,.872,.994),vec3(1.,.961,.885),sunset);
		float sunlit=smoothstep(.71,.98,c.g);
		float haze=smoothstep(-.14,.57,air.z+.074*air.w);
		float light=(.119*air.z+.054*air.w)*strength;
		c+=vec3(1.,.94,.95)*light*(1.-.41*sunlit);
		float density=(.066+.103*depth+.075*plume)*haze*strength;
		density*=.48+.52*smoothstep(.24,.73,c.g);
		c=mix(c,glow+air.w*vec3(.14,.11,.08),density);
	}
	// Low, rising spray where the long curtains meet cloud. At each toe
	// a little vapour drifts past the last filaments, not over the spires.
	if(p.x>1060. && p.x<2500. && p.y>460. && p.y<1360.){
		float haze=spot(p-vec2(1477.,993.),vec2(42.,31.));
		haze+=spot(p-vec2(1332.,882.),vec2(39.,18.));
		haze+=spot(p-vec2(1870.,678.),vec2(46.,25.));
		haze+=spot(p-vec2(2100.,769.),vec2(48.,25.));
		haze+=spot(p-vec2(1768.,1150.),vec2(41.,29.));
		haze+=spot(p-vec2(1154.,1252.),vec2(54.,25.));
		haze+=spot(p-vec2(1520.,1250.),vec2(33.,19.));
		haze+=spot(p-vec2(2393.,908.),vec2(22.,15.));
		haze+=spot(p-vec2(1655.,541.),vec2(25.,13.));
		if(haze>.016){
			float fog=cloud_noise(p.yx,168.,16.,9.,41.,t);
			float foam=cloud_noise(p.yx+vec2(fog*11.,.0),136.,9.,13.,85.,t);
			float opacity=haze*smoothstep(.4,.77,original.b)*smoothstep(.32,.86,.64*fog+.36*foam);
			c=mix(c,vec3(.935,.959,1.),.31*opacity);
		}
	}
	// Preserve the original gold beam and upward movement on its axis.
	vec2 a=p*vec2(960.,540.)/D;
	if(abs(a.x-622.)<156. && a.y<400.){
		float column=spot(a-vec2(622,86),vec2(42.,113.));
		float shafts=cloud_noise(a.yx,465.,3.448,7.,0.,t);
		c+=vec3(1.,.766,.297)*column*shafts*.18;
		float ray=spot(a-vec2(621,65),vec2(12.,84.))*(.51+.49*sin(phase*4.+.044*a.y));
		c+=vec3(.17,.126,.058)*ray;
	}
	COLOR=vec4(c,1.);
}
