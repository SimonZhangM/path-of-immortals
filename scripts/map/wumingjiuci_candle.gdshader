shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Wick in source pixels, flame length and radius of the original painted light.
instance uniform vec4 wick;
instance uniform int lamp_pass = 0; // 0 combined, 1 background only, 2 flame only
varying flat vec4 motion;

void vertex() {
	float t = TAU * fract(TIME / 16.0);
	float seed = dot(wick.xy, vec2(0.194, 0.573));
	float room = dot(wick.xy, vec2(0.004, -0.002));
	float gust = pow(0.5 + 0.5 * sin(3.0*t + room + 0.52*sin(t*5.0)), 4.0);
	float wind = 0.095*sin(5.0*t+room) + 0.22*gust*cos(7.0*t+room);
	float roll = sin(11.0*t + seed + 0.9*sin(6.0*t + seed*0.2));
	float tremor = sin(31.0*t + seed*1.3 + 0.7*sin(15.0*t+seed));
	float lilt = sin(17.0*t+seed*0.82) + 0.48*sin(42.0*t+seed);
	float bend = wind + 0.105*roll + 0.038*tremor;
	float pulse = 0.51*sin(9.0*t+seed*2.1) + 0.27*lilt + 0.18*tremor - 0.36*gust;
	motion = vec4(bend, 1.0+0.21*pulse-0.25*abs(bend), 0.75*roll-0.44*lilt, pulse);
}

void fragment() {
	vec2 p = (UV/TEXTURE_PIXEL_SIZE - wick.xy)*vec2(1.0,-1.0);
	float h = wick.z;
	float w = wick.w;
	float heat = motion.w;
	float aa = max(0.9, 0.05*h + 0.50*fwidth(p.x));
	// Clear the static glint above the wick using only neighbouring paint.
	float old = (1.0-smoothstep(w*0.6,w+1.4,abs(p.x))) * smoothstep(-0.35,1.6,p.y)
		* (1.0-smoothstep(1.16*h,1.39*h,p.y));
	vec3 under = COLOR.rgb;
	if (lamp_pass == 2) { old = 0.0; }
	if (old>0.0) {
		vec2 offset = vec2(w+1.9,0.0);
		vec2 row = vec2(wick.x, wick.y-p.y);
		vec3 left = textureLod(TEXTURE,(row-offset)*TEXTURE_PIXEL_SIZE,0.65).rgb;
		vec3 right = textureLod(TEXTURE,(row+offset)*TEXTURE_PIXEL_SIZE,0.65).rgb;
		under = mix(under,mix(left,right,0.5+0.5*p.x/offset.x),old);
	}

	// The base stays pinned. The upper part bends more and narrows in a draught.
	float y = p.y / (h * motion.y);
	float v = clamp(y,0.0,1.0);
	float x = p.x - h*(motion.x*v*v + motion.z*0.24*v*(1.0-v));
	float width = (h*0.147+0.28)*(1.0-0.09*heat+0.055*motion.z);
	float r = width * sqrt(max(0.0, 4.0*v*(1.0-v))) * (1.53-1.32*v);
	float edge = min(r-abs(x),h*min(y,1.0-y));
	float flame = smoothstep(-aa,aa,edge)*(1.0-0.52*smoothstep(0.54,1.0,v));
	float white = smoothstep(-0.68*aa,1.16*aa,edge-0.15*width-v*v*width*0.72);
	vec3 wax = mix(vec3(1.0,0.78,0.25),vec3(1.0,0.47,0.08),v*v);
	vec3 fire = mix(wax,vec3(1.0,1.0,0.88+0.08*heat),white);
	fire = mix(fire,vec3(1.0,0.62,0.21),0.55*(1.0-smoothstep(0.01,0.18,v)));
	// Amber light on the holder and surrounding stone, independent of the outline.
	vec2 q = p/h - vec2(motion.x*0.22,0.40*motion.y);
	float glow = exp(-dot(q,q)*0.53)*(0.134+0.093*heat);
	q.x *= 1.37;
	float near_glow = exp(-dot(q,q)*4.5)*(0.44+0.12*heat);
	vec3 radiance = vec3(1.0,0.46,0.08)*(glow+near_glow);
	fire += radiance*0.16;
	COLOR = vec4(mix(under*old+radiance,fire,flame),mix(old,1.0,flame));
	if (lamp_pass == 1) { COLOR = vec4(under*old,old); }
}
