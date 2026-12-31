shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float seconds;
// Width, energy, angular speed and number of travelling highlights.
uniform vec4 bands[16];
uniform float phase[16];
varying flat float index;
varying flat float opacity;

void vertex() {
	index = round(COLOR.r*32.);
	opacity = COLOR.a;
	if (index < 7.) {
		vec2 center = vec2(679.,index<3. ? 584. : (index<4. ? 588. : 589.));
		VERTEX = center+(VERTEX-center)*(.86+.14*smoothstep(.14,1.52,seconds));
	}
}

float beam(float d,float width) {
	float v = d/width;
	return exp(-v*v);
}

void fragment() {
	int i = int(index);
	vec4 band = bands[i];
	bool floor_ring = i>=7;
	bool blue = i==8 || i==12 || i==13 || i==14;
	float t = seconds;
	float flash = beam(t-(floor_ring?2.58:2.53),.36);
	float emit = floor_ring ? (.025+.975*smoothstep(.11,1.63,t))*(1.+.19*flash)
		: smoothstep(.14,1.52,t)*(1.+.26*flash);
	float d = UV.y;
	float w = band.x;
	float a = UV.x*TAU;
	float head = (a-phase[i]-t*band.z)*sign(band.z);
	float u = fract(-head*band.w/TAU+.012);
	float glow = smoothstep(0.,.075,u)*(1.-smoothstep(.1,.58,u));
	glow *= (.77+.23*cos(4.28*t+a*3.))*step(.5,band.w);
	float line = beam(d,.52*w)*.78+.19*beam(d,1.5*w)+.065*beam(d,4.5*w);
	float hot = glow*(beam(d,.59*w)+.42*beam(d,1.7*w)+.085*beam(d,4.4*w));
	float braid = 0.;
	if(i==13 || i==14) {
		for (int k=0;k<5;k++) {
			float j=float(k);
			float offset=4.8*sin(a*9.+3.*j-t*2.2)+4.7*cos(5.*a+j*1.37+1.26*t)+3.*sin(a*17.+t*2.05+j);
			braid+=beam(d-offset*mix(.19,1.,pow(abs(cos(a)),10.)),.67)*.26;
		}
	}
	float veil = .06*beam(d,8.*w);
	if(i==13 || i==9 || i==8) veil += (i==13?.38:.15)*beam(d,17.);
	if(!floor_ring && w>2.) veil += .065*beam(d,21.);
	vec3 ink = blue ? vec3(.02,.37,1.) : vec3(1.,.56,.085);
	vec3 pale = blue ? vec3(.39,.81,1.) : vec3(1.,.8,.31);
	vec3 energy = ink*veil+pale*(line+braid)+mix(pale,vec3(1.),.67)*hot;
	// The ellipses converge behind the plinth. Ease the far edge so the
	// reflected light and several highlights still read as separate colours.
	float depth = floor_ring ? .83-.31*smoothstep(.05,.88,-sin(a)) : 1.;
	energy *= emit*band.y*(1.-smoothstep(18.,32.,abs(d)))*depth;
	float cover = 1.-exp(-(.98*line+.78*hot+.65*braid+.2*veil)*emit*band.y);
	COLOR = vec4(1.-exp(-energy*1.2),cover)*opacity;
}
