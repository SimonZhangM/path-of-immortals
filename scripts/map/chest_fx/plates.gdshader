shader_type canvas_item;
render_mode unshaded;
uniform sampler2D closed : source_color, filter_linear_mipmap;
uniform sampler2D opened : source_color, filter_linear_mipmap;
uniform float opening = 0.;
uniform float draw_width;
uniform vec2 hinge;
uniform vec2 far_hinge;
uniform vec2 tip;
uniform float direction;
uniform float thickness;
uniform float art_size;
varying float local_x;
void vertex() {
	local_x = VERTEX.x / draw_width;
}
void fragment() {
	vec2 p = UV*art_size;
	// The wooden floor and box front appear from underneath the rising lid.
	float line = hinge.y + (p.x-hinge.x)*(far_hinge.y-hinge.y)/(far_hinge.x-hinge.x);
	float lower = smoothstep(-3.,2.,p.y-line);
	float height = max(0.,far_hinge.y-p.y);
	float border = far_hinge.x + height*(tip.x-far_hinge.x)/max(1.,far_hinge.y-tip.y);
	float side = smoothstep(1.,5.,direction*(p.x-border))*smoothstep(-thickness,-.76*thickness,p.y-line);
	float reveal = max(smoothstep(.87,.99,opening),max(side*smoothstep(.01,.12,opening),lower*smoothstep(.10,.22,opening)));
	vec4 c = mix(texture(closed,UV),texture(opened,UV),reveal);
	COLOR = vec4(c.rgb,c.a*(1.-smoothstep(.90,1.,local_x)));
}
