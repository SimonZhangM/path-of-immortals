shader_type canvas_item;
render_mode unshaded;
uniform float age;
void fragment(){
	vec2 d=UV/TEXTURE_PIXEL_SIZE-vec2(396.7,212.);
	vec3 base=COLOR.rgb;
	// Trace the cool facet itself, including the narrow tip. Do not sway the root.
	float wet=smoothstep(.075,.32,base.g-base.r)*smoothstep(.10,.37,base.b)
	 *smoothstep(-24.,-18.,d.y)*(1.-smoothstep(19.,23.,d.y));
	float breath=.5+.5*cos(age*2.14+.2);
	float s=fract((age+.18)/3.6);
	float band=d.y+.68*d.x-mix(-44.,57.,s);
	float sweep=exp(-.042*band*band)+.24*exp(-.25*(band+6.)*(band+6.));
	float vein=abs(d.x+1.45*sin(d.y*.28+age*.51)+.025*d.y);
	float fire=exp(-.17*vein*vein)*(.5+.5*sin(age*2.55+d.y*.26));
	vec3 jade=base*vec3(.78,.84,.91)+vec3(.01,.114,.069)*breath;
	jade+=vec3(.39,.46,.32)*sweep + vec3(.06,.21,.07)*fire;
	jade+=vec3(.23,.28,.09)*exp(-.03*(d.y-11.)*(d.y-11.))*(1.-breath);
	COLOR=vec4(jade,wet);
}
