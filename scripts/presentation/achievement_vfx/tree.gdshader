shader_type canvas_item;
render_mode unshaded;

// Source pixels of the illustration. The last tenth keeps the panel's original fade.
uniform float draw_width;
uniform float seconds;
uniform sampler2D strips : filter_linear, repeat_disable;
uniform sampler2D randoms : filter_linear, repeat_enable;
uniform ivec2 ribbons;
uniform vec2 wish_start = vec2(-10.0);
varying float local_x;

void vertex() {
	local_x = VERTEX.x / draw_width;
}
float shade(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return textureLod(randoms, (cell + f + .5) / 256., 0.).r;
}
float pulse(float x) {
	return exp(-x*x);
}
float patch(vec2 p, vec2 center, vec2 size) {
	return 1.-smoothstep(.56,1.,length((p-center)/size));
}
float crimson(vec3 c) {
	return smoothstep(.048,.19,c.r-c.g-.63*max(c.g-c.b,0.)) * smoothstep(.17,.49,c.r);
}
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float t = seconds;
	vec4 source = COLOR;
	float lod = log2(max(1.,length(vec2(dFdx(p.x),dFdy(p.x)))));
	vec4 guide = textureLod(strips,UV,0.);
	float gust = .60*sin(1.04*t-p.x*.006+p.y*.002)+.31*sin(1.72*t-p.x*.013-p.y*.003)+.22*sin(.57*t+2.);
	float crown = 1.-smoothstep(384.,478.,p.y);
	crown = max(crown,patch(p,vec2(28.,546.),vec2(147.,203.)));
	crown = max(crown,patch(p,vec2(646.,498.),vec2(208.,213.)));
	// Keep the silhouette of the trunk and the village still, including the spaces between branches.
	vec3 low = textureLod(TEXTURE, UV, 2.25).rgb;
	float green = smoothstep(.035,.165,low.g-.78*low.r-.10*low.b);
	float leaves = crown * green * (1.-guide.r);
	float ripple = .63*sin(1.48*t-.042*p.x+.029*p.y)+.36*sin(.076*p.y+.044*p.x+2.03*t);
	vec2 leaf_wind = vec2(2.7*gust+1.19*ripple, .97*ripple-.80*gust+.53*sin(.029*p.x+1.42*t));
	vec2 uv_wind = UV-leaf_wind*leaves*TEXTURE_PIXEL_SIZE;
	vec4 ink = texture(TEXTURE,uv_wind);
	// Local warp from the tied end to the free end. Each pair shares the slow
	// pressure wave, while the two tips lag and turn by different amounts.
	if (guide.r > .002) {
		float index = round(texelFetch(strips,ivec2(p),0).a*255.);
		float u = guide.g;
		float side = 2.*guide.b-1.;
		float phase = 1.17*t+index*2.41-1.55*u;
		float wind = .68*sin(1.09*t-.0057*p.x+.0014*p.y-.98*u)
			+ .30*sin(1.83*t-.0081*p.x-2.35*u+.49*index)
			+ .28*sin(phase)+.14*sin(2.1*phase+side*.83);
		float curl = sin(phase+u*3.8+side*1.37);
		float bend = min(1.,guide.r*2.)*u*(1.32-.32*u);
		vec2 motion = bend * vec2(8.75*wind+1.35*side*curl,1.13*curl-1.48*wind*wind);
		vec2 moving_uv = UV-motion*TEXTURE_PIXEL_SIZE;
		vec3 silk = textureLod(TEXTURE, moving_uv, lod).rgb;
		float red = crimson(silk);
		// Union the two fine silhouettes so even the pale stitches leave no
		// duplicate marks while bark outside the old and new hems stays still.
		float moved = textureLod(strips,moving_uv,0.).r;
		float cloth = clamp(2.*max(moved,guide.r)-1.,0.,1.);
		float sheen = .075*sin(3.8*u-1.88*t+index+side*2.)+.032*curl;
		silk *= 1.+sheen*red*bend;
		ink.rgb = mix(ink.rgb,silk,cloth);
		// A second quick claim can light the other ribbon independently.
		float start = int(index) == ribbons.x ? wish_start.x : (int(index) == ribbons.y ? wish_start.y : -10.);
		float age = t-start;
		if (age >= 0. && age < 1.32) {
			float ray = pulse((u-(age-.035)*2.02)/.254);
			float warmth = pulse((age-.56)/.39);
			float gate = smoothstep(0.,.12,age)*cloth*smoothstep(0.,.115,u);
			float weave = .67+.33*smoothstep(.39,.89,silk.r);
			ink.rgb += gate*red*weave*(vec3(.48,.20,.043)*warmth+vec3(.72,.63,.24)*ray);
		}
	}
	// Filtered canopy light changes luminance only. No offset on roots, seat, well or railings.
	vec2 drift = vec2(12.*sin(.67*t)+5.*sin(1.2*t),7.*sin(.96*t+1.));
	vec2 q = p+drift+vec2(11.*sin(.018*p.y+.95*t),6.*sin(.021*p.x-.69*t));
	float flecks = .56*shade(q/38.)+.30*shade((p-drift.yx*.6)/19.)+.14*shade(q/10.);
	float dapple = smoothstep(.29,.69,flecks)-.49;
	float bark = patch(p,vec2(309.,593.),vec2(215.,332.));
	float receiving = max(.81*leaves,bark)*(1.-.74*guide.r);
	float light = dapple*receiving;
	ink.rgb *= 1.+vec3(.221,.207,.174)*light;
	ink.rgb += vec3(.072,.052,.017)*max(0.,light);
	COLOR = vec4(ink.rgb,source.a*(1.-smoothstep(.90,1.,local_x)));
}
