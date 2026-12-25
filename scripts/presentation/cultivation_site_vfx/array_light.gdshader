shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float draw_width = 616.0;
varying float local_x;
void vertex(){ local_x = VERTEX.x / draw_width; }

float rand2(vec2 p){
	vec3 s = fract(p.xyx * vec3(.1031,.11369,.13787));
	s += dot(s,s.yzx + 19.19);
	return fract((s.x+s.y)*s.z);
}
float n(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rand2(i),rand2(i+vec2(1,0)),f.x),
		mix(rand2(i+vec2(0,1)),rand2(i+vec2(1)),f.x),f.y);
}
float pool(vec2 p,vec2 c,vec2 r){
	return 1.-smoothstep(.53,1.,length((p-c)/r));
}
float band(float x,float l,float h,float edge){
	return smoothstep(l-edge,l+edge,x)*(1.-smoothstep(h-edge,h+edge,x));
}
uniform float power;
uniform float breath;
uniform float spin;

void fragment(){
	vec2 p=UV*1003.;
	float t=clock;
	vec3 src=COLOR.rgb;
	vec3 col=src;
	float x=p.x, y=p.y;
	// Existing smoke above the censer. Only move the bright veil over the stone.
	if(x>690. && y<438. && y>297.){
		float cloud=max(pool(p,vec2(780,404),vec2(48,34)),max(pool(p,vec2(846,381),vec2(74,28)),pool(p,vec2(913,392),vec2(55,41))));
		float plume=cloud*smoothstep(.39,.73,src.b)*band(y,322.,419.,7.);
		float flow=n(p/vec2(17,10)+vec2(-t*1.44,t*.94))-.5;
		vec3 haze=texture(TEXTURE,UV+vec2(flow*3.2,flow*4.1)/1003.).rgb;
		col=mix(src,haze,plume*.74)+vec3(.30,.27,.25)*plume*flow;
	}
	float wick=pool(p,vec2(62,205),vec2(53,50));
	float flame=.51+.23*sin(5.6*t+.37*sin(4.*t))+.11*sin(11.7*t)+.14*sin(3.1*t);
	col+=vec3(.24,.174,.069)*wick*(flame-.35);
	if(y<269.){
		// Distant cascade behind the light ribbon, with a fixed scroll, branches and skyline.
		float cascade=max(pool(p,vec2(389,78),vec2(38,64)),max(pool(p,vec2(503,115),vec2(20,74)),pool(p,vec2(626,170),vec2(18,93))));
		float down=n(vec2(x/7.,(y-87.*t)/26.))-.5;
		col+=vec3(.16,.17,.19)*down*cascade*smoothstep(.03,.17,src.b-src.r);
		float u=(269.-y)/252.;
		float center=531.-50.*cos(u*6.6-.33)+17.*sin(u*4.3);
		float bandlight=band(x,454.,605.,13.)*band(y,38.,265.,16.)*smoothstep(.028,.175,src.r-src.b)*smoothstep(.61,.95,src.r);
		float rip=.5+.5*sin(16.*u-3.0*spin+.025*(x-center));
		col*=1.+bandlight*mix(-.19,.155*rip-.127,power);
		col+=vec3(.07,.035,.012)*bandlight*power*rip;
	}
	if(y>280. && y<827.){
		vec2 d=p-vec2(496.,509.);
		d.y/= .661;
		float radius=length(d);
		float ring=band(radius,80.,175.,8.);
		float gold=smoothstep(.08,.32,src.r-src.b)*smoothstep(.37,.93,src.r);
		float beam=max(band(x,490.,503.,6.)*band(y,392.,615.,8.),band(y,503.,516.,6.)*band(x,308.,684.,11.));
		float inner=1.-smoothstep(30.,125.,radius);
		float angle=atan(d.y,d.x+.0001);
		float surge=pow(.5+.5*cos(2.*angle-1.24*spin),3.);
		float sheen=(.012+.15*surge+.045*breath)*power;
		col+=gold*ring*vec3(1.,.71,.39)*sheen;
		col+=vec3(1.,.51,.13)*inner*power*(.065+.11*breath);
		float light=max(ring,beam)*gold;
		float stone=max(pool(p,vec2(225,514),vec2(121,92)),pool(p,vec2(773,511),vec2(119,91)));
		float gems=max(pool(p,vec2(494,703),vec2(124,95)),pool(p,vec2(492,350),vec2(108,75)));
		float jewel=max(stone,gems)*smoothstep(.33,.98,max(src.b,max(src.r,src.g)));
		col*=1.+max(jewel,light)*mix(-.195,-.058+.07*breath,power);
	}
	COLOR=vec4(col,COLOR.a*(1.-smoothstep(.90,1.,local_x)));
}
