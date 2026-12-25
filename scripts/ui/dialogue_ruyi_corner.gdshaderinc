// Distance inward from the two gold centerlines, in the ruyi frame's pixels.
// Leave the outer curl open to the map and fill behind the inner curl.
bool inside_ruyi_corner(vec2 p) {
	if (p.x >= 84.0 || p.y >= 18.0) {
		return true;
	}
	float rise = min(17.6, 2.0 + 0.64 * max(p.x - 26.0, 0.0));
	float fall = min(0.60 * (96.0 - p.x), 1.60 * (84.0 - p.x));
	return p.y >= max(7.0 - p.x, min(rise, fall));
}
