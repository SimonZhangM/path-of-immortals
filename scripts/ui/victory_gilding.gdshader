shader_type canvas_item;
render_mode unshaded;

// UV is relative to the untrimmed atlas. Neither the painting nor its strokes move.
uniform float age = 0.0;
uniform vec2 title_bounds = vec2(.52, .47);

void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	vec2 d = abs(p);
	vec4 art = COLOR;
	// Part the light like water on either side of the central seal.
	float reach = smoothstep(.015, .59, age) * 1.36;
	float wave = d.x + .076 * d.y * d.y + .018 * sin(p.y * 7.2 - 3.1 * d.x);
	float opened = 1.0 - smoothstep(reach - .24, reach + .06, wave);
	float rim = exp(-pow(abs((wave - reach + .095) / .102),2.0));
	// Short reflection on the embossed strokes only. Leave dark fields dark.
	float gilded = smoothstep(.57, .94, art.r) * smoothstep(.32,.69,art.g)
		* smoothstep(.058,.235,art.r-art.b);
	float face = (1.0 - smoothstep(title_bounds.x-.055, title_bounds.x+.016, d.x))
		* (1.0 - smoothstep(title_bounds.y-.085, title_bounds.y+.055, d.y));
	float front = (age-.48) * 1.14;
	float spec = abs(d.x - p.y * .13 - front);
	float sheen = (.54*exp(-spec*spec*520.) + .19*exp(-spec*spec*66.)) * face * gilded;
	vec3 gleam = vec3(1.0,.78,.40)*rim*.68 + vec3(1.0,.98,.86)*sheen;
	COLOR = vec4(art.rgb + (1.0 - art.rgb)*gleam,art.a*opened);
}
