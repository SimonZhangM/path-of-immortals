shader_type canvas_item;
render_mode unshaded, blend_add;
instance uniform float elapsed;
uniform vec2 heart;

// The blue heart in N05 already has a white center. Catch light on its rim.
float spark(vec2 p, float age, float scale) {
	float s=smoothstep(-.27,.02,age)*(1.-smoothstep(.02,.51,age));
	float a=.13+.29*age;
	vec2 v=abs(mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p)/scale;
	float d=length(v);
	float star=exp(-.20*d*d)*1.17 + .89*exp(-v.x*.095-v.y*1.53)
		+1.23*exp(-v.x*1.38-v.y*.068)+.45*exp(-abs(v.x-v.y)*1.81-d*.19);
	return star*s + .38*exp(-d*.145)*exp(-age*age*8.);
}

void fragment(){
	vec2 p=(UV/TEXTURE_PIXEL_SIZE-heart)/vec2(1.03,.91);
	float phase=fract(elapsed/12.);
	float t=phase*TAU;
	float dist=length(p*vec2(1.,.81));
	vec3 ice=vec3(.22,.79,1.);
	vec3 pale=vec3(.79,.97,1.);
	float cut=(1.-smoothstep(31.,39.,abs(p.x)))*(1.-smoothstep(29.,36.,p.y))*smoothstep(-41.,-33.,p.y);
	float blue=smoothstep(.11,.42,COLOR.b-COLOR.r);
	vec3 add=ice*exp(-dist*.048)*(.085+.062*sin(3.*t+.7));
	float beat=mod(elapsed+6.,12.)-6.;
	vec3 age=mod(vec3(beat)-vec3(1.52,6.38,10.28)+6.,12.)-6.;
	float face=abs(p.x)/20.+abs(p.y)/28.;
	float hit=abs(age.x)<abs(age.y)?age.x:age.y;
	if(abs(age.z)<abs(hit)) hit=age.z;
	float sweep=p.x*.83-p.y*.56-61.*(hit+.19);
	float glint=exp(-.043*sweep*sweep)+.38*exp(-.009*(sweep+7.)*(sweep+7.));
	add+=ice*blue*(1.-smoothstep(1.,1.32,face))*(.32*glint+.034*(1.+sin(t*4.+p.y*.16)));
	add+=pale*(spark(p-vec2(-18.,0.),age.x,1.04)+spark(p-vec2(12.,-9.),age.y,1.12)
		+.86*spark(p-vec2(0.,-24.),age.z,.82));
	COLOR=vec4(add*cut,1.);
}
