shader_type canvas_item;
render_mode unshaded;
uniform sampler2D cloud : filter_linear_mipmap,repeat_disable;
uniform sampler2D tiles : filter_linear,repeat_disable;
uniform sampler2D bank : filter_linear_mipmap,repeat_disable;
uniform sampler2D decor : filter_linear,repeat_disable;
// XY is the map marker in source pixels. Z selects a mask. W is the wave radius.
#include "res://scripts/map/world_map_fog_layout.gdshaderinc"
uniform vec4 areas[COUNT];
uniform float seconds;

float blend_d(float x, float y, float k) {
	float u=max(0.,k-abs(x-y));
	return max(x,y)+.25*u*u/k;
}
vec2 fold(vec2 coord){
	return abs(mod(coord,2.)-1.);
}

vec3 pigment(float light) {
	vec3 dusk=vec3(.105,.20,.32);
	vec3 shade=vec3(.305,.44,.55);
	vec3 body=vec3(.71,.79,.82);
	vec3 light_side=vec3(.994,.948,.826);
	vec3 ink=mix(dusk,shade,smoothstep(-.18,.46,light));
	ink=mix(ink,body,smoothstep(.28,.82,light));
	return mix(ink,light_side,smoothstep(.70,1.12,light));
}
void fragment(){
	vec2 size=vec2(textureSize(TEXTURE,0))*.5;
	vec2 p=UV*size;
	float t=TAU*seconds/32.;
	vec2 a=vec2(sin(t),cos(t));
	vec2 b=vec2(cos(t*2.),sin(t*2.));
	vec2 eddy=vec2(sin(t+p.y*.019),cos(t+p.x*.012));
	vec3 low=textureLod(cloud,(p+(1.-2.*UV)*vec2(16.,9.)+a*vec2(12.,5.)+eddy*3.)/size,0.).rgb;
	// Independent billows, small wisps and a slow drift over the chart.
	vec2 micro=vec2(.07,.43)+UV*vec2(2.56,2.77)+(b*11.+eddy*5.+vec2(low.g,low.r)*27.)/size;
	vec3 fine=textureLod(cloud,fold(micro),0.).rgb;
	vec2 whorl=vec2(p.x*.83+p.y*.54,p.x*-.54+p.y*.83);
	vec3 curl=textureLod(cloud,fold((whorl+30.*fine.rg+a*6.)/vec2(211.,169.)),0.).rgb;
	float grain=low.b-.5;
	float folds=(low.r-.56)*.41+(low.g-.55)*.42+(fine.r-.55)*.37+(curl.r-.5)*.17;
	vec2 warp=vec2(low.g-.56,fine.r-.5)*vec2(22.,12.)+vec2(curl.g-.52,low.r-.57)*vec2(8.,9.);
	float open_d=-80.;
	float nearest=1000.;
	float unexplored=1000.;
	float overlap=0.;
	for(int i=0;i<COUNT;i++){
		vec4 z=areas[i];
		vec2 delta=p-z.xy*.5;
		float distance_px=length(delta);
		unexplored=min(unexplored,distance_px+max(0.,z.w+5.));
		if(z.w<=-38.)continue;
		vec2 tile=vec2(mod(z.z,grid.x),floor(z.z/grid.x));
		vec2 coord=clamp(p+warp-fog_tile_origin(i),vec2(.5),cell-.5)/cell;
		float sd=(textureLod(tiles,(coord+tile)/grid,0.).r*255.-128.)/1.6;
		float wave=z.w-length(delta+warp);
		float within=-blend_d(-sd,-wave,22.);
		// Fade the last narrow strips where two already-visited regions meet.
		float bridge=smoothstep(-17.,1.,min(open_d,within));
		overlap=max(overlap,bridge);
		open_d=blend_d(open_d,within,31.);
		nearest=min(nearest,distance_px+max(0.,46.-wave));
	}
	// Soft rolling shelves follow the coast. Stone shadow also recedes at sea.
	float ragged=clamp(folds*33.+(curl.r-.5)*4.,-13.,13.);
	open_d+=overlap*18.;
	float edge=open_d-ragged;
	float still_hidden=1.-smoothstep(7.,26.,unexplored);
	float reached=1.-smoothstep(7.,23.,nearest);
	float haze=1.-smoothstep(-19.,23.,open_d-0.5*ragged);
	float dense=1.-smoothstep(-10.,14.,edge);
	float unknown=mix(mix(dense,haze,.34),1.,still_hidden)*(1.-reached);
	float light=low.r*.68 + fine.r*.23+low.g*.055+curl.r*.035;
	float rim=1.-smoothstep(1.,39.,abs(edge+5.));
	float shadow=smoothstep(-.4,1.,(p.y-660.)*.001);
	light=light*.98+.009+.19*rim*(1.-still_hidden)-.12*shadow;
	vec3 mist=pigment(light)+grain*.019;
	// The only protected zones are the two pieces of printed artwork. Open
	// water is under a continuous cloud ceiling right up to the painted sky.
	float safe=1.;
	vec2 side=min(p,size-p);
	float frame=1.-smoothstep(-8.,87.,min(side.x,side.y)+folds*38.);
	mist=mix(mist,vec3(.991,.899,.741),.27*frame);
	float south=step(.5,UV.y);
	float east=step(.5,UV.x);
	float script=textureLod(decor,UV,0.).r*255.-128.;
	float distance_to_cloud=side.y-277.*exp(-side.x*.00565);
	float dist=mix(script,distance_to_cloud,south);
	float near_paper=1.-smoothstep(78.,126.,script);
	float cumulus=(1.-smoothstep(360.,614.,side.x))*(1.-smoothstep(65.,155.,distance_to_cloud));
	float region=mix(near_paper,cumulus,south);
	if(region>0.){
		vec3 tuft=textureLod(cloud,fold((p+11.*fine.rg+3.2*b)/vec2(132.,97.)),0.).rgb;
		float flow=(low.g-.56)*.59+(fine.r-.54)*.7+(curl.r-.5)*.31+(tuft.r-.51)*.22;
		float along=.83*side.x-.61*side.y+262.+850.*(east+2.*south);
		float x=along+6.*a.x+3.*sin(t+side.y*.025)+6.*folds+.41*dist;
		float depth=dist*.39+flow*34.+3.*a.y;
		vec3 roll=textureLod(bank,vec2(x,depth+32.)/vec2(3520.,104.),0.).rgb;
		float sun=roll.r/max(.04,roll.g);
		// Preserve warm original cloud crests, progressively diffuse their
		// smaller features and carry their light into the moving blue fog.
		vec3 linen=textureLod(TEXTURE,UV,3.9).rgb;
		vec3 broad=textureLod(TEXTURE,UV,5.).rgb;
		float paper=smoothstep(.36,.87,.16*COLOR.r+.52*linen.r+.32*broad.r);
		float ivory=smoothstep(-.025,.16,linen.r-linen.b+.04);
		float drift=clamp(flow,-.46,.53);
		float gap=dist-mix(23.,46.,south)*drift-(roll.b-.6)*6.;
		float haze=smoothstep(mix(3.,-118.,south),mix(73.,70.,south),gap);
		float veil=smoothstep(mix(1.,-90.,south),mix(22.,56.,south),dist);
		float ink=mix(1.,smoothstep(.1,13.,script),1.-south);
		float pigment_mask=paper*(.47+.53*ivory);
		safe=ink*mix(1.,haze,pigment_mask);
		safe=mix(safe,1.,veil*(1.-pigment_mask));
		if(south>.5){
			safe*=smoothstep(-191.,-85.,distance_to_cloud);
			safe=mix(safe,1.,smoothstep(7.,58.,distance_to_cloud));
		}else{
			// No mountain, roof or rock in the background can show through.
			safe=mix(safe,1.,smoothstep(20.,51.,script));
		}
		safe=mix(1.,safe,region);
		float reflected=1.-smoothstep(mix(5.,-30.,south),mix(117.,145.,south),gap);
		float volume=clamp(.41*light+.23*fine.g+.19*tuft.r+.17*sun,0.,1.);
		vec3 lit=mix(vec3(.74,.771,.786),vec3(1.,.953,.862),smoothstep(.21,.84,volume));
		vec3 warm=mix(lit,vec3(.965,.87,.735),.24*(1.-south));
		// Reflected light crosses the old pen lines continuously on both sides.
		mist=mix(mist,warm,(.80+.16*paper)*reflected*region);
	}
	float opacity=unknown*safe;
	// A visible shadow must have a cloud casting it. Two explored banks can
	// overlap in a long, shallow seam after the cloud edge has receded.
	float cast=.32*(1.-smoothstep(2.,44.,abs(edge-5.)))*smoothstep(.0,.17,unknown);
	vec3 paint=COLOR.rgb*(1.-safe*cast*(1.-reached)*vec3(.99,.78,.60));
	COLOR.rgb=mix(paint,mist,opacity);
	// The painted chart has a translucent patch. Dense fog covers it, too.
	COLOR.a=mix(COLOR.a,1.,opacity);
}
