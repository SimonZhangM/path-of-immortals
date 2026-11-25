shader_type canvas_item;
render_mode unshaded;

// Reuse the shop quality texture without its separate border. Fade into the name.
void fragment() {
	vec4 sampled = texture(TEXTURE, UV);
	float upper_corner_distance = min(length(UV), length(UV - vec2(1.0, 0.0)));
	float corner_alpha = smoothstep(0.02, 0.18, upper_corner_distance);
	COLOR *= vec4(sampled.rgb, sampled.a * corner_alpha * (1.0 - smoothstep(0.55, 1.0, UV.y)));
}
