shader_type canvas_item;
render_mode unshaded,blend_add;
uniform float elapsed;
uniform sampler2D silk: filter_linear, repeat_enable;
void fragment(){
	float t=elapsed;
	vec2 p=vec2((UV.x-.5)*190.,(1.-UV.y)*208.-28.);
	float h=p.y;
	float descend=smoothstep(1.5,2.45,t);
	float focus=smoothstep(1.53,2.64,t);
	float fade=1.-smoothstep(2.42,3.35,t);
	float pulse=exp(-pow(abs(t-2.37)*4.3,2.));
	float x=p.x+(3.-focus)*sin(.066*h+t*3.);
	float envelope=exp(-x*x/(1970.-1210.*focus));
	float width=50.-36.*focus+sin(.048*h+4.*t)*5.;
	float strands=exp(-pow(abs(abs(x)-width)*.19,2.));
	// Keep the upper plume short: the far metal stone is just behind the actor.
	float skirt=smoothstep(-20.,6.,h)*(1.-smoothstep(38.,75.,h));
	vec2 uv=vec2(x+.07*h,h+t*111.);
	float fine=textureLod(silk,uv/vec2(1004.,11535.),0.).r;
	float flicker=textureLod(silk,uv/vec2(2424.,19405.),0.).r;
	float silk_light=strands*(.094+.17*fine)+envelope*(.13+.18*flicker+.36*pow(fine,3.));
	float seed=exp(-x*x/86.);
	vec3 color=vec3(.09,1.,.42)*silk_light;
	color+=vec3(.61,1.,.65)*(.49*seed+.29*envelope)*pulse;
	COLOR=vec4(color,.84*skirt*descend*fade);
}
