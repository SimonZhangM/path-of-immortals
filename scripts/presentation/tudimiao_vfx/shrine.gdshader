shader_type canvas_item;
render_mode unshaded;

uniform float seconds;
uniform float warmth;
const vec2 ART = vec2(716.0, 1075.0);

float gust(float t) {
	return .59 * sin(1.12*t-.5) + .28 * sin(1.87*t+.24) + .16 * sin(.53*t+.7);
}

float ellipse(vec2 q, vec2 r, float edge) {
	return 1.0 - smoothstep(edge, 1.0, length(q/r));
}

float random2(vec2 p) {
	vec3 h = fract(p.xyx*vec3(.1031,.1030,.0973));
	h += dot(h, h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float field(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(random2(a),random2(a+vec2(1,0)),f.x),mix(random2(a+vec2(0,1)),random2(a+1.0),f.x),f.y);
}

// Fixed tie and a moving hem. The phase lag increases towards the free end.
vec2 ribbon(vec2 p, vec2 knot, float len, float w, float slant, float strength, float t) {
	vec2 v = p-knot;
	float h = v.y/len;
	float u = clamp(h,0.,1.);
	float side = abs(v.x-slant*u);
	float m = (1.-smoothstep(w*.51, w, side)) * u * (1.-smoothstep(1.,1.19,h));
	float wind = gust(t-.63*u) + .24*sin(t*2.55-5.7*u) + .1*sin(t*3.5-7.9*u);
	return m * strength * vec2(wind,.1*sin(4.4*u-t*2.6)-.09*wind*wind);
}

// The outdoor ties are cut out of the source by colour and silhouette.
// The knot stays put. The back layer is sampled in stationary coordinates.
float cloth_key(vec3 c, vec2 p, vec2 knot, float len, float slope, float half_width) {
	float y = p.y-knot.y;
	float f = clamp(y/len,0.,1.);
	float x = abs(p.x-knot.x-slope*f);
	float radius = mix(4.4,half_width,smoothstep(0.,.84,f));
	float mask = (1.-smoothstep(radius+1.5,radius+4.,x))*(1.-smoothstep(len-1.,len+2.,y));
	return mask*smoothstep(.052,.164,c.r-c.g);
}

vec3 silk_tail(sampler2D scene, vec2 p, vec3 bg, vec2 knot, float len, float slope, float w, float amplitude, float t) {
	float y = p.y-knot.y;
	float f = clamp(y/len,0.,1.);
	float axis = knot.x+slope*f;
	// Flex increases gradually below the tied part. No horizontal UV falloff.
	float a = t-.58*f;
	float push = .80*gust(a)+.21*sin(2.15*t-5.6*f)+.09*sin(3.12*t-8.1*f);
	float dx = amplitude*push*f*(.25+.75*f);
	vec2 v = p-vec2(dx,-.72*f*push*push);
	vec3 thread = textureLod(scene,v/ART,0.).rgb;
	float moved = cloth_key(thread,v,knot,len,slope,w);
	// Include the source's dark antialiased outline in the backing layer.
	// The two edges reveal independent, stationary samples of nearby foliage.
	float radius = mix(5.,w,smoothstep(0.,.85,f)) + 2.15;
	float side = p.x-axis;
	float shift = w + 6.;
	float ground = smoothstep(.78,.94,f);
	vec2 l = p-vec2(shift,4.+ground*3.);
	vec2 r = p+vec2(shift,5.-ground*8.);
	if (knot.y>300.) {
		// The fence continues horizontally. Stay on the leafy side of the trunk.
		l = vec2(p.x-20.,p.y);
		r = vec2(678.+clamp(.42*(side-7.),-2.5,3.),p.y+2.5);
	}
	vec3 left = textureLod(scene,l/ART,0.).rgb;
	vec3 right = textureLod(scene,r/ART,0.).rgb;
	vec3 under = mix(left,right,smoothstep(-3.,3.,side));
	float clear = (1.-smoothstep(radius-.5,radius+2.,abs(side)))*(1.-smoothstep(len+.4,len+3.6,y));
	// Retain the tips' irregular outline and the fence below the east tie.
	vec2 inner = p-vec2(sign(side)*min(abs(side),2.4),2.0);
	vec3 near_edge = textureLod(scene,inner/ART,0.).rgb;
	float fringe = max(cloth_key(near_edge,inner,knot,len,slope,w),cloth_key(bg,p,knot,len,slope,w));
	clear *= mix(1.,smoothstep(.02,.45,fringe),smoothstep(.81,.91,f));
	vec3 base = mix(bg,under,clear);
	vec3 color = mix(base,thread,moved);
	return mix(bg,color,smoothstep(.06,.26,f));
}

// Rigid pendulum, followed by a separate flexible tassel. Sample the silhouette
// independently so the stone edge and fence remain straight behind it.
vec2 swing(vec2 p, vec2 pivot, float t) {
	vec2 v = p-pivot;
	float a = .043*gust(t)+.010*sin(t*2.71);
	vec2 q = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*v + pivot;
	float f = clamp((q.y-438.)/56.,0.,1.);
	q.x -= (4.6*gust(t-.41)+1.55*sin(3.17*t))*f;
	return q;
}

float box_dist(vec2 p, vec2 c, vec2 r) {
	vec2 d = abs(p-c)-r;
	return length(max(d,vec2(0.)))+min(max(d.x,d.y),0.);
}

float paper_lamp(vec2 p, bool east) {
	float off = east? 589.8:179.5;
	vec2 body = vec2(p.x-off,p.y-(east? 383.8:393.4));
	float shell = (length(body/(east? vec2(38.3,31.4):vec2(36.0,30.2)))-1.)*31.;
	float hook = box_dist(p,vec2(off,east? 319.:336.),vec2(3.65,east? 25.:20.));
	float lid = box_dist(p,vec2(off,east? 347.8:360.),vec2(east? 15.8:14.6,6.1));
	float base = box_dist(p,vec2(off,east? 422.4:430.),vec2(east? 15.6:14.5,east? 9.6:9.1));
	float knot = box_dist(p,vec2(off,east? 436.:442.),vec2(2.0,7.));
	float lengthwise = smoothstep(east? 446.:450.,494.,p.y);
	float half_width = 5.4+3.1*lengthwise;
	float strand = box_dist(p,vec2(off+(east?.1:.5),east? 467.8:470.2),vec2(half_width,east? 26.6:24.9));
	return min(min(shell,min(hook,lid)),min(base,min(knot,strand)));
}

vec3 hang(sampler2D scene, vec2 p, vec2 q, bool east, vec3 bg) {
	float shape = paper_lamp(q,east);
	float source = paper_lamp(p,east);
	float strand = smoothstep(east? 430.:437.,east? 438.:445.,p.y);
	float center = east? 589.8:179.9;
	vec3 color = texture(scene,q/ART).rgb;
	// Reveal only the area vacated by the fringe using adjacent painted background.
	vec3 lo = texture(scene,(p+vec2(-20.,0.))/ART).rgb;
	vec3 hi = texture(scene,(p+vec2(19.,0.))/ART).rgb;
	vec3 under = mix(lo,hi,smoothstep(-7.,5.,p.x-center));
	if (east) {
		under = texture(scene,vec2(p.x,499.+.62*(496.-p.y))/ART).rgb;
	}
	vec3 clean = mix(bg,mix(color,under,strand),1.-smoothstep(.2,1.55,source));
	return mix(clean,color,1.-smoothstep(.05,1.48,shape));
}

vec3 lamp_light(vec2 p, vec2 c, float t, float w) {
	vec2 q = p-c;
	float breath = .50+.28*sin(2.21*t)+.16*sin(3.52*t+.7)+.06*sin(t*6.2);
	float light = .22+.69*breath+.5*w;
	return (ellipse(q,vec2(37.,35.),.0)*vec3(.32,.168,.036) + ellipse(q,vec2(71.,67.),.0)*vec3(.087,.031,.008))*light;
}

// Sample the same boards above the painted stray wisp, keeping the vertical
// grain continuous. At the altar, follow each horizontal moulding separately.
vec3 behind_incense(sampler2D scene, vec2 p, vec3 original) {
	float h = 558.-p.y;
	float x = 384.-.52*h-8.5*smoothstep(45.,64.,h)+14.*smoothstep(64.,83.,h);
	float span = mix(6.4,16.,smoothstep(16.,57.,h));
	float cover = (1.-smoothstep(span*.68,span+1.4,abs(x-p.x)))*smoothstep(455.,466.,p.y)*(1.-smoothstep(559.,561.,p.y));
	if (cover<.001) { return original; }
	vec2 wood_uv = vec2(p.x,413.+(p.y-456.)*.58);
	vec3 wood = textureLod(scene,wood_uv/ART,0.).rgb;
	wood *= mix(1.06,.47,smoothstep(363.,378.,p.x)*smoothstep(492.,531.,p.y));
	// Do not cross onto the painted red panel or the incense stems.
	if (p.y<531.) {
		cover *= 1.-smoothstep(376.,377.45,p.x);
		return mix(original,wood,cover);
	}
	vec3 lip = textureLod(scene,vec2(382.+(p.x-375.)*.65,p.y)/ART,0.).rgb;
	vec3 altar = mix(wood,lip,smoothstep(369.,371.,p.x));
	if (p.y>=536.) {
		float u = 367.+(p.x-x)*.64;
		u += 9.8*smoothstep(547.,555.,p.y);
		altar = textureLod(scene,vec2(u,p.y)/ART,0.).rgb;
		cover *= 1.-smoothstep(386.,388.5,p.x);
	}
	return mix(original,altar,cover);
}

float incense(vec2 p, vec2 tip, float seed, float t) {
	float h = tip.y-p.y;
	float z = clamp(h/136.,0.,1.);
	float st = t - h*.028;
	float air = gust(t-.009*h);
	float radius = 1.25 + .053*h + .00039*h*h;
	float x = p.x-tip.x + h*(.12+.33*smoothstep(4.,75.,h)-.16*air);
	x += (1.-exp(-max(h,0.)*.045)) * (sin(seed+st*2.84)*3.25+sin(st*1.56+.5)*h*.108+sin(.16*h-t*3.45+seed)*h*.035);
	vec2 uv = vec2(x*.059+seed,st*1.39);
	float n = field(uv) + .46*field(uv*2.31+.43) + .18*field(uv*4.97+.7);
	float d = x/max(.9,radius) + (n-.8)*(1.02+z);
	float density = .45+.55*field(uv*.72+seed*5.);
	float plume = exp(-d*d*1.7)*.17 + exp(-d*d*.22)*.078
		+ exp(-pow(abs(d+sin(t*1.9-.093*h+seed)*1.09),2.)*4.)*.080;
	float billow = .83+.30*sin(st*3.18+seed)+.15*sin(st*6.2+.42*seed);
	return plume*density*mix(1.08,billow,smoothstep(3.,44.,h))*smoothstep(-1.,7.,h)*(1.-smoothstep(32.,132.-seed*3.,h));
}

void fragment() {
	vec2 p = UV*ART;
	float t = seconds;
	vec2 d = vec2(0.);
	if (p.y<237.) {
		float leaf = max(ellipse(p-vec2(111.,81.),vec2(196.,126.),.45),
			max(ellipse(p-vec2(237.,9.),vec2(149.,95.),.54),ellipse(p-vec2(687.,22.),vec2(119.,106.),.36)));
		leaf *= smoothstep(0.,15.,min(p.x,p.y))*(1.-smoothstep(698.,715.,p.x));
		leaf *= smoothstep(24.,58.,length(p-vec2(166.,134.)));
		float moving = gust(t+.005*p.x)+.28*sin(p.y*.088+.029*p.x-2.7*t);
		d += leaf*vec2(2.25*moving,.87*moving+.45*sin(.048*p.x+1.4*t));
	}
	if (p.y>271. && p.y<520.) {
		d += ribbon(p,vec2(259.,340.),77.,15.,0.,3.6,t-.11)*smoothstep(248.,251.,p.x)*(1.-smoothstep(267.,270.,p.x));
		d += ribbon(p,vec2(375.,334.),61.,20.,-.5,4.6,t-.24);
		d += ribbon(p,vec2(506.,331.),80.,16.,0.,3.1,t-.36)*(1.-smoothstep(513.,516.,p.x));
	}
	if (p.y>817. && p.x>488.) {
		float flower = max(ellipse(p-vec2(641.,920.),vec2(91.,88.),.57),ellipse(p-vec2(689.,871.),vec2(54.,57.),.33));
		d += flower*vec2(3.2,-.92)*(gust(t-.6+p.x*.005)+.24*sin(2.61*t-.046*p.y))*(1.-smoothstep(696.,715.,p.x));
	}
	vec2 q = p-d;
	vec4 col = texture(TEXTURE,q/ART);
	if (p.x>137. && p.x<194. && p.y>122. && p.y<227.) {
		col.rgb = silk_tail(TEXTURE,p,col.rgb,vec2(167.8,122.),99.,-3.,12.5,8.3,t);
	} else if (p.x>501. && p.x<545. && p.y>79. && p.y<150.) {
		col.rgb = silk_tail(TEXTURE,p,col.rgb,vec2(523.4,79.),66.,-1.8,8.3,5.3,t-.27);
	} else if (p.x>632. && p.x<692. && p.y>348. && p.y<461.) {
		col.rgb = silk_tail(TEXTURE,p,col.rgb,vec2(668.,348.),108.,-6.,12.7,6.9,t-.46);
	}
	if (p.y>292. && p.y<508. && ((p.x>103. && p.x<253.) || (p.x>514. && p.x<664.))) {
		bool east = p.x>300.;
		vec2 pivot = east? vec2(590.,294.):vec2(179.,312.);
		if (p.y>=pivot.y) {
			vec2 uv = swing(p,pivot,t-(east? .47:.14));
			col.rgb = hang(TEXTURE,p,uv,east,col.rgb);
			col.rgb += lamp_light(uv,east? vec2(589.,384.):vec2(179.,393.),t+(east?.85:0.),warmth);
		}
	}
	if (p.y>358. && p.y<566. && p.x>286. && p.x<486.) {
		col.rgb = behind_incense(TEXTURE,p,col.rgb);
		float smoke = incense(p,vec2(385.7,522.),.12,t)+incense(p,vec2(399.6,520.),1.8,t)+incense(p,vec2(413.5,520.),3.45,t);
		col.rgb = mix(col.rgb,vec3(.86,.865,.895),smoke*(1.+.18*warmth));
	}
	// Light passing through the canopy only varies the value of the painted shadows.
	float stone = ellipse(p-vec2(358.,833.),vec2(371.,243.),.34);
	stone += ellipse(p-vec2(237.,490.),vec2(47.,147.),.31)+ellipse(p-vec2(543.,487.),vec2(40.,143.),.33);
	if (stone>.0) {
		vec2 uv = p*vec2(.029,.058);
		float pattern = field(uv+vec2(.30*gust(t+.002*p.x),.19*sin(t)))-field(uv);
		col.rgb *= 1.+pattern*stone*.19;
	}
	col.a *= 1.-smoothstep(.90,1.,UV.x);
	COLOR = col;
}
