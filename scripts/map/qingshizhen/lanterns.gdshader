shader_type canvas_item;
render_mode unshaded, blend_add;
// The flame changes inside the paper, with a dimmer, broader glow outside.
// All frequencies are whole cycles in the town's 24-second period.
instance uniform float elapsed;
varying vec3 glow;
varying vec2 wick;

void vertex() {
	float id = round(COLOR.r * 31.);
	float amber = COLOR.g;
	float a = elapsed * TAU / 24.;
	float phi = id * 2.39996;
	float slow = sin(a * (6. + mod(id, 4.)) + phi);
	float flutter = sin(a * (13. + mod(id, 5.)) + phi * 3.7 + .55 * slow);
	float breath = .51 + .31 * slow + .13 * flutter + .05 * sin(32. * a + phi * 4.1);
	wick = vec2(.065 * flutter, .08 - .095 * slow);
	glow = mix(vec3(1.,.59,.135), vec3(1.,.72,.28), amber) * (.034 + .25 * breath);
	COLOR = vec4(1.);
}
void fragment() {
	vec2 p = (UV - .5) * 6.8;
	vec2 q = p - wick;
	float d = dot(p,p);
	float core = exp(-dot(q,q) * 2.2);
	float shade = 1. - smoothstep(.48,1.16,d);
	float air = exp(-d * .43) * (1. - smoothstep(6.,11.,d));
	COLOR = vec4(glow * (.73 * core + .3 * shade + .29 * air), 1.);
}
