shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float seconds;
varying float sunlight;

float gust(float t, float lag) {
	return .71*sin(2.*t-lag)+.22*sin(3.*t-1.49*lag+.48)+.13*sin(5.*t-2.22*lag-1.24);
}

float tip(float t, float x, float start, float span, float delay) {
	float u=clamp((x-start)/span,0.,1.);
	float lift=gust(t,delay+2.58*u)+.105*sin(6.*t-7.83*u-2.1*delay);
	return smoothstep(0.,.39,u)*(.47*u+.53*u*u)*lift;
}

void vertex() {
	float id=floor(COLOR.r*8.+.5);
	float t=TAU*fract(seconds/12.)-2.37;
	vec2 p=VERTEX;
	float bend=0.;
	float slope=0.;
	sunlight=1.;
	if(id==1.) {
		p-=vec2(2240.,750.);
		float top=6.4*tip(t,p.x,19.,79.,.26);
		float mid=8.3*tip(t,p.x,34.,108.,.61);
		float low=6.6*tip(t,p.x,35.,88.,1.01);
		float part=smoothstep(46.,68.,p.y+4.*sin(.05*p.x));
		float tail=smoothstep(73.,93.,p.y);
		bend=mix(mix(top,mid,part),low,tail);
		slope=mix(mix(.16,-.07,part),.19,tail);
	} else if(id==4.) {
		// The two gold threads disappear into painted leaves. Taper just
		// before the ambiguous strokes, leaving the branch and light still.
		bend=4.1*tip(t,p.x,2314.,52.,.56)*(1.-smoothstep(2350.,2374.,p.x));
		slope=-.19;
	} else if(id==5.) {
		bend=3.65*tip(t,p.x,2318.,36.,1.10)*(1.-smoothstep(2342.,2361.,p.x));
		slope=.37;
	} else if(id==6.) {
		bend=6.1*tip(t,p.x,2306.,83.,.47);
		slope=.29;
	} else if(id==7.) {
		p-=vec2(2240.,1020.);
		float u=clamp((p.x-65.)/191.,0.,1.);
		float fold=clamp((p.y-17.-.128*p.x)/82.,0.,1.);
		float lag=1.42+2.66*u+fold*.73;
		float wave=gust(t,lag);
		float softness=smoothstep(.0,.23,u)*(.60*u+.40*u*u);
		bend=softness*((9.2-2.5*fold)*wave+.87*sin(6.*t-7.9*u-3.1*fold+.35));
		slope=.27+.24*fold;
		sunlight+=.017*softness*sin(2.*t-lag+.93);
	}
	// id 0 is the exposed scenery and has identically zero displacement.
	VERTEX+=vec2(slope*bend-.012*bend*bend,-bend);
	COLOR=vec4(1.);
}

void fragment() {
	// Match the original photo's mip at each resolution, independent of how
	// the moving triangles stretch. The menu uses keep-aspect covered.
	float lod=log2(min(2787.*SCREEN_PIXEL_SIZE.x,1568.*SCREEN_PIXEL_SIZE.y));
	vec4 texel=textureLod(TEXTURE,UV,clamp(lod,0.,2.));
	COLOR=vec4(texel.rgb*sunlight,texel.a);
}
