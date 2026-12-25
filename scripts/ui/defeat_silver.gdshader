shader_type canvas_item;
render_mode unshaded;
uniform float age = 0.0;

void fragment() {
	vec4 art = COLOR;
	vec2 p = UV;
	// A low, cool reflection crosses only the actual silver strokes.
	float silver = smoothstep(.41, .86, art.r) * smoothstep(.51, .91, art.b);
	float type_mask = (1.0 - smoothstep(.228, .265, abs(p.x - .5)))
		* (1.0 - smoothstep(.235, .32, abs(p.y - .48)));
	float curtain = p.y - .065 * sin(6.4*p.x - .7) + .17 * (p.x - .5);
	float fall = 1.13 * (1.0 - pow(1.0 - clamp((age-.26)/.94, 0.0, 1.0), 1.5)) - .10;
	float v = abs(curtain - fall);
	float streak = exp(-v*v*330.0) + .21 * exp(-v*v*51.0);
	vec3 reflection = vec3(.57, .78, 1.0) * streak * silver * type_mask;
	// Temper the metal as the light dies. Preserve the darkest calligraphic edges.
	art.rgb *= mix(vec3(.78, .84, .93), vec3(.98, .99, 1.), smoothstep(-.25, .12, fall-curtain));
	art.rgb += reflection * .48;
	art.rgb += vec3(.08,.10,.13) * silver * (1.0 - smoothstep(.24,.51,age));
	COLOR = art;
}
