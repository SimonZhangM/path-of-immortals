shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
instance uniform float elapsed;

float noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(randoms,(floor(p)+f*f*(3.-2.*f)+.5)/256.,0.).r-.5;
}

// The draught starts vertically, then joins the breeze above the bronze cap.
float trail(float height) {
	return height*.18+.72*max(0.,height-14.);
}

void fragment() {
	vec2 q = (UV/TEXTURE_PIXEL_SIZE-vec2(2049.,915.))*vec2(1.,-1.);
	float h = q.y;
	float t = elapsed/16.;
	float turn = TAU*t;
	vec3 base = COLOR.rgb;
	float vent = smoothstep(-.25,1.2,h+min(1.,.025*q.x*q.x));
	float centre = trail(h);
	float dist = abs(q.x-centre);
	float gate = (1.-smoothstep(72.,99.,h))*(1.-smoothstep(28.,45.,dist));
	gate *= smoothstep(-31.,-19.,q.x)*(1.-smoothstep(78.,96.,q.x));
	// Suppress the painted plume only where its cool, desaturated brushwork
	// lies along this trail. Preserve warm leaves, gaps of sky and the dome.
	float vapor = smoothstep(.07,.48,base.b)*smoothstep(-.265,-.02,base.b-base.g);
	vapor *= 1.-smoothstep(51.,68.,h);
	vapor *= 1.-smoothstep(14.+.35*h,19.+.35*h,dist);
	// Restore leafy shadow between puffs using the nearby deep-green crown.
	vec2 under = vec2(2019.,910.) + vec2(.63*(q.x-centre),-.42*h);
	vec3 forest = textureLod(TEXTURE,under*TEXTURE_PIXEL_SIZE,1.2).rgb;
	vec3 back = mix(vec3(.045,.203,.148),min(forest,vec3(.21,.39,.27)),.64);
	vapor *= .86;
	// Two overlapping streams of noise move with the updraft. Fade between
	// them before the clock wraps, so a plume doesn't jump at the loop.
	float cycle = fract(2.*t);
	vec2 flow = vec2((q.x-centre)*.096,h*.085-16.*cycle);
	vec2 next = flow + vec2(0.,16.);
	float w = smoothstep(.20,.96,cycle);
	float roll = mix(noise(flow),noise(next),w);
	float fold = mix(noise(flow*2.13+roll*.68),noise(next*2.13+roll*.68),w);
	float drift = sin(turn*13.-h*.23)+.68*sin(turn*7.-h*.142);
	float spread_wind = smoothstep(.5,14.,h)*(1.+.145*min(h,45.));
	vec2 p = q + vec2(roll*1.85+fold*.99-drift*.87,fold*.9+roll*.68)
		*spread_wind;
	float density = 1.9*exp(-.5*dot(q/vec2(2.1,4.),q/vec2(2.1,4.)));
	for (int i = 0; i < 15; i++) {
		float k = float(i);
		float tick = t*4.+k/15.;
		float age = fract(tick);
		float idx = mod(floor(tick),4.);
		vec2 uv = vec2(k*7.+.5,idx*13.+.5)/256.;
		float r = textureLod(randoms,uv,0.).r;
		float s = textureLod(randoms,uv+vec2(.5,0.),0.).r;
		float lift = 85.*age*(1.21-.21*age);
		float spread = smoothstep(0.,24.,lift);
		float x = trail(lift)+spread*((r-.5)*11.+2.*sin(lift*.13+turn*1.+s));
		vec2 d = p - vec2(x,lift);
		d.x -= d.y*(.12+.42*spread);
		float size = (2.4+age*10.)*(.84+.34*s);
		d /= vec2(size,size*(1.24-.51*spread));
		float opacity = smoothstep(0.,.06,age)*(1.-smoothstep(.13,.995,age));
		density += opacity*(.46+.81*r)*exp(-.52*dot(d,d));
	}
	density *= 1.+.45*fold+.25*roll;
	vec3 tint = mix(vec3(.99,.997,1.),vec3(.807,.874,.972),smoothstep(4.,28.,h));
	float mist = 1.-exp(-density*1.26);
	float coverage = mist + (1.-mist)*vapor;
	// Outside the plume the underlying leaf animation should remain visible.
	COLOR = vec4(mix(back,tint,mist/max(coverage,.0001)),vent*gate*coverage);
}
