shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	// Radius 2 px Gaussian approximation [1, 4, 6, 4, 1]. Linear filtering
	// combines the two outer taps on each side into a single sample.
	vec2 d = SCREEN_PIXEL_SIZE * 1.2;
	vec2 dx = vec2(d.x, 0.0);
	vec2 dy = vec2(0.0, d.y);
	vec3 center = texture(scene, SCREEN_UV).rgb;
	vec3 sides = texture(scene, SCREEN_UV + dx).rgb + texture(scene, SCREEN_UV - dx).rgb
		+ texture(scene, SCREEN_UV + dy).rgb + texture(scene, SCREEN_UV - dy).rgb;
	vec3 corners = texture(scene, SCREEN_UV + d).rgb + texture(scene, SCREEN_UV - d).rgb
		+ texture(scene, SCREEN_UV + dx - dy).rgb + texture(scene, SCREEN_UV - dx + dy).rgb;
	vec3 blurred = (36.0 * center + 30.0 * sides + 25.0 * corners) / 256.0;
	COLOR = vec4(mix(blurred, COLOR.rgb, 0.5), COLOR.a);
}
