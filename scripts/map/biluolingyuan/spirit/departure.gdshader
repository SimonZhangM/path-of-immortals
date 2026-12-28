shader_type canvas_item;
render_mode unshaded;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float progress;
uniform float actor_scale;
varying vec2 local;
void vertex(){
	local=VERTEX*actor_scale;
}
void fragment(){
	// Work in map pixels from the feet, independent of atlas frame packing.
	vec2 p=local;
	float noise=textureLod(grain,p/vec2(988.,1376.),0.).r-.5;
	float grit=textureLod(grain,p/vec2(276.,427.),0.).r-.5;
	float edge=mix(22.,-127.,progress)-p.y+noise*16.+grit*5.+4.*sin(.14*p.x+progress*5.);
	float rim=(1.-smoothstep(-1.,14.,edge))*smoothstep(0.,.19,progress);
	float jade=(1.-smoothstep(1.,41.,edge))*smoothstep(0.,.22,progress);
	// Transmute the full silhouette before the trailing edge passes the torso.
	float spirit=smoothstep(.035,.43,progress);
	vec3 body=mix(COLOR.rgb,vec3(.17,1.,.63),max(jade*.58,spirit*.86));
	COLOR.rgb=mix(body,vec3(.89,1.,.75),rim)+vec3(.13,.36,.15)*jade;
	COLOR.a*=smoothstep(-7.,4.5,edge)*(1.-.68*smoothstep(.25,.8,progress));
}
