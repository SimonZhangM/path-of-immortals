shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// The river crosses the map diagonally. Slide each row into a 1168 px strip.
// Upper RG: transverse distance, B: coverage. Lower RG: upstream distance,
// B: direction in [0, .48] or falling water through impact in [.55, 1].
uniform sampler2D field : filter_linear, repeat_disable;
const vec2 UNPACK = vec2(256.0, 1.0) / 65535.0 * 255.0;

vec2 field_uv(vec2 pixel) {
	pixel.x -= clamp(2.0 * (1455.5 - pixel.y), 0.0, 1143.0);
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
		vec3 channel = textureLod(field, uv, 0.0).rgb;
		if (channel.b > 0.0) {
			vec3 path = textureLod(field, uv + vec2(0.0, 0.5), 0.0).rgb;
			vec2 p = vec2(dot(path.rg, UNPACK) * 4096.0, dot(channel.rg, UNPACK) * 640.0 - 320.0);
			float phase = fract(TIME / PERIOD);
			bool falling = path.b > 0.515;
			float angle = path.b * (PI / 0.48);
			vec2 upstream = -vec2(cos(angle), sin(angle));
			float clock = 16.0 * phase + 0.17 * sin(p.y * 0.17 + p.x * 0.013);
			float stride = 23.0;
			if (falling) {
				// The main curtain widens and accelerates down the cliff.
				bool main_fall = pixel.y < 572.0;
				float tilt = main_fall ? mix(0.29, 0.06, smoothstep(125.0, 405.0, pixel.y))
					: (pixel.y > 909.0 && pixel.y < 1024.0 ? -0.17 : 0.27);
				upstream = normalize(vec2(tilt, -1.0));
				clock = 48.0 * phase + 0.09 * sin(0.21 * p.y);
				stride = main_fall ? mix(26.0, 48.0, smoothstep(112.0, 451.0, pixel.y)) : 24.0;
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
				// The deep pool slows the current. Low ripples spread from the impact
				// and disappear before reaching the shallow bed and downstream shelves.
				vec2 delta = (pixel - vec2(1752.0, 542.0)) * vec2(1.0, 2.35);
				float radius = length(delta);
				float pool = 1.0 - smoothstep(250.0, 480.0, radius);
				float crest = cos(radius * 0.195 - phase * TAU * 12.0 + 0.8 * sin(p.y * 0.11));
				float wake = 1.0 - smoothstep(40.0, 222.0, radius);
				RiverSurface water = river_surface(upstream, p.x, p.y, channel.b, wake, phase);
				vec2 offset = water.offset + vec2(0.0, 0.92 * crest * pool);
				body = light_river(textureLod(TEXTURE, UV + offset * TEXTURE_PIXEL_SIZE, 0.0).rgb, water);
				body = body * (1.0 - 0.62 * (a.z + b.z)) + 0.62 * moving;
				body = mix(body, vec3(0.89, 1.0, 1.0), 0.15 * pool * smoothstep(0.68, 1.0, crest));
			}
			COLOR.rgb = mix(COLOR.rgb, body, channel.b);
		}
	}
}
