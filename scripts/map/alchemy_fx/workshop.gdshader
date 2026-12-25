shader_type canvas_item;
render_mode unshaded;
#include "fields.gdshaderinc"
uniform float clock;
uniform float heat;
void fragment(){
	vec2 p=UV*vec2(716.,1075.);
	float t=clock;
	vec3 col=COLOR.rgb;
	// Window light, hanging lamp and the small aperture of the actual shop stove.
	float f=light_wave(t+.41);
	if(p.x>380. && p.x<558. && p.y>606. && p.y<770.){
		vec2 d=p-vec2(475.,696.);
		float gate=band(d.x+.042*d.y,-25.,26.,1.6)*band(d.y,-24.,24.,1.2);
		if(gate>0.){
			float hot=smoothstep(.39,.91,col.r);
			vec3 fg=flame(col,vec2((d.x+4.)/31.,(24.-d.y)/53.),t*.84+.85,heat*.47);
			col=mix(col,fg,hot*gate*.85);
		}
		col+=vec3(1.,.46,.067)*(.045+.137*f+.19*heat)*spot(p,vec2(472.,696.),vec2(80.,68.));
		col+=vec3(1.,.56,.14)*(.09+.27*f)*spot(p,vec2(448.,747.),vec2(43.,7.));
	}
	if(p.y<185.){
		col+=vec3(1.,.62,.18)*(.055+.053*sin(t*2.47)+.045*f)*spot(p,vec2(320.,85.),vec2(77.,77.));
	}
	if(p.y>440. && p.y<556. && p.x>360. && p.x<538.){
		// Keep the hand, ladle, loose herbs and bronze rim in the original pixels.
		float mask=spot(p,vec2(462.,523.),vec2(82.,66.))*band(p.y,456.,552.,3.);
		mask*=smoothstep(418.,453.,p.x)+.45*spot(p,vec2(391.,542.),vec2(27.,18.));
		mask*=smoothstep(.48,.88,col.b)*(1.-smoothstep(.16,.35,col.r-col.b));
		vec2 o=vec2(4.2*sin(p.y*.078+t*1.65),3.4*sin(t*2.1+p.x*.069));
		vec3 src=texture(TEXTURE,UV+o*mask/vec2(716.,1075.)).rgb;
		col=mix(col,src,mask*smoothstep(.51,.86,src.b)*.82);
		float ink=veil(p/55.,t*.79);
		col+=vec3(1.,.94,.85)*mask*((ink-.51)*.53+.05*heat);
	}
	COLOR=vec4(col,COLOR.a*(1.-smoothstep(.90,1.,UV.x)));
}
