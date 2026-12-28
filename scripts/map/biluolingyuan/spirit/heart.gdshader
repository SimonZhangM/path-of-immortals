shader_type canvas_item;
render_mode unshaded;
uniform float age;
void fragment(){
	vec2 p=UV/TEXTURE_PIXEL_SIZE-vec2(1080.,0.);
	vec3 paint=COLOR.rgb;
	float green=smoothstep(.015,.132,paint.g-paint.r)*smoothstep(-.06,.14,paint.b-paint.r+.065)
		*smoothstep(.23,.63,paint.g)*smoothstep(.2,.48,paint.b);
	float west=smoothstep(79.,120.,p.x);
	float end_fade=smoothstep(59.,102.,p.y)*(1.-smoothstep(590.,615.,p.y));
	float right=1.-smoothstep(460.,501.,p.x);
	float lane=p.y-.52*p.x+7.*sin(p.x*.04+p.y*.015);
	float body=.5+.5*sin(.034*lane+1.39*age+.58*sin(.09*p.x-1.23*age));
	float beat=.5+.5*sin(age*1.12-.011*lane);
	// Saturate only the cool translucent channels, preserving the wood grain.
	vec3 cool=paint*vec3(.46,.82,.74)+vec3(.0,.047,.004);
	vec3 bright=paint*vec3(.92,1.08,.91)+vec3(.004,.085,.035);
	vec3 lit=mix(cool,bright,body*.54+beat*.35);
	COLOR=vec4(lit,green*west*end_fade*right);
}
