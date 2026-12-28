shader_type canvas_item;
render_mode unshaded;

uniform bool encounter;

void fragment() {
	// Atlas UVs are in the source painting, before map zoom or UI scaling.
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	if (encounter) {
		vec2 d = p - vec2(569., 233.5);
		float edge = length(d / vec2(17., 30.));
		COLOR = vec4(texture(TEXTURE, UV - vec2(47., 0.) * TEXTURE_PIXEL_SIZE).rgb,
			1. - smoothstep(1.02, 1.30, edge));
	} else {
		// Carry the neighbouring rock faces down to the moss line. Narrow
		// the blend below the jade to remove its thin streak of blue light.
		float x = p.x - 396.5;
		float moss = smoothstep(231., 244., p.y);
		float width = mix(15., 4., moss);
		float alpha = (1. - smoothstep(width, width + 7., abs(x)))
			* smoothstep(170., 176., p.y) * (1. - smoothstep(259., 266., p.y));
		float spread = mix(.49, .85, moss);
		float offset = mix(26., 14., moss);
		vec2 wall = vec2(396.5 + spread*x, p.y);
		vec3 left = texture(TEXTURE, (wall - vec2(offset, 0.)) * TEXTURE_PIXEL_SIZE).rgb;
		vec3 right = texture(TEXTURE, (wall + vec2(offset, 0.)) * TEXTURE_PIXEL_SIZE).rgb;
		COLOR = vec4(mix(left, right, smoothstep(-9., 7., x)), alpha);
	}
}
