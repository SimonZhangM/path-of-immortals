shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

uniform sampler2D detail : filter_linear, repeat_disable;
uniform sampler2D flexibility : filter_nearest, repeat_disable;
uniform float phase;
varying vec2 original;
varying float flex;

void vertex() {
	original = VERTEX;
	flex = texelFetch(flexibility,ivec2(round(original / 7.0)),0).r;
}

void fragment() {
	// The foreground and the background sample the very same moving leaf.
	vec3 wind = canopy_wind(original,vec2(1.),phase,flex);
	vec2 pixel = original - wind.xy;
	vec2 st = UV - wind.xy * 3.0 / vec2(textureSize(detail,0));
	float opacity = texture(detail, st).r;
	vec3 base = texture(TEXTURE,original*TEXTURE_PIXEL_SIZE).rgb;
	vec3 leaf = texture(TEXTURE,pixel*TEXTURE_PIXEL_SIZE).rgb;
	leaf *= vec3(1.) + wind.z*vec3(1.16,1.,.7);
	COLOR = vec4(mix(base,leaf,smoothstep(0.,.13,flex)),opacity);
}
