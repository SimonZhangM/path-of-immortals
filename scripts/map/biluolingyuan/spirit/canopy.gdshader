shader_type canvas_item;
render_mode unshaded,blend_add;
uniform float seconds;
uniform float power;
uniform float swell;
uniform float flash;
uniform sampler2D silk : filter_linear,repeat_enable;
void fragment(){
	vec2 p=vec2((UV.x-.5)*254.,(1.-UV.y)*302.-34.);
	float h=p.y;
	float s=seconds;
	float bend=sin(h*.049-2.7*s)+.43*cos(.02*h-2.*s);
	float x=p.x+3.*bend;
	float base=smoothstep(-27.,7.,h)*(1.-smoothstep(48.,240.,h));
	float rise=1.-smoothstep(0.,16.+236.*swell,h);
	float column=exp(-x*x/(1480.+12.*max(0.,h)));
	float center=exp(-x*x/87.);
	// Slow translucent shafts vary independently as they climb.
	vec2 uv=vec2(x+.35*bend,-h+90.*s);
	float coarse=textureLod(silk,uv/vec2(3354.,20482.),0.).r;
	float grain=textureLod(silk,uv/vec2(725.,9600.),0.).r;
	float thin=pow(.03+.96*grain,4.);
	float tissue=column*(.076+.19*coarse+.26*thin);
	float hem=abs(x)-64.-4.*sin(.08*h+s*2.);
	float sides=.19*exp(-.013*hem*hem)*(.27+.73*coarse);
	vec3 light=(tissue+sides)*vec3(.15,1.,.53);
	light+=vec3(.53,1.,.42)*column*.32*pow(.12+.86*coarse,3.);
	light+=vec3(.51,1.,.61)*flash*(.55*center+.39*column);
	COLOR=vec4(light,power*base*rise);
}
