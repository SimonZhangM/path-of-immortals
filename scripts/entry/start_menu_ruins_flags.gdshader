shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float seconds;
varying float sun;
// Height of last fastening, free end, lateral reach, gust arrival.
vec4 flag(float id){
	if(id<1.)return vec4(87.,178.,2.05,1.21);
	if(id<2.)return vec4(59.,180.,1.87,2.13);
	if(id<3.)return vec4(172.,271.,2.51,2.43);
	if(id<4.)return vec4(69.,203.,3.26,.76);
	if(id<5.)return vec4(89.,305.,5.95,1.63);
	return vec4(104.,325.,6.93,2.08);
}
void vertex(){
	sun=1.;
	if(UV.y>.5){
		vec2 s=UV*vec2(672.,688.);
		float i=floor(s.x/112.);
		vec4 cloth=flag(i);
		float height=s.y-344.-cloth.x;
		float u=clamp(height/(cloth.y-cloth.x),0.,1.);
		float v=(s.x-i*112.-56.)/36.;
		float t=TAU*fract(seconds/12.);
		float delay=cloth.w+1.26*u+.22*v;
		float load=(.55*u+.45*u*u)*smoothstep(0.,.29,u);
		float gust=.68*sin(2.*t-delay)+.24*sin(3.*t-1.32*delay+.54)+.17*sin(t-.61*delay+1.21);
		float pleat=4.*t-5.6*u-.87*v-cloth.w;
		float ripple=sin(pleat)+.29*sin(1.5*pleat-2.15*v+.42);
		float dx=cloth.z*load*(.17+.92*gust+.113*ripple);
		// A tensioned hem rises when the cloth arcs out of the plane.
		float depth=cloth.z*load*(.85*cos(2.*t-delay)+.46*ripple);
		float rise=(dx*dx+depth*depth)*.68/max(height,10.);
		VERTEX+=vec2(dx,-rise+.066*cloth.z*load*sin(pleat+.57*v));
		sun+=smoothstep(0.,.34,u)*(.043*cos(pleat+1.86*v)+.024*sin(2.*t-delay+v*2.1)+.027*gust);
	}
}
void fragment(){
	vec4 dye=texture(TEXTURE,UV);
	COLOR=vec4(dye.rgb*sun,dye.a);
}
