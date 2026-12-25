shader_type canvas_item;
render_mode unshaded;
uniform sampler2D randoms : filter_linear, repeat_enable;
#include "res://scripts/map/mountain_mist.gdshaderinc"
uniform float seconds;
const vec2 D=vec2(2787.,1568.);
varying vec2 location;
varying vec3 ribbon;
void vertex(){
	location=VERTEX/D;
	ribbon=COLOR.rgb;
}
void fragment(){
	float t=fract(seconds/12.);
	vec3 base=texture(TEXTURE,location).rgb;
	float across=abs(2.*ribbon.r-1.);
	float height=ribbon.b;
	float start=smoothstep(0.,.061,height);
	float end=1.-smoothstep(.65,1.,height);
	float gate=ribbon.g*start*end*(1.-smoothstep(.37,1.,across));
	float breakup=smoothstep(.22,.9,height);
	vec2 q=UV;
	// Long coherent strands gather into finer foam below each lip.
	float body=cloud_noise(q,920.,7.9,38.,49.,t)-.5;
	float twist=cloud_noise(q,986.,4.7,54.,169.,t)-.5;
	q.y+=(body*1.93+twist*.91)*(.39+.81*breakup);
	float strand=cloud_noise(q,1006.,2.65,52.,89.,t)-.5;
	float lace=cloud_noise(q,1085.,1.7,76.,144.,t)-.5;
	float drops=cloud_noise(q,1128.,1.31,131.,208.,t)-.5;
	float flow=body*.4+twist*.21+strand*.41+lace*.226+drops*(.058+.078*breakup);
	float film=smoothstep(-.30,.31,flow);
	float glitter=smoothstep(.13,.47,.48*strand+.46*lace+.29*body+.18*twist);
	float light=dot(base,vec3(.23,.61,.16));
	gate*=smoothstep(.31,.58,base.b)*smoothstep(.19,.40,base.g)
		*(1.-smoothstep(.154,.29,base.r-base.b));
	// Match the local colour temperature, including the bright sunlit spill
	// below the little pavilion. The cliff side stays comparatively dark.
	vec2 p=location*D;
	float backlit=smoothstep(1320.,1390.,p.x)*(1.-smoothstep(1540.,1588.,p.x))*smoothstep(1080.,1142.,p.y);
	float warm=max(backlit,smoothstep(-.084,.092,base.r-base.b));
	vec3 white=mix(vec3(.864,.931,1.),vec3(1.04,1.01,.959),warm);
	vec3 deep=mix(vec3(.273,.385,.585),vec3(.77,.704,.652),warm);
	vec3 shade=mix(base*.801,deep,.35+.16*smoothstep(.76,1.,light));
	vec3 rush=mix(shade,white,clamp(.11+.73*film+.26*glitter+.27*(light-.66),0.,1.));
	rush+=vec3(.108,.128,.141)*flow;
	rush=mix(rush,white,.18*breakup*smoothstep(.09,.43,drops+.29*body));
	float opacity=gate*mix(.62,.9,smoothstep(420.,1110.,p.y));
	COLOR=vec4(rush,opacity);
}
