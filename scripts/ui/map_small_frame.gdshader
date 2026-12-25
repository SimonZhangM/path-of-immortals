shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://scripts/ui/small_key_frame.gdshaderinc"

void fragment() {
	// The inner panel on UI-jiaohu-size-small is centered at (371,273).
	vec2 p = UV * vec2(742.0, 539.0) - vec2(371.0, 273.0);
	vec2 half_size = vec2(300.0, 195.0);
	vec2 inset = half_size - abs(p);
	// Sample just inside the old gold curls and gems near the edges.
	// The divider and the clouds stay at their original coordinates.
	float corner = 1.0 - smoothstep(40.0, 65.0, inset.x);
	float tip = 1.0 - smoothstep(45.0, 69.0, abs(p.x));
	float scroll = 1.0 - smoothstep(52.0, 73.0, inset.y);
	vec2 loc = p + vec2(371.0, 273.0);
	loc.y -= sign(p.y) * max(0.0, 6.0 + 18.0 * max(corner, tip) - inset.y);
	loc.x -= sign(p.x) * max(0.0, 3.0 + 13.0 * scroll - inset.x);
	vec3 ink = textureLod(TEXTURE, loc * TEXTURE_PIXEL_SIZE, 0.0).rgb;
	COLOR = small_key_panel(p * 0.75, half_size * 0.75, ink, 1.0);
}
