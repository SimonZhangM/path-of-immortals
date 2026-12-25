shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
instance uniform float elapsed;

float noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(randoms,(floor(p)+f*f*(3.-2.*f)+.5)/256.,0.).r-.5;
}

// Project a short-lived ember along the updraft. Birth seeds wrap at 16 s.
vec3 embers(vec2 q, float phase) {
	vec3 color = vec3(0.);
	for (int i = 0; i < 7; i++) {
		float k = float(i);
		float n = 12.+mod(k,5.);
		float tick = phase*n+k*.786;
		float age = fract(tick)*2.15;
		if (age < 1.) {
			vec2 uv = vec2(k*11.+.5,mod(floor(tick),n)+.5)/256.;
			float r = textureLod(randoms,uv,0.).r;
			float s = textureLod(randoms,uv+vec2(.0,.25),0.).r;
			float x = (r-.5)*15.+age*(4.*(s-.5)+sin(age*7.+k));
			float h = 3.1+age*(9.+5.*s)*(1.3-.3*age);
			vec2 d = (q-vec2(x,h))*vec2(1.,.58);
			float w = smoothstep(0.,.15,age)*(1.-smoothstep(.52,1.,age));
			color += vec3(1.,.81-age*.43,.12)*w*(exp(-dot(d,d)*5.3)+.24*exp(-dot(d,d)*.86));
		}
	}
	return color;
}

void fragment() {
	vec2 q = (UV/TEXTURE_PIXEL_SIZE-vec2(2056.,1011.55))*vec2(1.,-1.);
	float t = elapsed/16.;
	float a = TAU*t;
	vec3 base = COLOR.rgb;
	float h = max(q.y,0.);
	float pulse = .52*sin(a*31.)+.31*sin(a*47.+1.)+.22*sin(a*73.+3.)+.15*sin(a*9.);
	// The painted back wall, inside the brass arch. Leave the attendant, poker
	// and front lip of the coal bed in front of the moving flame.
	float rim = length(vec2(q.x-4.,max(0.,h-1.)*.96));
	float mask = (1.-smoothstep(13.7,15.2,rim))*smoothstep(-1.9,.9,q.y);
	mask *= 1.-smoothstep(8.,10.7,q.x)*smoothstep(4.4,8.,h);
	mask *= 1.-smoothstep(1.,4.,q.x)*(1.-smoothstep(-.8,.95,q.y));
	mask *= smoothstep(.065,.32,base.r-base.b);
	float r2 = dot(q-vec2(0.,3.),q-vec2(0.,3.));
	float pool = exp(-r2*.010);
	vec3 glow = mix(vec3(.41,.045,.002),vec3(1.,.32,.002),pool);
	vec3 paint = mix(base,glow,(1.-smoothstep(7.,13.,sqrt(r2)))*mask);
	// Move the turbulence upwards, with several tongues growing at different
	// times across the charcoal. The hottest core stays near the fuel.
	vec2 stream = q*vec2(.19,.20)-vec2(0.,256.*t);
	float roll = noise(stream+vec2(.5,11.));
	float curl = noise(stream*vec2(1.74,2.)+vec2(roll,9.));
	float grain = noise(4.*stream+curl);
	float v = h/12.;
	float x = q.x+(1.+v*3.)*roll+.88*curl+v*(1.5*sin(a*24.-v*5.)+1.1*sin(a*39.-v*7.));
	float heat = 1.25-abs(x)*.104-h*.176;
	for (int i = 0; i < 5; i++) {
		float k = float(i)-2.;
		float lift = 12.8-abs(k)*3.05+2.35*sin(a*(21.+3.*k)+k*4.1)+1.6*pulse;
		float side = x-3.7*k*(1.-v*.33)+v*1.25*sin(a*(18.-k)+3.*k);
		heat = max(heat,1.-h/lift-abs(side)*(.163+.032*abs(k)));
	}
	heat += .28*curl+.19*roll+.14*grain;
	vec3 flame = mix(vec3(1.,.23,.003),vec3(1.,.91,.038),smoothstep(-.04,.48,heat));
	flame = mix(flame,vec3(1.,1.,.81),smoothstep(.42,.98,heat));
	paint = mix(paint,flame,mask*smoothstep(-.22,.135,heat));
	paint += mask*(embers(q,t)+vec3(.09,.085,.006)*pool*pulse);
	float reflection = (1.-smoothstep(9.,19.,sqrt(r2)))*smoothstep(.05,.46,base.r-base.b);
	paint += vec3(.105,.063,.012)*reflection*pulse;
	COLOR = vec4(paint,1.);
}
