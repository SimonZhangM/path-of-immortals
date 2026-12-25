shader_type canvas_item;
render_mode unshaded;
uniform sampler2D fields : filter_linear, repeat_disable;
uniform sampler2D randoms : filter_linear, repeat_enable;
uniform sampler2D flex : filter_linear, repeat_disable;
uniform sampler2D behind : filter_linear_mipmap, repeat_disable;
uniform float seconds;
#include "res://scripts/map/mountain_mist.gdshaderinc"
const vec2 SOURCE=vec2(2784.,1566.);
const vec2 ATLAS=vec2(1648.,752.);

vec2 patch(vec2 p){
	if(p.x<856. && p.y<362.) return p;
	if(p.x>2343. && p.y>942. && p.y<1304.) return p+vec2(-1472.,-928.);
	if(p.x>1542. && p.x<2265. && p.y>1142. && p.y<1483.) return p+vec2(-1536.,-752.);
	if(p.x<378. && p.y>1062. && p.y<1306.) return p+vec2(736.,-672.);
	if(p.x>1126. && p.x<1609. && p.y>1270. && p.y<1496.) return p+vec2(0.,-880.);
	return vec2(-1.);
}

// Two rotations, one about the woody fork and a smaller one at each
// terminal stem. The breeze arrives from the right in uneven intervals.
vec2 displacement(vec2 uv, vec2 p, float phase){
	vec4 response=(textureLod(flex,uv,0.)*255.-128.)/vec4(31.,31.,81.,81.);
	float travel=.0087*p.x+.0031*p.y;
	float gust=.71*sin(2.*phase+travel)+.24*cos(3.*phase+.84*travel+1.7)
		+.16*sin(phase+.49*travel+.92);
	float stalk=.67*sin(3.*phase+.029*p.x-.019*p.y-.7)
		+.29*sin(5.*phase-.022*p.x+.015*p.y+.8)+.19*cos(7.*phase+travel);
	return response.xy*gust+response.zw*stalk;
}

float crest(vec2 p, float phase, float t){
	vec2 q=vec2(p.y+.98*sin(.035*p.x+2.*phase)+.51*sin(.088*p.x-3.*phase),p.x);
	float a=cloud_noise(q,14.1,11.,10.,24.,t);
	float b=cloud_noise(vec2(-q.x,q.y),15.4,17.4,6.,119.,t);
	return .68*a+.32*b;
}
void fragment(){
	vec2 at=UV*SOURCE;
	vec2 p=at/2.9;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	float t=fract(seconds/12.);
	float phase=t*TAU;
	vec4 mask=textureLod(fields,UV,0.);
	vec3 c=COLOR.rgb;
	vec2 xy=patch(at);
	if(xy.x>=0.){
		vec2 shift=displacement(xy/ATLAS,at,phase);
		if(at.x>2336.){
			shift*=smoothstep(1005.,1015.,at.y)*smoothstep(2345.,2368.,at.x);
			// Water glints over the leading twig, just below the wharf.
			shift*=max(smoothstep(2460.,2474.,at.x),smoothstep(1134.,1144.,at.y));
			shift*=1.-smoothstep(1240.,1260.,at.y);
		}
		if(dot(shift,shift)>.0001){
			vec2 q=xy-shift;
			vec4 fixed_at=textureGrad(behind,xy/ATLAS,dx*SOURCE/ATLAS,dy*SOURCE/ATLAS);
			vec4 moved=textureGrad(behind,q/ATLAS,dx*SOURCE/ATLAS,dy*SOURCE/ATLAS);
			// Remove the old backdrop from the moved edge. Put the light from
			// this pixel back through the gap, including the sky between leaves.
			vec3 fresh=textureGrad(TEXTURE,UV-shift/SOURCE,dx,dy).rgb;
			vec3 leaves=fresh+(fixed_at.rgb-moved.rgb)*(1.-moved.a);
			c=mix(c,leaves,smoothstep(.0,.075,max(fixed_at.a,moved.a)));
		}
	}
	float water=mask.r*smoothstep(245.,295.,p.y)*(1.-smoothstep(387.5,453.5,p.y));
	water*=smoothstep(295.,535.,at.x)*(1.-smoothstep(2175.,2420.,at.x));
	if(water>.001){
		float k=crest(p,phase,t);
		float k2=crest(p*vec2(.72,.56)+81.,phase,t);
		float sx=sin(p.y*.85+5.*k2+phase*3.);
		float amber=smoothstep(.032,.26,c.r-c.b);
		vec2 offset=vec2(((k-.5)*4.+sx*.45)*(1.16+1.23*amber),(.49*sin(p.y*.44+p.x*.045-phase*3.)+(k2-.5)*1.6)*.85);
		vec2 v=UV+offset*water*.79/vec2(960.,540.);
		float ok=textureLod(fields,v,0.).r;
		vec3 wave=mix(c,textureGrad(TEXTURE,v,dx,dy).rgb,.92*ok);
		wave*=1.+(k-.5)*(.21+.404*amber)*.72;
		vec3 tint=mix(vec3(.65,.84,1.),vec3(1.,.78,.43),amber);
		float gloss=smoothstep(.752,.99,k+.18*(k2-.5));
		wave=mix(wave,tint,gloss*(.18+amber*.619)*.72);
		c=mix(c,wave,water);
	}
	if(mask.g>.001 && p.y<190. && p.x<610.){
		vec2 v=vec2(-p.y,p.x+p.y*.24);
		float curtain=cloud_noise(v,303.,1.67,37.,48.,t)*.61+cloud_noise(v,348.,.86,58.,143.,t)*.39;
		c+=vec3(.76,.87,1.)*(curtain-.49)*.51*mask.g*smoothstep(.41,.72,c.g);
	}
	if(mask.b>.001){
		vec2 q=p;
		float first=cloud_noise(q,68.,32.,2.,54.,t)-.5;
		q.y+=18.*first+9.*(cloud_noise(q,76.,11.,3.,123.,t)-.5);
		float f=cloud_noise(q,86.,14.,2.,48.,t)*.55+cloud_noise(q,76.,8.,4.,161.,t)*.31+cloud_noise(q,63.,3.,9.,22.,t)*.14;
		float fader=smoothstep(.18,.88,f);
		vec3 mist=mix(c*(.904+.15*fader),vec3(.74,.8,1.),.31*fader);
		c=mix(c,mist,mask.b);
	}
	// The distant settlement retains its existing faint, warm glimmer.
	if(p.y>128. && p.y<314. && p.x>180. && p.x<692.){
		float warm=smoothstep(.20,.56,c.r-c.b)*smoothstep(.56,.93,dot(c,vec3(.23,.64,.13)));
		float wink=.4+.32*sin(p.x*.121+5.*phase)+.26*sin(p.y*.53+p.x*.061-phase*3.);
		c+=vec3(.21,.16,.085)*warm*wink*(1.-smoothstep(575.,692.,p.x));
	}
	if(mask.a>.007){
		// Small changes in flame length affect the amber paper more than
		// the white centre. No motion of frames, tassels or window mullions.
		float seed=mask.g*TAU;
		float flame=.57*sin(phase*4.+seed+.66*cos(phase*2.+seed))
			+.32*sin(phase*7.-seed*2.)+.17*sin(phase*11.+seed*4.2)+.09*cos(phase*17.+seed*3.);
		float paper=smoothstep(.32,.86,c.r)*smoothstep(.025,.40,c.r-c.b);
		float core=smoothstep(.72,1.,c.g)*smoothstep(.62,.96,c.r);
		float amount=(.68*paper+.27*core)*sqrt(mask.a);
		float distance_scale=.62+.38*smoothstep(410.,870.,at.y);
		c+=vec3(.085,.144,.094)*amount*flame*distance_scale;
		c+=vec3(1.,.404,.097)*(.043+.037*flame)*smoothstep(0.,.28,mask.a)*distance_scale;
	}
	COLOR=vec4(clamp(c,vec3(0.),vec3(1.)),1.);
}
