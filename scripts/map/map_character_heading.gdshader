shader_type canvas_item;
render_mode unshaded;
uniform float gradient_top = 10.0;
uniform float gradient_bottom = 60.0;
uniform vec4 light_gold : source_color = vec4(1.0, 0.957, 0.80, 1.0);
uniform vec4 deep_gold : source_color = vec4(0.81, 0.71, 0.47, 1.0);
varying float label_y;
void vertex() {
	label_y = VERTEX.y;
}
void fragment() {
	float t = smoothstep(gradient_top, gradient_bottom, label_y);
	// Fragment COLOR already contains the font coverage; do not sample it twice.
	COLOR.rgb *= mix(light_gold.rgb, deep_gold.rgb, t);
}
