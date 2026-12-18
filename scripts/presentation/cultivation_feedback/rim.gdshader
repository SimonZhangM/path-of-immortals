shader_type canvas_item;
render_mode unshaded;
uniform float pulse;
uniform float gold;
uniform float cut=0.;
uniform int part=0;
// Share the map's 1920-wide drawing coordinates at any window stretch.
uniform float unit_scale = 1.0;
varying vec2 design_pos;
void vertex(){
    design_pos=(MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy / unit_scale;
}
void fragment(){
	if(part!=0){
		float dist=design_pos.y-cut+2.*sin(design_pos.x*.10);
		float mask=smoothstep(-13.,13.,dist);
		COLOR.a*=part==1?1.-mask:mask;
		COLOR.rgb+=vec3(.92,.68,.32)*exp(-abs(dist)*.069);
	}
	vec2 d=TEXTURE_PIXEL_SIZE*vec2(10.);
	float glow=1.-.25*(texture(TEXTURE,UV+d).a+texture(TEXTURE,UV-d).a+texture(TEXTURE,UV+vec2(d.x,-d.y)).a+texture(TEXTURE,UV+vec2(-d.x,d.y)).a);
	COLOR.rgb+=pulse*(.16+glow*1.64)*mix(vec3(.15,.95,1.),vec3(1.,.76,.19),gold);
}
