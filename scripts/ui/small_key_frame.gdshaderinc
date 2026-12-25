// Small dialogs share the stepped corners of the medium panel's inner trim.
// Both p and half_size are measured from the center in 1080p design pixels.
uniform sampler2D key_frame : source_color, filter_linear_mipmap, repeat_disable;
varying vec4 panel_tint;

void vertex() {
	panel_tint = COLOR;
}

vec4 small_key_panel(vec2 p, vec2 half_size, vec3 ink, float opacity) {
	vec2 inset = half_size - abs(p);
	float d = min(inset.x, inset.y);
	float along = max(inset.x, inset.y);
	float fill = opacity * smoothstep(-0.5, 0.5, d);
	float shade = mix(0.76, 1.0, smoothstep(0.5, 6.0, d));
	vec4 panel = vec4(ink * shade, 1.0) * fill;
	if (d < 21.0) {
		// Keep the first 57 pixels at each end undistorted. The centerlines
		// on the 1536 x 901 source run from (76.5,82) to (1455.5,829.5).
		vec2 run = half_size - vec2(57.0);
		vec2 pos = vec2(76.5, 82.0) + (p + half_size) / 0.66;
		pos += (vec2(1379.0, 747.5) - 2.0 * half_size / 0.66) * smoothstep(-run, run, p);
		vec4 rim = textureLod(key_frame, pos / vec2(1536.0, 901.0), 0.38);
		rim.a *= 1.0 - smoothstep(18.0, 21.0, d);
		rim.a *= 1.0 - smoothstep(4.0, 6.0, d) * smoothstep(36.0, 43.0, along);
		panel = mix(panel, vec4(rim.rgb, 1.0), rim.a);
	}
	return panel * vec4(panel_tint.rgb, 1.0) * panel_tint.a;
}
