shader_type canvas_item;
render_mode unshaded;
uniform float age = 0.0;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	vec2 p = UV * vec2(1672.,941.);
	float t = age * 0.785398;
	// Small, local changes to illumination only. The fox and shoreline stay still.
	float lamp = exp(-length(p - vec2(968.,600.))/39.);
	c += vec3(1.,.58,.16)*lamp*(.17+.11*sin(5.*t)+.03*sin(12.*t));
	float water = smoothstep(358.,399.,p.y)*(1.-smoothstep(493.,550.,p.y))
			*smoothstep(810.,860.,p.x)*(1.-smoothstep(1130.,1250.,p.x));
	water += smoothstep(714.,798.,p.y)*smoothstep(842.,935.,p.x)*(1.-smoothstep(1050.,1140.,p.x));
	float flicker = sin(t*4.0+0.26*p.y+sin(p.x*.05+t*2.))*sin(t*2.+0.045*p.x+0.62*p.y);
	c += water * smoothstep(.32,.84,c.r) * flicker * vec3(.25,.18,.105);
	float tail = exp(-length(p-vec2(271.+54.*sin(2.*t),491.-32.*sin(2.*t)))/27.);
	c += vec3(.16,1.,.86)*tail*(.11+.09*sin(3.*t));
	c *= 1.0 - .50*smoothstep(712.,858.,p.y)*(1.-smoothstep(140.,310.,abs(p.x-639.)));
	vec2 ridge = (p-vec2(1492.,799.))/vec2(177.,83.);
	c *= 1.0 - .73*exp(-dot(ridge,ridge));
	COLOR = vec4(c,1.);
}
