shader_type canvas_item;
render_mode unshaded;

uniform bool sector;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 extent = vec2(100.0);
uniform float progress = 0.0;

float bell(float x) {
	return exp(-x * x);
}

void fragment() {
	vec2 point = (UV - 0.5) * extent;
	float shorter = min(extent.x, extent.y);
	float remaining = 1.0;
	float glow = 0.0;
	float core = 0.0;
	if (progress > 0.0) {
		if (sector) {
			float radius = length(point);
			float angle = mod(atan(point.x, -point.y + 0.00001) + TAU, TAU);
			float delta = angle - progress * TAU;
			float arc = (mod(delta + PI, TAU) - PI) * radius;
			float width = 0.72 + 0.026 * radius;
			remaining = smoothstep(-0.5, 0.5, delta * max(radius, 0.001));
			// Fade in along the first fifth of the ray; keep the outer tip legible.
			float radial_gain = smoothstep(0.0, shorter * 0.10, radius);
			core = bell(arc / width) * radial_gain;
			glow = (0.55 * exp(-abs(arc) / (width * 2.9)) +
				0.20 * bell((arc + 2.2 * width) / (4.0 * width))) * radial_gain;
		} else {
			float distance_y = (UV.y - progress) * extent.y;
			remaining = smoothstep(-0.5, 0.5, distance_y);
			core = bell(distance_y / 1.15);
			glow = 0.31 * exp(-abs(distance_y) / 5.2) + 0.22 * bell((distance_y + 7.0) / 11.0);
		}
	}
	float onset = smoothstep(0.0, 0.025, progress);
	float finish = 1.0 - smoothstep(0.98, 1.0, progress);
	glow *= onset;
	core *= 0.94 * onset;
	float shade = (sector ? mix(0.11, 0.60, remaining) : mix(0.035, 0.475, remaining));
	vec3 premult = mix(vec3(0.023, 0.039, 0.075) * shade, tint.rgb, glow);
	premult = mix(premult, mix(tint.rgb, vec3(1.0), 0.70), core);
	float alpha = mix(mix(shade, 1.0, glow), 1.0, core);
	COLOR = vec4(premult / max(alpha, 0.001), alpha * finish * COLOR.a);
}
