shader_type canvas_item;
render_mode unshaded;

uniform float draw_width = 738.0;
varying float local_x;

void vertex() {
	// Use the displayed rectangle, independent of covered texture UV cropping.
	local_x = VERTEX.x / draw_width;
}

void fragment() {
	COLOR.a *= 1.0 - smoothstep(0.90, 1.0, local_x);
}
