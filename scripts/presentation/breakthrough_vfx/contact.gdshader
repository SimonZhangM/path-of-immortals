shader_type canvas_item;
render_mode unshaded;
// Only sample the lower lip of the seat. The receiver extends past the source art.
uniform sampler2D stone : filter_linear, repeat_disable;
uniform vec2 extent;
uniform bool platform;

float silhouette(vec2 p) {
	vec2 uv = p / extent;
	float fade = platform ? 22.0 : 13.0;
	float top = extent.y - (platform ? 65.0 : 27.0);
	float a = texture(stone, uv).a * smoothstep(top,top+fade,p.y);
	return (uv.x<0. || uv.x>1. || uv.y>1.) ? 0. : a;
}

void fragment() {
	vec2 p = vec2(UV.x*(extent.x+24.)-12., extent.y+(UV.y-1.)*89.+12.);
	float opacity = 0.;
	for(int i=0;i<3;i++) {
		float spread = platform ? vec3(.78,2.36,5.3)[i] : vec3(.64,1.69,3.51)[i];
		vec2 center = p - vec2(0., platform ? vec3(1.11,2.29,3.15)[i] : vec3(.95,1.86,2.7)[i]);
		float layer = .25*silhouette(center);
		for(int j=0;j<8;j++){
			float a = 0.785398*float(j);
			layer += .09375*silhouette(center + spread*vec2(cos(a),sin(a))*1.4);
		}
		opacity += (1.-opacity) * layer * (i==2 ? .35 : .56);
	}
	COLOR = vec4(.02,.035,.078,opacity);
}
