shader_type canvas_item;
render_mode unshaded;

uniform float phase;
instance uniform vec4 net; // centre and slack radii, in pixels
instance uniform vec4 pull; // tension axis in pixels, phase offset, crosswise sag
varying flat vec4 strain;
varying flat float sheen;

void vertex() {
	float a = phase * TAU;
	float pressure = .7 + .3*sin(3.*a-.0048*(net.x+.26*net.y));
	float tension = sin(5.*a + pull.z + .25*sin(2.*a + pull.z)) * pressure;
	float release = sin(7.*a + 1.43*pull.z - .85);
	strain = vec4(pull.xy * tension, release*pull.w, .17*sin(3.*a + pull.z));
	sheen = .065*tension + .023*release;
}

// Keep warm timber and dark gaps in the stationary background. With the
// threshold set below the palest strands, both sides of a moving thread
// sample once from the deformed image, even as it passes a dark beam.
float silk(vec3 color) {
	return smoothstep(.095,.26,color.b)*(1.-smoothstep(.055,.15,color.r-color.b));
}

void fragment() {
	vec2 rel = (UV / TEXTURE_PIXEL_SIZE - net.xy) / net.zw;
	float slack = max(0.,1.-dot(rel,rel));
	slack *= slack*(3.-2.*slack);
	// The pull runs along the nearest post or ledge. A smaller wave travels
	// across the net, with zero deflection and zero slope at each fastening.
	vec2 offset = strain.xy*(1.+strain.w*rel.x) + vec2(-rel.y,.58+rel.x)*strain.z;
	vec2 lookup = UV - slack * offset * TEXTURE_PIXEL_SIZE;
	vec3 thread = texture(TEXTURE,lookup).rgb;
	vec3 old = texture(TEXTURE,UV).rgb;
	float silver = silk(thread)*smoothstep(.19,.56,thread.b);
	float weight = max(silk(old),silk(thread));
	COLOR = vec4(thread * (1.+silver*slack*sheen),weight*smoothstep(0.,.06,slack));
}
