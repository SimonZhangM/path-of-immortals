// Colour thresholds at pale paving/leaf boundaries leave a static second edge.
// Move both sides of thin outlines coherently, with zero motion at the trunk.
// For the same pixel the background and occluder sample the same texel.
float crown_zone(vec2 p, vec2 centre, vec2 half_size) {
	vec2 m = smoothstep(half_size,half_size+vec2(13.),abs(p-centre));
	return 1.-max(m.x,m.y);
}
float continuous_leaf(vec2 p) {
	float zone = crown_zone(p,vec2(1628.,1009.),vec2(80.,55.));
	zone = max(zone,crown_zone(p,vec2(2338.,1100.),vec2(69.,52.)));
	zone = max(zone,crown_zone(p,vec2(829.,1330.),vec2(44.,28.)));
	zone = max(zone,crown_zone(p,vec2(2154.,628.),vec2(155.,69.)));
	return zone;
}
float crown_flex(vec2 p, float flex, float coherence, float weight) {
	float lower = smoothstep(998.,1028.,p.y);
	float stem = (1.-smoothstep(4.,22.,abs(p.x-1638.))) * lower;
	float falloff = smoothstep(956.,970.,p.y);
	float pin = mix(1.,falloff*(1.-.86*stem),crown_zone(p,vec2(1628.,1009.),vec2(80.,55.)));
	return flex*mix(.35+.65*weight,.57*pin,coherence);
}

// Protect dark wood, the wishing tree's vermilion ribbons and the blue water
// behind the willows. Blossom heads keep their light pink/ivory highlights.
float leaf_or_petal(vec3 c, float flowering) {
	float leaf = smoothstep(.01,.09,c.g - c.b) * smoothstep(-.055,.025,c.g - c.r);
	float tip = smoothstep(.06,.18,c.g - c.r) * smoothstep(-.04,.065,c.g - c.b);
	float flower = smoothstep(.36,.64,c.b) * smoothstep(-.10,.04,c.r - c.b) * smoothstep(.44,.72,c.r);
	return max(max(leaf,tip),flower * flowering);
}
