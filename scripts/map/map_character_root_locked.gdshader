shader_type canvas_item;
render_mode unshaded;

uniform bool locked = false;
uniform float orb_diameter = 200.0;
// Local pixel centers, radius and enabled flag for the seven baked-in orbs.
uniform vec4 locked_regions[7];
varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float amount = 0.0;
	if (locked) {
		float radius = orb_diameter * 0.48;
		amount = 1.0 - smoothstep(radius - 2.0, radius, distance(local_position, vec2(orb_diameter * 0.5)));
	}
	for (int i = 0; i < 7; i++) {
		vec4 region = locked_regions[i];
		if (region.w > 0.5) {
			float distance_from_center = distance(local_position, region.xy);
			// Stop at the orb edge; leave surrounding diagram lines and glows intact.
			amount = max(amount, 1.0 - smoothstep(region.z - 2.0, region.z, distance_from_center));
		}
	}
	float grey = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR.rgb = mix(COLOR.rgb, vec3(grey * 0.72), amount);
}
