shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/qingheyuan/canopy_wind.gdshaderinc"

// R leafy tips, G wall vines, B wisteria, A white flowering sprays.
// Sample the same weight field at the same map position on both depth layers.
uniform sampler2D bends : filter_linear, repeat_disable;
uniform float phase;
uniform float rise;
uniform bool foreground = false;
varying vec2 map_point;

vec4 weights(vec2 p) {
	return textureLod(bends, (p * .25 + .5) / vec2(textureSize(bends, 0)), 0.);
}

vec3 motion(vec2 p, vec4 w) {
	vec3 v = canopy_wind(p, vec2(1.), phase, max(w.r,w.a));
	float tip = max(w.g, w.b);
	// Each pendant is tied at its top. A travelling gust rocks its lower
	// leaves a little later. A short second oscillation settles the tip.
	float a = TAU * phase;
	float lane = p.x + .26 * p.y;
	float gust = .68 + .32 * sin(3.*a - .0048*lane + .6);
	float angle = 5.*a - .009*lane - .39*sin(.083*p.x) - .35*tip;
	float swing = 1.77*sin(angle) + .38*sin(8.*a - .013*lane + .31);
	float dx = tip * gust * swing;
	v.xy += vec2(dx, tip * (.18*cos(angle) - .13*abs(dx)));
	return v * rise;
}

void vertex() {
	map_point = VERTEX;
	if (foreground) {
		// Follow the original hand-traced polygon at the white crown and stair.
		vec3 v = motion(VERTEX, weights(VERTEX));
		VERTEX += v.xy;
		map_point = VERTEX;
	}
}

// Gate motion by the paint on either side of the moving silhouette.
// This keeps a thin green strand from bending the cliff behind it.
float coverage(vec3 c, vec4 w) {
	float green = smoothstep(.038,.12,c.g-c.b) * smoothstep(-.046,.014,c.g-c.r);
	float pink = smoothstep(.052,.16,c.r-c.g) * smoothstep(-.054,.046,c.b-c.g);
	float purple = smoothstep(.065,.16,c.b-c.g) * smoothstep(-.057,.038,c.r-c.g);
	float golden = smoothstep(.21,.38,c.g-c.b) * smoothstep(.015,.14,c.r-c.g);
	float cream = smoothstep(.53,.86,min(c.r,min(c.g,c.b))) * smoothstep(-.08,.025,c.r-c.b);
	vec4 ink = vec4(max(max(green,pink),max(purple,golden)),green*smoothstep(-.014,.026,c.g-c.r),purple,max(cream,green));
	return max(max(ink.x*smoothstep(0.,.15,w.r),ink.y*smoothstep(0.,.18,w.g)),
		max(ink.z*smoothstep(0.,.18,w.b),ink.w*smoothstep(0.,.14,w.a)));
}

void fragment() {
	vec4 w = weights(map_point);
	vec3 wind = motion(map_point,w);
	vec2 uv = map_point*TEXTURE_PIXEL_SIZE;
	vec3 base = texture(TEXTURE,uv).rgb;
	vec3 tip = texture(TEXTURE,uv-wind.xy*TEXTURE_PIXEL_SIZE).rgb;
	float alpha = max(coverage(base,w),coverage(tip,w));
	tip *= vec3(1.) + .72*wind.z*vec3(1.16,1.,.7);
	COLOR = foreground ? vec4(mix(base,tip,alpha),1.) : vec4(tip,alpha);
}
