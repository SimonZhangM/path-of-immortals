shader_type canvas_item;
render_mode unshaded;

uniform sampler2D restored_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 origin_px;
uniform float radius_px;
uniform float feather_px;

void fragment() {
	// Both the ground and the occluding roof use the original map's UVs.
	float d = length(UV / TEXTURE_PIXEL_SIZE - origin_px);
	float half_width = 0.5 * feather_px;
	float blend = 1.0 - smoothstep(radius_px - half_width, radius_px + half_width, d);
	COLOR = mix(texture(TEXTURE, UV), texture(restored_map, UV), blend);
}
