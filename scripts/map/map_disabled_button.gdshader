shader_type canvas_item;
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float gray = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(mix(gray, 0.82, 0.25)), source.a);
}
