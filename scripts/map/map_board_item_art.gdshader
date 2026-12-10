shader_type canvas_item;
render_mode unshaded;

// Keep trilinear minification for small board icons. A mild negative bias
// retains fine painted details without the aliasing of disabling mipmaps.
uniform float detail_bias = -0.35;
varying vec4 item_tint;

void vertex() {
	item_tint = COLOR;
}

void fragment() {
	COLOR = texture(TEXTURE, UV, detail_bias) * item_tint;
}
