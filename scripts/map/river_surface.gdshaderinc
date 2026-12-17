// Noise and lighting shared by regional rivers. Both coordinates are in
// source pixels. "along" increases upstream, "stream" labels each flow line.
uniform sampler2D randoms : filter_linear, repeat_enable;
const float PERIOD = 12.0;

// Positive phase advects each band downstream. Wrap the last cell
// back to the first so the noise is continuous through the end of the loop.
float current(vec2 p, float width, float height, float cells, float seed, float cycle) {
	vec2 q = vec2((p.x / width + cycle) * cells, p.y / height + seed);
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = vec2(mod(i.x, cells), i.y) + vec2(0.5, 0.5 + f.y);
	vec2 b = vec2(mod(i.x + 1.0, cells) + 0.5, a.y);
	return mix(textureLod(randoms, a / 256.0, 0.0).r, textureLod(randoms, b / 256.0, 0.0).r, f.x);
}

// Keep TEXTURE in fragment(). The headless shader compiler cannot pass
// a built-in sampler to a helper function.
struct RiverSurface {
	vec2 offset;
	float gain;
	vec3 highlight;
	float glint;
};

RiverSurface river_surface(vec2 tangent, float along,
		float stream, float open_water, float wake, float cycle) {
	float t = cycle * TAU;
	vec2 cross_flow = vec2(-tangent.y, tangent.x);
	vec2 p = vec2(along, stream);
	float swell = current(p, 336.0, 17.0, 6.0, 13.0, cycle) - 0.5;
	float shift = current(p, 432.0, 9.0, 13.0, 69.0, cycle) - 0.5;
	p.y += 6.5 * swell + 2.8 * shift + 0.75 * sin(0.12 * stream + 0.035 * along + 2.0 * t);
	p.x += 9.0 * shift + 5.0 * sin(p.y * 0.24 + 0.017 * along + t);
	float layer = current(p, 396.0, 5.0, 11.0, 115.0, cycle);
	float ripple = current(p, 432.0, 2.7, 25.0, 168.0, cycle);
	float small = current(p, 504.0, 1.7, 53.0, 40.0, cycle);
	float drift = current(p, 276.0, 4.6, 8.0, 201.0, cycle);
	float n = layer * 0.50 + ripple * 0.33 + small * 0.17;

	// Limit refraction in the shallows so submerged stones stay readable.
	vec2 delta = tangent * (3.4 * shift + 2.3 * swell + 1.9 * (ripple - 0.5))
		+ cross_flow * (2.5 * (n - 0.5) + 1.3 * shift);
	delta *= mix(0.34, 1.46, open_water);
	float sun = smoothstep(0.38, 0.84, drift + 0.20 * swell);
	float line = 1.0 - smoothstep(0.013, 0.100, abs(n - 0.64));
	float fleck = smoothstep(0.74, 0.88, ripple * 0.49 + small * 0.32 + layer * 0.19);
	float bright = smoothstep(0.54, 0.80, n);
	float strand = 1.0 - smoothstep(0.008, 0.084, abs(layer * 0.72 + ripple * 0.28 - 0.5));
	float froth = (0.06 + 0.54 * wake) * strand * smoothstep(0.33, 0.74, small * 0.35 + drift * 0.65);

	// Broken highlights follow the channel independently of the fine ripples.
	vec2 reach = vec2(along, stream + 3.5 * swell + 2.1 * shift + 0.6 * (small - 0.5));
	float broken = current(reach, 480.0, 9.5, 18.0, 82.0, cycle);
	float curl = current(reach, 480.0, 10.0, 7.0, 213.0, cycle);
	float crest = abs(fract((reach.y + 7.0 * curl + 1.2 * ripple) / 15.4) - 0.5);
	float silver = (1.0 - smoothstep(0.013, 0.112, crest)) * smoothstep(0.57, 0.85, broken);
	float glint = line * (0.028 + 0.21 * sun + 0.11 * wake) + fleck * (0.43 + 0.54 * sun)
		+ froth + silver * (0.52 + 0.30 * wake);
	float gain = 1.0 + 0.105 * swell + 0.07 * (ripple - 0.5) + 0.14 * (layer - 0.5);
	vec3 highlight = vec3(0.095, 0.16, 0.17) * bright * (0.4 + sun);
	return RiverSurface(delta, gain, highlight, glint);
}

vec3 light_river(vec3 base, RiverSurface water) {
	float light = smoothstep(0.13, 0.56, base.g);
	return mix(base * water.gain + water.highlight, vec3(0.92, 1.0, 0.99), clamp(water.glint * light, 0.0, 0.94));
}
