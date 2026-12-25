shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

uniform sampler2D detail : filter_linear, repeat_disable;
uniform sampler2D weights : filter_nearest, repeat_disable;
uniform float phase;
varying vec2 pos;
varying float flex;

void vertex() {
	pos = VERTEX;
	flex = texelFetch(weights,ivec2(round(pos / 7.)),0).r;
}

// Same colour selection and wind grid as the underlying ivy. Leave the
// masonry and carved wood still, even within the radius of a leaf tuft.
float leaf(vec3 c) {
	float cool = smoothstep(.006,.066,c.g-c.r);
	float warm = smoothstep(.033,.116,c.g-c.b) * smoothstep(-.085,-.012,c.g-c.r);
	return max(cool*smoothstep(-.036,.018,c.g-c.b), warm);
}

void fragment() {
	vec3 base = texture(TEXTURE,pos*TEXTURE_PIXEL_SIZE).rgb;
	vec3 wind = canopy_wind(pos,vec2(1.),phase,flex);
	vec3 tip = texture(TEXTURE,(pos-wind.xy)*TEXTURE_PIXEL_SIZE).rgb;
	float amount = max(leaf(base),leaf(tip))*smoothstep(0.,.13,flex);
	vec2 shift = wind.xy*3./vec2(textureSize(detail,0));
	float ink = texture(detail,UV).r;
	float edge = texture(detail,UV-shift).r;
	tip *= vec3(1.)+wind.z*vec3(1.16,1.,.7);
	COLOR = vec4(mix(base,tip,amount),mix(ink,edge,amount));
}
