shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

const float TOP = 0.0;
const float CARRY = 0.54;
#define WATERFALLS

// The atlas follows the widening curtain over each ledge. Its compressed
// longitudinal spacing accelerates the streaks towards the plunge pool.
vec3 cascade(vec3 base, vec2 p, float phase, float zone) {
	float impact = smoothstep(0.55, 1.0, zone);
	float swell = current(p, 1104.0, 8.0, 28.0, 81.0, phase) - 0.5;
	p.y += 1.9 * swell;
	float sheet = current(p, 1344.0, 3.2, 55.0, 18.0, phase);
	float jet = current(p, 1488.0, 1.65, 103.0, 104.0, phase);
	float thread = 0.55 * sheet + 0.45 * jet + 0.16 * swell;
	vec3 rush = base * (0.98 + 0.43 * (thread - 0.5));
	rush = mix(rush, vec3(0.94, 0.99, 1.0), 0.78 * smoothstep(0.49, 0.84, thread));

	// Short, outward-moving eddies replace the long threads at the foot.
	vec2 pool = vec2(p.x + 0.17 * abs(p.y - 256.0), p.y);
	float foam = current(pool, 492.0, 5.0, 74.0, 62.0, phase);
	float spray = current(pool, 696.0, 2.1, 171.0, 153.0, phase);
	float bubbles = smoothstep(0.34, 0.78, 0.57 * foam + 0.43 * spray);
	vec3 froth = mix(base * (0.88 + 0.21 * foam), vec3(0.97, 1.0, 1.0), 0.64 * bubbles);
	return mix(rush, froth, impact);
}

vec3 river_sheen(vec3 body, vec2 p, float phase) {
	float sun = current(p, 408.0, 4.8, 20.0, 29.0, phase);
	return mix(body, vec3(0.86, 1.0, 1.0), 0.28 * smoothstep(0.72, 0.95, sun));
}

#define VALLEY_MIST
#include "res://scripts/map/mountain_mist.gdshaderinc"

// The narrow ribbon in the northeast follows the slope of the canopy.
void valley_wind(vec2 px, out vec2 wind_pos, out vec2 drift, out float strength) {
	float foreground = smoothstep(1100.0, 1400.0, px.y);
	float east = smoothstep(2100.0, 2490.0, px.x) * (1.0 - foreground);
	float slope = mix(0.085, 0.38, east);
	wind_pos = vec2(px.x, px.y + slope * (px.x - 2590.0));
	drift = vec2(1.0, -slope) * mix(34.0, 44.0, foreground);
	strength = mix(0.85, 1.0, foreground) + 0.09 * east;
}

#include "res://scripts/map/river_bend.gdshaderinc"
