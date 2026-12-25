shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

#include "street_wind.gdshaderinc"

uniform float phase;
uniform sampler2D detail : filter_linear, repeat_disable;
uniform sampler2D leaves : filter_nearest, repeat_disable;
uniform sampler2D flowers : filter_nearest, repeat_disable;
varying vec2 flexibility;
varying vec2 original_px;
void vertex() {
	original_px = VERTEX;
	ivec2 ij = ivec2(round(VERTEX/7.));
	flexibility = vec2(texelFetch(leaves,ij,0).r,texelFetch(flowers,ij,0).r);
}
void fragment() {
	vec2 uv = original_px*TEXTURE_PIXEL_SIZE;
	vec3 base = texture(TEXTURE,uv).rgb;
	float flowering = step(flexibility.x,flexibility.y);
	float flex = max(flexibility.x,flexibility.y);
	float weight = leaf_or_petal(base,flowering);
	vec2 pos = uv/TEXTURE_PIXEL_SIZE;
	float coherence = continuous_leaf(pos);
	vec3 wind = canopy_wind(uv,TEXTURE_PIXEL_SIZE,phase,crown_flex(pos,flex,coherence,weight));
	vec3 shifted = texture(TEXTURE,uv-wind.xy).rgb;
	float paint = mix(weight, min(weight,leaf_or_petal(shifted,flowering)),.74);
	paint = mix(paint,1.,coherence);
	shifted *= vec3(1.) + wind.z * vec3(1.16,1.,.70);
	vec2 offset = wind.xy * 3. / (TEXTURE_PIXEL_SIZE * vec2(textureSize(detail,0)));
	float ink = texture(detail,UV-offset*mix(weight,1.,coherence)).r;
	vec3 surface = mix(base,shifted,paint*smoothstep(.015,.16,flex));
	// Remove paving picked up at the very edge of the bough over N43.
	// Restrict the colour test to the dark green tips away from the ribbons.
	if (pos.x > 1707. && pos.x < 1789. && pos.y > 501. && pos.y < 580.) {
		ink *= 1. - smoothstep(.36,.68,surface.r) * smoothstep(.33,.6,surface.b);
	}
	COLOR = vec4(surface,ink);
}
