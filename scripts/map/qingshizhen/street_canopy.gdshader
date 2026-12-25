shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

#include "street_wind.gdshaderinc"

uniform float phase;
instance uniform float flowering;
varying float flexibility;

void vertex() {
	flexibility = COLOR.r;
	COLOR = vec4(1.);
}

void fragment() {
	vec3 original = texture(TEXTURE, UV).rgb;
	float weight = leaf_or_petal(original,flowering);
	vec2 pos = UV/TEXTURE_PIXEL_SIZE;
	float coherence = continuous_leaf(pos);
	vec3 wind = canopy_wind(UV,TEXTURE_PIXEL_SIZE,phase,crown_flex(pos,flexibility,coherence,weight));
	vec3 shifted = texture(TEXTURE, UV - wind.xy).rgb;
	float paint = mix(weight, min(weight,leaf_or_petal(shifted,flowering)),.74);
	paint = mix(paint,1.,coherence);
	shifted *= vec3(1.) + wind.z * vec3(1.16,1.,.70);
	COLOR = vec4(shifted,paint * smoothstep(.015,.16,flexibility));
}
