shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform float seconds;
const vec2 SIZE=vec2(2784.,1566.);
varying vec2 pos;
varying vec4 sheet;
void vertex(){
	pos=VERTEX;
	sheet=COLOR;
}
void fragment(){
	vec2 uv=pos/SIZE;
	vec2 dx=dFdx(uv),dy=dFdy(uv);
	vec3 base=texture(TEXTURE,uv).rgb;
	float t=fract(seconds/12.);
	float u=sheet.r;
	float h=sheet.g;
	float kind=sheet.b;
	float gate=sheet.a*smoothstep(0.,.10,min(u,1.-u));
	gate*=smoothstep(.0,.125,h)*(1.-smoothstep(.84,1.,h));
	float wet=smoothstep(.043,.165,base.b-base.r+.1*base.g)*smoothstep(.21,.36,base.g);
	float light=smoothstep(.63,.89,min(base.g,base.b));
	gate*=max(wet,light);
	vec3 white=vec3(.91,.982,1.);
	vec2 q=UV;
	// At a foreshortened ledge the same filament may span much less than
	// one screen pixel. Fade out that octave before it turns into a grid.
	float footprint=length(vec2(dFdx(q.y),dFdy(q.y)));
	float fine=1.-smoothstep(.94,2.55,footprint);
	float middle=1.-smoothstep(2.13,4.6,footprint);
	vec3 c=base;
	// Acceleration is encoded in the longitudinal coordinate of the mesh.
	// The bridge spillway turns right, while the upper falls turn left.
	float low=step(.15,kind);
	q.y*=mix(.82,.60,low);
	// Preserve strand length and the 12 s loop while easing the current.
	float body=cloud_noise(q,646.,9.3,26.,61.,t)-.5;
	float split=cloud_noise(q,750.,5.2,37.,111.,t)-.5;
	q.y+=(body*2.13+split*1.21)*(.43+.73*h);
	float strand=(cloud_noise(q,745.,3.45,48.,177.,t)-.5)*middle;
	float film=(cloud_noise(q,846.,2.22,69.,143.,t)-.5)*fine;
	float drops=(cloud_noise(q,893.,2.68,98.,97.,t)-.5)*middle;
	float rush=.46*body+.35*split+.39*strand+.17*film+.17*h*drops;
	float foam=smoothstep(.046,.47,rush+.13*drops);
	vec2 slope=mix(vec2(-.39,.93),vec2(.84,.66),low);
	vec3 moving=textureGrad(TEXTURE,uv+slope*(split*3.5+body*4.)/SIZE,dx,dy).rgb;
	vec3 shade=mix(base,moving,.43)*(.91+.39*rush);
	c=mix(shade,white,foam*.47+.043+.058*light);
	c+=vec3(.084,.107,.114)*(film+strand)*(.48+h);
	// On the short drops, curl into light over the lip, then into shade
	// on the downward face. Leave the tall translucent veils alone.
	if(low>.5){
		float curl=h+.064*split+.037*strand;
		float ridge=1.-smoothstep(.03,.24,abs(curl-.31));
		float shadow=1.-smoothstep(.04,.29,abs(curl-.63));
		c*=1.-.24*shadow;
		c=mix(c,white,ridge*(.22+.23*rush));
	}
	gate*=mix(.74,.75,low)*mix(1.,.54+.46*smoothstep(.16,.48,h),low);
	// Only the falling sheet is sampled from the original art.
	// Feather out before the live foam begins at each landing.
	if(low>.5){
		float drop=pos.y<1400.?pos.y-1383.+.21*(pos.x-2194.):pos.y-1461.+.21*(pos.x-2372.);
		gate*=1.-smoothstep(-15.,-3.,drop);
		if(pos.y<1345.)gate*=smoothstep(1301.,1338.,pos.y);
	}else{
		gate*=1.-smoothstep(.8,.95,h);
	}
	COLOR=vec4(clamp(c,vec3(0.),vec3(1.)),gate);
}
