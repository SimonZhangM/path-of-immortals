shader_type canvas_item;
render_mode unshaded;

uniform bool talent = false;
uniform sampler3D field : filter_linear, repeat_enable;
uniform float cycle = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float soft_max(float a, float b) {
	float diff = a - b;
	return (a + b + sqrt(diff * diff + 0.0016)) * 0.5;
}

// A single tube of mist. Its spine bends, the ends pull apart and the thick
// section rolls from one end to the other. All lighting uses these coordinates.
vec3 body_space(vec2 uv, float t) {
	float pull = cos(t * 2.0 - 0.7);
	float lean = sin(t);
	float left = 0.078 - 0.053 * pull + 0.015 * lean;
	float right = 0.941 + 0.032 * pull + 0.009 * lean;
	float u = (uv.x - left) / (right - left);
	float bank = cos(6.1*u - t * 2.0 + 0.8*sin(t));
	float bend = sin(8.4*u - 2.0*t + 0.5*sin(5.0*u+t));
	float tip = 1.0 - smoothstep(0.04,0.39,u);
	float end = smoothstep(0.66,1.0,u);

	// The two ends move in opposition. The broad middle stays behind the text.
	float spine = 0.511 + (0.041 + 0.083 * tip + 0.048 * end) * bend;
	spine += 0.066 * tip * cos(t) - 0.053 * end * sin(t + 0.5);
	float thickness = 0.345 - 0.023 * pull - 0.046 * bank;
	thickness += 0.025 * sin(16.5 * u + t + 0.75 * bend);
	thickness += tip * (0.071 * lean - 0.049) - end * (0.048 * lean + 0.026);
	// Compress the surface gently near the two headings and the ends of the lines.
	float center = smoothstep(.34,.46,uv.x) * (1. - smoothstep(.55,.67,uv.x));
	float title = smoothstep(.224,.328,uv.x) * (1. - smoothstep(.665,.765,uv.x));
	float text = smoothstep(.24,.34,uv.x) * (1. - smoothstep(.815,.907,uv.x));
	float high = soft_max(spine - thickness, 0.059 + 0.063 * center);
	high -= title * soft_max(high - .211, 0.);
	float low = -soft_max(-spine - thickness,-0.935 + 0.052 * center);
	low += text * soft_max(.796 - low, 0.);
	float v = 2.0 * (uv.y - high) / (low - high) - 1.0;
	// Rounded end caps follow the bend, with no separate outer shell.
	float a = 0.209 + 0.064 * sin(t + 0.52);
	float b = 0.140 - 0.03 * sin(t + 0.32);
	float cap = min(u / a - 1.0, 0.) + max((u - 1.0) / b + 1.0, 0.);
	return vec3(u, v, cap);
}

vec4 cloud(vec2 uv) {
	float t = TAU * cycle;
	vec3 q = body_space(uv,t);
	vec3 p = vec3(q.x * 1.04, q.y * 0.17, 0.12 * cos(t));
	float curl = texture(field, p + vec3(0.08 * sin(t), 0.07 * cos(t), 0.62)).r - 0.5;
	float surface = 1.0 - dot(q.yz, q.yz) + 0.13 * curl;
	float quiet = smoothstep(.24,.36,uv.x) * (1. - smoothstep(.81,.92,uv.x))
		* smoothstep(.15,.25,uv.y) * (1. - smoothstep(.715,.81,uv.y));
	vec3 rgb = vec3(0.0);
	float alpha = 0.;
	// Accumulate translucency through the changing cross-section, back to front.
	for (int i = 0; i < 9; i++) {
		float z = (float(i) - 4.) * 0.24;
		float n = texture(field, p + vec3(0.055*curl, 0.10*curl, 0.21*z)).r - 0.5;
		n += 0.24 * (texture(field, 2.04*p + vec3(.35, .14*curl, .38*z)).r - .5);
		float depth = surface - z*z + 0.52*n;
		float cover = smoothstep(-0.36,0.43,depth);
		float lit = clamp(0.24 + 1.25*n + 0.14*z - 0.25*curl,0.,1.);
		vec3 color = mix(vec3(.041,.129,.201), vec3(.27,.56,.59), lit);
		color += vec3(.32,.46,.41) * exp(-abs(depth - .065) * 6.0);
		color = mix(color, vec3(.062,.162,.226), quiet * .77);
		float a = 0.225 * cover;
		rgb = mix(rgb, color, a);
		alpha += (1. - alpha) * a;
	}
	float flare = 0.5 + 0.5 * sin(15. * q.x - 2.*t + q.y * 1.66);
	float edge = exp(-abs(surface - .078) * 36.);
	float thread = exp(-abs(surface - .214 - .21*curl - .08*sin(q.x*19.+t)) * 28.);
	float light = (0.24 + 0.64*flare) * (0.58*edge + 0.23*thread + 0.25*exp(-abs(surface - .15)*6.));
	light *= 1. - .79 * quiet;
	rgb += mix(vec3(.48,.92,.87),vec3(.99,.90,.62),flare*flare) * light;
	alpha += (1.0 - alpha) * light;
	vec2 margin = min(uv,1.0-uv);
	float fade = smoothstep(0.,0.014,margin.x) * smoothstep(.015,.078,margin.y);
	return vec4(rgb / max(alpha,0.001), alpha * fade);
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	if (talent) {
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		vec4 mist = cloud((p - vec2(14.,36.)) / vec2(1236.,481.));
		// Only the painted crescent is static. Do not composite the old silk outline.
		vec2 moon = (p - vec2(1124.,116.)) / vec2(57.,45.);
		ink.a *= 1.0 - smoothstep(.98,1.3,length(moon));
		float a = ink.a + mist.a * (1. - ink.a);
		ink = vec4(mix(mist.rgb * mist.a, ink.rgb, ink.a) / max(a,0.001), a);
	} else {
		float light = smoothstep(0.38, 0.86, max(ink.r, ink.g));
		ink.a *= mix(0.63, 1.0, light);
	}
	COLOR = ink * tint;
}
