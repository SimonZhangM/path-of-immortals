shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float mid;
uniform float axis;
// Share the map's 1920-wide drawing coordinates at any window stretch.
uniform float unit_scale = 1.0;
varying vec2 design_pos;
void vertex(){
    design_pos=(MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy / unit_scale;
}
void fragment(){
	float y=clamp((design_pos.y-mid)/52.+.47,0.,1.);
	float k=exp(-abs(design_pos.x-axis-(clock*412.-176.)-(design_pos.y-mid)*.34)*.048);
	vec3 col=mix(vec3(1.,.925,.57),vec3(1.,.997,.864),smoothstep(.04,.33,y));
	col=mix(col,vec3(1.,.702,.167),smoothstep(.30,.79,y));
	col=mix(col,vec3(1.,.911,.526),smoothstep(.8,1.,y));
	COLOR.rgb*=mix(col,vec3(1.,1.,.965),k);
}
