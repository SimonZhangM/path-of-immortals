shader_type canvas_item;
render_mode unshaded;
uniform float seconds;

float hash2(vec2 p) {
	vec3 s = fract(p.xyx * vec3(.1031, .1030, .0973));
	s += dot(s, s.yzx + 33.33);
	return fract((s.x + s.y) * s.z);
}

float field(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0 - 2.0*f);
	return mix(mix(hash2(a), hash2(a+vec2(1.,0.)), f.x),
		mix(hash2(a+vec2(0.,1.)), hash2(a+vec2(1.)), f.x), f.y);
}

float wisp(vec2 p) {
	mat2 turn = mat2(vec2(1.65,1.22),vec2(-1.22,1.65));
	float a = field(p);
	vec2 b = turn*p + vec2(.64,-.78)*a;
	return a*.51 + .31*field(b) + .18*field(turn*b);
}

float oval(vec2 p, vec2 size) {
	vec2 v = p / size;
	return 1.0 - smoothstep(0., 1., dot(v,v));
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec3 ink = COLOR.rgb;
	float t = seconds;
	float lit = smoothstep(.16,.41,ink.g) * smoothstep(.005,.08,ink.b-ink.r);
	// The silver thread widens and disappears in spray before it touches the rocks.
	float y = p.y - 819.;
	float x = p.x - (1055. - 12.*(1.-exp(-max(0.,y)*.088)) - .084*y);
	float fall = (1. - smoothstep(3.,8.5+.054*y,abs(x))) * smoothstep(-1.,6.,y) * (1.-smoothstep(67.,101.,y));
	// Two sloping runs of white water, separated by the break in the cliff.
	vec2 d = p - vec2(1021.,960.);
	float upper = oval(vec2(d.x+d.y*.72,d.y),vec2(40.,72.));
	d = p - vec2(891.,1071.);
	float lower = oval(vec2(d.x+d.y*1.42,d.y),vec2(57.,61.));
	float water = 0.;
	if (fall + upper + lower > .001 && lit > .001) {
		float stream = field(vec2(x*.47, y*.089 - t*4.5))*.65 + field(vec2(x*.23, y*.042 - t*1.8))*.35;
		// Flow in the local tangent frame of each reach. The mask only grades
		// intensity, so a boundary cannot compress the ripples into stripes.
		vec2 along = lower > 0. ? vec2(-.82,.57) : vec2(-.58,.81);
		float down = dot(p, along);
		float crossway = dot(p, vec2(along.y, -along.x));
		float ripple = field(vec2(crossway*.15,down*.092-t*2.95))*.60
			+ field(vec2(crossway*.092,down*.052-t*1.36))*.40;
		water = lit * (fall * (stream-.46)*.54 + (upper+lower) * (ripple-.46)*.32);
	}
	// Mist slides upstream across the foot of the falls, without moving any source pixel.
	d = p - vec2(1032.,920.);
	float spray = oval(vec2(d.x,d.y+d.x*.49), vec2(80.,44.));
	d = p - vec2(934.,1031.);
	float foot = oval(vec2(d.x,d.y+d.x*.35), vec2(102.,48.));
	d = p - vec2(819.,1069.);
	float valley = oval(vec2(d.x,d.y+d.x*.53), vec2(116.,42.));
	float haze = spray + foot*.78 + valley*.62;
	float fog = 0.;
	if(haze > .001) {
		vec2 wind = vec2(p.x + t*7.7, p.y + t*2.3);
		float a = wisp(wind*vec2(.035,.067));
		float b = wisp((wind + vec2(t*3.1,t*2.5))*vec2(.063,.084)+vec2(a*.8,a*.28));
		float density = smoothstep(.30,.77,mix(a,b,.36));
		fog = haze * density * smoothstep(.08,.27,ink.b) * .17;
	}
	// Only emit the changed light. The unmodified picture stays at its original resolution.
	float edge = min(min(p.x-700.,1113.-p.x), min(p.y-798.,1118.-p.y));
	float weight = abs(water);
	float alpha = weight + (1.-weight)*fog;
	vec3 tint = water > 0. ? vec3(.87,.95,1.) : vec3(.045,.14,.24);
	COLOR = vec4(mix(vec3(.69,.83,1.), tint, weight/max(.00001,alpha)), alpha*smoothstep(0.,15.,edge));
}
