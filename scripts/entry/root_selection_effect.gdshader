shader_type canvas_item;
uniform float extent = 170.0;
uniform vec2 radii = vec2(130.0, 125.0);
uniform float angle = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform bool animate = true;
uniform float preview_time = 0.0;

float rim_band(float distance_px, float width_px) {
	float d = distance_px / width_px;
	return exp(-d * d);
}

void fragment() {
	vec2 point = (UV - 0.5) * extent * 2.0;
	float c = cos(angle);
	float s = sin(angle);
	vec2 local = vec2(c * point.x + s * point.y, -s * point.x + c * point.y);
	vec2 ellipse = local / radii;
	float distance_to_rim = (length(ellipse) - 1.0) * min(radii.x, radii.y);
	float clock = animate ? TIME : preview_time;
	float breath = 0.88 + 0.12 * sin(clock * 2.1);
	// The configured ellipse follows the painted rim; its inner trim is 8 source pixels inward.
	float inner_stroke = rim_band(distance_to_rim + 8.0, 2.0);
	float outer_stroke = rim_band(distance_to_rim, 1.15);
	float halo = rim_band(distance_to_rim, 12.0);
	float theta = atan(ellipse.y, ellipse.x);
	float orbit = pow(max(0.0, cos(theta - clock * 0.8)), 45.0);
	float runner = orbit * rim_band(distance_to_rim, 4.0);
	float markers = pow(max(0.0, cos(theta * 4.0)), 110.0) * rim_band(distance_to_rim, 5.0);
	float highlight = clamp(inner_stroke + outer_stroke * 0.65 + runner + markers, 0.0, 1.0);
	vec3 color = mix(tint.rgb, vec3(1.0, 0.94, 0.73), highlight);
	float alpha = clamp((inner_stroke * 0.95 + outer_stroke * 0.65 + halo * 0.3 + runner * 0.7 + markers * 0.65) * breath, 0.0, 1.0);
	COLOR = vec4(color, alpha);
}
