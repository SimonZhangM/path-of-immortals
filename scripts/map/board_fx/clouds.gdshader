shader_type canvas_item;
render_mode unshaded;
uniform float seconds;
uniform vec2 frame_x;
float field(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(field(i),field(i+vec2(1,0)),f.x),mix(field(i+vec2(0,1)),field(i+vec2(1)),f.x),f.y);
}
float layer(vec2 uv){
	float f=0.;
	mat2 turn=mat2(vec2(1.64,1.21),vec2(-1.21,1.64));
	float a=.54;
	for(int j=0;j<4;j++){
		f+=a*noise2(uv);
		uv=turn*uv+vec2(11.3,5.81);
		a*=.502;
	}
	return f;
}
void fragment(){
	vec2 p=UV*1254.;
	float x=abs(p.x-637.);
	float rise=smoothstep(0.,1.37,seconds);
	// The terrain and mist end together beneath the gold stroke.
	float edge=min(p.x-frame_x.x,frame_x.y-p.x);
	float cover=smoothstep(.45,1.45,edge);
	float breathe=sin(seconds*1.18+p.x*.014);
	float alpha=0.;
	vec3 cloud=vec3(.41,.78,.92);
	if(cover>0. && p.y>135. && p.y<1135. && (x>293. || p.y>858.)){
		vec2 pos=vec2(p.x, p.y-(103.*rise+31.*seconds));
		float a=layer(pos*vec2(.009,.019));
		// Bend the descending wisps gently so the fine layer never folds into hard ridges.
		float b=layer(vec2(p.x,p.y-161.*rise-seconds*52.)*vec2(.0076,.016)+vec2(1.37,.69)*(a-.5)+vec2(1.45,.715));
		float c=layer(pos*vec2(.011,.023)+vec2(.91*(b-.5),.29*(a-.5))+vec2(.975,.205));
		// Give the two flowing strata their own contours. Keep mist at the outer
		// edge even where a passing cloud thins over the mountain silhouettes.
		float across=x+(a-.5)*84.+(b-.5)*36.;
		float height=p.y+(c-.5)*74.;
		float flank=smoothstep(353.,484.,across)*(1.-.27*smoothstep(465.,584.,across));
		float base=smoothstep(902.,972.,height)*(1.-smoothstep(948.,1072.,height));
		float veil=flank+base*.64*(1.-flank);
		float mask=cover*veil*smoothstep(184.,393.,height)*(1.-smoothstep(962.,1091.,height));
		float v=.21*a+.51*b+.28*c;
		float f=smoothstep(.31,.75,v);
		cloud=mix(vec3(.27,.57,.81),vec3(.94,1.,.97),smoothstep(.33,.71,v));
		alpha=mask*(.09+.91*f)*(.53+.1*breathe+.31*sin(rise*3.14159));
	}
	COLOR=vec4(cloud,alpha*COLOR.a*smoothstep(.01,.29,seconds));
}
