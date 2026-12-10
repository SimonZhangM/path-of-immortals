shader_type canvas_item;
render_mode unshaded;

uniform vec4 base_color : source_color;
uniform vec4 glow_color : source_color;
uniform vec4 rim_color : source_color;
uniform float frame_side = 34.0;
uniform int glow_shape : hint_enum("Upper left", "Leaf", "Moss", "Embers", "Blood", "Frost", "Sides", "Sweep", "Ring");

float soft_light(vec2 uv, vec2 center, vec2 spread) {
	vec2 delta = (uv - center) / spread;
	return exp(-dot(delta, delta));
}

float light_at(vec2 uv) {
	switch (glow_shape) {
		case 1: return soft_light(uv, vec2(0.67, 0.10), vec2(0.41, 0.35));
		case 2: return soft_light(uv, vec2(0.23, 0.70), vec2(0.47, 0.53));
		case 3: return soft_light(uv, vec2(0.40, 0.98), vec2(0.57, 0.42));
		case 4: return soft_light(uv, vec2(0.24, 0.88), vec2(0.44, 0.31));
		case 5: return max(soft_light(uv, vec2(0.10, 0.18), vec2(0.23, 0.34)),
				0.6 * soft_light(uv, vec2(0.89, 0.10), vec2(0.20, 0.30)));
		case 6: return max(soft_light(uv, vec2(0.08, 0.43), vec2(0.20, 0.39)),
				0.65 * soft_light(uv, vec2(0.90, 0.35), vec2(0.18, 0.34)));
		case 7: return soft_light(vec2(uv.x + uv.y, uv.x), vec2(0.85, 0.23), vec2(0.22, 0.46));
		case 8: {
			float ring = (length(uv - vec2(0.42, 0.57)) - 0.43) / 0.15;
			return exp(-ring * ring) * (0.90 - 0.55 * uv.x);
		}
	}
	return soft_light(uv, vec2(0.18, 0.12), vec2(0.42, 0.38));
}

void fragment() {
	// A fixed one-design-pixel rim, with antialiasing at both viewport scales.
	vec2 q = (abs(UV - 0.5) - 0.5) * frame_side + 1.5;
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 1.5;
	float aa = max(0.5 * fwidth(edge), 0.01);
	float badge_shade = 1.0 - 0.88 * soft_light(UV, vec2(0.91, 0.88), vec2(0.30, 0.26));
	vec3 fill = mix(base_color.rgb, glow_color.rgb, light_at(UV) * badge_shade);
	vec3 framed = mix(fill, rim_color.rgb, smoothstep(-1.0 - aa, -1.0 + aa, edge));
	COLOR *= vec4(framed, 1.0 - smoothstep(-aa, aa, edge));
}
