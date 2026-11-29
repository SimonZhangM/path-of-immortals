shader_type canvas_item;
render_mode unshaded;

// Recolor the authored outer gold filigree in place: preserve its exact alpha,
// silhouette and position, leaving the inner caption plaque untouched.
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float outer_band = max(1.0 - smoothstep(0.10, 0.12, min(UV.x, 1.0 - UV.x)),
		1.0 - smoothstep(0.20, 0.24, min(UV.y, 1.0 - UV.y)));
	float gold = smoothstep(0.06, 0.18, source.r - source.b)
		* smoothstep(0.03, 0.12, source.g - source.b);
	source.rgb = mix(source.rgb, vec3(1.0, 0.91, 0.48), gold * outer_band * 0.95);
	COLOR = source;
}
