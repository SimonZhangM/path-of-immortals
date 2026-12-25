shader_type canvas_item;
render_mode unshaded;
uniform sampler2D old_page : source_color, filter_linear_mipmap;
uniform float progress;

void fragment() {
	// Both pages use the same atlas window. Only the choice area changes.
	vec4 old = texture(old_page,UV);
	float panel = smoothstep(.54,.56,UV.x)*smoothstep(.21,.26,UV.y)*(1.-smoothstep(.918,.959,UV.x));
	float phase = progress*1.42 - .42*clamp((UV.y-.23)/.66,0.,1.);
	vec3 ink = vec3(.044,.081,.115);
	vec3 sheet = mix(old.rgb,ink,smoothstep(.0,.48,phase));
	sheet = mix(sheet,COLOR.rgb,smoothstep(.49,1.,phase));
	COLOR.rgb = mix(COLOR.rgb,sheet,panel);
}
