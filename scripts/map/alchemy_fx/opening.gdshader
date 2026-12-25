shader_type canvas_item;
render_mode unshaded;
#include "fields.gdshaderinc"

// Named gates follow the game artwork in 1536 x 901 source coordinates.
// The backing TextureRect displays only a subregion of that texture.
uniform float clock;
uniform float beat;
uniform float lift;
uniform bool won;
uniform bool result;
const vec2 SIZE=vec2(1536.,901.);
const vec2 PIN=vec2(772.,484.);
mat2 rot(float a){
	float c=cos(a),s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
float lid(vec2 p){
	vec2 q=rot(.456)*(p-PIN);
	vec2 v=q/vec2(100.7,q.y<0.?47.:24.);
	float oval=1.-smoothstep(.988,1.046,length(v));
	float knob=1.-smoothstep(.91,1.085,length((rot(.4)*(p-vec2(750.,431.)))/vec2(21.,16.6)));
	return max(knob,oval);
}
float backlight(vec2 p,float t){
	vec2 v=p-vec2(789.,550.);
	float g=sin(v.x*.17/(1.-v.y*.012)+t*1.78)*.5+.5;
	return spot(p,vec2(789.,545.),vec2(90.,107.))*(.32+.64*g*g);
}
void fragment(){
	vec2 p=UV*SIZE;
	float t=clock;
	float u=beat;
	vec3 col=COLOR.rgb;
	float area=band(p.x,588.,1436.,10.)*band(p.y,302.,815.,6.);
	vec3 paper=mix(vec3(.039,.067,.098),vec3(.055,.085,.117),smoothstep(605.,1280.,p.x));
	if(area>0. && !result){
		col=mix(col,paper,area*smoothstep(-.43,-.03,u));
	}
	if(area>0. && result){
		vec3 light=won?vec3(1.,.6,.12):vec3(1.,.18,.04);
		bool near_kiln=p.x<934. && p.y>388. && p.y<741.;
		if(near_kiln){
			// The two result paintings have the same handle and rim. Rotate
			// the solid lid about its own centre without bending the pot.
			if(p.y<583. && p.x>648. && p.x<921. && lift<.99999){
				vec2 center=mix(vec2(788.,531.),PIN,lift);
				vec2 src=PIN+rot(-.463*(1.-lift))*(p-center);
				vec3 clean=paper;
				if(won) clean+=light*backlight(p,t)*lift;
				else clean+=vec3(.21,.205,.195)*spot(p,vec2(790.,522.),vec2(34.,65.))*veil(p/38.,t);
				vec2 cut=rot(.456)*(p-PIN);
				float cover=1.-smoothstep(1.,1.22,length(cut/vec2(105.,cut.y<0.?52.:29.)));
				cover=max(cover,1.-smoothstep(.94,1.25,length((p-vec2(750.,430.))/vec2(25.,21.))));
				vec3 under=mix(col,clean,cover*(1.-smoothstep(535.,541.,p.y)));
				vec3 moving=texture(TEXTURE,src/SIZE).rgb;
				vec3 lifted=mix(under,moving,lid(src));
				col=mix(lifted,col,smoothstep(.962,1.,lift));
			}
			if(won){
				float pulse=.5+.5*sin(t*3.66);
				float gold=smoothstep(.05,.27,col.r-col.b);
				col+=gold*light*spot(p,vec2(789.,641.),vec2(96.,56.))*(.47*pulse+.09);
				col+=light*backlight(p,t)*.43*lift*band(p.y,502.,556.,6.);
				col+=gold*vec3(.18,.23,.18)*spot(p,vec2(788.,545.),vec2(115.,99.))*light_wave(t);
				float satin=spot(p,vec2(670.,547.),vec2(64.,50.))+spot(p,vec2(893.,522.),vec2(44.,47.));
				col*=1.+satin*(veil(p/64.,t)-.5)*1.18;
			}else{
				float burn=1.-smoothstep(.12,1.12,u);
				float metal=spot(p,vec2(789.,633.),vec2(79.,50.));
				float mouth=spot(p,vec2(788.,551.),vec2(74.,13.));
				col+=light*burn*(.64*metal+.92*mouth)*smoothstep(.11,.52,col.r);
				float wisp=spot(p,vec2(797.,518.),vec2(45.,45.))+spot(p,vec2(886.,529.),vec2(35.,39.))
					+spot(p,vec2(680.,476.),vec2(38.,77.))+spot(p,vec2(697.,426.),vec2(42.,36.));
				float drift=veil(p/46.,t*.94);
				float m=band(p.y,398.,540.,4.)*min(1.,wisp)*smoothstep(.074,.3,col.r)
					*(1.-smoothstep(.012,.086,col.r-col.b))*smoothstep(.78,1.,lift);
				vec2 off=vec2(sin(p.y*.093+t*1.9)*3.3+4.*(drift-.45),3.1*sin(p.x*.10+2.16*t));
				col=mix(col,texture(TEXTURE,UV+m*off/SIZE).rgb,m*.88);
				col+=m*(drift-.47)*.43;
				// An advected plume rises from inside the rim, drifts to the right and cools.
				float h=clamp((549.-p.y)/119.,0.,1.);
				float x0=788.+62.*h+17.*h*sin(h*9.-u*2.6);
				float vapor=veil(vec2((p.x-x0)/35.,p.y/62.),t*1.23);
				float w=21.+h*26.;
				float steam=1.-smoothstep(w*.13,w,abs(p.x-x0+(vapor-.5)*36.));
				steam*=band(p.y,437.,546.,6.)*smoothstep(h,h+.52,u)*(1.-h);
				float thickness=.18+.31*(1.-smoothstep(.62,1.96,u));
				col=mix(col,vec3(.76,.737,.71),steam*thickness*smoothstep(.18,.79,vapor));
			}
		}
		float enter=smoothstep(.19,.52,u);
		float region=band(p.y,411.,710.,25.)*band(p.x,643.,909.,26.);
		enter=mix(enter,smoothstep(.012,.15,u),region);
		if(p.y<396.){
			float dist=abs(p.x-1008.);
			enter=mix(enter,smoothstep(.19,.49,u-dist*.00052),band(p.y,302.,389.,7.));
			float wave=spot(p,vec2(732.+(u-.24)*600.,349.),vec2(88.,54.));
			col+=vec3(1.,.76,.39)*wave*smoothstep(.14,.69,col.r)*.68;
		}
		if(!won && p.x>955. && p.x<1416. && p.y>406. && p.y<541.){
			col=mix(col,vec3(dot(col,vec3(.30,.56,.14))),.43);
		}
		col=mix(col,paper,area*(1.-enter));
	}
	COLOR=vec4(col,COLOR.a);
}
