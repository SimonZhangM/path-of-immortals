// Upper RG encodes the transverse coordinate, B the water mask.
// Lower RG encodes upstream distance, B the local wake or cascade.
uniform sampler2D field : filter_linear, repeat_disable;
const vec2 UNPACK = vec2(256.0, 1.0) / 65535.0 * 255.0;

#ifndef RIVER_TIME
#define RIVER_TIME TIME
#endif

float transverse(vec2 uv) {
	return dot(textureLod(field, uv, 0.0).rg, UNPACK) * 512.0;
}

// Carry the painted whitewater downstream on two overlapping passes.
// Reject samples crossing a bank or bridge, including along narrow bends.
vec3 advect(vec2 flow_uv, vec2 direction, vec2 unit, float clock) {
	float f = fract(clock);
	vec2 step_px = direction * ((f - 0.5) * 24.0);
	float weight = textureLod(field, flow_uv + step_px * unit, 0.0).b;
	weight *= textureLod(field, flow_uv + step_px * unit * 0.5, 0.0).b;
	weight *= 0.5 - 0.5 * cos(TAU * f);
	return vec3(step_px, weight);
}

void fragment() {
	vec2 size = vec2(textureSize(field, 0));
	vec2 unit = 1.0 / size;
	vec2 uv = (UV / TEXTURE_PIXEL_SIZE - vec2(0.0, TOP)) * unit;
	if (uv.y >= 0.0 && uv.y < 0.5) {
		vec3 channel = textureLod(field, uv, 0.0).rgb;
		if (channel.b > 0.0) {
			vec3 path = textureLod(field, uv + vec2(0.0, 0.5), 0.0).rgb;
			float along = dot(path.rg, UNPACK) * 8192.0;
#ifdef RIVER_DISTANCE_FADE
			channel.b *= river_visibility(along);
#endif
			float stream = dot(channel.rg, UNPACK) * 512.0;
			float phase = fract(RIVER_TIME / PERIOD);
			float wake = path.b;
#ifdef WATERFALLS
			wake = min(path.b * 2.5, 1.0);
			if (path.b > 0.5) {
				COLOR.rgb = mix(COLOR.rgb, cascade(COLOR.rgb, vec2(along, stream), phase, path.b), channel.b);
			} else
#endif
			{
				float dx = transverse(uv + vec2(unit.x, 0.0)) - transverse(uv - vec2(unit.x, 0.0));
				float dy = transverse(uv + vec2(0.0, unit.y)) - transverse(uv - vec2(0.0, unit.y));
				vec2 tangent = vec2(dy, -dx) / max(length(vec2(dx, dy)), 0.25);
				RiverSurface water = river_surface(tangent, along, stream, channel.b, wake, phase);
				vec3 body = light_river(textureLod(TEXTURE, UV + water.offset * TEXTURE_PIXEL_SIZE, 0.0).rgb, water);
				// Offset neighbouring ripples slightly so the whole river never resets at once.
				float clock = phase * 16.0 + 0.22 * sin(stream * 0.18 + along * 0.013);
				vec3 a = advect(uv, tangent, unit, clock);
				vec3 b = advect(uv, tangent, unit, clock + 0.5);
				vec3 carried = textureLod(TEXTURE, UV + a.xy * TEXTURE_PIXEL_SIZE, 0.0).rgb * a.z
					+ textureLod(TEXTURE, UV + b.xy * TEXTURE_PIXEL_SIZE, 0.0).rgb * b.z;
				body = body * (1.0 - CARRY * (a.z + b.z)) + CARRY * carried;

				body = river_sheen(body, vec2(along, stream), phase);

				// Keep the dark arches in shade even as flecks pass through them.
				float shade = smoothstep(0.15, 0.55, COLOR.g);
				COLOR.rgb = mix(COLOR.rgb, body, channel.b * mix(0.40, 1.0, shade));
			}
		}
	}

#ifdef CLIFF_WATERFALLS
	COLOR.rgb = cliff_waterfalls(COLOR.rgb, UV / TEXTURE_PIXEL_SIZE, fract(RIVER_TIME / PERIOD));
#endif

#ifdef VALLEY_MIST
	// The town only stores the upper part of its mask. Both are in source pixels.
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec2 mask_size = vec2(textureSize(valley, 0));
	if (px.y < mask_size.y) {
		vec3 bank = textureLod(valley, px / mask_size, 0.0).rgb;
		if (bank.r > 0.001) {
			float t = fract(0.5 * RIVER_TIME / PERIOD);
			vec2 wind_pos, drift;
			float strength;
			valley_wind(px, wind_pos, drift, strength);
			vec3 air = cloud_shape(wind_pos, t);
			float f = fract(6.0 * t + 0.07 * sin(wind_pos.y * 0.035));
			vec2 a = UV + (drift * (0.5 - f) + vec2(0.0, air.z * 0.54)) * TEXTURE_PIXEL_SIZE;
			vec2 b = a + (f < 0.5 ? -0.5 : 0.5) * drift * TEXTURE_PIXEL_SIZE;
			vec2 mask_scale = TEXTURE_PIXEL_SIZE * mask_size;
			vec3 base = COLOR.rgb;
			vec3 first = mix(base, textureLod(TEXTURE, a, 0.7).rgb, textureLod(valley, a / mask_scale, 0.0).b);
			vec3 second = mix(base, textureLod(TEXTURE, b, 0.7).rgb, textureLod(valley, b / mask_scale, 0.0).b);
			vec3 veil = mix(first, second, 0.5 + 0.5 * cos(TAU * f));
			vec3 mist = mist_color(base, veil, air, bank.g, vec3(0.20, 0.15, 0.10), 0.76);
			COLOR.rgb = mix(base, mist, bank.r * strength);
		}
	}
#endif
}
