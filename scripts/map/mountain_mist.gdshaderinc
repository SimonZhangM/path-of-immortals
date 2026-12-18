// R limits the effect to mountain passes. G marks mist, B excludes trees and rock edges from displaced samples.
uniform sampler2D valley : filter_linear, repeat_disable;

// Two banks of mist drift independently along the mountainsides. The rising
// edge catches the light, the shadowed underside dissolves into the valley.
// The wind crosses negative lattice coordinates. Wrap once in integer
// space so both sides of each join use precisely the same noise texel.
float cloud_noise(vec2 p, float width, float height, float cells, float seed, float t) {
	vec2 q = vec2((p.x / width + t) * cells, p.y / height + seed);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	int count = int(cells);
	int left = (int(floor(q.x)) + 32 * count) % count;
	int right = (left + 1) % count;
	float row = (floor(q.y) + 0.5 + f.y) / 256.0;
	float l = textureLod(randoms, vec2((float(left) + 0.5) / 256.0, row), 0.0).r;
	float r = textureLod(randoms, vec2((float(right) + 0.5) / 256.0, row), 0.0).r;
	return mix(l, r, f.x);
}

vec3 cloud_shape(vec2 pixel, float t) {
	vec2 q = vec2(-pixel.x, pixel.y);
	float roll = cloud_noise(q, 294.0, 88.0, 4.0, 94.0, t) - 0.5;
	float wind = cloud_noise(q, 186.0, 41.0, 5.0, 11.0, t) - 0.5;
	q.y += 51.0 * roll + 21.0 * wind;
	q.x += 28.0 * wind;
	float crest = cloud_noise(q, 234.0, 24.0, 8.0, 181.0, t) - 0.5;
	q.y += 13.0 * crest;
	float wisp = cloud_noise(q, 268.0, 11.0, 17.0, 138.0, t) - 0.5;
	float eddy = cloud_noise(q, 285.0, 5.0, 39.0, 202.0, t) - 0.5;
	float bulk = 0.56 * roll + 0.33 * wind + 0.34 * crest + 0.17 * wisp + 0.085 * eddy;
	float light = cloud_noise(q - vec2(3.0, 8.0), 234.0, 24.0, 8.0, 181.0, t);
	return vec3(bulk, (crest + 0.5 - light) + 0.4 * wisp + 0.15 * eddy, 28.0 * wind + 9.0 * crest);
}

vec3 mist_color(vec3 base, vec3 veil, vec3 air, float fog, vec3 shadow, float opacity) {
	float clear = 1.0 - smoothstep(-0.32, 0.07, air.x);
	vec3 mist = mix(base, veil, fog * 0.86);
	mist -= shadow * fog * clear;
	float density = smoothstep(-0.12, 0.35, air.x + 0.065 * fog);
	vec3 cloud = vec3(0.86, 0.93, 1.0) + vec3(0.32, 0.23, 0.14) * air.y;
	cloud += vec3(0.19, 0.15, 0.08) * air.x;
	return mix(mist, cloud, opacity * density);
}
