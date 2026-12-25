shader_type canvas_item;
render_mode unshaded;
// Local mill coordinates. The sprite and spray share an origin (xy) and scale (z).
instance uniform float elapsed;
uniform vec3 mill_frame;
const vec2 AXIS = vec2(98.0,102.0);
const vec2 DEPTH = vec2(30.5,-14.5);
const vec3 INK = vec3(.088,.047,.036);
const vec3 SUN = vec3(.99,.765,.438);
const vec3 OAK = vec3(.713,.415,.219);
const vec3 EDGE = vec3(.27,.135,.065);

float mask(float d, float w) {
	return 1.0 - smoothstep(-w,w,d);
}
vec2 plane(vec2 q) {
	// inverse projection of a circle whose axes are (.82,.119) and (.032,1)
	return vec2(q.x-.032*q.y,.82*q.y-.119*q.x)/.816192;
}
vec2 polar(vec2 q, float repeat_count, float spin) {
	float step_angle = TAU / repeat_count;
	float theta = atan(q.y, q.x+0.00001);
	float a = mod(theta-spin+.5*step_angle,step_angle)-.5*step_angle;
	return length(q)*vec2(cos(a),sin(a));
}
float grain(float u, float v) {
	return .032*sin(3.3*v + .21*sin(u*.54)+.35*sin(u*.12))
			+ .023*cos(v*1.47-u*.095)+.012*sin(v*.82+u*1.2);
}
// A broad spoke face, narrow lit bevel, and the darker return face.
vec3 spokes(vec3 c, vec2 p, float spin, float light, float aa) {
	float r=length(p);
	vec2 uv=polar(p,12.,spin);
	float a=atan(p.y,p.x+.0001);
	float shade=.79+.21*cos(a+2.15)+.065*cos(a*2.-spin*2.);
	float face=uv.y*clamp(3.2*cos(a-.55),-1.,1.);
	float thick=3.68-.017*r;
	vec3 beam=OAK*(shade+.16+grain(uv.x,uv.y)*1.5);
	beam=mix(beam,SUN,smoothstep(.6,2.15,-face)*.80);
	beam=mix(beam,EDGE,smoothstep(1.65,2.8,face));
	c=mix(c,INK,mask(abs(uv.y)-thick-1.35,aa));
	c=mix(c,beam*light,mask(abs(uv.y)-thick+.41,aa));
	return c;
}
vec3 rim(vec3 c,vec2 p,float spin,float light,float aa){
	float r=length(p);
	float a=atan(p.y,p.x+.0001);
	float lum=.884+.173*cos(a+2.15)+.044*sin(6.*(a-spin));
	float v=r-67.;
	float seam=polar(p,6.,spin+.26).y;
	vec3 timber=OAK*(lum+.09+grain((a-spin)*67.,v)*1.7);
	timber=mix(timber,EDGE,.28*mask(abs(seam)-.36,.46));
	timber=mix(timber,EDGE,.63*smoothstep(2.9,4.9,-v));
	timber=mix(timber,SUN,.67*mask(abs(v-4.18)-.68,.55));
	timber=mix(timber,SUN,.32*mask(abs(v+3.14)-.38,.52));
	c=mix(c,INK,mask(abs(v)-7.28,aa));
	c=mix(c,timber*light,mask(abs(v)-5.38,aa));
	// Exposed wooden dowels and their specular lips.
	vec2 peg=polar(p,12.,spin)-vec2(66.8,0.);
	peg=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*peg;
	c=mix(c,INK,mask(length(peg)-2.66,aa));
	c=mix(c,vec3(.64,.35,.17)*light,mask(length(peg+vec2(.45,.46))-1.70,aa));
	c=mix(c,SUN*light,mask(length(peg+vec2(1.12,1.18))-.78,aa));
	return c;
}
// Each paddle spans the axle depth. Project the tangent and radial faces
// separately, so boards seen edge-on disappear behind the near hoop.
vec3 paddles(vec3 c, vec2 p, float spin, float aa) {
	float nearest=2.;
	vec3 chosen=vec3(0.);
	float coverage=0.;
	vec2 n=vec2(cos(spin),sin(spin));
	float step_angle=TAU/18.;
	mat2 step_rot=mat2(vec2(cos(step_angle),sin(step_angle)),vec2(-sin(step_angle),cos(step_angle)));
	for(int i=0;i<18;i++){
		vec2 t=vec2(-n.y,n.x);
		vec2 ray=vec2(dot(DEPTH,n),dot(DEPTH,t));
		vec2 start=vec2(dot(p,n)-67.,dot(p,t));
		vec2 inv=1./(ray+vec2(.00001));
		vec2 a=start*inv;
		vec2 b=vec2(8.5,2.36)*abs(inv);
		vec2 enter=a-b;
		vec2 leave=a+b;
		float z=max(.072,max(enter.x,enter.y));
		float end=min(.935,min(leave.x,leave.y));
		if(z<end && z<nearest){
			nearest=z;
			vec2 v=start-ray*z;
			bool edge=enter.x>enter.y;
			float side=edge?v.y:v.x;
			float width=edge?2.36:8.5;
			float brightness=.35+.4*max(0.,dot(n,vec2(-.56,-.828)));
			if(!edge) brightness+=.21*sign(v.y)*dot(t,vec2(-.56,-.828));
			float grain_line=grain(z*32.,side);
			vec3 hue=OAK*(brightness+grain_line);
			hue=mix(hue,SUN,.55*mask(abs(side+width-1.27)-.45,.5));
			if(!edge) hue=mix(hue,SUN,.40*mask(abs(side-7.65)-.67,.45));
			chosen=mix(INK,hue,mask(abs(side)-width+1.0,aa));
			coverage=smoothstep(0.,aa*1.35,(end-z)*length(ray));
		}
		n=step_rot*n;
	}
	return mix(c,chosen,coverage);
}
vec4 mill(vec2 q,vec3 src,vec3 beyond,float aa){
	vec2 p=plane(q-AXIS);
	vec2 back=p-DEPTH;
	float s=clamp(dot(p,DEPTH)/dot(DEPTH,DEPTH),0.,1.);
	float shell=length(p-DEPTH*s);

	float spin=-TAU*fract(elapsed/12.);
	// The original rear tips extend a few pixels beyond the moving boards.
	float gap=mask(length(back)-84.,.95)*smoothstep(134.,154.,q.x)*(1.-smoothstep(70.,75.,q.y));
	gap=max(gap,mask(length(back)-80.,1.0)*smoothstep(95.,105.,q.x)*(1.-smoothstep(34.,45.,q.y)));
	// Retain the original axle cap, bank foliage, chute and running foam.
	float r=length(p);
	gap=max(gap,mask(length(q-vec2(107.,19.))-6.5,2.));
	float paint=max(gap,mask(shell-75.95,1.12));
	float green=smoothstep(.012,.098,src.g-src.r)*smoothstep(.02,.17,src.g-src.b);
	float froth=smoothstep(.06,.21,src.b-src.r)+smoothstep(.72,.99,min(src.r,src.b));
	float lip=97.+q.x*.515+4.*sin(q.x*.16);
	float spray=smoothstep(lip-12.,lip+1.,q.y)*min(1.,froth);
	float leaves=green*smoothstep(107.,120.,q.y);
	float foreground=max(leaves,max(spray,smoothstep(lip+2.,lip+10.,q.y)));
	foreground=max(foreground,smoothstep(130.,143.,q.y)*smoothstep(145.,165.,q.x));
	// The cascade starts behind the lower bough. Keep the leafy silhouette
	// but let the rotating timber fill the notch above it.
	float apron=smoothstep(52.,57.,q.x)*(1.-smoothstep(104.,111.,q.x))
		*smoothstep(116.,120.,q.y)*(1.-smoothstep(159.,166.,q.y));
	float flow=q.x-77.;
	float crest=145.5+.28*flow+.003*flow*flow
		+1.36*smoothstep(5.,12.,flow)-1.28*smoothstep(12.,19.,flow)
		+.40*sin(.33*flow+spin*12.)+.18*sin(.56*flow+spin*18.);
	float depth=q.y-crest;
	float start=smoothstep(69.,75.,q.x);
	float lip_mix=smoothstep(-1.25,1.36,depth)*start;
	// Keep the underlying stream and its moving foam. Remove the two
	// bright spurs upstream, including the isolated speck between leaves.
	float old_tip=mask(length((q-vec2(84.5,150.5))*vec2(.89,1.))-5.9,1.7);
	float water=smoothstep(2.1,7.4,depth-7.7*old_tip);
	water=max(water,smoothstep(.8,3.5,depth)*smoothstep(.967,.998,min(src.r,min(src.g,src.b))));
	foreground=mix(foreground,max(leaves,water),apron);
	float cap=1.-smoothstep(12.4,15.8,length((q-vec2(94.,102.))*vec2(.965,1.)));
	paint*=1.-max(foreground,cap);
	if(paint<.001) return vec4(0.);
	// The masonry and blue water glimpsed through the open spokes stay put.
	float ripple=sin(q.y*.36-q.x*.12+sin(q.x*.14)-spin*(-10.));
	vec3 pool=mix(vec3(.53,.795,.936),vec3(.20,.298,.378),smoothstep(46.,137.,q.y+q.x*.16));
	pool+=.035*ripple+.022*sin(.45*q.x+.23*q.y+spin*6.);
	float bank=smoothstep(-1.,2.,q.x*.485+4.-q.y);
	vec3 paving=mix(vec3(.79,.68,.54),vec3(1.,.935,.81),smoothstep(0.,6.,q.x*.485-q.y));
	vec3 c=mix(pool,paving,bank);
	c=mix(c,vec3(.31,.302,.30),smoothstep(90.,141.,q.x)*mask(abs(q.x*.485-q.y+14.)-13.,2.0));
	c*=1.-.54*mask(length(p-DEPTH*.54)-53.,22.);
	vec3 street=mix(vec3(1.,.882,.745),vec3(1.,.95,.821),smoothstep(23.,75.,q.y));
	vec3 outside=mix(beyond,street,smoothstep(98.,123.,q.x));
	c=mix(c,outside,gap*smoothstep(70.,75.,shell));
	if(length(back)<66.5) c=spokes(c,back,spin,.54,aa);
	c=rim(c,back,spin,.51,aa);
	c=mix(c,INK,mask(length(back)-12.,aa));
	c=mix(c,vec3(.20,.112,.067),mask(shell-13.,aa));
	c=paddles(c,p,spin,aa);
	// Inner and outer thickness of the front hoop.
	vec2 bevel=p-DEPTH*.083;
	c=mix(c,mix(INK,EDGE,.36),mask(abs(length(bevel)-67.)-7.5,aa));
	if(r<66.5) c=spokes(c,p,spin,1.,aa);
	c=rim(c,p,spin,1.,aa);
	c*=1.-.34*mask(r-19.,5.);
	c*=1.-.24*smoothstep(130.,171.,q.y);
	// Broken highlights along the wet arc just before the paddle emerges.
	float wet=mask(abs(r-69.)-4.,1.1)*smoothstep(134.,163.,q.y)*smoothstep(108.,141.,q.x);
	c+=vec3(.10,.13,.145)*wet*smoothstep(.25,.84,sin(atan(p.y,p.x)*36.-spin*36.));

	// Round the meeting edge over the lip and hide the static spoke tip.
	if(apron>0. && depth>-4.) {
		float glint=sin(.64*flow-.49*depth+spin*9.);
		vec3 white=mix(vec3(.71,.87,.96),vec3(.997,.999,1.),
			smoothstep(-1.4,3.3,depth+.59*glint));
		float wet_edge=.14*smoothstep(-3.4,.25,depth);
		c=mix(c,vec3(.47,.68,.81),apron*start*wet_edge);
		c=mix(c,white,apron*lip_mix);
	}
	return vec4(c*paint,paint);
}
void fragment(){
	vec2 q=(UV/TEXTURE_PIXEL_SIZE-mill_frame.xy)/mill_frame.z;
	vec3 beyond=textureLod(TEXTURE,UV+vec2(-.6,-4.)*mill_frame.z*TEXTURE_PIXEL_SIZE,0.).rgb;
	float scale_px=clamp(length(fwidth(q))*.70,.45,2.);
	float aa=.52+.33*scale_px;
	float d=.48+.18*scale_px;
	// Subpixel samples soften the foreshortened moving slats to match the art.
	vec4 acc=vec4(0.);
	for(int y=-1;y<=1;y++) {
		for(int x=-1;x<=1;x++) {
			float w=(x==0?.42:.29)*(y==0?.42:.29);
			acc+=w*mill(q+d*vec2(float(x),float(y)),COLOR.rgb,beyond,aa);
		}
	}
	COLOR=vec4(acc.rgb/max(.0001,acc.a),acc.a);
}
