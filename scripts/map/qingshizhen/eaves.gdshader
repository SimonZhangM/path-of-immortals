shader_type canvas_item;
render_mode unshaded;
uniform sampler2D detail : filter_linear, repeat_disable;
varying vec2 source;
void vertex() {
	source = VERTEX;
}
void fragment() {
	COLOR = vec4(texture(TEXTURE,source*TEXTURE_PIXEL_SIZE).rgb, texture(detail,UV).r);
}
