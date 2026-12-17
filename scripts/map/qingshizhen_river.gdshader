shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// This section of the town painting begins at source row 200. Both halves
// of the atlas use RG for a 16-bit coordinate. B holds coverage or foam.
const float TOP = 200.0;
const float CARRY = 0.74;

// Only the far bend beyond the bridge north of the waterwheel fades.
// The upstream distance reaches 665 at the far lip of that arch.
#define RIVER_DISTANCE_FADE
float river_visibility(float along) {
	return mix(0.16, 1.0, smoothstep(320.0, 665.0, along));
}

vec3 river_sheen(vec3 body, vec2 p, float phase) {
	p.y += 3.2 * (current(p, 384.0, 12.0, 7.0, 51.0, phase) - 0.5);
	float glimmer = current(p, 384.0, 4.2, 25.0, 107.0, phase);
	float band = current(p, 384.0, 7.0, 11.0, 32.0, phase);
	float sheen = 0.57 * glimmer + 0.43 * band;
	body *= 1.0 + (sheen - 0.5) * 0.23;
	return mix(body, vec3(0.88, 0.98, 1.0), 0.62 * smoothstep(0.66, 0.88, sheen));
}

#include "res://scripts/map/river_bend.gdshaderinc"
