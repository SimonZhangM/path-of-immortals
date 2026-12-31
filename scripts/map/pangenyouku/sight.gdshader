shader_type canvas_item;
render_mode unshaded;
uniform sampler2D vapor : filter_linear_mipmap, repeat_disable;
varying vec2 map_px;
uniform float feather;
uniform float sight_px; // horizontal half-cover radius, in unscaled map pixels
uniform vec2 actor;
uniform vec2 wake;
uniform vec3 glimpse = vec3(0.0); // xy: story focus in map pixels, z: opening
uniform float age;
uniform vec3 forks[4]; // xy is a connected point, z is the current opening.
uniform vec2 facets[5];
uniform int facet_count = 5;

vec2 fold(vec2 p) {
	return abs(mod(p, 2.0) - 1.0);
}
vec2 field(vec2 p) {
	return textureLod(vapor,fold(p),0.0).rg - vec2(0.56,0.55);
}
float radius(vec2 d) {
	return length(d * vec2(1.0,1.17));
}
float unite(float a, float b, float width) {
	float h = max(width - abs(a-b), 0.0);
	return min(a,b) - 0.25*h*h/width;
}
void vertex() {
	map_px = VERTEX;
}

vec4 fog(vec2 p) {
	float strength = min(sight_px / 367.5, 1.);
	float dist = radius(p-actor);
	// Even with the strongest crystal and negative noise offsets (under 356 px),
	// the branch clamp below guarantees full black beyond this bound.
	if (dist*.82 > sight_px + feather + 356.*strength && glimpse.z <= 0.) {
		return vec4(0.,0.,0.,1.);
	}
	vec2 flow = vec2(7.2,-3.8)*age;
	// Keep the banks of mist in the rock's reference frame when the actor moves.
	vec2 lo = field((p+flow) / vec2(1540.,1160.) + vec2(.1,.42));
	vec2 curl = field((p.yx - flow + 100.*lo) / vec2(680.,970.));
	vec2 fine = field((p + curl*52. + flow*.54) / vec2(442.,320.));
	float density = lo.r*.92 + lo.g*.50 + curl.r*.64 + curl.g*.42 + fine.r*.30;
	float tissue = smoothstep(-.32,.39,density);
	float d = unite(dist, radius(p-wake)+19., 44.*strength);
	// Extend the soft fringe only along long adjacent branches, never toward a hidden room.
	for(int i=0; i<4; i++) {
		if (forks[i].z <= 0.) continue;
		vec2 dir = forks[i].xy - actor;
		float k = clamp(dot(p-actor,dir) / max(dot(dir,dir),1.0), 0., 1.);
		float penumbra = radius(p-actor-k*dir) + 284.*k;
		// At k=0 both fields share an origin. A smooth union there would
		// brighten the entire rear half-plane and expose its straight edge.
		float forward_light = forks[i].z * smoothstep(0., .35, k);
		d = mix(d,unite(d,penumbra,65.*strength),forward_light * smoothstep(105.,365.,sight_px));
	}
	d = max(d,dist*.82);
	float local = 0.;
	for(int i=0; i<facet_count; i++) {
		float near = 1.-smoothstep(sight_px*.70,sight_px+feather,radius(facets[i]-actor));
		local = max(local,near*(1.-smoothstep(25.,180.,length(facets[i]-p))));
	}
	float depth = d + strength*(smoothstep(.35*sight_px,1.14*sight_px,d)*(density*155.+fine.y*26.) - local*95.);
	float offset = (depth-sight_px)/feather;
	if (glimpse.z > 0.) {
		// A separate soft opening in the same mist, never a corridor to the actor.
		float edge = radius(p - glimpse.xy) + density * 48. + fine.y * 14.;
		offset = min(offset, (edge - mix(-160., 226., glimpse.z)) / 112.);
	}
	float cover = smoothstep(-1.,1.,offset);
	float veil = smoothstep(-.77,.91,offset) * (1.-smoothstep(.25,1.68,offset));
	vec3 abyss = mix(vec3(.008,.015,.027),vec3(.030,.049,.069),tissue);
	vec3 wisps = vec3(.056,.089,.109) * veil * (.23 + tissue*.91);
	// A normal alpha overlay blends with the existing map without a screen copy.
	float glow = 1.-smoothstep(.08,1.0,offset);
	return vec4((abyss + wisps)*glow,cover);
}

void fragment() {
	vec4 mist = fog(map_px);
	COLOR = vec4(mist.rgb, mist.a*COLOR.a);
}
