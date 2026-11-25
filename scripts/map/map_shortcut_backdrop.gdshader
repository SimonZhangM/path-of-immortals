shader_type canvas_item;
render_mode unshaded;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// Reuse the original rim and diamonds. Replace only its baked central symbol
// with a deep-teal fill, leaving the user's foreground image on a separate layer.
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float radius = length(UV - vec2(0.5)) * 314.0;
	float blend = 1.0 - smoothstep(99.0, 108.0, radius);
	float shade = pow(clamp(radius / 102.0, 0.0, 1.0), 2.2);
	vec3 fill = mix(vec3(0.004, 0.105, 0.13), vec3(0.005, 0.18, 0.21), shade);
	COLOR = vec4(mix(source.rgb, fill, blend), source.a) * tint;
}
