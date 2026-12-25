shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Entirely procedural. Draw once into the page cache, independently of selection.
uniform vec3 dye;
uniform vec4 ink;
uniform float grade;
const vec2 card = vec2(176.0, 210.0);

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

float wash(vec2 p) {
	float n=0.0, a=.53;
	for(int k=0; k<5; k++) {
		n+=a*noise(p);
		p=mat2(vec2(1.68,1.26),vec2(-1.26,1.68))*p+vec2(5.61,7.39);
		a*=.49;
	}
	return n;
}

vec2 turn(vec2 p, float t) {
	float c=cos(t), s=sin(t);
	return mat2(vec2(c,s),vec2(-s,c))*p;
}

float hairline(float dist, float width) {
	return 1.0-smoothstep(0.0,width,abs(dist));
}

float spark(vec2 p, float radius) {
	p=abs(p)/radius;
	float h=dot(p,p);
	return exp(-h*16.0)+.53*exp(-min(p.x,p.y)*8.0-h*1.8);
}

float dust(vec2 p) {
	vec2 cell=floor(p);
	float n=hash(cell+31.0);
	vec2 q=fract(p)-.12-.76*vec2(hash(cell),hash(cell-4.0));
	return step(.54,hash(cell-17.9))*smoothstep(.59,.94,n)*exp(-dot(q,q)*mix(260.0,55.0,n));
}

// Layered silhouettes are continuous along x. Distant ridges dissolve into
// the jade wash; a sparse metal edge catches light only on exposed summits.
float peak(float x,float seed) {
	float sum=0.0, gain=.48;
	for(int k=0;k<7;k++){
		sum+=noise(vec2(x,seed))*gain;
		x=x*2.04+13.2;
		seed+=23.1;
		gain*=.52;
	}
	return sum;
}

vec3 jade(vec2 p, vec3 tint, vec3 light, vec3 metal) {
	vec2 seed=ink.xy*25.0;
	vec2 v=turn(p,(ink.z-.5)*1.8);
	float depth=wash(v*3.8+seed);
	float grain=wash(v*vec2(5.0,12.0)+seed+depth*1.95);
	float vein=grain+.22*depth+v.y*.32;
	float falloff=1.0-smoothstep(.35,.76,length(p));
	float sun=exp(-dot(p+vec2(.04,.045),p+vec2(.04,.045))*8.3);
	vec3 base=vec3(.022,.044,.073)+tint*(.096+.10*depth+.095*falloff+.34*sun);
	// Light through amber, cinnabar and gold, strongest above the peaks.
	float high=step(4.5,grade);
	vec3 glow=grade<5.5 ? vec3(1.0,.53,.135) : (grade<6.5 ? vec3(1.0,.246,.189) : vec3(1.0,.834,.315));
	base+=glow*high*(.061+.064*falloff+.047*sun+.03*(grain-.5));
	float beam=exp(-abs(v.x+.20-ink.w*.48)*4.7);
	base+=light*(.025+.085*beam)*smoothstep(-.03,.5,-p.y);
	base+=tint*((grain-.5)*.109+.028*hairline(vein-.50,.052))*(1.0-sun);
	float mist=wash(p*vec2(3.2,12.0)+seed.yx);
	float x=p.x;
	float valleys=.18-.36*abs(x)+.055*sin(x*5.5+ink.x*TAU);
	for(int k=0;k<3;k++){
		float i=float(k);
		float z=peak((x+ink.z)*5.3,seed.x+19.0*i);
		float h=.17+valleys+.093*i+.33*(z-.52);
		float delta=(p.y-h)*176.0;
		float cover=smoothstep(-.6,.65,delta);
		vec3 stone=vec3(.019,.035,.061)+tint*(.255-.087*i+.112*(mist-.45)+.065*(z-.5));
		stone+=glow*high*(.074-.025*i);
		stone+=light*.058*exp(-max(0.0,delta)*.08);
		float catch_light=smoothstep(.46,.76,mist+.22*ink.w);
		base=mix(base,stone,cover);
		base+=mix(light,metal,.75)*hairline(delta,1.1)*catch_light*(.078+grade*.029+.064*high);
	}
	base+=light*.10*smoothstep(.46,.82,mist+.10)*smoothstep(.05,.27,p.y);
	base+=metal*dust(p*18.0+seed)*smoothstep(.22,.43,length(p))*(.081+.041*grade);
	return base;
}

void fragment() {
	vec2 px=UV*card;
	vec2 p=px/card.x-.5;
	vec2 edge=min(px,card-px);
	vec2 q=7.4-edge;
	float d=7.4-(length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0));
	vec3 tint=pow(dye,vec3(1.32));
	vec3 light=mix(dye,vec3(.96,.98,1.),.36);
	vec3 metal=mix(light,vec3(1.0,.822,.516),smoothstep(1.0,5.0,grade));
	vec3 col=jade(p,tint,light,metal);
	float shine=sin(7.8*p.x+4.6*p.y+ink.z*TAU);
	// Dark footing for the real UI's separate title strip.
	col=mix(col,vec3(.033,.050,.079)+tint*(.145+.04*shine),smoothstep(165.0,177.0,px.y));
	col+=vec3((hash(floor(px)+ink.xy*68.0)-.5)*.026);
	col*=1.0-.27*exp(-max(d,0.0)*.15);
	col+=light*hairline(px.y-174.0,.95)*(.075+.12*abs(p.x)*2.0);
	{
		float gate=smoothstep(56.0,84.0,abs(px.x-88.0));
		col+=metal*.18*hairline(d-4.1,.89)*gate*(.65+.35*shine);
		// Tapered brass inlay and a cut lozenge at the base of the jade.
		vec2 h=abs(px-vec2(88.0,173.6));
		float lozenge=h.x*.68+h.y;
		float line=hairline(h.y,1.0)*smoothstep(4.0,12.0,h.x)*(1.0-smoothstep(14.0,74.0,h.x));
		float seal=hairline(lozenge-3.2,.9)+.85*hairline(lozenge,2.1);
		col+=metal*(line*.45+seal*.67)*(.49+grade*.074);
	}
	if (grade>=4.0) {
		vec2 pos=vec2(.38,.26*(ink.z-.5)+.13);
		pos.x*=sign(ink.w-.5);
		col+=metal*(.22+.033*grade)*spark((p-pos)*176.0,3.4);
	}
	vec3 rim=mix(dye,light,.12+.11*shine)*(.83+.115*shine+.08*step(4.5,grade));
	col=mix(col,rim,1.0-smoothstep(.92,1.98,d));
	COLOR=vec4(col,1.0);
}
