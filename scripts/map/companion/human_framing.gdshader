shader_type canvas_item;
render_mode unshaded;

uniform float figure_scale = 1.0;

void fragment() {
	// Match the vertical scale across the figure. Ease back to the original
	// texture edges through the scenery so the entire panel stays filled.
	float x = UV.x - 0.5;
	float edge = smoothstep(0.25, 0.5, abs(x));
	COLOR = texture(TEXTURE, vec2(0.5 + mix(x / figure_scale, x, edge), UV.y));
}
