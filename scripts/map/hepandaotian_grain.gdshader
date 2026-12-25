shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/hepandaotian_wind.gdshaderinc"

varying vec2 strength;
void vertex() {
	strength = COLOR.rg;
	COLOR = vec4(1.);
}
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float fade = smoothstep(0.,1.,strength.x);
	float time = fract(TIME / WIND_PERIOD);
	vec3 wind = breeze(p, time);
	float depth = strength.y;
	vec2 row = vec2(p.x, p.y + 0.209*p.x);
	float tuft = noise_at(row/vec2(19.,9.));
	float flutter = noise_at(row/vec2(9.,4.8) + vec2(1.,-0.4)*sin(time*TAU*4.));
	// The roots at the near bank are pinned. Shorter blades give less than long ones.
	float bend = depth * fade * wind.x * (1.0 + 0.42*tuft + 0.17*flutter);
	vec2 offset = vec2(7.1*bend,(2.1 + 1.25*max(bend,0.))*bend);
	vec3 grain = textureLod(TEXTURE, UV - offset*TEXTURE_PIXEL_SIZE, 0.).rgb;
	float ear = smoothstep(.44,.95,grain.r);
	float flecks = .95 + 0.43*tuft + .26*flutter;
	float shine = (wind.y*.173 - wind.z*.161) * flecks;
	vec3 lit = grain * (1.+shine*vec3(.81,1.,1.03));
	lit += vec3(.043,.041,.015) * wind.y*ear;
	vec3 base = textureLod(TEXTURE,UV,0.).rgb;
	COLOR = vec4(mix(base,lit,fade*min(1.,depth+0.14)),1.);
}
