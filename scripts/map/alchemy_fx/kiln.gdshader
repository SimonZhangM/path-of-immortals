shader_type canvas_item;
render_mode unshaded;
#include "fields.gdshaderinc"

uniform float clock;
uniform float fire;
uniform float pulse;
uniform float gather;
uniform float clear_slots;

void fragment(){
	vec2 p=UV*vec2(582.,416.);
	vec3 col=COLOR.rgb;
	float a=COLOR.a;
	float t=clock;
	float flick=light_wave(t);
	// Isolate the bronze silhouette and gold ground seal when the slots fade away.
	float bronze=band(p.x,155.,417.,3.)*smoothstep(147.,155.,p.y);
	float plate=smoothstep(314.,352.,p.y)*band(p.x,123.,444.,11.);
	plate=max(plate,smoothstep(353.,365.,p.y)*band(p.x,80.,489.,18.));
	a*=mix(1.,max(bronze,plate),clear_slots);
	if(bronze>0.){
		vec2 d=p-vec2(287.,302.);
		float arch=(1.-smoothstep(33.,35.,length(vec2(d.x,min(0.,d.y)*1.08))))*band(d.y,-36.,21.,1.);
		if(arch>0.){
			vec3 hot=flame(col,vec2(d.x/34.,(21.-d.y)/49.),t,fire);
			col=mix(col,hot,arch*smoothstep(.39,.75,col.r));
		}
		float light=spot(p,vec2(287.,310.),vec2(99.,74.));
		col+=vec3(1.,.4,.035)*(.18*flick+.26*fire)*light;
		float gold=smoothstep(.09,.34,col.r-col.b);
		float seam=band(p.x,210.,362.,10.)*spot(p,vec2(286.,224.),vec2(96.,10.));
		float engraving=gold*bronze*(1.-smoothstep(296.,349.,p.y));
		col+=vec3(1.,.59,.13)*(seam*(.13+.67*fire)+engraving*(pulse*.24+fire*.064));
		// The wisps in the painting are transparent. Only advect smoke, never bronze.
		if(p.y<232. && (p.x<236. || p.x>336.)){
			float side=p.x<286.?-1.:1.;
			float steam=spot(p,vec2(286.+side*90.,190.),vec2(41.,46.));
			float w=steam*(1.-smoothstep(.025,.19,col.r-col.b))*smoothstep(.025,.22,a);
			vec2 u=p+vec2(4.*sin(.107*p.y+2.28*t+side),3.6*sin(.07*p.x+t*1.9))*w;
			vec4 v=texture(TEXTURE,u/vec2(582.,416.));
			float mixin=w*(1.-smoothstep(.06,.17,v.r-v.b));
			col=mix(col,v.rgb,mixin);
			a=mix(a,v.a,mixin);
			a*=1.+(.42+fire*.35)*steam*(veil(p/35.,t*1.22)-.32);
		}
	}
	if(p.y>344.){
		vec2 r=(p-vec2(285.,374.))/vec2(189.,27.);
		float aura=band(length(r),.62,1.05,.16);
		float turn=atan(r.y,r.x+.0001);
		float on=pow(.5+.5*cos(3.*turn-1.85*t-7.*gather),7.);
		col*=1.+aura*(.42*on-.14+.20*fire);
		a*=1.+aura*(.62*on-.18+.22*fire);
	}
	COLOR=vec4(col,clamp(a,0.,1.));
}
