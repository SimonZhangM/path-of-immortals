shader_type canvas_item;

// Restore the blue strip behind the five emblems baked into UI-start-saveload.webp.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	if (p.x > 1106.0 && p.x < 1162.0 && p.y > 502.0 && p.y < 775.0) {
		vec4 left = texture(TEXTURE, vec2(1106.0 * TEXTURE_PIXEL_SIZE.x, UV.y));
		vec4 right = texture(TEXTURE, vec2(1162.0 * TEXTURE_PIXEL_SIZE.x, UV.y));
		float fade = smoothstep(502.0, 507.0, p.y) * (1.0 - smoothstep(769.0, 775.0, p.y));
		COLOR = mix(COLOR, tint * mix(left, right, (p.x - 1106.0) / 56.0), fade);
	}
}
