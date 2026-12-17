shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// R: movable water and intertidal sand. G: signed distance to the wash line.
// B: distance from the nearest solid silhouette in foreshortened sea space.
uniform sampler2D coast : filter_linear, repeat_disable;

vec2 distances(vec2 uv) {
	return textureLod(coast, uv, 0.0).gb * vec2(192.0, 110.0) - vec2(48.0, 0.0);
}

void fragment() {
	vec3 mask = textureLod(coast, UV, 0.0).rgb;
	if (mask.r > 0.0) {
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		vec2 world = vec2(px.x, px.y * 1.85);
		vec2 normal = vec2(0.41, 0.912);
		vec2 p = vec2(dot(world, normal), dot(world, vec2(normal.y, -normal.x)));
		float phase = fract(TIME / PERIOD);
		float t = TAU * phase;
		float shore = mask.g * 192.0 - 48.0;
		float clear = mask.b * 110.0;
		float beach = 1.0 - smoothstep(28.0, 115.0, shore);
		float water = smoothstep(-17.0, 8.0, shore);
		float reef = (1.0 - smoothstep(14.0, 86.0, clear)) * (1.0 - beach);
		// The piers shelter the inner harbour from the long offshore swell.
		float sheltered = smoothstep(1570.0, 1870.0, px.x) * (1.0 - smoothstep(2150.0, 2540.0, px.x))
			* smoothstep(400.0, 670.0, px.y) * (1.0 - smoothstep(990.0, 1330.0, px.y));

		// Long crests arrive from the lower right. A crossing train of finer
		// ripples breaks up the highlights and the reflections in their troughs.
		float wind = current(p, 684.0, 152.0, 5.0, 12.0, phase) - 0.5;
		float swell = TAU * (p.x / 154.0 + phase * 4.0) + 1.9 * wind + 0.62 * sin(0.021 * p.y + t);
		float cross_sea = TAU * ((world.y - world.x * 0.24) / 103.0 + phase * 3.0) + 1.7 * wind;
		p.x += 12.0 * wind + 4.2 * sin(cross_sea) + 2.0 * sin(0.09 * p.y + t);
		float roll = current(p, 504.0, 65.0, 12.0, 62.0, phase) - 0.5;
		float chop = current(p, 420.0, 21.0, 29.0, 141.0, phase) - 0.5;
		float fine = current(p, 354.0, 9.0, 57.0, 173.0, phase) - 0.5;
		float crest = sin(swell) + 0.43 * sin(cross_sea) + 0.86 * roll;
		float ripple = 0.46 * roll + 0.34 * chop + 0.20 * fine;
		vec2 offset = vec2(2.5 * cos(swell) - 1.7 * cos(cross_sea) + 3.7 * chop,
			2.9 * cos(swell) + 1.8 * cos(cross_sea) + 3.5 * roll + 1.7 * fine);
		offset *= (1.0 - 0.46 * sheltered) * water * mix(0.45, 1.0, smoothstep(1.0, 31.0, clear));

		float swash = 0.0;
		float front = shore;
		float foam = 0.0;
		if (beach > 0.0 || reef > 0.0) {
			vec2 dx = vec2(16.0 * TEXTURE_PIXEL_SIZE.x, 0.0);
			vec2 dy = vec2(0.0, 16.0 * TEXTURE_PIXEL_SIZE.y);
			vec2 gx = distances(UV + dx) - distances(UV - dx);
			vec2 gy = distances(UV + dy) - distances(UV - dy);
			vec2 seaward = vec2(gx.x, gy.x);
			seaward /= max(32.0, length(seaward));
			vec2 outward = vec2(gx.y, gy.y * 0.52);
			outward /= max(29.0, length(outward));
			// The leading edge runs up the beach quickly, leaving lace and wet
			// sand behind as it drains. Its timing varies along the shoreline.
			float tide = 3.0 * t + px.x * 0.010 + 0.52 * sin(px.x * 0.022 + t) + 0.54 * wind;
			swash = (12.0 * sin(tide) - 2.1 * sin(2.0 * tide) + 3.0 * sin(2.0 * t + 0.028 * px.x));
			swash *= mix(1.0, 0.54, smoothstep(1570.0, 1660.0, px.x));
			swash *= smoothstep(-33.0, -8.0, shore) * beach * smoothstep(1.0, 28.0, clear);
			swash *= mix(0.48, 1.0, smoothstep(8.0, 58.0, length(px - vec2(1070.0, 1219.0))));
			front += swash + 4.7 * chop + 2.2 * fine;
			offset += seaward * swash;
			float pulse = 4.0 * t - 0.132 * clear + 0.014 * px.x + 0.8 * wind;
			offset += outward * reef * (2.6 * sin(pulse) + 1.4 * roll);
			float lace = 1.0 - smoothstep(0.7, 3.0, abs(front - 2.0));
			float fold = abs(fract((shore + 13.0 * wind + 6.0 * chop) / 62.0 + 3.0 * phase + px.x * 0.0016) - 0.5);
			float broken = (1.0 - smoothstep(0.012, 0.068, fold)) * smoothstep(-0.1, 0.34, ripple);
			foam = beach * (lace * (0.44 + 0.42 * chop) + 0.54 * broken * smoothstep(9.0, 31.0, shore));
			foam += reef * smoothstep(0.57, 1.05, cos(pulse) + 0.45 * chop) * smoothstep(0.03, 0.30, ripple) * 0.29 * smoothstep(0.35, 0.75, COLOR.g);
		}

		// Protect ropes, birds, mooring posts and the rock edges even during run-up.
		offset *= mask.r;
		vec2 uv = UV + offset * TEXTURE_PIXEL_SIZE;
		float safe = textureLod(coast, uv, 0.0).r;
		safe *= textureLod(coast, mix(UV, uv, 0.5), 0.0).r;
		vec3 paint = mix(COLOR.rgb, textureLod(TEXTURE, uv, 0.0).rgb, safe);
		float gloss = smoothstep(0.26, 0.44, ripple + 0.073 * crest);
		float glitter = smoothstep(0.33, 0.46, 0.49 * fine + 0.31 * chop + 0.20 * roll);
		float strength = (1.0 - 0.44 * sheltered) * water;
		paint *= 1.0 + (0.062 * crest + 0.14 * ripple) * strength;
		paint += vec3(0.06, 0.14, 0.15) * gloss * strength;
		float wet = beach * smoothstep(-23.0, -8.0, shore) * (1.0 - smoothstep(-4.0, 1.0, front));
		paint *= 1.0 - 0.105 * wet;
		float silver = (0.22 * gloss + 0.43 * glitter) * strength + foam;
		paint = mix(paint, vec3(0.93, 1.0, 0.99), clamp(silver, 0.0, 0.9));
		COLOR.rgb = mix(COLOR.rgb, paint, mask.r);
	}
}
