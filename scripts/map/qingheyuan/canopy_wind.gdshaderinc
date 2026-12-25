// Shared by leaves, branches and occlusion. xy = local UV shift, z = lighting.
uniform bool foliage_motion = true;
vec3 canopy_wind(vec2 uv, vec2 pixel, float phase_in, float flex) {
	if (!foliage_motion) return vec3(0.0);
	vec2 p = uv / (pixel * 1.75);
	float a = TAU * phase_in;
	// Each breeze reaches the crowns a little later along the lane.
	float lane = p.x + .26 * p.y;
	float swell = sin(3. * a - .0084 * lane + .54 * sin(a + .014 * p.y));
	float strength = .34 + .66 * smoothstep(-.92, .91, swell);
	float bough = sin(.048 * p.x + .081 * p.y) + .68 * cos(.092 * p.x - .074 * p.y);
	float lag = .016 * lane + .53 * bough;
	float sway = sin(5. * a - lag + .48 * sin(2. * a - .012 * lane));
	float recoil = sin(8. * a - 1.31 * lag + .7);
	// Short strokes follow the tips rather than moving the whole crown in unison.
	float cluster = sin(.19 * p.x - .095 * p.y) + cos(.162 * p.y + .102 * p.x);
	float flutter = sin(13. * a - .048 * lane + cluster + .61 * bough);
	float tilt = cos(9. * a - .033 * lane + bough - .68 * cluster);
	float push = strength * (1.03 + 1.42 * sway + .36 * recoil + .35 * flutter);
	push += .30 * sway - .45;
	float lift = strength * (.62 * cos(5. * a - lag) + .42 * tilt + .16 * flutter);
	vec2 drift = flex * vec2(push, lift + .14 * push);
	float glint = flex * strength * (.038 * tilt + .021 * flutter);
	return vec3(pixel * 1.75 * drift, glint);
}
