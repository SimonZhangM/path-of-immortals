shader_type canvas_item;
render_mode unshaded;

uniform float seconds;
varying float opacity;
void vertex() { opacity = COLOR.a; }

void fragment() {
	// The two registered exposures occupy adjacent half sheets. Never blend
	// their silhouettes: the animated lighting only changes the colour.
	vec4 soft = texture(TEXTURE,UV);
	vec4 gold = texture(TEXTURE,UV+vec2(.5,0.));
	float row = UV.y*880.;
	bool stone = row>652.;
	float delay = stone ? .19+.15*clamp((820.-row)/125.,0.,1.)
		: .34+.45*clamp((620.-row)/470.,0.,1.);
	float lit = smoothstep(delay,delay+(stone?1.55:1.74),seconds);
	COLOR = vec4(mix(soft.rgb,gold.rgb,lit),gold.a*opacity);
}
