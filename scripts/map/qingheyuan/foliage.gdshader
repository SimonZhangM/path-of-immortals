shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

uniform float phase = 0.0;
varying float flexibility;

void vertex() {
	flexibility = COLOR.r;
	COLOR = vec4(1.);
}

void fragment() {
	vec3 wind = canopy_wind(UV, TEXTURE_PIXEL_SIZE, phase, flexibility);
	vec3 leaf = texture(TEXTURE, UV - wind.xy).rgb;
	leaf *= vec3(1.) + wind.z * vec3(1.16, 1., .7);
	COLOR = vec4(leaf, smoothstep(0., .13, flexibility));
}
