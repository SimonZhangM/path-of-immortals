shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
uniform sampler2D track_mask : filter_linear_mipmap;
uniform vec4 mask_rect;
uniform vec2 track_size;
uniform vec2 head_anchor;
uniform vec2 curve_center;
uniform vec2 curve_radius;
uniform float overlap;

void fragment() {
	// Match the supplied crescent; tuck the fill seam inside its opaque bright rim.
	float local_y = (UV.y - 0.5) * track_size.y + head_anchor.y - curve_center.y;
	float arc = sqrt(max(0.0, 1.0 - pow(local_y / curve_radius.y, 2.0)));
	float curve_offset = curve_center.x + curve_radius.x * arc - head_anchor.x - overlap;
	float boundary = progress + curve_offset / track_size.x * (1.0 - smoothstep(0.98, 1.0, progress));
	float edge = 1.0 - smoothstep(boundary - 2.5 / track_size.x, boundary, UV.x);
	float mask = texture(track_mask, mask_rect.xy + UV * mask_rect.zw).a;
	float core = exp(-pow((UV.y - 0.48) * 4.2, 2.0));
	float wave = sin(UV.x * 34.0 - phase * 2.7 + sin(UV.x * 13.0 + phase) * 0.8);
	float ribbon = exp(-pow((UV.y - 0.47 - wave * 0.10) * 22.0, 2.0));
	float fine = exp(-pow((UV.y - 0.68 - sin(UV.x * 48.0 - phase * 3.2) * 0.06) * 30.0, 2.0));
	float front = exp(-pow((UV.x - boundary) * 65.0, 2.0));
	vec3 color = mix(vec3(0.015, 0.28, 0.48), vec3(0.16, 0.91, 1.0), core);
	// Ease the ribbons into the crescent instead of ending on a white hard seam.
	color += vec3(0.35, 0.55, 0.51) * ribbon * 0.9 * (1.0 - front * 0.65);
	color += vec3(0.08, 0.28, 0.35) * fine * (1.0 - front * 0.5);
	color = mix(color, vec3(0.22, 0.80, 0.91), front * 0.45);
	// Preserve inherited opacity so the shared reveal tween also fades the fill.
	COLOR *= vec4(clamp(color, vec3(0.0), vec3(1.0)), edge * mask * step(0.0001, progress));
}
