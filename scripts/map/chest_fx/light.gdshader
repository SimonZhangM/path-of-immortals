shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float age;
uniform float power;
uniform float split;
uniform vec2 a;
uniform vec2 b;
uniform vec2 c;
uniform vec2 d;
uniform float art_size;
float bell(float v) {return exp(-v*v);}
float side(vec2 p,vec2 s,vec2 e) {
	vec2 dir = normalize(e-s);
	return dot(p-s,vec2(-dir.y,dir.x));
}
void fragment(){
	vec2 p = UV*art_size;
	float width = length(c-d);
	vec2 axis = normalize(c-d);
	vec2 m = mix((a+b)*.5,(c+d)*.5,.63);
	float x = dot(p-m,axis)/width;
	float h = dot(m-p,vec2(-axis.y,axis.x))/width;
	float phase = max(age,0.);
	float onset = smoothstep(-.18,.16,age);
	float burst = bell((age-.37)/.45);
	float surge = bell((age-.81)/1.34);
	float steady = .18+.034*sin(2.8*phase)+.017*sin(4.7*phase);
	float heat = onset*(steady+.48*burst+.38*surge);
	// Soft light behind the original front lip. The two compartments are
	// separated by an unlit strip at the base of the fan.
	float walls = min(side(p,b,c),min(side(p,c,d),side(p,d,a)));
	float opening = smoothstep(-1.6,5.,walls)*smoothstep(-20.,14.,side(p,a,b));
	float divide = 1.-split+split*smoothstep(.005,.048,abs(side(p,(a+b)*.5,(d+c)*.5))/width);
	float hole = opening*(.11+.89*divide);
	float y = max(0.,h);
	float ray = x/(.50+.83*y)-.12*y;
	float ribs = .22+.29*pow(.5+.5*cos(19.*ray-1.3*age),3.)+.43*pow(.5+.5*cos(38.*ray+.97*age),8.)+.19*pow(.5+.5*cos(92.*ray-1.63*age),16.);
	float height = .26+.24*burst+.16*surge;
	float edge = smoothstep(.0,.24,h)+opening*(1.-smoothstep(.0,.24,h));
	float window = (1.-smoothstep(.57,1.,abs(ray)))*bell(y/height)*edge;
	float fans = bell((ray-.51)/.35)+bell((ray+.49)/.37);
	float gleam = window*(.14+.77*ribs)*(.31+.69*fans)*(.40+.58*surge+.36*burst);
	float dust = (bell((x-.25)/.23)+bell((x+.26)/.21))*bell((h-.05)/.17)*(.07+.93*edge);
	vec3 ember = vec3(1.,.40,.065);
	vec3 gold = vec3(1.,.71,.20);
	vec3 silk = vec3(1.,.95,.60);
	vec3 color = heat*(hole*(.44*ember+.35*gold)+.40*dust*gold+gleam*mix(gold,silk,.43*burst));
	color += vec3(1.,.56,.18)*.16*burst*bell(length(vec2(x*1.43,h*2.65)));
	color *= mix(1.,.24+.76*divide,opening);
	COLOR=vec4(color*power,1.);
}
