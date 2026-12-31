shader_type canvas_item;
render_mode unshaded;
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float cover(float distance_px, float aa) {
	return 1.0 - smoothstep(-aa, aa, distance_px);
}

void fragment() {
	// Match the 240 px button circle on each 314 px foreground canvas.
	vec2 p = (UV - 0.5) * 314.0;
	float r = length(p);
	float aa = max(0.6, fwidth(r) * 0.55);
	vec2 n = p / max(1.0, r);
	float v = dot(n, vec2(-0.52, -0.854));
	float light = pow(max(v, 0.0), 6.0) + 0.78 * pow(max(-v, 0.0), 8.0);
	vec3 bronze = mix(vec3(0.58, 0.35, 0.13), vec3(0.99, 0.79, 0.45), 0.48 + 0.32 * v);
	vec3 gold = mix(bronze, vec3(1.0, 0.955, 0.73), light);
	vec3 dark = vec3(0.047, 0.084, 0.094);

	vec3 stone = mix(vec3(0.018, 0.105, 0.132), vec3(0.027, 0.289, 0.306), smoothstep(-110.0, 105.0, p.y));
	stone *= 1.0 - 0.53 * smoothstep(78.0, 106.0, r);
	stone += vec3(0.048, 0.099, 0.102) * pow(max(0.0, 1.0 - length(p - vec2(-32.0, -60.0)) / 102.0), 2.0);

	// A single beveled gold rim with a dark outline.
	vec3 col = mix(dark, gold, cover(r - 118.2, aa));
	col = mix(col, bronze * 0.64, cover(r - 112.2, aa));
	col = mix(col, dark, cover(r - 109.0, aa));
	col = mix(col, stone, cover(r - 106.5, aa));

	// Mirror the jade settings and keep the light coming from the upper left.
	vec2 q = vec2(p.x, abs(p.y) - 114.0);
	float d = abs(q.x) * 1.32 + abs(q.y);
	float a = max(0.7, aa * 1.2);
	float facet = q.x + q.y * sign(p.y);
	vec3 setting = mix(vec3(0.75, 0.46, 0.16), vec3(1.0, 0.9, 0.59), 1.0 - smoothstep(-6.0, 6.0, facet));
	vec3 jade = mix(vec3(0.14, 0.67, 0.54), vec3(0.78, 1.0, 0.83), 1.0 - smoothstep(-7.0, 4.0, facet));
	const float bezel_extent = 22.2;
	float diamond = cover(d - bezel_extent, a);
	col = mix(col, dark, diamond);
	col = mix(col, setting, cover(d - 18.5, a));
	col = mix(col, vec3(0.036, 0.223, 0.204), cover(d - 12.0, a));
	col = mix(col, jade, cover(d - 9.5, a));

	float body = max(cover(r - 122.0, aa), diamond);
	float shadow = 0.56 * (1.0 - smoothstep(118.0, 140.0, length(p - vec2(0.0, 6.0))));
	float alpha = body + (1.0 - body) * shadow;
	col = mix(vec3(0.025, 0.038, 0.045), col, body / max(0.001, alpha));
	if (hover_amount > 0.0) {
		// Leave the jade, bezel and their antialiased edges untouched.
		float hover = hover_amount * smoothstep(bezel_extent + a, bezel_extent + 2.0 * a, d);
		col *= mix(vec3(1.0), vec3(1.12, 1.1, 1.04), hover);
		float rim = 0.9 * cover(abs(r - 120.0) - 2.4, aa);
		float halo = 0.42 * smoothstep(116.0, 122.0, r) * (1.0 - smoothstep(122.0, 144.0, r));
		float glow = hover * mix(halo, 1.0, rim);
		alpha += (1.0 - alpha) * glow;
		col = mix(col, vec3(0.965, 0.835, 0.498), glow / max(0.001, alpha));
	}
	COLOR = vec4(col, alpha) * tint;
}
