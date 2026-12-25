shader_type canvas_item;
render_mode unshaded;
varying vec2 px;
uniform vec4 areas[8];
uniform int count;
uniform float light;
uniform float passing;
uniform float at;
uniform float enter;
uniform float leave;

void vertex() {
	px = VERTEX;
}
void fragment() {
	float highlight = 0.;
	float row = count==0 ? 1. : 0.;
	for(int i=0;i<count;i++){
		vec4 area = areas[i];
		vec2 gate = smoothstep(area.xy-vec2(1.),area.xy,px)*(1.-smoothstep(area.zw,area.zw+vec2(1.),px));
		highlight = max(highlight,gate.x*gate.y);
		row = max(row,gate.y);
	}
	float shine = exp(-pow(abs((px.x-at)/31.),2.));
	float weight = max(highlight*light,passing*shine*row);
	COLOR.rgb = mix(COLOR.rgb,vec3(1.,.865,.428),weight);
	COLOR.a *= (1.-leave)*(1.-smoothstep(enter-34.,enter,px.x));
}
