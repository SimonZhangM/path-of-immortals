shader_type canvas_item;
render_mode unshaded;

// R28 is drawn in map pixels, with N25 on the left. The crown silhouettes
// cover the walker independently. Only the route fades between trunks.
varying float path_x;

void vertex() {
	path_x = VERTEX.x;
}

void fragment() {
	float west = 1.0 - smoothstep(1947.0, 1976.0, path_x);
	float east = smoothstep(2096.0, 2136.0, path_x);
	COLOR.a *= west + east;
}
