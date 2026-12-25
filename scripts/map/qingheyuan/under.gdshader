shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

// The original route and the actual player sprite provide the fragments.
// A canopy clips just these two items. The separate branch mesh handles N17 and N20 signs.
uniform sampler2D slots : filter_nearest, repeat_disable;
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform sampler2D flexibility : filter_nearest, repeat_disable;
uniform vec2 pixel_ratio = vec2(1.);
uniform vec2 anchor = vec2(0.);
uniform vec2 shade_marker;
uniform bool actor = false;
uniform float phase = 0.;
varying vec2 source_px;

void vertex() {
	source_px = anchor + VERTEX * pixel_ratio;
}

// Triangles have the same diagonal as the leaf mesh. Match its interpolated
// weights even at the still edge of each moving clump.
float weight_at(vec2 p) {
	vec2 grid = max(vec2(0.),p) / 7.;
	ivec2 i = ivec2(floor(grid));
	vec2 f = fract(grid);
	float tl = texelFetch(flexibility,i,0).r;
	float br = texelFetch(flexibility,i+ivec2(1),0).r;
	float side = texelFetch(flexibility,i+(f.x>f.y?ivec2(1,0):ivec2(0,1)),0).r;
	return tl*(1.-max(f.x,f.y)) + side*abs(f.x-f.y) + br*min(f.x,f.y);
}

float cover(vec2 p) {
	if (any(lessThan(p,vec2(0.))) || any(greaterThanEqual(p,vec2(2765.,1580.)))) return 0.;
	// The farmer's front step on the N19 spur lies in front of the house.
	if (actor && p.x>2260. && p.y<362. && anchor.y>335.) return 0.;
	if (actor && distance(p,shade_marker) < 17.6) return 0.;
	vec2 drift = canopy_wind(p,vec2(1.),phase,weight_at(p)).xy;
	vec2 still = max(p-drift,vec2(0.));
	vec2 address = round(texelFetch(slots,ivec2(floor(still/32.)),0).rg * 255.);
	if (address.x < .5) return 0.;
	vec2 local = (address - 1.)*34. + 1. + mod(still,32.);
	return texture(atlas,local / vec2(textureSize(atlas,0))).r;
}

void fragment() {
	COLOR.a *= 1. - cover(source_px);
}
