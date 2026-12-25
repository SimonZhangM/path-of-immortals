// Fields in source pixels. Rising columns are advected along y, with a
// slower, larger eddy bending the smaller streaks across the draught.
float hash21(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float n(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
		mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),f.x),f.y);
}
float spot(vec2 p,vec2 c,vec2 radius){
	vec2 v=(p-c)/radius;
	return 1.-smoothstep(.0,1.,dot(v,v));
}
float band(float x,float lo,float hi,float w){
	return smoothstep(lo-w,lo+w,x)*(1.-smoothstep(hi-w,hi+w,x));
}
float light_wave(float t){
	return .5+.21*sin(6.53*t+.35)+.17*sin(9.27*t+1.5)+.12*sin(14.52*t);
}
vec3 flame(vec3 base, vec2 p, float t, float heat){
	// Both stove apertures measure p.y upwards from the grate.
	// Keep the broad tongues and the finer tips travelling towards higher p.y.
	vec2 q=vec2(p.x*4.,t*2.55-p.y*2.);
	float gust=n(q*.66+vec2(t*.61,0.));
	q.x+=1.5*(gust-.5);
	float z=.57*n(q)+.30*n(q*2.24+vec2(0.,t))+.13*n(q*4.5);
	float f=1.04-p.y+1.42*(z-.49)-.40*p.x*p.x+.18*heat;
	vec3 flame_rgb=mix(vec3(.42,.086,.006),vec3(1.,.295,.005),smoothstep(.04,.39,f));
	flame_rgb=mix(flame_rgb,vec3(1.,.735,.055),smoothstep(.38,.70,f));
	flame_rgb=mix(flame_rgb,vec3(1.,.995,.72),smoothstep(.66,.97,f));
	return mix(base*vec3(.78,.55,.38),flame_rgb,smoothstep(-.26,.39,f)*.93)+vec3(.13,.06,.006)*gust;
}
float veil(vec2 p,float t){
	vec2 q=p+vec2(.14*sin(t*.72+p.y*2.4),t*.68);
	q+=vec2(1.1,.6)*(n(q*1.22+3.7)-.5);
	return .55*n(q*2.)+.29*n(q*4.06+1.35)+.16*n(q*8.1+5.9);
}
