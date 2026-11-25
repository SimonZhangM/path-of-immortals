shader_type canvas_item;
render_mode unshaded;
uniform float opacity = 0.9;
uniform float fade_power = 2.2;
uniform bool from_right = false;
void fragment() {
	// Each side supplies its fade power; mirror at the right screen edge.
	// Full-height coverage deliberately has no top/bottom feather.
	float inward = from_right ? 1.0 - UV.x : UV.x;
	float fade = 1.0 - pow(clamp(inward, 0.0, 1.0), fade_power);
	COLOR = vec4(0.015, 0.03, 0.045, opacity * fade);
}
