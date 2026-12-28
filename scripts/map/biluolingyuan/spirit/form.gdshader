shader_type canvas_item;
render_mode unshaded;
uniform float assembly;
uniform float actor_scale;
uniform sampler2D grain: filter_linear, repeat_enable;
varying vec2 pixel;
void vertex(){
	pixel=VERTEX*actor_scale;
}
void fragment(){
	vec2 p=pixel;
	float speckle=textureLod(grain,p/vec2(500.,864.),0.).r;
	float veil=textureLod(grain,p/vec2(1169.,2070.),0.).r;
	float s=assembly;
	float h=clamp(-p.y*.01025,0.,1.);
	float d=.43*speckle+.26*veil+.31*h;
	float opacity=smoothstep(.02,.39,s-.21*d);
	float change=smoothstep(.26,.92,s-.13*(d-.5));
	float lift=1.-smoothstep(.2,.76,s);
	float highlight=exp(-pow(abs(s-.16-.56*h-.14*speckle)*8.,2.));
	vec3 light=vec3(.22,.94,.54)+vec3(.58,.34,.33)*highlight;
	vec3 tint=mix(COLOR.rgb,light,.89);
	COLOR.rgb=mix(tint,COLOR.rgb,change);
	COLOR.a*=opacity*(1.-.34*lift);
}
