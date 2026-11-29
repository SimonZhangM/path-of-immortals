shader_type canvas_item;
render_mode unshaded;

uniform sampler2D track_mask : filter_linear_mipmap;
uniform vec4 mask_rect;
uniform vec4 head_in_track;
uniform vec2 source_size;
uniform vec2 curve_center;
uniform vec2 curve_radius;

void fragment() {
	vec2 track_uv = head_in_track.xy + UV * head_in_track.zw;
	float inside = step(0.0, track_uv.x) * step(track_uv.x, 1.0) * step(0.0, track_uv.y) * step(track_uv.y, 1.0);
	float mask = texture(track_mask, mask_rect.xy + clamp(track_uv, vec2(0.0), vec2(1.0)) * mask_rect.zw).a;
	vec2 point = UV * source_size;
	float arc = sqrt(max(0.0, 1.0 - pow((point.y - curve_center.y) / curve_radius.y, 2.0)));
	float depth = curve_center.x + curve_radius.x * arc - point.x;
	// Keep the outer luminous rim; feather the inward face over the moving fill.
	float inward_blend = 1.0 - smoothstep(8.0, 40.0, depth);
	COLOR.a *= mask * inside * inward_blend;
}
