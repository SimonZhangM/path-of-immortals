shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

uniform float phase;
varying float flexibility;

void vertex() {
	flexibility = COLOR.r;
	COLOR = vec4(1.);
}

// Sway the ivy down to its fine tips, excluding the slate tiles and timber
// visible between leaves. Check both footprints so vacated tips leave no echo.
float leaf(vec3 c) {
	float cool = smoothstep(.006,.066,c.g-c.r);
	float warm = smoothstep(.033,.116,c.g-c.b) * smoothstep(-.085,-.012,c.g-c.r);
	return max(cool*smoothstep(-.036,.018,c.g-c.b), warm);
}

void fragment() {
	vec3 wind = canopy_wind(UV,TEXTURE_PIXEL_SIZE,phase,flexibility);
	vec3 origin = texture(TEXTURE,UV).rgb;
	vec3 tip = texture(TEXTURE,UV-wind.xy).rgb;
	float canopy = max(leaf(origin),leaf(tip));
	tip *= vec3(1.) + wind.z * vec3(1.16,1.,.7);
	COLOR = vec4(tip,canopy*smoothstep(0.,.13,flexibility));
}
