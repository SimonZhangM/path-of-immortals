shader_type canvas_item;
render_mode unshaded;

// Canvas coordinates include both the parent scale and each element's drawing transform.
uniform vec4 blocked[7]; // Orb center, radius, lock center y.
uniform int count = 0;
uniform float lock_half;
varying vec2 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float gap = 6.0;
	for (int i = 0; i < count; i++) {
		vec4 disk = blocked[i];
		vec2 delta = abs(point - disk.xw);
		float lock_gap = max(delta.x, delta.y) - lock_half;
		gap = min(gap, min(distance(point, disk.xy) - disk.z, lock_gap));
	}
	COLOR.a *= smoothstep(1.0, 6.0, gap);
}
