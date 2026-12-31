shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float seconds;
float sweep(vec2 pixel, float offset, vec2 axis) {
	return clamp(dot(pixel-vec2(offset,0.),axis)/dot(axis,axis),0.,1.);
}

void fragment() {
	float front = (seconds-.73)*930./1.94-52.;
	vec2 p = UV*vec2(790.,338.);
	float ramp = sweep(p,front-140.,vec2(255.,42.));
	float reveal = 1.-.318*min(1.,ramp/.46)-.682*max(0.,(ramp-.46)/.54);
	float edge = sweep(p,front-147.,vec2(196.,34.));
	float gleam = max(0.,min(edge/.65,(1.-edge)/.35));
	float a = COLOR.a*reveal*smoothstep(.56,1.2,seconds);
	COLOR = vec4((COLOR.rgb+vec3(1.,.87,.62)*.68*gleam)*a,a);
}
