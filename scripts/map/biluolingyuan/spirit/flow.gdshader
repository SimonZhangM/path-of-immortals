shader_type canvas_item;
render_mode unshaded,blend_add;
uniform float age;
varying vec2 pixel;
varying vec4 route;
void vertex(){
	pixel=VERTEX+vec2(1080.,0.);
	route=COLOR;
}
void fragment(){
	vec3 ink=texture(TEXTURE,pixel*TEXTURE_PIXEL_SIZE).rgb;
	float emerald=smoothstep(.008,.105,ink.g-ink.r)*smoothstep(.04,.23,ink.b);
	float distance_across=abs(UV.y);
	float v=route.g*55.+50.;
	float along=UV.x-v*age+route.r*296.;
	float h=mod(along+162.,282.)-162.;
	float spine=exp(-distance_across*distance_across*61.);
	float glow=exp(-distance_across*distance_across*4.9);
	float kernel=exp(-h*h*.017);
	float tail=exp(-h*h*(h<0.?.00061:.0044));
	float narrow=exp(-h*h*.00025);
	float scintillation=.84+.16*sin(5.*age+route.r*16.+UV.x*.09);
	vec3 aura=vec3(.06,.92,.24)*glow*(.05+.28*tail+.12*narrow);
	vec3 core=vec3(.70,1.,.53)*spine*(.026+.62*tail+.55*kernel);
	// Keep the soft halo on the edges of the bark. The bright line stays inside.
	vec3 light=aura*(.24+.76*emerald)+core*emerald;
	float c=route.a*route.b*scintillation;
	COLOR=vec4(light,c);
}
