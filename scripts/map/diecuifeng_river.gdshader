shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// Two source-pixel crops stacked vertically. R confines refraction to water,
// G marks falling water, B follows the axis of each narrow cascade.
uniform sampler2D field : filter_linear, repeat_disable;
const vec2 WEST = vec2(820.0, 552.0);
const vec2 SOUTH = vec2(1840.0, 1130.0);

// Foreshortened crests spread out from the impact or a small disturbance.
// Return a signed slope for refraction and a narrow sunlit rim.
vec2 rings(vec2 relative, float phase, float radius, float wobble) {
	float d = length(relative * vec2(1.0, 2.15));
	float fade = smoothstep(2.0, 13.0, d) * (1.0 - smoothstep(radius * 0.35, radius, d));
	float wave = cos(TAU * (d / 20.0 - phase) + wobble);
	return vec2(wave, smoothstep(0.68, 1.0, wave)) * fade;
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	bool south = pixel.x >= SOUTH.x;
	vec2 p = pixel - (south ? SOUTH : WEST);
	vec2 extent = south ? vec2(340.0, 300.0) : vec2(560.0, 640.0);
	if (all(greaterThanEqual(p, vec2(0.0))) && all(lessThan(p, extent))) {
		vec2 atlas = (p + vec2(0.0, south ? 640.0 : 0.0)) / vec2(textureSize(field, 0));
		vec3 channel = textureLod(field, atlas, 0.0).rgb;
		if (channel.r > 0.0) {
			float cycle = fract(TIME / PERIOD);
			float fall = channel.g;
			float pond = south ? 1.0 - smoothstep(139.0, 165.0, p.y)
				: smoothstep(231.0, 260.0, p.y) * (1.0 - smoothstep(315.0, 348.0, p.y));
			vec2 dir = south ? vec2(0.0, 1.0) : vec2(0.8, 0.6);
			vec2 across = vec2(-dir.y, dir.x);
			vec2 flow = vec2(-dot(p, dir), dot(p, across));
			// Accelerate over ledges, then slow down in the deeper water.
			vec2 jet = vec2(-p.y, channel.b * 255.0 - 128.0);
			float sheet = current(jet, 924.0, 3.1, 60.0, 34.0, cycle);
			float thread = current(jet, 1080.0, 1.6, 109.0, 183.0, cycle);
			float rush = (sheet - 0.5) * 0.61 + (thread - 0.5) * 0.39;
			float entry = south ? 48.0 : 310.0;
			flow.x -= clamp(-flow.x - entry, 0.0, 115.0);
			float swell = current(flow, 360.0, 8.5, 12.0, 63.0, cycle) - 0.5;
			flow.y += 3.2 * swell;
			float riffle = current(flow, 396.0, 3.3, 32.0, 125.0, cycle) - 0.5;
			float light = current(flow, 336.0, 2.1, 46.0, 17.0, cycle) - 0.5;

			vec2 wave = vec2(0.0);
			if (pond > 0.0 || (south && p.y > 229.0)) {
				vec2 origin = south ? vec2(172.0, 85.0) : vec2(214.0, 240.0);
				float pace = south ? 6.0 : 10.0;
				if (south && p.y > 229.0) {
					origin = vec2(98.0, 240.0);
					pace = 11.0;
				}
				wave = rings(p - origin, cycle * pace, south ? 91.0 : 136.0, 1.3 * swell);
				if (pond > 0.0) {
					vec2 spot = south ? vec2(119.0, 110.0) : vec2(266.0, 290.0);
					wave += 0.55 * rings(p - spot, cycle * 7.0 + 0.43, 61.0, riffle);
					// Leave the head of the south pool clear for its downward current.
					if (south) {
						wave *= mix(0.17, 0.95, smoothstep(73.0, 107.0, p.y));
					}
				}
			}

			vec2 drift = dir * (3.3 * swell + 1.6 * riffle) + across * (1.6 * light);
			drift *= 1.0 - 0.58 * pond;
			drift.y += wave.x * 0.82;
			vec2 offset = mix(drift, vec2(thread - 0.5, 5.0 * rush), fall);
			vec3 base = textureLod(TEXTURE, UV + offset * channel.r * TEXTURE_PIXEL_SIZE, 0.0).rgb;
			float slope = 0.46 * swell + 0.37 * riffle + 0.17 * light;
			float shimmer = smoothstep(0.16, 0.39, slope) * mix(0.55, 0.17, pond);
			if (south && pond > 0.0) {
				float streak = current(vec2(-p.y, p.x + 1.4 * swell), 216.0, 3.7, 17.0, 92.0, cycle);
				shimmer += pond * 0.18 * smoothstep(0.58, 0.94, streak);
			}
			shimmer += wave.y * (0.17 + 0.14 * light);
			float sun = mix(shimmer, 0.62 * smoothstep(0.03, 0.36, rush), fall);
			base *= 1.0 + mix(slope * (0.32 - 0.13 * pond) + 0.054 * wave.x, 0.41 * rush, fall);
			vec3 water = mix(base, vec3(0.92, 0.99, 1.0), sun);
			COLOR.rgb = mix(COLOR.rgb, water, channel.r);
		}
	}
}
