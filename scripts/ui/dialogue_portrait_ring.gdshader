shader_type canvas_item;

// Ordinary dialogue frame. Keep the painted highlights, but let concentric
// circles define both silhouettes in the 627 x 750 portrait-frame canvas.
const float OUTER_RADIUS = 283.0;
const float INNER_RADIUS = 260.5;
const vec2 PAINT_CENTER = vec2(318.5, 373.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) / TEXTURE_PIXEL_SIZE;
	float r = length(p);
	float pixel = max(length(vec2(dFdx(r), dFdy(r))), 0.001);
	float edge = min(r - INNER_RADIUS, OUTER_RADIUS - r);
	float coverage = clamp(0.5 + edge / pixel, 0.0, 1.0);

	// Sample the gold band about its painted center, not the canvas center.
	float t = clamp((r - INNER_RADIUS) / (OUTER_RADIUS - INNER_RADIUS), 0.0, 1.0);
	vec2 sample_pos = PAINT_CENTER + p / max(r, 1.0) * mix(255.5, 281.5, t);
	vec3 gold = texture(TEXTURE, sample_pos * TEXTURE_PIXEL_SIZE).rgb;
	COLOR = tint * vec4(gold, coverage);
}
