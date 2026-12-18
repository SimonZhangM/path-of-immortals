shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
#include "res://scripts/map/mountain_mist.gdshaderinc"

// Only the two water-bearing crops of the painting are stored. The coast is
// at the top of the atlas, with the small western stream below it.
uniform sampler2D field : filter_linear, repeat_disable;
const vec2 BROOK = vec2(500.0, 210.0);
const vec2 COAST = vec2(2086.0, 104.0);
const vec2 BROOK_TILE = vec2(0.0, 1472.0);

vec2 distances(vec2 uv) {
	return textureLod(field, uv, 0.0).gb * vec2(192.0, 110.0);
}

// Move the painted highlights over the ledge in two overlapping passes.
vec3 carry(vec2 uv, vec2 step_uv, vec2 travel, float clock) {
	float f = fract(clock);
	vec2 delta = travel * (0.5 - f);
	float weight = textureLod(field, uv + delta * step_uv, 0.0).r;
	weight *= textureLod(field, uv + 0.5 * delta * step_uv, 0.0).r;
	return vec3(delta, weight * (0.5 - 0.5 * cos(TAU * f)));
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec2 unit = 1.0 / vec2(textureSize(field, 0));
	float phase = fract(TIME / PERIOD);
	float t = TAU * phase;
	vec2 p = pixel - BROOK;
	if (all(greaterThanEqual(p, vec2(0.0))) && all(lessThan(p, vec2(520.0, 512.0)))) {
		vec2 uv = (p + BROOK_TILE) * unit;
		vec3 channel = textureLod(field, uv, 0.0).rgb;
		if (channel.r > 0.0) {
			// R is coverage, G the steepness of the drop, B follows the water column.
			float drop = channel.g;
			vec2 dir = vec2(0.8, 0.6);
			vec2 flow = vec2(-dot(p, dir), dot(p, vec2(-dir.y, dir.x)));
			vec2 jet = vec2(-p.y, channel.b * 255.0 - 128.0);
			float sheet = current(jet, 1092.0, 3.6, 47.0, 35.0, phase);
			float spray = current(jet, 1248.0, 1.7, 105.0, 194.0, phase);
			float rush = 0.62 * sheet + 0.38 * spray;
			float wake = 1.0 - smoothstep(8.0, 69.0, length((p - vec2(201.0, 217.0)) * vec2(1.0, 1.7)));
			RiverSurface surface = river_surface(-dir, flow.x, flow.y, channel.r, wake, phase);
			vec2 travel = mix(22.0 * dir, vec2(3.0, 24.0), drop);
			float clock = phase * (drop > 0.5 ? 44.0 : 16.0) + 0.11 * sin(0.17 * flow.y);
			vec3 a = carry(uv, unit, travel, clock);
			vec3 b = carry(uv, unit, travel, clock + 0.5);
			vec3 moving = textureLod(TEXTURE, UV + a.xy * TEXTURE_PIXEL_SIZE, 0.0).rgb * a.z
				+ textureLod(TEXTURE, UV + b.xy * TEXTURE_PIXEL_SIZE, 0.0).rgb * b.z;
			// Let the procedural ripples bridge the two animation speeds.
			float blend = smoothstep(0.0, 0.42, abs(drop - 0.5));
			moving *= blend;
			float weight = (a.z + b.z) * blend;
			vec3 base = textureLod(TEXTURE, UV + surface.offset * channel.r * TEXTURE_PIXEL_SIZE, 0.0).rgb;
			vec3 water = light_river(base, surface);
			water = water * (1.0 - 0.52 * weight) + 0.52 * moving;
			vec3 curtain = COLOR.rgb * (1.0 - weight) + moving;
			curtain *= 0.79 + 0.40 * rush;
			curtain = mix(curtain, vec3(0.94, 0.99, 1.0), 0.68 * smoothstep(0.51, 0.89, rush));
			COLOR.rgb = mix(COLOR.rgb, mix(water, curtain, drop), channel.r);
		}
	} else if (pixel.x >= COAST.x && pixel.y >= COAST.y) {
		p = pixel - COAST;
		vec2 uv = p * unit;
		vec3 channel = textureLod(field, uv, 0.0).rgb;
		if (channel.r > 0.0) {
			// Perspective compresses the spacing and travel of distant waves.
			// Fade the motion and glints, leaving the colours of the islands intact.
			float near_view = smoothstep(42.0, 1080.0, p.y);
			float depth = 0.20 + 0.80 * near_view;
			float shore = channel.g * 192.0 - 48.0;
			float clearance = channel.b * 110.0;
			float beach = 1.0 - smoothstep(15.0, 82.0, shore);
			float reef = (1.0 - beach) * (1.0 - smoothstep(14.0, 88.0, clearance));
			float height = 2400.0 * log(1.0 + p.y / 420.0);
			vec2 wave = vec2(0.66 * p.x + height, p.x - height * 0.25);
			float breeze = current(wave, 636.0, 95.0, 7.0, 34.0, phase) - 0.5;
			float roll = wave.x * 0.047 + t * 4.0 + 2.1 * breeze;
			wave.x += 13.0 * breeze + 4.0 * sin(wave.y * 0.052 + t);
			float chop = current(wave, 492.0, 33.0, 17.0, 81.0, phase) - 0.5;
			float small = current(wave, 396.0, 13.0, 39.0, 194.0, phase) - 0.5;
			float light = 0.46 * chop + 0.36 * small + 0.18 * breeze;
			vec2 offset = vec2(3.2 * cos(roll) + 3.7 * chop, 2.1 * cos(roll) + 2.7 * small);
			offset *= depth * smoothstep(-10.0, 9.0, shore) * mix(0.35, 1.0, smoothstep(1.0, 28.0, clearance));
			float foam = 0.0;
			if (beach > 0.0 || reef > 0.0) {
				vec2 dx = vec2(12.0 * unit.x, 0.0);
				vec2 dy = vec2(0.0, 12.0 * unit.y);
				vec2 gx = distances(uv + dx) - distances(uv - dx);
				vec2 gy = distances(uv + dy) - distances(uv - dy);
				vec2 seaward = vec2(gx.x, gy.x);
				seaward /= max(24.0, length(seaward));
				vec2 outward = vec2(gx.y, gy.y * 0.5);
				outward /= max(22.0, length(outward));
				float tide = t * 3.0 + 0.016 * p.y + 0.76 * breeze;
				float wash = (8.0 * sin(tide) - 1.5 * sin(2.0 * tide)) * beach;
				wash *= smoothstep(-24.0, -7.0, shore) * smoothstep(0.0, 20.0, clearance);
				float pulse = t * 4.0 - 0.135 * clearance + 0.02 * p.y + breeze;
				offset += depth * (wash * seaward + 3.0 * outward * reef * sin(pulse));
				float lace = 1.0 - smoothstep(0.7, 3.4, abs(shore + wash + 4.5 * chop - 2.0));
				foam = beach * lace * (0.38 + 0.31 * small);
				foam += 0.34 * reef * smoothstep(0.31, 0.74, COLOR.g) * smoothstep(0.6, 1.05, cos(pulse) + chop) * smoothstep(0.0, 0.33, light);
			}
			offset *= channel.r;
			float safe = textureLod(field, uv + offset * unit, 0.0).r;
			vec3 paint = mix(COLOR.rgb, textureLod(TEXTURE, UV + offset * TEXTURE_PIXEL_SIZE, 0.0).rgb, safe);
			float wet = smoothstep(-12.0, 4.0, shore);
			paint *= 1.0 + (0.062 * sin(roll) + 0.18 * light) * wet;
			float gleam = 0.42 * smoothstep(0.24, 0.44, light + 0.06 * sin(roll));
			paint = mix(paint, vec3(0.91, 1.0, 1.0), foam + gleam * wet);
			COLOR.rgb = mix(COLOR.rgb, paint, channel.r * depth);
		}
	}

	vec3 bank = textureLod(valley, UV, 0.0).rgb;
	if (bank.r > 0.001) {
		float mist_time = fract(0.5 * TIME / PERIOD);
		vec3 air = cloud_shape(pixel + vec2(0.08 * pixel.y, 0.0), mist_time);
		// Distant islands and the narrow banks behind the gate are quieter.
		float foreground = smoothstep(820.0, 1510.0, pixel.y);
		float strength = mix(pixel.x < 940.0 ? 0.86 : 0.69, 1.0, foreground);
		float f = fract(mist_time * 6.0 + 0.08 * sin(pixel.y * 0.028));
		vec2 drift = vec2(38.0, -4.0) * strength;
		vec2 a = UV + (drift * (0.5 - f) + vec2(0.0, air.z * 0.56)) * TEXTURE_PIXEL_SIZE;
		vec2 b = a + (f < 0.5 ? -0.5 : 0.5) * drift * TEXTURE_PIXEL_SIZE;
		// Keep the pine silhouettes stationary even as the cloud texture rolls past.
		vec3 base = COLOR.rgb;
		vec3 first = mix(base, textureLod(TEXTURE, a, 0.7).rgb, textureLod(valley, a, 0.0).b);
		vec3 second = mix(base, textureLod(TEXTURE, b, 0.7).rgb, textureLod(valley, b, 0.0).b);
		vec3 veil = mix(first, second, 0.5 + 0.5 * cos(TAU * f));
		vec3 mist = mist_color(base, veil, air, bank.g, vec3(0.18, 0.125, 0.075), 0.73);
		COLOR.rgb = mix(base, mist, bank.r * strength);
	}
}
