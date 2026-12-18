shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
#include "res://scripts/map/mountain_mist.gdshaderinc"

// Two-layer data texture. Top RG: stream coordinate, B: coverage,
// A: local slope. Bottom RG: path distance, B: heading or stage of the fall.
uniform sampler2D field : filter_linear, repeat_disable;
const vec2 UNPACK = vec2(256.0, 1.0) / 65535.0 * 255.0;

vec2 field_uv(vec2 pixel) {
	pixel.x -= 1040.0;
	return pixel / vec2(textureSize(field, 0));
}

// Interleave two moving copies of the painted highlights. Fade each out
// before it wraps and reject displaced samples on rocks or the bridge.
vec3 carry(vec2 pixel, vec2 upstream, float clock) {
	float f = fract(clock);
	vec2 offset = upstream * (f - 0.5);
	float weight = textureLod(field, field_uv(pixel + offset), 0.0).b;
	weight *= textureLod(field, field_uv(pixel + 0.5 * offset), 0.0).b;
	return vec3(offset, weight * (0.5 - 0.5 * cos(TAU * f)));
}

vec3 waterfall(vec3 paint, vec2 p, float zone, float phase) {
	float impact = smoothstep(0.55, 1.0, zone);
	float roll = current(p, 1320.0, 11.0, 24.0, 67.0, phase) - 0.5;
	p.y += roll * 3.0;
	float sheet = current(p, 1440.0, 4.5, 43.0, 8.0, phase);
	float jet = current(p, 1584.0, 1.9, 107.0, 150.0, phase);
	float rush = 0.58 * sheet + 0.42 * jet + 0.21 * roll;
	// Short, diverging flecks of foam at the bottom of each drop.
	vec2 pool = vec2(p.x + 0.23 * abs(p.y), p.y);
	float spray = current(pool, 620.0, 3.5, 103.0, 210.0, phase);
	float foam = current(pool, 492.0, 6.8, 57.0, 49.0, phase);
	float highlight = mix(rush, 0.48 * spray + 0.52 * foam, impact);
	vec3 body = paint * (0.97 + 0.47 * (highlight - 0.5));
	return mix(body, vec3(0.96, 0.99, 1.0), 0.76 * smoothstep(0.44, 0.86, highlight));
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec2 uv = field_uv(pixel);
	if (uv.x >= 0.0 && uv.x < 1.0) {
		vec4 channel = textureLod(field, uv, 0.0);
		if (channel.b > 0.0) {
			vec3 path = textureLod(field, uv + vec2(0.0, 0.5), 0.0).rgb;
			vec2 p = vec2(dot(path.rg, UNPACK) * 4096.0, dot(channel.rg, UNPACK) * 640.0 - 320.0);
			float phase = fract(0.5 * TIME / PERIOD);
			bool falling = path.b > 0.515;
			float angle = path.b * (PI / 0.48);
			vec2 upstream = -vec2(cos(angle), sin(angle));
			float clock = 16.0 * phase + 0.17 * sin(p.y * 0.17 + p.x * 0.013);
			float stride = 23.0;
			if (falling) {
				// Follow the bend at each ledge. Keep the distant drops restrained.
				float tilt = (channel.a - 0.5) * PI;
				upstream = -vec2(sin(tilt), cos(tilt));
				clock = 46.0 * phase + 0.09 * sin(0.21 * p.y);
				stride = mix(19.0, 32.0, smoothstep(260.0, 1760.0, pixel.y));
				stride *= 1.0 - 0.63 * smoothstep(0.55, 1.0, path.b);
			}
			vec3 a = carry(pixel, upstream * stride, clock);
			vec3 b = carry(pixel, upstream * stride, clock + 0.5);
			vec3 moving = textureLod(TEXTURE, UV + a.xy * TEXTURE_PIXEL_SIZE, 0.0).rgb * a.z
				+ textureLod(TEXTURE, UV + b.xy * TEXTURE_PIXEL_SIZE, 0.0).rgb * b.z;
			vec3 body;
			if (falling) {
				float strength = 1.0 - 0.60 * smoothstep(0.62, 0.98, path.b);
				vec3 painted = COLOR.rgb * (1.0 - strength * (a.z + b.z)) + strength * moving;
				body = waterfall(painted, p, path.b, phase);
			} else {
				float wake = 0.36;
				RiverSurface water = river_surface(upstream, p.x, p.y, channel.b, wake, phase);
				vec2 offset = water.offset;
				body = light_river(textureLod(TEXTURE, UV + offset * TEXTURE_PIXEL_SIZE, 0.0).rgb, water);
				body = body * (1.0 - 0.62 * (a.z + b.z)) + 0.62 * moving;
			}
			float proximity = smoothstep(220.0, 1630.0, pixel.y);
			float visibility = mix(0.62, 1.0, proximity);
			COLOR.rgb = mix(COLOR.rgb, body, channel.b * visibility);
		}
	}

	vec3 bank = textureLod(valley, UV, 0.0).rgb;
	if (bank.r > 0.001) {
		float t = fract(0.5 * TIME / PERIOD);
		vec3 air = cloud_shape(pixel, t);
		float strength = mix(0.65, 1.0, smoothstep(180.0, 1550.0, pixel.y)) + 0.17 * (1.0 - smoothstep(245.0, 500.0, pixel.y));
		float f = fract(t * 6.0 + 0.08 * sin(pixel.y * 0.028));
		vec2 drift = vec2(39.0, -4.5) * strength;
		vec2 a = UV + (drift * (0.5 - f) + vec2(0.0, air.z * 0.56)) * TEXTURE_PIXEL_SIZE;
		vec2 b = a + (f < 0.5 ? -0.5 : 0.5) * drift * TEXTURE_PIXEL_SIZE;
		// Keep the pine silhouettes stationary even as the cloud texture rolls past.
		vec3 base = COLOR.rgb;
		vec3 first = mix(base, textureLod(TEXTURE, a, 0.7).rgb, textureLod(valley, a, 0.0).b);
		vec3 second = mix(base, textureLod(TEXTURE, b, 0.7).rgb, textureLod(valley, b, 0.0).b);
		vec3 veil = mix(first, second, 0.5 + 0.5 * cos(TAU * f));
		vec3 mist = mist_color(base, veil, air, bank.g, vec3(0.21, 0.15, 0.09), 0.78);
		COLOR.rgb = mix(base, mist, bank.r * strength);
	}
}
