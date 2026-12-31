shader_type canvas_item;
render_mode unshaded;

// The lookup stores geometry in half-pixels (12 bits per axis). Vertex
// interpolation opens each petal around its hinge, with no image dissolve.
uniform sampler2D motion : filter_nearest, repeat_disable;
uniform float seconds;
varying float tone;
vec2 pose(int key,int id) {
	ivec2 pixel = ivec2(id%451,key*17+id/451);
	vec3 packed = round(texelFetch(motion,pixel,0).rgb*255.);
	return packed.xy*8.+.5*vec2(floor(packed.z/16.),mod(packed.z,16.));
}

void vertex() {
	float f = clamp(20.*seconds,0.,64.);
	int key = min(int(f),63);
	VERTEX = mix(pose(key,VERTEX_ID),pose(key+1,VERTEX_ID),f-float(key));
	float u = float((VERTEX_ID%451)/11)/40.;
	float open = smoothstep(.14,2.9,seconds);
	tone = 1.-(1.-open)*(.035+.13*u*u);
}

void fragment() {
	COLOR.rgb *= tone;
	COLOR.a *= smoothstep(.21,1.37,seconds);
}
