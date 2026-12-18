shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// The background, droplets and training crystal share a local 24-second clock.
instance uniform float elapsed;
#define RIVER_TIME elapsed
#define CLIFF_WATERFALLS
#include "res://scripts/map/qingshizhen_falls.gdshaderinc"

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

#define VALLEY_MIST
#include "res://scripts/map/mountain_mist.gdshaderinc"

// Drift along the western cliff, with less motion at the distant foothills.
void valley_wind(vec2 px, out vec2 wind_pos, out vec2 drift, out float strength) {
	float west = 1.0 - smoothstep(520.0, 705.0, px.x);
	float distant = west * (1.0 - smoothstep(312.0, 410.0, px.y));
	float gorge = west * smoothstep(390.0, 520.0, px.y);
	float slope = 0.075 * (1.0 - distant) + 0.24 * gorge;
	wind_pos = vec2(px.x * (1.0 + 0.48 * distant), px.y + slope * (px.x - 395.0));
	drift = vec2(1.0, -slope) * (35.0 + 6.0 * gorge - 12.0 * distant);
	strength = 0.88 + 0.12 * gorge - 0.30 * distant;
}

#include "res://scripts/map/river_bend.gdshaderinc"
