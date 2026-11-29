shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec4 source = texture(TEXTURE, UV);
	// The four authored cards become independent scrolling rows. Remove only
	// their baked copies at runtime; preserve the user's original image bytes.
	if (p.x >= 631.0 && p.x <= 1108.0 && p.y >= 364.0 && p.y <= 807.0) {
		vec4 left = texture(TEXTURE, vec2(628.0, p.y) * TEXTURE_PIXEL_SIZE);
		vec4 right = texture(TEXTURE, vec2(1113.0, p.y) * TEXTURE_PIXEL_SIZE);
		source = mix(left, right, smoothstep(631.0, 1108.0, p.x));
	}
	COLOR = source;
}
