shader_type canvas_item;
render_mode unshaded;
varying vec2 point;
uniform float sweep;
uniform float unit_scale = 1.0;
uniform vec2 center;
uniform vec3 tint;
void vertex(){
	point = ((MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy - center) / unit_scale;
}
void fragment(){
	float d = abs(point.x + point.y * .49 - sweep);
	COLOR.rgb += tint * exp(-d * .033) * .29 + vec3(.8,.72,.36) * exp(-d * .19) * .23;
}
