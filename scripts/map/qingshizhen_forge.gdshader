shader_type canvas_item;
render_mode unshaded;
// Use on small regions of the original town painting, with identical filtering.
uniform sampler2D randoms : filter_linear, repeat_enable;
uniform bool outside = false;

float turbulence(vec2 grid) {
	vec2 f = fract(grid);
	vec2 uv = (floor(grid) + f*f*(3.0-2.0*f) + 0.5) / 256.0;
	return textureLod(randoms, uv, 0.0).r - 0.5;
}

// Thin hot gas between turbulent folds, shed from several different places in the coal bed.
float jet(vec2 q, float start, float height, float breadth, float bend) {
	float v = q.y / height;
	float x = q.x - start * (1.0 - 0.44 * v) - bend * v * v;
	float taper = 1.0 - v;
	return (taper - abs(x) / breadth) * 0.72 + 0.21 - 0.14*v;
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
			float y = 6.0 + (outside? 68.0 : 39.0)*(0.66+0.50*r.z)*age*(1.22-0.22*age);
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

void fragment() {
	vec2 origin = outside ? vec2(2226.3,1332.5) : vec2(1972.8,1353.2);
	vec2 p = (UV / TEXTURE_PIXEL_SIZE - origin) * vec2(1.0,-1.0);
	vec3 base = COLOR.rgb;
	// One clock for the flame, reflected light and sparks at half preview speed.
	float t = fract(TIME / 24.0);
	float phase = TAU*t;
	float seed = outside ? 31.5 : 94.5;
	float beat = 0.43*sin(phase*17.0+seed)+0.32*sin(phase*29.0+seed*2.4)
		+ 0.18*sin(phase*47.0+seed)+0.12*sin(phase*71.0+seed*0.7);
	float breathe = beat*0.80 + 0.25*sin(phase*7.0+seed);
	float h = max(0.0,p.y);
	float top = outside ? 50.0 : 39.0;
	vec2 q = vec2(p.x/(outside?20.0:23.0),h/top);
	float arch = outside ? 1.0 : (1.0-smoothstep(38.5,42.0,h-0.32*p.x));
	float hearth = outside ? smoothstep(-3.1,-0.4,p.y-0.012*p.x*p.x)
		: smoothstep(-1.6,2.1,p.y)*smoothstep(-27.0,-23.0,p.x)*(1.0-smoothstep(21.0,25.0,p.x));
	float distance2 = dot(p-vec2(0.0,8.0),p-vec2(0.0,8.0));
	float spill = exp(-distance2/1540.0)*(1.0-smoothstep(57.0,76.0,sqrt(distance2)));
	// Lower the painted orange silhouette to the colour of the illuminated back wall.
	// Reconstruct the warm glow behind the painted silhouette with a continuous
	// falloff. A colour threshold here would leave a stationary traced outline.
	float old;
	vec3 wall;
	if (outside) {
		float back = smoothstep(18.0,37.0,h + 0.26*p.x);
		wall = mix(vec3(0.62,0.235,0.064),vec3(0.75,0.41,0.235),back);
		float section = h - 0.36*p.x;
		// Continue the jamb and sill behind the last curl of painted fire.
		float inner = 1.0-smoothstep(0.6,2.0,p.x);
		vec3 wood = mix(vec3(0.43,0.165,0.03),vec3(0.28,0.11,0.028),smoothstep(41.0,43.0,section));
		wood = mix(wood,vec3(0.165,0.106,0.078),smoothstep(44.0,46.0,section)*(1.0-smoothstep(-5.5,-3.0,p.x)));
		// Pull a little detail through from the unlit half of the window.
		vec2 slat = origin + vec2(-12.5 + 0.30*p.x, -section + 4.0);
		vec3 timber = textureLod(TEXTURE, slat * TEXTURE_PIXEL_SIZE, 0.5).rgb;
		wood = mix(wood,timber,0.61*smoothstep(43.0,48.0,section)*(1.0-smoothstep(-4.5,-2.5,p.x)));
		wall = mix(wall,wood,inner*smoothstep(38.0,40.0,section));
		float side = abs(p.x + 0.9 + 0.42*max(h-48.0,0.0));
		float radius = mix(24.0,10.5,smoothstep(8.0,43.0,h));
		old = (1.0-smoothstep(radius-4.0,radius+4.5,side))*(1.0-smoothstep(56.0,62.0,h));
		old *= smoothstep(-4.4,0.2,p.y-0.010*p.x*p.x);
	} else {
		float side = abs(p.x);
		float radius = mix(29.0,12.0,smoothstep(9.0,40.0,h));
		old = (1.0-smoothstep(radius-6.0,radius+6.5,side))*hearth*arch;
		wall = mix(vec3(0.49,0.205,0.092),vec3(0.83,0.28,0.042),exp(-h*h/450.0));
	}
	vec3 paint = mix(base,wall,old);
	float pool = exp(-distance2/560.0)*hearth;
	paint += vec3(0.20,0.093,0.015)*breathe*spill*arch;
	paint += vec3(0.24,0.060,0.007)*pool;
	// Flow up the flame in source pixels. The noise sampler wraps every 256 cells.
	vec2 stream = vec2(p.x*0.105+seed,h*0.114-256.0*t);
	float billow = turbulence(stream*vec2(0.52,0.5)+vec2(8.0,-128.0*t));
	float roll = turbulence(stream + vec2(0.74*billow,seed));
	float fold = turbulence(stream*vec2(2.4,2.0)+vec2(1.8*roll,seed*0.5));
	float fibre = turbulence(stream*vec2(4.6,3.0)+vec2(fold,seed));
	float sway = 0.20*sin(phase*16.0+seed-4.7*q.y)+0.11*sin(phase*27.0-7.1*q.y+seed);
	q.x += q.y*(sway+0.55*billow) + (0.06+0.26*q.y)*roll + 0.07*fold;
	q.y *= 1.04 - 0.14*breathe;
	float core = 1.09 - 1.35*q.y - abs(q.x)*1.03;
	float center = jet(q,0.0,0.99+0.15*sin(phase*21.0+seed),0.53,0.06);
	float left = jet(q,-0.46,0.61+0.14*sin(phase*31.0+seed),0.34,0.14);
	float right = jet(q,0.42,0.67+0.16*sin(phase*23.0-seed),0.31,-0.12);
	float fringe = jet(q,-0.76,0.33+0.13*sin(phase*18.0+seed),0.24,-0.11);
	float flare = jet(q,0.71,0.28+0.11*sin(phase*39.0+seed),0.23,0.19);
	float fire = max(max(core,center),max(max(left,right),max(fringe,flare))*0.87);
	fire += (0.54*roll + 0.33*fold + 0.11*fibre + 0.26*billow) * (0.55+0.78*min(q.y,0.63));
	fire += 0.095*exp(-q.y*9.0);
	float plume = max(0.0,1.0-abs(q.x)*0.83-0.82*q.y + roll*0.32);
	paint += vec3(0.58,0.12,0.009)*plume*arch*hearth;
	vec3 fire_color = mix(vec3(1.0,0.23,0.012),vec3(1.0,0.49,0.01),smoothstep(0.02,0.31,fire));
	fire_color = mix(fire_color,vec3(1.0,0.90,0.035),smoothstep(0.28,0.51,fire));
	fire_color = mix(fire_color,vec3(1.0,1.0,0.56),smoothstep(0.56,0.82,fire));
	fire_color = mix(fire_color,vec3(1.0,1.0,0.95),smoothstep(0.80,1.09,fire));
	float alpha = smoothstep(-0.085,0.26,fire)*hearth*arch*(1.0-smoothstep(1.02,1.33,q.y));
	paint = mix(paint,fire_color,alpha);
	// Molten bed and reflected light on the inner rim.
	float coals = exp(-0.004*p.x*p.x-0.071*(p.y+1.0)*(p.y+1.0));
	paint += vec3(0.24,0.12,0.014)*coals*(0.75+beat+roll);
	paint += sparks(p,t,seed,1.18+0.11*beat)*arch;
	// Illuminate the immediate surroundings when an upright jet develops.
	float light = 0.5 + 0.24*sin(phase*21.0+seed) + 0.36*breathe;
	paint += vec3(0.11,0.043,0.002)*light*spill*arch;
	COLOR.rgb = paint;
}
