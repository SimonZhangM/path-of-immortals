shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
uniform float seconds = 0.0;
uniform bool effects_enabled = true;
uniform float art_scale = 1.0;
uniform vec2 pivot = vec2(0.5, 1.0);

float band(float x, float a, float b, float fade) {
	return smoothstep(a,a+fade,x)*(1.-smoothstep(b-fade,b,x));
}

float pond(vec2 p) {
	// Three openings in the balustrade and a strip below the bridge.
	float x = p.x;
	float y = p.y;
	float behind = band(x,1092.,1144.,6.)*band(y,696.,775.,5.);
	float bridge = band(x,1359.,1457.,9.)*band(y,534.,563.,5.);
	float upper = band(x,1420.,1800.,29.) * band(y,568.+.13*(x-1450.),632.+.057*(x-1500.),10.);
	float top = 774.-89.*smoothstep(1300.,1400.,x)+49.*smoothstep(1550.,1800.,x);
	float bottom = 819.+28.*smoothstep(1260.,1370.,x)+83.*smoothstep(1380.,1490.,x)
			+94.*smoothstep(1570.,1635.,x);
	float water = band(y,top,bottom,13.)*smoothstep(1242.,1270.,x);
	// Protect the foreground stones as well as the reed tips.
	water *= smoothstep(.98,1.2,length((p-vec2(1824.,878.))/vec2(112.,36.)));
	water *= smoothstep(.97,1.2,length((p-vec2(1937.,832.))/vec2(118.,47.)));
	return max(water,max(.53*behind,max(.41*bridge,.68*upper)));
}

void fragment() {
	// Inverse of the particle transform. Reflect only the margins behind the UI.
	vec2 uv = pivot + (UV-pivot)/art_scale;
	uv = 2.*clamp(uv, vec2(0.), vec2(1.))-uv;
	vec2 p = uv*vec2(1920.,1080.);
	vec3 ink = texture(TEXTURE,uv).rgb;
	float cycle = seconds/14.;
	float phase = TAU*cycle;
	if (effects_enabled && p.x>1091. && p.y>528.) {
		float m = pond(p) * smoothstep(-.03,.057,ink.g-ink.r+.07*(ink.b-.22));
		if (m>.001) {
			float depth = smoothstep(540.,1000.,p.y);
			vec2 along = vec2((p.x-.19*p.y)/(.39+depth*.49),p.y+.073*(p.x-1420.));
			RiverSurface w = river_surface(normalize(vec2(.98,-.19)),along.x,along.y,.47,.014,cycle);
			vec2 drift = w.offset*vec2(.62,.73)*m;
			vec3 glint = textureLod(TEXTURE,uv+drift/vec2(1920.,1080.),0.).rgb;
			ink = mix(ink,mix(glint,light_river(glint,w),.58),m);
		}
		if (p.x>1500. && p.x<1730. && p.y>630. && p.y<724.) {
			float h = (p.y-636.-.053*(p.x-1520.))/(47.+22.*smoothstep(1650.,1710.,p.x));
			float wet = band(h,0.,1.09,.18)*band(p.x,1520.,1721.,15.)*smoothstep(.44,.87,ink.b);
			vec2 down = vec2(-61.*h*(1.4-.4*h),p.x+4.*h);
			float foam = .6*current(down,734.,2.,56.,70.,cycle)+.4*current(down,948.,3.4,41.,158.,cycle);
			ink = mix(ink,mix(ink*.81,vec3(.96,.99,1.),smoothstep(.25,.89,foam)),wet*.55);
		}
	}
	// Only the exposed path receives the moving pattern of light through bamboo.
	if (effects_enabled && p.y>790.) {
		float l = band(p.x,275.,522.,37.)*smoothstep(803.,860.,p.y);
		float r = band(p.x,855.,1430.,45.)*smoothstep(957.,989.,p.y-.169*(p.x-865.));
		float exposed = max(l,r)*smoothstep(.27,.77,ink.r);
		vec2 q = vec2(p.x+.56*p.y,p.y*2.35);
		q += vec2(18.*sin(phase+.014*q.y)+6.*cos(2.*phase),11.*cos(phase+q.x*.012));
		float shade = textureLod(randoms,q/(256.*21.),0.).r*.66+textureLod(randoms,q/(256.*9.),0.).r*.34;
		ink *= 1.+(.068-.208*smoothstep(.41,.78,shade))*exposed;
	}
	COLOR.rgb = ink;
}
