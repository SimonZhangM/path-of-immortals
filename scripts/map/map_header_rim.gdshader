shader_type canvas_item;
render_mode unshaded;
uniform vec2 tip;
uniform vec2 jewel;
uniform float light;
uniform float arrival;
void fragment(){
	vec4 tex=COLOR;
	vec2 at=UV*vec2(627.,750.);
	vec2 v=at-tip;
	float arc=exp(-dot(v,v)/4300.)*light;
	vec2 u=at-jewel;
	float finish=exp(-dot(u,u)/1800.)*arrival;
	float gleam=arc*1.28+finish*0.73;
	vec3 shine=tex.rgb*0.5+vec3(0.62,0.40,0.11);
	COLOR=vec4(tex.rgb+gleam*shine,tex.a);
}
