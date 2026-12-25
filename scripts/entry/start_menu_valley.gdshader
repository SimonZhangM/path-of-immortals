shader_type canvas_item;
render_mode unshaded;
uniform sampler2D fields : filter_linear_mipmap, repeat_disable;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform sampler2D harvest : filter_linear_mipmap, repeat_disable;
uniform float seconds;
uniform sampler2D flex : filter_linear, repeat_disable;
uniform sampler2D tiles : filter_nearest, repeat_disable;
uniform sampler2D behind : filter_linear_mipmap, repeat_disable;
const vec2 SIZE=vec2(2784.,1566.);
const vec2 D = vec2(960.,540.);

float noise(vec2 u){
	vec2 f = fract(u);
	return textureLod(randoms, (floor(u)+f*f*(3.-2.*f)+.5)/256., 0.).r;
}
float spot(vec2 v, vec2 width){
	vec2 p=v/width;
	return exp(-dot(p,p));
}
float crest(vec2 p, float t){
	vec2 wave=vec2(p.x*.091,p.y*.72);
	wave.y+=.74*sin(p.x*.035+t*1.08)+.36*sin(p.x*.088-t*1.23);
	float a=noise(wave+vec2(-t*.85,t*.83));
	float b=noise(wave*vec2(.63,.54)+vec2(t*.43,-t*.5));
	return a*.68+b*.32;
}

vec2 sway(vec2 p,float a){
	vec4 bends=(textureLod(flex,p/SIZE,0.)*255.-128.)/vec4(31.,31.,81.,81.);
	float travel=.0081*p.x-.0056*p.y+.39*sin(p.x*.018+p.y*.01);
	float main=.68*sin(a*2.+travel)+.26*sin(3.*a+.74*travel+1.65)+.16*cos(a+.94*travel);
	float detail=.61*sin(a*3.+.031*p.x-.017*p.y-.8)+.33*sin(5.*a+.023*p.y+.027*p.x)+.16*cos(6.*a+travel);
	return bends.xy*main+bends.zw*detail;
}

// Keep the original light shafts and current. Blend the displacement and
// specular terms at the seam, never two different copies of the river.
vec3 sunlight(vec2 p,float t){
	vec2 source=vec2(410.,75.);
	vec2 beam=p-source;
	float fade=spot(beam-vec2(151.,103.),vec2(224.,142.))*smoothstep(0.,115.,beam.y);
	float dir=atan(beam.y,beam.x+.001);
	float window=noise(vec2(dir*15.-.34*t,13.3+t*.27));
	float streak=noise(vec2(dir*52.+.51*t,14.7-t*.074));
	float rays=.73*window+.27*streak;
	return vec3(1.,.799,.452)*fade*(rays-.32)*.174;
}

vec4 tide(vec2 p,float t){
	float k=crest(p,t);
	float k2=crest(p*vec2(.72,.56)+81.,t*.61);
	float sx=sin(p.y*.85 + 5.*k2 + t*1.7);
	vec2 offset=vec2((k-.5)*4.+sx*.45, .49*sin(p.y*.44 + p.x*.045-t*1.5)+(k2-.5)*1.6);
	float gloss=smoothstep(.752,.99,k+.18*(k2-.5));
	return vec4(offset,(k-.5)*(.21+.47*.14)*.69,clamp(gloss*(.18+.14*.72)*.69,0.,.82));
}

// Separate the slow rolling body from the finer strands blowing past it.
// Offset is limited to a few source pixels even on the nearest dark bank.
vec3 cumulus(vec2 p,float t){
	vec2 q=vec2(p.x,p.y+.156*p.x);
	float sheet=cloud_noise(q,432.,185.,3.,91.,t)-.5;
	float rise=cloud_noise(q+vec2(15.,26.)*sheet,361.,109.,3.,12.,t)-.5;
	q.y+=sheet*30.+rise*18.;
	float fold=cloud_noise(q,318.,58.,5.,179.,t)-.5;
	float wisp=cloud_noise(q+vec2(8.*rise,11.*fold),258.,32.,6.,35.,t)-.5;
	vec2 shift=vec2(9.7*sheet+4.23*rise+1.6*fold+.51*wisp,3.35*rise-1.78*sheet+1.18*fold+.48*wisp);
	return vec3(shift,.45*sheet+.38*rise+.29*fold+.13*wisp);
}

// A long gust travels across the plots. Local delays are along the leaning
// stalks. Colour changes are confined to the small sunlit faces of the ears.
vec3 wheat(vec3 c,vec3 ear,vec2 p,float angle){
	float row=p.y+.042*p.x;
	float drift=angle*2.+p.x*.019+row*.023+.81*sin(row*.034+p.x*.0031-angle);
	float gust=.61*sin(drift)+.26*sin(3.*angle+.037*p.x+row*.051)+.16*cos(angle+.016*p.x-row*.018);
	float end=ear.b-.5;
	float twist=.53*sin(4.*angle+.056*p.x+row*.022+end*1.75)+.31*cos(5.*angle+p.x*.098-.033*row+end*2.);
	float lean=gust+.25*twist+.09*end;
	vec2 delta=vec2(3.51*lean,.78*lean*lean+.28*twist-.43*lean);
	float sun=.031*(gust+.38*twist)*smoothstep(.69,.95,c.r)*smoothstep(.04,.31,c.g-c.b);
	return vec3(delta*ear.g,sun*ear.g);
}

// Trace the two hems independently. A warm highlight on the tree or the
// lower roof can share the pigment of the banner, but must not follow it.
float silhouette(vec2 p,bool wall){
	float u=wall?(p.x-2249.25)/8.9:(p.x-1770.4)/12.2;
	float bottom=wall?664.31+1.16*smoothstep(.59,.98,u):571.14+3.78*(u-.375)*(u-.375);
	float right=wall?2258.12+.81*smoothstep(650.,663.,p.y):1782.45+1.36*smoothstep(565.,573.,p.y);
	return (1.-smoothstep(right+.13,right+1.18,p.x))*(1.-smoothstep(bottom+.1,bottom+1.11,p.y));
}

// The banners hang from short crossbars against different backgrounds.
// Pin both the rod and the narrow seam skimming the upright. A small
// delayed curl lifts the unsupported corner after each gust.
vec3 banner(sampler2D photo,vec2 p,vec2 dx,vec2 dy,float a,bool wall,vec3 original){
	vec2 mount=wall?vec2(2249.25,635.8):vec2(1770.4,534.9);
	vec2 size=wall?vec2(8.9,29.):vec2(12.2,37.);
	vec2 uv=clamp((p-mount)/size,vec2(0.),vec2(1.));
	float h=uv.y;
	float w=uv.x;
	float free_edge=smoothstep(.015,.25,h)*smoothstep(.005,.34,w);
	if(free_edge<.001)return original;
	float lag=(wall?.18:1.22)+h*1.18+.34*w;
	float wind=.69*sin(2.*a-lag)+.22*sin(3.*a-1.19*lag+.87)+.14*cos(a-.71*lag);
	float fold=4.*a-5.2*h+1.56*w-lag;
	float curl=sin(fold)+.32*sin(1.5*fold+1.51*w-1.04);
	float reach=(wall?1.79:2.36)*free_edge*(.53*h+.47*h*h)*(.58+.42*w);
	float bend=reach*(.94*wind-.085+.184*curl);
	float lift=reach*(.29*sin(fold-.72*w)+.09*cos(2.*a-lag))-.65*bend*bend/size.y;
	vec2 moved=p-vec2(bend,lift);
	vec3 ink=textureGrad(photo,moved/SIZE,dx,dy).rgb;
	// Use the red-gold pigment to separate the cloth from grey stone,
	// blue tiles and foliage. Preserve the light already falling on them.
	// Include the antialiased fringe of the lower point, particularly
	// where its orange pigment is already mixed into the blue-grey wall.
	float low=wall?-.132:-.084;
	float src=smoothstep(low,.32,original.r-original.b)*silhouette(p,wall);
	float dst=smoothstep(low,.32,ink.r-ink.b)*silhouette(moved,wall);
	float hem=smoothstep(.80,1.02,h+.056*(1.-w));
	float edge=mount.x+size.x+(wall?3.4:4.1);
	vec2 side=vec2(edge,p.y);
	vec2 under=vec2(p.x,mount.y+size.y+3.);
	vec3 ground=mix(textureGrad(photo,side/SIZE,dx,dy).rgb,
		textureGrad(photo,under/SIZE,dx,dy).rgb,hem);
	float lit=(.052*cos(fold+1.34*w)+.027*sin(2.*a-lag+1.91*w)+.014*wind)*free_edge;
	vec3 fabric=ink*(1.+lit*dst);
	float keep=smoothstep(.0,.071,max(src,dst));
	vec3 result=mix(original,fabric,keep);
	return mix(result,ground,max(src-dst,0.)*(1.-dst)*.88);
}

void fragment(){
	vec2 p=UV*SIZE;
	vec2 v=UV*D;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	float t=fract(seconds/12.);
	float angle=TAU*t;
	vec3 c=COLOR.rgb;
	vec4 m=textureLod(fields,UV,.56);
	// Only cloud and mist pixels need the slowly varying wind clock.
	if(m.g>.003 || m.b>.003){
		float clock=t+.013*sin(angle)+.004*sin(angle*2.+.7);
		if(m.g>.003){
			float depth=.24+.76*(1.-smoothstep(52.,497.,p.y));
			float keep=m.g*depth*smoothstep(.56,.98,textureLod(fields,UV,3.).g);
			vec3 air=cumulus(p,clock);
			vec2 delta=air.xy*keep;
			delta.y*=smoothstep(.0,19.,p.y);
			delta.x*=smoothstep(.0,24.,min(p.x,SIZE.x-p.x));
			c=textureGrad(TEXTURE,UV+delta/SIZE,dx,dy).rgb;
			float white=smoothstep(.36,.81,c.r+.15*c.g-.47*(c.b-c.r));
			float storm=smoothstep(1400.,2200.,p.x)*(1.-smoothstep(.36,.76,c.g));
			c+=air.z*keep*vec3(.124,.102,.087)*(.13+.87*max(white,storm));
		}
		if(m.b>.003){
			// Lift only the luminous vapour along the saddles, keeping
			// roofs, pine silhouettes and the horizon at their own UV.
			vec3 air=cloud_shape(p*vec2(-1.33,1.31),clock);
			float fog=smoothstep(.34,.69,c.r)*smoothstep(.48,.81,c.b);
			float veil=m.b*fog*(.71+.29*smoothstep(1030.,2480.,p.x));
			c=mist_color(c,c,air,veil,vec3(.096,.079,.054),.45*veil);
		}
	}
	float s=t*12.;
	float fade=smoothstep(2./3.,1.,t);
	if(p.x>1770.4 && p.x<1788. && p.y>534.9 && p.y<575.){
		c+=banner(TEXTURE,p,dx,dy,angle,false,COLOR.rgb)-COLOR.rgb;
	}else if(p.x>2249.25 && p.x<2263. && p.y>635.8 && p.y<667.){
		c+=banner(TEXTURE,p,dx,dy,angle,true,COLOR.rgb)-COLOR.rgb;
	}
	if(v.y>75.){
		vec3 light=sunlight(v,s);
		if(fade>0.)light=mix(light,sunlight(v,s-12.),fade);
		c+=light;
	}
	float water=m.r*(1.-m.a);
	if(water>.001){
		vec4 flow=tide(v,s);
		if(fade>0.)flow=mix(flow,tide(v,s-12.),fade);
		vec2 q=UV+flow.xy*water/D;
		vec4 bank=textureLod(fields,q,0.);
		float ok=bank.r*(1.-bank.a);
		vec3 wave=mix(c,textureLod(TEXTURE,q,.47).rgb,ok*.92);
		wave*=1.+flow.z;
		wave=mix(wave,vec3(.89,.978,1.),flow.w);
		c=mix(c,wave,water);
	}
	if(p.x>1040. && p.y>754. && p.y<1318.){
		vec2 extent=vec2(1744.,564.);
		vec2 local=(p-vec2(1040.,754.))/extent;
		// Filter the inclination over several pixels, independent of the
		// painted shadow slits. Each ear keeps its continuous curve.
		vec3 ear=textureLod(harvest,local,1.30).rgb;
		if(ear.r>.007){
			vec3 bend=wheat(c,ear,p,angle);
			float cover=textureLod(harvest,local-bend.xy/extent,1.30).r;
			vec3 corn=textureGrad(TEXTURE,UV-bend.xy/SIZE,dx,dy).rgb;
			corn+=bend.z*vec3(.47,1.,.82);
			c=mix(c,corn,smoothstep(.065,.57,ear.r)*smoothstep(.04,.43,cover));
		}
	}
	vec2 block=floor(p/64.);
	vec3 tile=texelFetch(tiles,ivec2(block),0).rgb;
	if(tile.b>.5){
		vec2 shift=sway(p,angle);
		if(dot(shift,shift)>.0001){
			vec2 atlas=vec2(textureSize(behind,0));
			vec2 xy=round(tile.rg*255.)*80.+8.+p-block*64.;
			vec4 fixed_at=textureGrad(behind,xy/atlas,dx*SIZE/atlas,dy*SIZE/atlas);
			vec4 moved=textureGrad(behind,(xy-shift)/atlas,dx*SIZE/atlas,dy*SIZE/atlas);
			vec3 sample_color=textureGrad(TEXTURE,UV-shift/SIZE,dx,dy).rgb;
			vec3 leaf=sample_color+(fixed_at.rgb-moved.rgb)*(1.-moved.a);
			c=mix(c,leaf,smoothstep(.003,.147,max(fixed_at.a,moved.a)));
		}
	}
	COLOR.rgb=clamp(c,vec3(0.),vec3(1.));
}
