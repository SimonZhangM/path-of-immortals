shader_type canvas_item;
render_mode blend_add,unshaded;
uniform float t;
uniform bool board;
uniform int tier;
const vec3 gold=vec3(1.,.59,.10);
const vec3 pale=vec3(1.,.94,.58);
const vec3 azure=vec3(.05,.8,1.);
float pulse(float d,float w){return exp(-d*d/(w*w));}
void fragment(){
	vec2 p=(UV-.5)*640.;
	float aspect=board?.645:.29;
	vec2 v=p/vec2(1.,aspect);
	float d=length(v);
	float a=atan(v.y,v.x);
	float u=t-.68;
	float charging=smoothstep(-.04,.47,t)*(1.-smoothstep(.48,.88,t));
	float hold=smoothstep(0.,.25,u)*(1.-smoothstep(.63,1.99,u));
	float peak=smoothstep(-.17,.025,u)*(1.-smoothstep(.02,.46,u));
	float surge=(1.-pow(1.-clamp(u/1.27,0.,1.),3.));
	float wave=smoothstep(-.025,.075,u)*(1.-smoothstep(.14,1.24,u));
	float r=mix(19.,board?232.:161.,surge);
	float dr=d-r;
	float primary=pulse(dr,3.)+.68*pulse(dr,8.)+.21*pulse(dr,23.);
	float r0=(board?66.:67.)+7.*sin(u*2.55)+7.*surge;
	float dial=d-r0;
	float streaks=.57+.24*sin(a*3.+u*6.)+.18*cos(a*7.-u*3.);
	float band=pulse(dial,2.5)+.42*pulse(dial+7.,1.4)+.23*pulse(dial-4.,7.);
	float scale=board?.70:1.;
	vec3 g=gold*(.41*pulse(d,76.)+.32*pulse(dial,15.));
	g+=pale*band*(.38+streaks*.69);
	float petals=pow(abs(cos(a*4.-t*1.13)),5.);
	g+=gold*petals*(pulse(dial-8.,4.)+.5*pulse(dial-19.,3.));
	vec3 res=hold*g*scale;
	res+=wave*(mix(gold,pale,.41)*primary*(.62+.31*streaks)+gold*pulse(dr+12.,3.2)*.41);
	res+=azure*charging*(.24*pulse(d,86.)+.82*pulse(d-106.+t*113.,3.)+.26*pulse(d-106.+t*113.,13.));
	res+=peak*(.63*gold*pulse(d,106.)+pale*pulse(d,37.)*.84);
	if(!board){
		float h=-p.y;
		float beam=sin(.23*p.x+t*.8)+.4*sin(.54*p.x-2.*t)+.28*sin(.93*p.x+t);
		float rays=(.15+.32*pow(max(0.,beam)*.63,2.))*(.5+.5*sin(.105*p.x+1.2*t));
		res+=(gold*hold+azure*charging*.46)*pulse(p.x,67.)*rays*smoothstep(-4.,18.,h)*(1.-smoothstep(30.,188.+beam*50.,h));
		res+=vec3(1.,.66,.14)*pulse(length((p+vec2(0.,57.))/vec2(.85,1.)),76.)*(hold*.28+peak*.44);
	}else{
		res+=(pale*.27+gold*.52)*peak*pulse(p.y,2.7)*pulse(p.x,152.);
		res+=.45*hold*gold*pulse(d-102.,4.)*(.68+.32*cos(a*8.+t*5.));
	}
	if(!board && tier==0){
		res=azure*charging*(.19*pulse(d,85.)+.6*pulse(d-103.+t*115.,3.8))+
			wave*mix(gold,pale,.6)*primary*.9
			+hold*gold*(.36*pulse(d,82.)+.57*pulse(d-60.,5.)+.36*pulse(d-60.,2.4))
			+peak*gold*.61*pulse(d,117.);
	}
	if(!board && tier>=2){
		float grow=smoothstep(.0,tier==3?.76:.59,u);
		res*=tier==3?.42:.68;
		float outer=mix(29.,tier==3?180.:157.,grow);
		float sp=a+u*.23;
		float petal=pow(abs(cos(sp*(tier==3?6.:5.))),1.6);
		float rim=outer*(.745+.255*petal);
		float theta=mod(sp*1.90986+1.,2.)-1.;
		float hot=pow(1.-abs(theta),3.);
		float marks=pow(max(0.,cos(24.*sp)),24.);
		float amp=hold*grow*(tier==3?.47:.72);
		vec3 g2=tier==3?vec3(.23,1.,.87):gold;
		res+=amp*(pale*(.72*pulse(d-rim,2.25)+.47*pulse(d-outer*1.12,2.2)+.37*pulse(d-rim*.94,1.4))
			+g2*(.34*pulse(d-rim,10.)+.39*pulse(d-.97*outer,4.)+.65*marks*pulse(d-outer*1.04,7.)+
			hot*.24*pulse(d-outer*.86,30.)));
		res+=amp*.18*g2*pulse(d-outer*.91,33.);
		if(tier==3){
			float h=-p.y;
			float beam=.56+.32*sin(12.*a+u*4.)+.12*cos(44.*a-u*1.5);
			res+=vec3(.24,.95,.84)*.13*pulse(p.x,96.)*smoothstep(-8.,30.,h)*(1.-smoothstep(30.,250.,h))*hold;
			res+=vec3(1.,.80,.46)*.22*beam*amp*pulse(length(p+vec2(0.,80.)),119.);
		}
	}
	COLOR=vec4(res,1.);
}
