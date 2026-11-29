shader_type canvas_item;
render_mode unshaded;

// Source-image coordinates, also valid when this texture is drawn through an atlas.
uniform vec4 row_rects[5];
uniform int visible_rows = 0;
uniform int selected_row = -1;

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec4 result = texture(TEXTURE, UV);
	for (int i = 0; i < 5; i++) {
		vec4 r = row_rects[i];
		vec2 lo = r.xy - vec2(4.0);
		vec2 hi = r.xy + r.zw + vec2(4.0);
		if (p.x >= lo.x && p.x <= hi.x && p.y >= lo.y && p.y <= hi.y) {
			if (i >= visible_rows) {
				// Hide unused baked frames at display time; never alter the user's WebP.
				vec4 upper = texture(TEXTURE, vec2(p.x, lo.y - 2.0) * TEXTURE_PIXEL_SIZE);
				vec4 lower = texture(TEXTURE, vec2(p.x, hi.y + 2.0) * TEXTURE_PIXEL_SIZE);
				vec4 clean = mix(upper, lower, smoothstep(lo.y, hi.y, p.y));
				float edge = min(min(p.x - lo.x, hi.x - p.x), min(p.y - lo.y, hi.y - p.y));
				result = mix(result, clean, smoothstep(0.0, 2.0, edge));
			} else if (i == selected_row) {
				// Highlight the existing gold contour, not a second rectangular border.
				float gold = smoothstep(0.04, 0.18, result.r - result.b);
				result.rgb = mix(result.rgb, min(vec3(1.0), result.rgb * 1.65 + vec3(0.10, 0.06, 0.0)), gold);
			}
		}
	}
	COLOR = result;
}
