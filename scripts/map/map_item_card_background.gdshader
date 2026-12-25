shader_type canvas_item;
render_mode unshaded;

uniform vec2 panel_size = vec2(132.0, 197.0);
uniform vec4 source_region = vec4(0.09375, 0.0625, 0.8125, 0.875);
uniform float corner_radius = 10.0;
uniform float line_width = 2.0;
uniform vec4 line_color : source_color = vec4(0.647, 0.647, 0.647, 1.0);
uniform bool selected = false;
uniform bool jade = false;
uniform float focus_time = 1.0;
uniform vec4 selection_color : source_color = vec4(0.85, 0.85, 0.85, 1.0);
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec2 point = UV * panel_size;
	float radius = min(corner_radius, min(panel_size.x, panel_size.y) * 0.5);
	vec2 q = abs(point - panel_size * 0.5) - (panel_size * 0.5 - vec2(radius));
	float distance_to_edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float pixel_width = max(fwidth(distance_to_edge), 0.001);
	float outer_coverage = clamp(0.5 - distance_to_edge / pixel_width, 0.0, 1.0);
	float inner_coverage = clamp(0.5 - (distance_to_edge + line_width) / pixel_width, 0.0, 1.0);
	vec2 coords = source_region.xy + UV * source_region.zw;
	if (jade) {
		coords = clamp(coords,source_region.xy + .5*TEXTURE_PIXEL_SIZE,
			source_region.xy + source_region.zw - .5*TEXTURE_PIXEL_SIZE);
	}
	vec4 backing = texture(TEXTURE,coords);
	// Sample only authored interior artwork. A single analytic rounded mask
	// clips its corners and draws the independent inward 2px rarity stroke.
	COLOR = mix(selected ? selection_color : line_color, backing, inner_coverage) * vertex_tint;
	if (selected && focus_time < 1.0) {
		vec2 rel = UV - .5;
		float pulse = sin(PI * pow(focus_time,.71));
		float angle = atan(rel.y,rel.x) + .75*PI - focus_time*TAU;
		float glint = pow(max(0.,cos(angle)),18.) * pulse;
		float d = max(-distance_to_edge,0.0);
		float h = length(UV*vec2(176.,210.)-vec2(88.)) - (16.+102.*pow(focus_time,.69));
		vec3 pearl = mix(line_color.rgb,vec3(1.,.964,.84),.64);
		COLOR.rgb += pearl * ((.28*glint+.064*pulse)*exp(-d*.14)+.46*glint*(1.-inner_coverage));
		COLOR.rgb += mix(line_color.rgb,pearl,.31)*.145*pulse*exp(-abs(h)*.08)*(1.0-smoothstep(.73,.85,UV.y));
	}
	COLOR.a *= outer_coverage;
}
