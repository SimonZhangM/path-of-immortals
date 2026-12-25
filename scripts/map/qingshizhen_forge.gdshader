shader_type canvas_item;
render_mode unshaded;
// Use on small regions of the original town painting, with identical filtering.
uniform sampler2D randoms : filter_linear, repeat_enable;
uniform bool outside = false;
instance uniform float elapsed;

float turbulence(vec2 grid) {
	vec2 f = fract(grid);
	vec2 uv = (floor(grid) + f*f*(3.0-2.0*f) + 0.5) / 256.0;
	return textureLod(randoms, uv, 0.0).r - 0.5;
}

// Each glowing coal fleck has a finite launch, cooling time and ballistic drift.
vec3 sparks(vec2 p, float time, float seed, float power) {
	vec3 light = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		float idx = float(i);
		float k = seed + idx * 19.0;
		float period = 5.0 + mod(idx,4.0);
		float clock = time * period + fract(k * 0.7163);
		float birth = mod(floor(clock),period);
		vec3 r = vec3(
			textureLod(randoms, vec2(k, birth+2.5)/256.0,0.0).r,
			textureLod(randoms, vec2(k, birth+32.5)/256.0,0.0).r,
			textureLod(randoms, vec2(k, birth+92.5)/256.0,0.0).r);
		float age = fract(clock) * (12.0 / period) / mix(0.39,0.85,r.z);
		if (age < 1.0) {
			float x = (r.x-0.5)*28.0 + (r.y-0.50)*26.0*age
				+ 3.1*age*sin(8.0*age+k);
			float y = 6.0 + (outside? 61.0 : 35.0)*(0.66+0.50*r.z)*age*(1.22-0.22*age);
			float alpha = smoothstep(0.0,0.16,age)*(1.0-smoothstep(0.47,1.0,age));
			vec2 delta = p-vec2(x,y);
			delta.x -= delta.y*(r.y-0.5)*0.46;
			delta.y *= 0.47 + 0.32*age;
			float rr = dot(delta,delta);
			float pin = exp(-rr/(0.38+0.72*r.x));
			vec3 hot = mix(vec3(1.0,0.86,0.35),vec3(1.0,0.32,0.02),age);
			light += alpha*(hot*pin*1.35 + vec3(0.40,0.10,0.008)*exp(-rr*0.14));
		}
	}
	return light*power;
}

// Soft union between adjacent tongues keeps a single incandescent bed.
float join_embers(float a, float b) {
	float w = max(0., .17 - abs(a-b));
	return max(a,b) + w*w / .68;
}

float tongue(vec2 q, float x, float breadth, float reach, float arc) {
	float s = q.y / reach;
	float u = (q.x - x * (1. - .31*s) - s*s*arc) / breadth;
	return .88 - .83 * s - .70 * sqrt(u*u + .021);
}

void fragment() {
	vec2 origin = outside ? vec2(1957.1,1173.6) : vec2(1734.1,1191.8);
	vec2 p = (UV/TEXTURE_PIXEL_SIZE - origin) * vec2(1.,-1.) / .88;
	float t = fract(elapsed/24.);
	float a = TAU*t;
	float seed = outside ? 31.5 : 94.5;
	float beat = .51*sin(17.*a+seed) + .27*sin(27.*a+seed*2.4) + .14*cos(42.*a+seed);
	float draft = .78*beat + .31*sin(7.*a+seed);
	float h = max(0.,p.y);
	// Follow the elliptical lip and the soffit under the projecting roof.
	float lip = outside ? p.y+2.2-.012*p.x*p.x : p.y+.6+.55*cos(p.x*.37);
	float inside = smoothstep(-3.1,2.1,lip);
	float arch = outside ? 1. : 1.-smoothstep(33.,38.,h-.32*p.x);
	float side = 1.-smoothstep(outside ? 19.5 : 18., outside ? 24.5 : 22., abs(p.x));
	float d2 = dot(p-vec2(0.,9.),p-vec2(0.,9.));
	float spill = exp(-d2/1160.) * (1.-smoothstep(52.,69.,sqrt(d2)));

	// Rebuild only the painted fire, continuing the wall and the slanted sill
	// through the burned-in tips. The post and the forge rim retain their texture.
	vec3 bg = COLOR.rgb;
	vec3 wall;
	float cover;
	if (outside) {
		float section = h-.32*p.x;
		float sx = -15.5+.17*p.x;
		vec2 at = origin+.88*vec2(sx,-section-.32*sx);
		vec3 sill = textureLod(TEXTURE,at*TEXTURE_PIXEL_SIZE,.35).rgb;
		vec3 stone = mix(vec3(.43,.31,.27),vec3(.88,.695,.556),smoothstep(24.,27.,section));
		vec3 panel = mix(stone,vec3(.41,.19,.075),smoothstep(10.,13.,p.x));
		float wood = (1.-smoothstep(2.,5.,p.x))*smoothstep(40.5,43.8,section);
		wall = mix(panel,sill,wood);
		// Preserve the vertical edge at the right of the window.
		wall = mix(wall,vec3(.505,.248,.117),smoothstep(0.,2.,p.x)*
			(1.-smoothstep(3.,4.5,p.x))*smoothstep(45.,48.,section));
		float radius = mix(25.,13.,smoothstep(9.,39.,h));
		float axis = p.x + 1.4 + .35*max(0.,h-42.);
		cover = (1.-smoothstep(radius-2.,radius+4.,abs(axis))) *
			(1.-smoothstep(55.,62.,h));
	} else {
		wall = mix(vec3(.44,.204,.115),vec3(.64,.252,.088),exp(-h*h/366.));
		float width = mix(26.,12.,smoothstep(12.,37.,h));
		cover = (1.-smoothstep(width-5.,width+7.,abs(p.x))) * arch;
		cover *= 1.-smoothstep(20.,23.,p.x);
	}
	// Feather into the painted coals only after the flame itself is fully
	// opaque. A common mask on both layers used to leave a dark horizontal seam.
	cover *= smoothstep(1.3,6.6,lip);
	vec3 paint = mix(bg,wall,cover);
	paint += vec3(.23,.081,.008) * spill * (.58+.28*draft) * arch;

	// The three turbulence scales travel vertically. Keeping all time offsets
	// integer multiples of 256 makes the noise continuous across the town loop.
	float peak = outside ? 48. : 34.;
	vec2 q = vec2(p.x/(outside ? 20. : 21.),h/peak);
	float broad = turbulence(vec2(p.x*.067+seed,h*.085-256.*t));
	float bend = .12*sin(14.*a+seed-4.9*q.y)+.082*sin(23.*a-7.2*q.y+seed);
	float roll = turbulence(vec2(p.x*.142+1.1*broad,h*.133-256.*t+seed));
	float wisps = turbulence(vec2(p.x*.292+.92*roll,h*.205-512.*t+seed*.6));
	float fine = turbulence(vec2(p.x*.51+wisps,h*.33-768.*t+seed));
	q.x += q.y*(bend + .41*broad) + (.042+.17*q.y)*roll + .035*wisps;
	q.y *= 1.04 - .121*draft;
	float core = .99 - 1.78*q.y - .98*sqrt(q.x*q.x+.014);
	float center = tongue(q,0.,.49,.95+.15*sin(21.*a+seed),.046);
	float left = tongue(q,-.43,.35,.69+.16*sin(26.*a+seed),.15);
	float right = tongue(q,.42,.33,.73+.15*cos(23.*a-seed),-.084);
	float rim = max(tongue(q,-.69,.25,.36+.09*sin(19.*a),-.16),
		tongue(q,.69,.24,.30+.08*cos(22.*a),.17));
	float flame = join_embers(center,join_embers(left,right)*.85);
	flame = join_embers(join_embers(flame,core),rim*.69);
	float crest = smoothstep(.1,.93,q.y);
	flame += (.34*roll + .19*wisps + .056*fine + .165*broad)*(.62+.48*crest);
	float gas = exp(-1.58*q.x*q.x - 2.33*q.y*q.y);
	float mask = arch*inside*side;
	// A smooth thermal ramp avoids discrete white, yellow and red contours.
	float heat = smoothstep(-.18,1.07,flame+.057*exp(-6.*q.y));
	vec3 hot = vec3(1.,.184+.816*(1.-pow(1.-heat,2.18)),.014+.817*heat*heat*heat);
	float density = smoothstep(-.23,.265,flame) * (1.-smoothstep(.83,1.34,q.y));
	float air = gas*(1.15+.29*roll+.22*draft);
	paint = mix(paint,vec3(1.,.27,.036),min(1.,air)*mask*.74);
	paint = mix(paint,hot,mask*density);
	float bed = exp(-.004*p.x*p.x-.059*lip*lip);
	paint += vec3(.21,.104,.025)*bed*(.87+.35*beat+.41*roll);
	paint += sparks(p,t,seed,.83+.085*beat)*arch;
	paint += vec3(.056,.029,.003)*spill*(.68+.26*draft)*arch;
	COLOR.rgb = paint;
}
