shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform float seconds;
const vec2 D=vec2(2787.,1568.);

float bell(float x){return exp(-x*x);}
float noise2(vec2 p){
	vec2 f=fract(p);
	return textureLod(randoms,(floor(p)+f*f*(3.-2.*f)+.5)/256.,0.).r;
}

// Height measured outwards from the waterline in the foreshortened sea plane.
float shelf(vec2 p,vec2 center,vec2 extent){
	return (length((p-center)/extent)-1.)*extent.y;
}
float shore(vec2 p){
	float d=shelf(p,vec2(389.,508.),vec2(89.,18.));
	d=min(d,shelf(p,vec2(476.,492.),vec2(46.,14.)));
	d=min(d,shelf(p,vec2(704.,500.),vec2(26.,7.)));
	d=min(d,shelf(p,vec2(567.,632.),vec2(51.,12.)));
	d=min(d,shelf(p,vec2(678.,690.),vec2(123.,30.)));
	d=min(d,shelf(p,vec2(887.,692.),vec2(64.,17.)));
	d=min(d,shelf(p,vec2(811.,931.),vec2(137.,35.)));
	d=min(d,shelf(p,vec2(920.,1069.),vec2(78.,24.)));
	d=min(d,shelf(p,vec2(1166.,1166.),vec2(86.,28.)));
	return d;
}
vec2 facets(vec2 p,float t){
	float phase=TAU*t;
	vec2 w=p+vec2(0.,1.8*sin(p.x*.049+2.*phase)+.7*cos(p.x*.126+p.y*.27-phase));
	float a=cloud_noise(vec2(w.y,w.x),104.,18.,24.,72.,t);
	float b=cloud_noise(vec2(-w.x,w.y),196.,2.36,16.,110.,t);
	float c=cloud_noise(vec2(-w.y,w.x-w.y*.33),92.,8.5,31.,13.,t);
	return vec2(.43*a+.37*b+.2*c,.62*c+.38*b);
}
vec4 sea(vec2 p,float t,float golden){
	vec2 rip=facets(p,t);
	float h=rip.x-.5;
	vec2 drift=vec2(4.*h+2.8*(rip.y-.5),3.3*h);
	float glint=smoothstep(.693,.934,rip.x+.19*(rip.y-.5));
	float crest=0.;
	if(golden>.5){
		float beam=bell((p.x-2466.)/(27.+.17*(p.y-268.)));
		drift*=vec2(1.34,.83);
		glint=glint*(.24+.48*beam);
		h*=.54+beam;
	}else{
		// Shoaling waves move into the reefs. Vary the gaps along the crest;
		// only thin, broken ribbons survive near the shore.
		float near_water=smoothstep(398.,1067.,p.y);
		float stride=7.1+5.5*near_water;
		float d=shore(p);
		float band=(1.-smoothstep(.46,2.23,d/stride))*smoothstep(-.57,.17,d/stride);
		if(band>.001){
			vec2 wind=vec2(cos(TAU*t),sin(TAU*t));
			vec2 f=p*vec2(.032,.104)+.54*wind;
			float a=noise2(f)-.5;
			float b=noise2(f*2.9+wind*.48)-.5;
			float s=fract(d/stride+t*4.+.31*a+.16*b+.074*h)-.5;
			float width=.092+.034*b;
			float lace=smoothstep(.26,.76,noise2(f*.68+12.)+.46*a+.36*b+.36*h);
			float front=bell(s/width)+.34*bell((s-.15-.06*b)/.061);
			crest=band*front*(.04+.35*lace);
			h+=band*(bell((s+.08)/.23)-.74*bell((s-.24)/.20))*.25;
			drift.y+=band*.71*sin(TAU*s);
		}
		glint*=.23+.095*near_water;
	}
	return vec4(drift,h,crest+glint);
}

// Advect density and roll together, then take one sample of the painting.
// No second copy of a lit edge, even on the nearest bank of cloud.
vec4 breeze(vec2 p,float t,float depth,float plume){
	vec2 q=p*mix(1.27,.79,depth);
	q.x-=q.y*.26;
	q.y+=q.x*(.10+.35*plume);
	float mass=cloud_noise(vec2(-q.x,q.y),198.,75.,3.,22.,t)-.5;
	float roll=cloud_noise(vec2(-q.x,q.y+mass*37.),163.,43.,4.,153.,t)-.5;
	vec3 mist=cloud_shape(q+vec2(19.*mass,31.*roll),t);
	vec2 flow=vec2(10.5*mass+6.4*roll+mist.z*.24,4.3*roll-2.74*mass+2.8*mist.x);
	flow+=vec2(-4.9,1.4)*sin(TAU*t-.0022*p.x+.0012*p.y);
	flow.y-=plume*(flow.x*.51+3.1*mist.x);
	return vec4(flow*(.38+.76*depth),.61*mass+.53*roll+.85*mist.x,mist.y);
}

void fragment(){
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	vec2 p=UV*D;
	float t=fract(seconds/12.);
	vec3 o=COLOR.rgb;
	vec4 m=textureLod(fields,UV,0.);
	vec4 soft=textureLod(fields,UV,2.15);
	float gold=step(2290.,p.x);
	float depth=smoothstep(250.,1330.,p.y);
	float sea_depth=mix(.26+.74*smoothstep(369.,815.,p.y),.46+.5*smoothstep(266.,408.,p.y),gold);
	float ocean=m.r*smoothstep(.42,.98,soft.r)*sea_depth;
	float pool=m.a*smoothstep(.07,.32,o.g-o.r)*smoothstep(.51,.83,o.b);
	float fall=m.g*smoothstep(.43,.76,o.b)*smoothstep(.02,.20,o.b-o.r+.16*o.g);
	float wet=max(ocean,pool);
	float air=m.b*(1.-smoothstep(0.,.35,max(wet,fall)));
	vec2 delta=vec2(0.);
	vec3 shade=vec3(0.);
	vec3 tint=vec3(0.);
	float opacity=0.;
	if(wet>.001){
		vec4 swell=sea(p,t,gold);
		delta=swell.xy*wet*(1.-.46*pool);
		shade=swell.z*mix(vec3(.077,.157,.208),vec3(.109,.177,.25),gold)*wet;
		tint=mix(vec3(.86,.98,1.),vec3(1.,.975,.81),gold);
		opacity=swell.w*wet*(1.-.35*pool);
	}
	if(fall>.001){
		float slope=p.x>1650.?.097:.265;
		vec2 stream=vec2(-p.y,p.x+slope*p.y);
		float broad=cloud_noise(stream,891.,8.8,23.,33.,t)-.5;
		stream.y+=broad*2.03;
		float sheet=cloud_noise(stream,1043.,3.15,46.,65.,t)-.5;
		float thread=cloud_noise(stream,1163.,1.72,87.,96.,t)-.5;
		float jet=broad*.46+sheet*.52+thread*.26;
		delta+=vec2(-slope,1.)*fall*jet*7.;
		shade+=vec3(.35,.33,.24)*fall*jet;
		tint=vec3(.88,.965,1.);
		opacity+=fall*.59*smoothstep(-.06,.42,jet);
	}
	if(air>.001){
		float plume=smoothstep(790.,1060.,p.x)*(1.-smoothstep(1660.,1810.,p.x))*smoothstep(447.,831.,p.y);
		vec4 breeze_at=breeze(p,t,depth,plume);
		float bright=smoothstep(.51,.84,o.b)*smoothstep(.34,.68,o.g);
		float open_air=1.-smoothstep(720.,980.,p.x);
		float gate=max(bright,max(open_air,1.-smoothstep(180.,300.,p.y)));
		// In the valleys a bright texel may be a sliver of sky wedged
		// against dark masonry. Leave room for the full sampling footprint.
		float valley_area=smoothstep(778.,926.,p.x)*smoothstep(230.,346.,p.y);
		vec3 neighborhood=textureLod(TEXTURE,UV,3.34).rgb;
		float guard=smoothstep(.52,.81,min(neighborhood.g,neighborhood.b));
		float strength=air*gate*mix(1.,guard,valley_area);
		delta+=breeze_at.xy*strength*(1.-.42*plume)*mix(1.,guard*guard,valley_area);
		float density=breeze_at.z;
		shade+=strength*(vec3(.121,.117,.115)*density+vec3(.056,.055,.042)*breeze_at.w);
		tint=vec3(.993,.979,.977)+vec3(.17,.13,.086)*breeze_at.w;
		opacity+=strength*smoothstep(-.1,.59,density)*(.076+.081*depth+.126*plume);
	}
	vec3 c=textureGrad(TEXTURE,UV+delta/D,dx,dy).rgb;
	c=mix(c+shade,tint,clamp(opacity,0.,1.));
	// Travelling highlight on the gilded rim, strictly independent of the sky.
	vec2 r=(p-vec2(1959.,628.))*vec2(1.,2.5);
	float radius=length(r);
	float glimmer=pow(.5+.5*cos(2.*atan(r.y,r.x+.001)-TAU*3.*t+.0206*radius),4.);
	c+=vec3(.29,.21,.087)*bell((radius-346.)/22.)*glimmer*smoothstep(.036,.27,o.r-o.b);
	COLOR=vec4(c,1.);
}
